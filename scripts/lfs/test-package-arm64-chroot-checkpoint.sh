#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PACKAGER="$ROOT/scripts/lfs/package-arm64-chroot-checkpoint.sh"
fail(){ echo "ERROR: $*" >&2; exit 1; }
[[ "$(id -u)" -eq 0 ]] || fail "Run as root."
bash -n "$PACKAGER" || fail "ARM64 checkpoint packager has invalid shell syntax."

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
work="$tmp/work"
root="$work/lfs"
mkdir -p "$root"/{sources,tools,tools-aarch64,usr/bin,usr/lib,etc,var/log,home,root,tmp,run,dev,proc,sys,boot,mnt,opt,srv,media}
printf 'LFS_BOOK=13.1-systemd\n' > "$work/LFS-VERSION"
printf 'https://example.invalid/fixture.tar.xz\n' > "$root/sources/wget-list"
printf '0123456789abcdef0123456789abcdef  fixture.tar.xz\n' > "$root/sources/md5sums"
printf 'do not keep this downloaded source archive\n' > "$root/sources/fixture.tar.xz"
touch "$root/tools/.glitchcore-chapter6-complete" "$root/tools/.glitchcore-chroot-ready"
printf 'ARM64 Chapter 6 provenance\n' > "$root/CHAPTER-6-BUILD-INFO.txt"
cat > "$root/CHAPTER-7-CHROOT-PREP-INFO.txt" <<'EOF'
LFS_BOOK=13.1-systemd
TARGET=aarch64-lfs-linux-gnu
CHROOT_SMOKE=passed
EOF
printf 'fixture\n' > "$root/var/log/btmp"
chmod 600 "$root/var/log/btmp"
ln -s usr/bin "$root/bin"
ln -s usr/lib "$root/lib"
ln -s usr/sbin "$root/sbin"
mkdir -p "$root/usr/sbin"
printf 'AArch64 toolchain fixture\n' > "$root/tools-aarch64/README"
archive="$tmp/arm64-checkpoint.tar.gz"
bash "$PACKAGER" "$work" "$archive" 12345 12345
[[ "$(stat -c '%u:%g' "$archive")" == 12345:12345 ]] || fail "Archive ownership handoff is wrong."
[[ "$(stat -c '%a' "$archive")" == 644 ]] || fail "Archive permissions are wrong."
listing="$tmp/listing.txt"
tar -tzf "$archive" > "$listing"
grep -Fxq 'lfs/tools-aarch64/README' "$listing" || fail "Archive omitted isolated ARM64 cross-toolchain."
grep -Fxq 'lfs/sources/wget-list' "$listing" || fail "Archive omitted official LFS wget-list."
grep -Fxq 'lfs/sources/md5sums' "$listing" || fail "Archive omitted official LFS md5sums."
if grep -Fq 'lfs/sources/fixture.tar.xz' "$listing"; then fail "Archive unexpectedly included a downloaded source archive."; fi
grep -Fxq 'lfs/var/log/btmp' "$listing" || fail "Archive omitted root-only log file."
if grep -q '^lfs/lib64' "$listing"; then fail "ARM64 checkpoint must not contain x86_64 lib64."; fi
extract="$tmp/extract"
mkdir -p "$extract"
tar -xzf "$archive" -C "$extract"
[[ "$(cat "$extract/lfs/sources/wget-list")" == "https://example.invalid/fixture.tar.xz" ]] || fail "Restored official wget-list content changed."
[[ "$(cat "$extract/lfs/sources/md5sums")" == "0123456789abcdef0123456789abcdef  fixture.tar.xz" ]] || fail "Restored official md5sums content changed."
[[ ! -e "$extract/lfs/sources/fixture.tar.xz" ]] || fail "Downloaded source archive was restored into the compact checkpoint."
[[ "$(stat -c '%u:%g:%a' "$extract/lfs/var/log/btmp")" == 0:0:600 ]] || fail "Numeric ownership/mode was not preserved."
echo "GLITCH//CORE ARM64 Chapter 7 checkpoint packager tests: OK"
