#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILDER="$ROOT/scripts/lfs/build-lfs-xxhash.sh"
LOCK="$ROOT/config/lfs-extra-sources.lock"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$BUILDER" || fail "xxHash builder has invalid Bash syntax."
entry="$(awk -F'|' '$1=="xxhash"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "xxHash source pin missing or duplicated."
IFS='|' read -r name version archive url checksum extra <<< "$entry"
[[ "$version" == 0.8.4 && "$archive" == xxhash-0.8.4.tar.gz && -z "${extra:-}" ]] || fail "Unexpected xxHash source pin."
[[ "$checksum" == 5738270935e7c3d38a79b3adf7c9692566ce7895a25f67de43ad52ab504acd32 ]] || fail "Unexpected xxHash SHA-256."
command -v curl >/dev/null || fail "curl is required for the pinned xxHash source preflight."
command -v sha256sum >/dev/null || fail "sha256sum is required."

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
if [[ -n "${XXHASH_SOURCE_ARCHIVE:-}" ]]; then
  [[ -f "$XXHASH_SOURCE_ARCHIVE" && ! -L "$XXHASH_SOURCE_ARCHIVE" ]] || fail "XXHASH_SOURCE_ARCHIVE is not a regular file."
  cp -- "$XXHASH_SOURCE_ARCHIVE" "$T/$archive"
else
  curl --fail --location --retry 3 --retry-all-errors --connect-timeout 20 --max-time 180 --silent --show-error "$url" --output "$T/$archive"
fi
printf '%s  %s\n' "$checksum" "$T/$archive" | sha256sum --check --status || fail "xxHash source does not match its pinned SHA-256."

for arch in amd64 arm64; do
  L="$T/$arch"
  mkdir -p "$L"/{sources,tools,usr/bin,usr/lib,usr/include,dev,proc,sys,run}
  touch "$L/tools/.glitchcore-chapter7-temporary-tools-complete" "$L/tools/.glitchcore-ch8-glibc-complete"
  for bin in bash gcc make env; do
    printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$bin"
    chmod 0755 "$L/usr/bin/$bin"
  done
  if [[ "$arch" == arm64 ]]; then
    : > "$L/usr/lib/ld-linux-aarch64.so.1"
  else
    : > "$L/usr/lib/ld-linux-x86-64.so.2"
  fi
  cp "$T/$archive" "$L/sources/$archive"
  bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid $arch xxHash preflight rejected."
  JOBS=3 bash "$BUILDER" --check-only "$L" >/dev/null || fail "JOBS override rejected for $arch."
  [[ ! -e "$L/tools/.glitchcore-extra-xxhash-complete" ]] || fail "Check-only wrote the xxHash completion marker."
done

BAD="$T/bad-checksum"
cp -a "$T/amd64" "$BAD"
printf 'tamper' >> "$BAD/sources/$archive"
if bash "$BUILDER" --check-only "$BAD" >/dev/null 2>&1; then fail "Modified xxHash source archive was accepted."; fi

MISSING="$T/missing-glibc"
cp -a "$T/amd64" "$MISSING"
rm "$MISSING/tools/.glitchcore-ch8-glibc-complete"
if bash "$BUILDER" --check-only "$MISSING" >/dev/null 2>&1; then fail "Missing final Glibc checkpoint was accepted."; fi

UNSAFE="$T/unsafe-root"
cp -a "$T/amd64" "$UNSAFE"
rm -rf "$UNSAFE/usr/lib"
ln -s /tmp "$UNSAFE/usr/lib"
if bash "$BUILDER" --check-only "$UNSAFE" >/dev/null 2>&1; then fail "Symlinked /usr/lib was accepted."; fi

if bash "$BUILDER" --check-only / >/dev/null 2>&1; then fail "Host root filesystem was accepted."; fi
echo "LFS xxHash 0.8.4 preflight tests (amd64 + arm64): OK"
