#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILDER="$ROOT/scripts/lfs/build-lfs-alsa.sh"
PACKAGER="$ROOT/scripts/lfs/package-chapter8-checkpoint.sh"
LOCK="$ROOT/config/lfs-extra-sources.lock"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$BUILDER" || fail "Native LFS ALSA builder has invalid Bash syntax."
bash -n "$PACKAGER" || fail "Chapter 8 checkpoint packager has invalid Bash syntax."
terminators="$(grep -c '^CHROOT$' "$BUILDER" || true)"
[[ "$terminators" == 1 ]] || fail "ALSA builder must have exactly one closing CHROOT here-document marker."
grep -Fq 'ch8|extra' "$PACKAGER" || fail "Chapter 8 checkpoint packager must accept validated extra-package markers."

read_pin(){
  local wanted="$1" version="$2" archive="$3" sha="$4" line
  line="$(awk -F'|' -v wanted="$wanted" '$1==wanted{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "ALSA source pin missing or duplicated: $wanted"
  IFS='|' read -r n v a u h extra <<< "$line"
  [[ "$v" == "$version" && "$a" == "$archive" && "$h" == "$sha" && -z "${extra:-}" ]] || fail "Unexpected ALSA source pin: $wanted"
  printf '%s\n' "$line"
}
LIB_LINE="$(read_pin alsa-lib 1.2.16.1 alsa-lib-1.2.16.1.tar.bz2 f740db7f488255944ffd4428416ee3390a96742856916433df468c281436480e)"
UTILS_LINE="$(read_pin alsa-utils 1.2.16 alsa-utils-1.2.16.tar.bz2 092399d5e8749a1d5e188e393157521cec4b75693b60ebb79bbce728cff2232c)"
IFS='|' read -r _ _ LIB_ARCHIVE LIB_URL LIB_SHA <<< "$LIB_LINE"
IFS='|' read -r _ _ UTILS_ARCHIVE UTILS_URL UTILS_SHA <<< "$UTILS_LINE"

command -v sha256sum >/dev/null || fail "sha256sum is required."
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
verify_source(){
  local kind="$1" archive="$2" url="$3" sha="$4" variable source_path
  variable="ALSA_${kind}_SOURCE_ARCHIVE"
  source_path="${!variable:-}"
  if [[ -n "$source_path" ]]; then
    [[ -f "$source_path" && ! -L "$source_path" ]] || fail "$variable must be a regular file."
    cp -- "$source_path" "$T/$archive"
  else
    curl --fail --location --retry 3 --retry-all-errors --connect-timeout 20 --max-time 180 --silent --show-error "$url" --output "$T/$archive"
  fi
  printf '%s  %s\\n' "$sha" "$T/$archive" | sha256sum --check --status || fail "ALSA source SHA-256 mismatch: $archive"
}
verify_source LIB "$LIB_ARCHIVE" "$LIB_URL" "$LIB_SHA"
verify_source UTILS "$UTILS_ARCHIVE" "$UTILS_URL" "$UTILS_SHA"
tar -tjf "$T/$LIB_ARCHIVE" > "$T/alsa-lib-list.txt" || fail "Cannot read ALSA Library source archive."
tar -tjf "$T/$UTILS_ARCHIVE" > "$T/alsa-utils-list.txt" || fail "Cannot read ALSA Utilities source archive."
grep -Fxq 'alsa-lib-1.2.16.1/configure' "$T/alsa-lib-list.txt" || fail "ALSA Library configure script missing."
grep -Fxq 'alsa-utils-1.2.16/configure' "$T/alsa-utils-list.txt" || fail "ALSA Utilities configure script missing."

for arch in amd64 arm64; do
  L="$T/$arch"
  mkdir -p "$L"/{sources,tools,usr/bin,usr/lib,usr/include/ncursesw,usr/share/dpkg,dev,proc,sys,run}
  touch "$L/tools/.glitchcore-chapter7-temporary-tools-complete" "$L/tools/.glitchcore-ch8-glibc-complete" "$L/tools/.glitchcore-ch8-pkgconf-complete"
  for bin in bash gcc make env pkgconf; do
    printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$bin"
    chmod 0755 "$L/usr/bin/$bin"
  done
  printf '/* ncurses header fixture */\n' > "$L/usr/include/ncursesw/curses.h"
  : > "$L/usr/lib/libncursesw.so"
  if [[ "$arch" == arm64 ]]; then
    : > "$L/usr/lib/ld-linux-aarch64.so.1"
  else
    : > "$L/usr/lib/ld-linux-x86-64.so.2"
  fi
  cp "$T/$LIB_ARCHIVE" "$L/sources/$LIB_ARCHIVE"
  cp "$T/$UTILS_ARCHIVE" "$L/sources/$UTILS_ARCHIVE"

  bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid $arch clean ALSA full preflight rejected."
  bash "$BUILDER" --lib-only --check-only "$L" >/dev/null || fail "Valid $arch ALSA Library preflight rejected."
  if bash "$BUILDER" --utils-only --check-only "$L" >/dev/null 2>&1; then
    fail "ALSA Utilities accepted a rootfs without the ALSA Library marker."
  fi
  touch "$L/tools/.glitchcore-extra-alsa-lib-complete"
  mkdir -p "$L/usr/include/alsa"
  printf '/* ALSA header fixture */\n' > "$L/usr/include/alsa/asoundlib.h"
  : > "$L/usr/lib/libasound.so"
  : > "$L/usr/lib/libatopology.so"
  bash "$BUILDER" --utils-only --check-only "$L" >/dev/null || fail "Valid $arch ALSA Utilities preflight rejected."
  JOBS=3 bash "$BUILDER" --check-only "$L" >/dev/null || fail "ALSA JOBS override rejected for $arch."
  [[ ! -e "$L/tools/.glitchcore-extra-alsa-utils-complete" ]] || fail "Check-only wrote ALSA Utilities marker."
done

BAD="$T/bad-lib-checksum"
cp -a "$T/amd64" "$BAD"
printf tamper >> "$BAD/sources/$LIB_ARCHIVE"
if bash "$BUILDER" --check-only "$BAD" >/dev/null 2>&1; then fail "Modified ALSA Library source archive was accepted."; fi
MISSING="$T/missing-glibc"
cp -a "$T/amd64" "$MISSING"
rm "$MISSING/tools/.glitchcore-ch8-glibc-complete"
if bash "$BUILDER" --lib-only --check-only "$MISSING" >/dev/null 2>&1; then fail "Missing final Glibc marker was accepted."; fi
MISSING_LIB="$T/missing-alsa-lib"
cp -a "$T/amd64" "$MISSING_LIB"
rm "$MISSING_LIB/tools/.glitchcore-extra-alsa-lib-complete"
if bash "$BUILDER" --utils-only --check-only "$MISSING_LIB" >/dev/null 2>&1; then fail "Missing ALSA Library marker was accepted for ALSA Utilities."; fi
UNSAFE="$T/unsafe-root"
cp -a "$T/amd64" "$UNSAFE"
rm -rf "$UNSAFE/usr/lib"
ln -s /tmp "$UNSAFE/usr/lib"
if bash "$BUILDER" --check-only "$UNSAFE" >/dev/null 2>&1; then fail "Symlinked /usr/lib was accepted."; fi
if bash "$BUILDER" --check-only / >/dev/null 2>&1; then fail "Host root was accepted."; fi
echo "Native LFS ALSA Library/Utilities preflight tests (amd64 + arm64): OK"
