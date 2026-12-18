#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILDER="$ROOT/scripts/lfs/build-lfs-pkgconf.sh"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$BUILDER" || fail "Native LFS pkgconf builder has invalid Bash syntax."
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

for arch in amd64 arm64; do
  L="$T/$arch"
  mkdir -p "$L"/{sources,tools,usr/bin,usr/lib,usr/include,dev,proc,sys,run}
  touch "$L/tools/.glitchcore-chapter7-temporary-tools-complete" "$L/tools/.glitchcore-ch8-glibc-complete"
  for bin in bash gcc g++ python3 env; do
    printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$bin"
    chmod 0755 "$L/usr/bin/$bin"
  done
  if [[ "$arch" == arm64 ]]; then
    : > "$L/usr/lib/ld-linux-aarch64.so.1"
  else
    : > "$L/usr/lib/ld-linux-x86-64.so.2"
  fi

  mkdir -p "$T/src/ninja-1.13.2" "$T/src/meson-1.12.0" "$T/src/pkgconf-3.0.5"
  printf '#!/usr/bin/env python3\n# configure fixture\n' > "$T/src/ninja-1.13.2/configure.py"
  printf '#!/usr/bin/env python3\n# Meson bootstrap fixture\n' > "$T/src/meson-1.12.0/meson.py"
  printf 'project("pkgconf", "c")\n' > "$T/src/pkgconf-3.0.5/meson.build"

  tar -czf "$L/sources/ninja-1.13.2.tar.gz" -C "$T/src" ninja-1.13.2
  tar -czf "$L/sources/meson-1.12.0.tar.gz" -C "$T/src" meson-1.12.0
  tar -cJf "$L/sources/pkgconf-3.0.5.tar.xz" -C "$T/src" pkgconf-3.0.5
  (cd "$L/sources" && md5sum ninja-1.13.2.tar.gz meson-1.12.0.tar.gz pkgconf-3.0.5.tar.xz > md5sums)

  bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid $arch pkgconf preflight rejected."
  JOBS=3 bash "$BUILDER" --check-only "$L" >/dev/null || fail "JOBS override rejected for $arch."
  [[ ! -e "$L/tools/.glitchcore-ch8-ninja-complete" ]] || fail "Check-only wrote the Ninja marker."
  [[ ! -e "$L/tools/.glitchcore-ch8-pkgconf-complete" ]] || fail "Check-only wrote the Pkgconf marker."
done

BAD="$T/bad-checksum"
cp -a "$T/amd64" "$BAD"
printf tamper >> "$BAD/sources/pkgconf-3.0.5.tar.xz"
if bash "$BUILDER" --check-only "$BAD" >/dev/null 2>&1; then fail "Modified pkgconf archive was accepted."; fi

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
echo "Native LFS Ninja/Pkgconf preflight tests (amd64 + arm64): OK"
