#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PACKAGER="$ROOT/scripts/lfs/package-chapter8-checkpoint.sh"
fail(){ echo "ERROR: $*" >&2; exit 1; }

[[ "$(id -u)" -eq 0 ]] || fail "Run the checkpoint packager test as root."
bash -n "$PACKAGER" || fail "Chapter 8 checkpoint packager has invalid Bash syntax."

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
WORK="$T/work"
LFS="$WORK/lfs"
mkdir -p "$LFS"/{sources,tools,usr,bin,lib,sbin,lib64,etc,var,home,root,tmp,run,dev,proc,sys,boot,mnt,opt,srv,media}
printf 'LFS_VERSION=13.1-systemd\n' > "$WORK/LFS-VERSION"
touch "$LFS/tools/.glitchcore-chapter7-temporary-tools-complete"
touch "$LFS/tools/.glitchcore-ch8-man-pages-complete"
touch "$LFS/tools/.glitchcore-ch8-apt-cli-complete"
printf 'wget-list fixture\n' > "$LFS/sources/wget-list"
printf '0123456789abcdef0123456789abcdef  fixture-source.tar.xz\n' > "$LFS/sources/md5sums"
printf 'large source archive should not be carried\n' > "$LFS/sources/fixture-source.tar.xz"
printf 'chapter 6\n' > "$LFS/CHAPTER-6-BUILD-INFO.txt"
printf 'chapter 7 prep\n' > "$LFS/CHAPTER-7-CHROOT-PREP-INFO.txt"
printf 'chapter 7\n' > "$LFS/CHAPTER-7-BUILD-INFO.txt"
printf 'chapter 8\n' > "$LFS/CHAPTER-8-BUILD-INFO.txt"
mkdir -p "$LFS/usr/share/glitch-core"

ARCHIVE="$T/chapter8.tar.gz"
JOBS=2 bash "$PACKAGER" "$WORK" "$ARCHIVE" 12345 12345 ".glitchcore-ch8-apt-cli-complete"
[[ "$(stat -c '%u:%g' "$ARCHIVE")" == 12345:12345 ]] || fail "Checkpoint archive owner is incorrect."
[[ "$(stat -c '%a' "$ARCHIVE")" == 644 ]] || fail "Checkpoint archive mode is incorrect."

tar -tzf "$ARCHIVE" > "$T/list.txt"
grep -Fxq 'lfs/sources/wget-list' "$T/list.txt" || fail "Checkpoint omitted official wget-list."
grep -Fxq 'lfs/sources/md5sums' "$T/list.txt" || fail "Checkpoint omitted official md5sums."
grep -Fxq 'lfs/tools/.glitchcore-ch8-apt-cli-complete' "$T/list.txt" || fail "Checkpoint omitted completion marker."
if grep -Fq 'lfs/sources/fixture-source.tar.xz' "$T/list.txt"; then
  fail "Checkpoint unexpectedly carried a previously downloaded source archive."
fi

mkdir -p "$T/extract"
tar -xzf "$ARCHIVE" -C "$T/extract"
[[ "$(cat "$T/extract/lfs/sources/wget-list")" == "wget-list fixture" ]] || fail "Restored source manifest content changed."
[[ "$(cat "$T/extract/lfs/sources/md5sums")" == "0123456789abcdef0123456789abcdef  fixture-source.tar.xz" ]] || fail "Restored checksum manifest content changed."
echo "GLITCH//CORE compact Chapter 8 checkpoint packaging tests: OK"
