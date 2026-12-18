#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILDER="$ROOT/scripts/lfs/build-lfs-dpkg.sh"
LOCK="$ROOT/config/package-manager-sources.lock"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$BUILDER" || fail "Native LFS dpkg builder has invalid Bash syntax."
bash "$ROOT/scripts/lfs/test-dpkg-1.23.11-gcc16-fix.sh"
entry="$(awk -F'|' '$1=="dpkg"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "dpkg source pin is missing or duplicated."
IFS='|' read -r name version archive url checksum extra <<< "$entry"
[[ "$version" == 1.23.11 && "$archive" == dpkg_1.23.11.tar.xz && -z "${extra:-}" ]] || fail "Unexpected dpkg source pin."
[[ "$checksum" =~ ^[0-9a-f]{64}$ ]] || fail "Invalid dpkg source SHA-256."
command -v curl >/dev/null || fail "curl is required to fetch the pinned dpkg source for preflight tests."

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
if [[ -n "${DPKG_SOURCE_ARCHIVE:-}" ]]; then
  [[ -f "$DPKG_SOURCE_ARCHIVE" && ! -L "$DPKG_SOURCE_ARCHIVE" ]] || fail "DPKG_SOURCE_ARCHIVE is not a regular file."
  cp -- "$DPKG_SOURCE_ARCHIVE" "$T/$archive"
else
  curl --fail --location --retry 3 --retry-all-errors --connect-timeout 20 --max-time 240 --silent --show-error "$url" --output "$T/$archive"
fi
printf '%s  %s\n' "$checksum" "$T/$archive" | sha256sum --check --status || fail "dpkg source does not match its pinned SHA-256."

for arch in amd64 arm64; do
  L="$T/$arch"
  mkdir -p "$L"/{sources,tools,usr/bin,usr/lib,usr/include,dev,proc,sys,run}
  for marker in .glitchcore-extra-libmd-complete .glitchcore-ch8-pkgconf-complete .glitchcore-extra-xxhash-complete .glitchcore-ch8-zlib-complete .glitchcore-ch8-bzip2-complete .glitchcore-ch8-xz-complete; do
    touch "$L/tools/$marker"
  done
  for bin in bash gcc make env perl pkgconf xxhsum; do
    printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$bin"
    chmod 0755 "$L/usr/bin/$bin"
  done
  printf '/* libmd API fixture header */\\n' > "$L/usr/include/md5.h"
  for library in libmd.so.0 libz.so libbz2.so liblzma.so; do : > "$L/usr/lib/$library"; done
  ln -s pkgconf "$L/usr/bin/pkg-config"
  printf '%s\n' '/* xxHash API fixture */' > "$L/usr/include/xxhash.h"
  : > "$L/usr/lib/libxxhash.so"
  if [[ "$arch" == arm64 ]]; then
    : > "$L/usr/lib/ld-linux-aarch64.so.1"
  else
    : > "$L/usr/lib/ld-linux-x86-64.so.2"
  fi
  cp "$T/$archive" "$L/sources/$archive"
  bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid $arch dpkg preflight rejected."
  JOBS=3 bash "$BUILDER" --check-only "$L" >/dev/null || fail "JOBS override rejected for $arch."
  [[ ! -e "$L/tools/.glitchcore-ch8-dpkg-complete" ]] || fail "Check-only wrote the dpkg completion marker."
done

BAD="$T/bad-checksum"
cp -a "$T/amd64" "$BAD"
printf 'tamper' >> "$BAD/sources/$archive"
if bash "$BUILDER" --check-only "$BAD" >/dev/null 2>&1; then fail "Modified dpkg source archive was accepted."; fi

MISSING="$T/missing-dependency"
cp -a "$T/amd64" "$MISSING"
rm "$MISSING/tools/.glitchcore-extra-libmd-complete"
if bash "$BUILDER" --check-only "$MISSING" >/dev/null 2>&1; then fail "Missing libmd marker was accepted."; fi

MISSING_XXHASH="$T/missing-xxhash"
cp -a "$T/amd64" "$MISSING_XXHASH"
rm "$MISSING_XXHASH/tools/.glitchcore-extra-xxhash-complete"
if bash "$BUILDER" --check-only "$MISSING_XXHASH" >/dev/null 2>&1; then fail "Missing xxHash marker was accepted."; fi

UNSAFE="$T/unsafe-root"
cp -a "$T/amd64" "$UNSAFE"
rm -rf "$UNSAFE/usr/lib"
ln -s /tmp "$UNSAFE/usr/lib"
if bash "$BUILDER" --check-only "$UNSAFE" >/dev/null 2>&1; then fail "Symlinked /usr/lib was accepted."; fi

if bash "$BUILDER" --check-only / >/dev/null 2>&1; then fail "Host root filesystem was accepted."; fi
echo "Native LFS dpkg 1.23.11 preflight tests (amd64 + arm64): OK"
