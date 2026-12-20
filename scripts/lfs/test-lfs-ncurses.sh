#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILDER="$ROOT/scripts/lfs/build-lfs-ncurses.sh"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$BUILDER" || fail "Native LFS Ncurses builder has invalid Bash syntax."
grep -Fq -- '--with-shared' "$BUILDER" || fail "Ncurses must build shared libraries."
grep -Fq -- '--without-normal' "$BUILDER" || fail "Ncurses must not install static libraries."
grep -Fq -- '--with-cxx-shared' "$BUILDER" || fail "Ncurses must provide shared C++ bindings."
grep -Fq -- '--enable-pc-files' "$BUILDER" || fail "Ncurses pkg-config metadata must be installed."
grep -Fq 'sed -e' "$BUILDER" || fail "Ncurses wide-character curses.h ABI adjustment is missing."
grep -Fq 'setupterm("xterm-256color"' "$BUILDER" || fail "Ncurses native terminfo smoke consumer is missing."
[[ "$(grep -c '^CHROOT
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
for arch in amd64 arm64; do
  L="$T/$arch"
  mkdir -p "$L"/{sources,tools,usr/bin,usr/lib,usr/include,dev,proc,sys,run}
  touch "$L/tools/.glitchcore-chapter7-temporary-tools-complete" "$L/tools/.glitchcore-ch8-glibc-complete"
  for bin in bash gcc g++ make gawk env cp sed tar; do
    printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$bin"
    chmod 0755 "$L/usr/bin/$bin"
  done
  if [[ "$arch" == arm64 ]]; then : > "$L/usr/lib/ld-linux-aarch64.so.1"; else : > "$L/usr/lib/ld-linux-x86-64.so.2"; fi
  mkdir -p "$T/source/ncurses-6.6/misc"
  printf '#!/bin/sh\nexit 0\n' > "$T/source/ncurses-6.6/configure"
  printf 'xterm|xterm terminal fixture,\n' > "$T/source/ncurses-6.6/misc/terminfo.src"
  tar -czf "$L/sources/ncurses-6.6.tar.gz" -C "$T/source" ncurses-6.6
  (cd "$L/sources" && md5sum ncurses-6.6.tar.gz > md5sums)
  bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid $arch Ncurses preflight rejected."
  JOBS=3 bash "$BUILDER" --check-only "$L" >/dev/null || fail "Ncurses JOBS override rejected for $arch."
  [[ ! -e "$L/tools/.glitchcore-extra-ncurses-complete" ]] || fail "Check-only wrote Ncurses completion marker."
done

BAD="$T/bad-md5"
cp -a "$T/amd64" "$BAD"
printf tamper >> "$BAD/sources/ncurses-6.6.tar.gz"
if bash "$BUILDER" --check-only "$BAD" >/dev/null 2>&1; then fail "Modified Ncurses source archive was accepted."; fi

MISSING="$T/missing-glibc"
cp -a "$T/amd64" "$MISSING"
rm "$MISSING/tools/.glitchcore-ch8-glibc-complete"
if bash "$BUILDER" --check-only "$MISSING" >/dev/null 2>&1; then fail "Missing final Glibc marker was accepted."; fi

UNSAFE="$T/unsafe-root"
cp -a "$T/amd64" "$UNSAFE"
rm -rf "$UNSAFE/usr/lib"
ln -s /tmp "$UNSAFE/usr/lib"
if bash "$BUILDER" --check-only "$UNSAFE" >/dev/null 2>&1; then fail "Symlinked /usr/lib was accepted."; fi
if bash "$BUILDER" --check-only / >/dev/null 2>&1; then fail "Host root was accepted."; fi
echo "Native LFS Ncurses 6.6 preflight tests (amd64 + arm64): OK"
 "$BUILDER")" -eq 1 ]] || fail "Ncurses builder must have exactly one chroot here-document terminator."

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
for arch in amd64 arm64; do
  L="$T/$arch"
  mkdir -p "$L"/{sources,tools,usr/bin,usr/lib,usr/include,dev,proc,sys,run}
  touch "$L/tools/.glitchcore-chapter7-temporary-tools-complete" "$L/tools/.glitchcore-ch8-glibc-complete"
  for bin in bash gcc g++ make gawk env cp sed tar; do
    printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$bin"
    chmod 0755 "$L/usr/bin/$bin"
  done
  if [[ "$arch" == arm64 ]]; then : > "$L/usr/lib/ld-linux-aarch64.so.1"; else : > "$L/usr/lib/ld-linux-x86-64.so.2"; fi
  mkdir -p "$T/source/ncurses-6.6/misc"
  printf '#!/bin/sh\nexit 0\n' > "$T/source/ncurses-6.6/configure"
  printf 'xterm|xterm terminal fixture,\n' > "$T/source/ncurses-6.6/misc/terminfo.src"
  tar -czf "$L/sources/ncurses-6.6.tar.gz" -C "$T/source" ncurses-6.6
  (cd "$L/sources" && md5sum ncurses-6.6.tar.gz > md5sums)
  bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid $arch Ncurses preflight rejected."
  JOBS=3 bash "$BUILDER" --check-only "$L" >/dev/null || fail "Ncurses JOBS override rejected for $arch."
  [[ ! -e "$L/tools/.glitchcore-extra-ncurses-complete" ]] || fail "Check-only wrote Ncurses completion marker."
done

BAD="$T/bad-md5"
cp -a "$T/amd64" "$BAD"
printf tamper >> "$BAD/sources/ncurses-6.6.tar.gz"
if bash "$BUILDER" --check-only "$BAD" >/dev/null 2>&1; then fail "Modified Ncurses source archive was accepted."; fi

MISSING="$T/missing-glibc"
cp -a "$T/amd64" "$MISSING"
rm "$MISSING/tools/.glitchcore-ch8-glibc-complete"
if bash "$BUILDER" --check-only "$MISSING" >/dev/null 2>&1; then fail "Missing final Glibc marker was accepted."; fi

UNSAFE="$T/unsafe-root"
cp -a "$T/amd64" "$UNSAFE"
rm -rf "$UNSAFE/usr/lib"
ln -s /tmp "$UNSAFE/usr/lib"
if bash "$BUILDER" --check-only "$UNSAFE" >/dev/null 2>&1; then fail "Symlinked /usr/lib was accepted."; fi
if bash "$BUILDER" --check-only / >/dev/null 2>&1; then fail "Host root was accepted."; fi
echo "Native LFS Ncurses 6.6 preflight tests (amd64 + arm64): OK"
