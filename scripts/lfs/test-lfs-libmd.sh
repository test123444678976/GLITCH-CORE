#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
BUILDER="$ROOT/scripts/lfs/build-lfs-libmd.sh"
LOCK="$ROOT/config/lfs-extra-sources.lock"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$BUILDER" || fail "libmd builder has invalid Bash syntax."
entry="$(awk -F'|' '$1=="libmd"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "libmd lock entry missing or duplicated."
IFS='|' read -r name version archive url checksum <<< "$entry"
[[ "$version" == 1.3.0 && "$archive" == libmd-1.3.0.tar.xz ]] || fail "Unexpected libmd source pin."
[[ "$checksum" == fc0f1eb6b6766470326f2c014693809190e67dba84274a6fbae9d4912d066706 ]] || fail "Unexpected libmd source digest."
command -v curl >/dev/null || fail "curl is required to fetch the small pinned libmd source fixture."

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
curl --fail --location --retry 3 --silent --show-error "$url" --output "$T/$archive"
printf '%s  %s\n' "$checksum" "$T/$archive" | sha256sum --check --status || fail "Downloaded libmd source does not match the pinned SHA-256."

for arch in amd64 arm64; do
  L="$T/$arch"
  mkdir -p "$L"/{sources,tools,usr/bin,usr/lib,dev,proc,sys,run}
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
  bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid $arch libmd preflight rejected."
  JOBS=3 bash "$BUILDER" --check-only "$L" >/dev/null || fail "JOBS override rejected for $arch."
  [[ ! -e "$L/tools/.glitchcore-extra-libmd-complete" ]] || fail "Check-only wrote the libmd completion marker."
done

BAD="$T/bad-checksum"
cp -a "$T/amd64" "$BAD"
printf 'tamper' >> "$BAD/sources/$archive"
if bash "$BUILDER" --check-only "$BAD" >/dev/null 2>&1; then fail "Modified libmd source archive was accepted."; fi

MISSING="$T/missing-marker"
cp -a "$T/amd64" "$MISSING"
rm "$MISSING/tools/.glitchcore-chapter7-temporary-tools-complete"
if bash "$BUILDER" --check-only "$MISSING" >/dev/null 2>&1; then fail "Missing Chapter 7 checkpoint was accepted."; fi

UNSAFE="$T/unsafe-root"
cp -a "$T/amd64" "$UNSAFE"
rm -rf "$UNSAFE/usr/lib"
ln -s /tmp "$UNSAFE/usr/lib"
if bash "$BUILDER" --check-only "$UNSAFE" >/dev/null 2>&1; then fail "Symlinked /usr/lib was accepted."; fi

if bash "$BUILDER" --check-only / >/dev/null 2>&1; then fail "Host root filesystem was accepted."; fi
MISSING_GLIBC="$T/missing-glibc-marker"
cp -a "$T/amd64" "$MISSING_GLIBC"
rm "$MISSING_GLIBC/tools/.glitchcore-ch8-glibc-complete"
if bash "$BUILDER" --check-only "$MISSING_GLIBC" >/dev/null 2>&1; then fail "Missing final Glibc checkpoint was accepted."; fi

echo "LFS libmd 1.3.0 preflight tests (amd64 + arm64): OK"
