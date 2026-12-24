#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILDER="$ROOT/scripts/lfs/build-lfs-lz4.sh"
LOCK="$ROOT/config/lfs-extra-sources.lock"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$BUILDER" || fail "LZ4 native LFS builder has invalid Bash syntax."
grep -cx CHROOT "$BUILDER" | grep -qx 1 || fail "LZ4 builder must contain exactly one CHROOT terminator."
entry="$(awk -F'|' '$1=="lz4"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "LZ4 source pin missing or duplicated."
IFS='|' read -r name version archive url checksum extra <<< "$entry"
[[ "$version" == 1.11.1 && "$archive" == lz4-1.11.1.tar.gz && -z "${extra:-}" ]] || fail "Unexpected LZ4 source pin."
[[ "$checksum" == 683fed08a844ad012196381e40badf80c0bbe4962959761416d41c9e67d77ec7 ]] || fail "Unexpected LZ4 SHA-256."
command -v curl >/dev/null || fail "curl is required for LZ4 source verification."
command -v sha256sum >/dev/null || fail "sha256sum is required."

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
if [[ -n "${LZ4_SOURCE_ARCHIVE:-}" ]]; then
  [[ -f "$LZ4_SOURCE_ARCHIVE" && ! -L "$LZ4_SOURCE_ARCHIVE" ]] || fail "LZ4_SOURCE_ARCHIVE is not a regular file."
  cp -- "$LZ4_SOURCE_ARCHIVE" "$T/$archive"
else
  curl --fail --location --retry 3 --retry-all-errors --connect-timeout 20 --max-time 180 --silent --show-error "$url" --output "$T/$archive"
fi
printf '%s  %s\n' "$checksum" "$T/$archive" | sha256sum --check --status || fail "LZ4 source archive does not match pinned SHA-256."

for arch in amd64 arm64; do
  L="$T/$arch"
  mkdir -p "$L"/{sources,tools,usr/bin,usr/lib,usr/include,dev,proc,sys,run}
  touch "$L/tools/.glitchcore-chapter7-temporary-tools-complete" "$L/tools/.glitchcore-ch8-glibc-complete"
  for bin in bash gcc make env; do
    printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$bin"
    chmod 0755 "$L/usr/bin/$bin"
  done
  if [[ "$arch" == arm64 ]]; then : > "$L/usr/lib/ld-linux-aarch64.so.1"; else : > "$L/usr/lib/ld-linux-x86-64.so.2"; fi
  cp "$T/$archive" "$L/sources/$archive"
  bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid $arch LZ4 preflight rejected."
  JOBS=3 bash "$BUILDER" --check-only "$L" >/dev/null || fail "JOBS override rejected for $arch."
  [[ ! -e "$L/tools/.glitchcore-extra-lz4-complete" ]] || fail "Check-only wrote the LZ4 marker."
done

BAD="$T/bad-checksum"
cp -a "$T/amd64" "$BAD"
printf tamper >> "$BAD/sources/$archive"
if bash "$BUILDER" --check-only "$BAD" >/dev/null 2>&1; then fail "Modified LZ4 source archive was accepted."; fi

UNSAFE="$T/unsafe-root"
cp -a "$T/amd64" "$UNSAFE"
rm -rf "$UNSAFE/usr/lib"
ln -s /tmp "$UNSAFE/usr/lib"
if bash "$BUILDER" --check-only "$UNSAFE" >/dev/null 2>&1; then fail "Symlinked /usr/lib was accepted."; fi
if bash "$BUILDER" --check-only / >/dev/null 2>&1; then fail "Host root was accepted."; fi
echo "Native LFS LZ4 1.11.1 preflight tests (amd64 + arm64): OK"
 "$BUILDER")" == 1 ]] || fail "LZ4 builder has an unexpected command after its chroot here-document."
entry="$(awk -F'|' '$1=="lz4"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "LZ4 source pin missing or duplicated."
IFS='|' read -r name version archive url checksum extra <<< "$entry"
[[ "$version" == 1.11.1 && "$archive" == lz4-1.11.1.tar.gz && -z "${extra:-}" ]] || fail "Unexpected LZ4 source pin."
[[ "$checksum" == 683fed08a844ad012196381e40badf80c0bbe4962959761416d41c9e67d77ec7 ]] || fail "Unexpected LZ4 SHA-256."
command -v curl >/dev/null || fail "curl is required for LZ4 source verification."
command -v sha256sum >/dev/null || fail "sha256sum is required."

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
if [[ -n "${LZ4_SOURCE_ARCHIVE:-}" ]]; then
  [[ -f "$LZ4_SOURCE_ARCHIVE" && ! -L "$LZ4_SOURCE_ARCHIVE" ]] || fail "LZ4_SOURCE_ARCHIVE is not a regular file."
  cp -- "$LZ4_SOURCE_ARCHIVE" "$T/$archive"
else
  curl --fail --location --retry 3 --retry-all-errors --connect-timeout 20 --max-time 180 --silent --show-error "$url" --output "$T/$archive"
fi
printf '%s  %s\n' "$checksum" "$T/$archive" | sha256sum --check --status || fail "LZ4 source archive does not match pinned SHA-256."

for arch in amd64 arm64; do
  L="$T/$arch"
  mkdir -p "$L"/{sources,tools,usr/bin,usr/lib,usr/include,dev,proc,sys,run}
  touch "$L/tools/.glitchcore-chapter7-temporary-tools-complete" "$L/tools/.glitchcore-ch8-glibc-complete"
  for bin in bash gcc make env; do
    printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$bin"
    chmod 0755 "$L/usr/bin/$bin"
  done
  if [[ "$arch" == arm64 ]]; then : > "$L/usr/lib/ld-linux-aarch64.so.1"; else : > "$L/usr/lib/ld-linux-x86-64.so.2"; fi
  cp "$T/$archive" "$L/sources/$archive"
  bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid $arch LZ4 preflight rejected."
  JOBS=3 bash "$BUILDER" --check-only "$L" >/dev/null || fail "JOBS override rejected for $arch."
  [[ ! -e "$L/tools/.glitchcore-extra-lz4-complete" ]] || fail "Check-only wrote the LZ4 marker."
done

BAD="$T/bad-checksum"
cp -a "$T/amd64" "$BAD"
printf tamper >> "$BAD/sources/$archive"
if bash "$BUILDER" --check-only "$BAD" >/dev/null 2>&1; then fail "Modified LZ4 source archive was accepted."; fi

UNSAFE="$T/unsafe-root"
cp -a "$T/amd64" "$UNSAFE"
rm -rf "$UNSAFE/usr/lib"
ln -s /tmp "$UNSAFE/usr/lib"
if bash "$BUILDER" --check-only "$UNSAFE" >/dev/null 2>&1; then fail "Symlinked /usr/lib was accepted."; fi
if bash "$BUILDER" --check-only / >/dev/null 2>&1; then fail "Host root was accepted."; fi
echo "Native LFS LZ4 1.11.1 preflight tests (amd64 + arm64): OK"
