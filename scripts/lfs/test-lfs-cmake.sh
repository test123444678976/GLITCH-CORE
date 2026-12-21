#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILDER="$ROOT/scripts/lfs/build-lfs-cmake.sh"
LOCK="$ROOT/config/lfs-extra-sources.lock"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$BUILDER" || fail "Native LFS CMake builder has invalid Bash syntax."
grep -Fq -- '-DCMAKE_USE_OPENSSL=OFF' "$BUILDER" || fail "CMake bootstrap must disable its bundled curl OpenSSL dependency before OpenSSL is installed in LFS."
entry="$(awk -F'|' '$1=="cmake"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "CMake source pin missing or duplicated."
IFS='|' read -r name version archive url checksum extra <<< "$entry"
[[ "$version" == 4.5.1 && "$archive" == cmake-4.5.1.tar.gz && -z "${extra:-}" ]] || fail "Unexpected CMake source pin."
[[ "$checksum" == a79bf33cbe05686fdf79c2bbbcfe5e8e62ad16d3d540fa737cbedfeed41fb69e ]] || fail "Unexpected CMake source SHA-256."
command -v curl >/dev/null || fail "curl is required for CMake source verification."
command -v sha256sum >/dev/null || fail "sha256sum is required."

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
if [[ -n "${CMAKE_SOURCE_ARCHIVE:-}" ]]; then
  [[ -f "$CMAKE_SOURCE_ARCHIVE" && ! -L "$CMAKE_SOURCE_ARCHIVE" ]] || fail "CMAKE_SOURCE_ARCHIVE is not a regular file."
  cp -- "$CMAKE_SOURCE_ARCHIVE" "$T/$archive"
else
  curl --fail --location --retry 3 --retry-all-errors --connect-timeout 20 --max-time 240 --silent --show-error "$url" --output "$T/$archive"
fi
printf '%s  %s\n' "$checksum" "$T/$archive" | sha256sum --check --status || fail "CMake source archive does not match its pinned SHA-256."

for arch in amd64 arm64; do
  L="$T/$arch"
  mkdir -p "$L"/{sources,tools,usr/bin,usr/lib,usr/include,dev,proc,sys,run}
  touch "$L/tools/.glitchcore-chapter7-temporary-tools-complete" "$L/tools/.glitchcore-ch8-glibc-complete"
  for bin in bash gcc g++ make env; do
    printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$bin"
    chmod 0755 "$L/usr/bin/$bin"
  done
  if [[ "$arch" == arm64 ]]; then
    : > "$L/usr/lib/ld-linux-aarch64.so.1"
  else
    : > "$L/usr/lib/ld-linux-x86-64.so.2"
  fi
  cp "$T/$archive" "$L/sources/$archive"
  bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid $arch CMake preflight rejected."
  JOBS=3 bash "$BUILDER" --check-only "$L" >/dev/null || fail "JOBS override rejected for $arch."
  [[ ! -e "$L/tools/.glitchcore-extra-cmake-complete" ]] || fail "Check-only wrote the CMake completion marker."
done

BAD="$T/bad-checksum"
cp -a "$T/amd64" "$BAD"
printf tamper >> "$BAD/sources/$archive"
if bash "$BUILDER" --check-only "$BAD" >/dev/null 2>&1; then fail "Modified CMake source archive was accepted."; fi

MISSING="$T/missing-glibc"
cp -a "$T/amd64" "$MISSING"
rm "$MISSING/tools/.glitchcore-ch8-glibc-complete"
if bash "$BUILDER" --check-only "$MISSING" >/dev/null 2>&1; then fail "Missing final Glibc marker was accepted."; fi

UNSAFE="$T/unsafe-root"
cp -a "$T/amd64" "$UNSAFE"
rm -rf "$UNSAFE/usr/lib"
ln -s /tmp "$UNSAFE/usr/lib"
if bash "$BUILDER" --check-only "$UNSAFE" >/dev/null 2>&1; then fail "Symlinked /usr/lib was accepted."; fi

if bash "$BUILDER" --check-only / >/dev/null 2>&1; then fail "Host root filesystem was accepted."; fi
echo "Native LFS CMake 4.5.1 preflight tests (amd64 + arm64): OK"
