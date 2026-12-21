#!/usr/bin/env bash
set -Eeuo pipefail

# Package the Raspberry Pi 4B ARM64 Chapter 7 rootfs with numeric ownership.
# The resulting archive is handed back to the unprivileged Actions upload step.
fail(){ echo "ERROR: $*" >&2; exit 1; }
[[ $# -eq 4 ]] || fail "Usage: $0 WORK_ROOT ABSOLUTE_ARCHIVE_PATH OWNER_UID OWNER_GID"
WORK_ROOT_INPUT="$1"
ARCHIVE_INPUT="$2"
OWNER_UID="$3"
OWNER_GID="$4"

[[ "$(id -u)" -eq 0 ]] || fail "Run ARM64 checkpoint packaging as root."
[[ "$WORK_ROOT_INPUT" == /* && -d "$WORK_ROOT_INPUT" ]] || fail "WORK_ROOT must be an existing absolute directory."
[[ "$ARCHIVE_INPUT" == /* ]] || fail "Archive path must be absolute."
[[ "$OWNER_UID" =~ ^[0-9]+$ && "$OWNER_GID" =~ ^[0-9]+$ ]] || fail "Archive owner must use numeric UID and GID."

WORK_ROOT="$(realpath -e -- "$WORK_ROOT_INPUT")"
[[ "$WORK_ROOT" != "/" ]] || fail "Refusing to package from host root."
ROOTFS="$WORK_ROOT/lfs"
[[ -d "$ROOTFS" && ! -L "$ROOTFS" ]] || fail "Expected an ordinary ARM64 LFS rootfs at $ROOTFS."
[[ -s "$ROOTFS/sources/wget-list" && -s "$ROOTFS/sources/md5sums" ]] || fail "Official LFS source manifests are missing."
[[ -s "$WORK_ROOT/LFS-VERSION" && ! -L "$WORK_ROOT/LFS-VERSION" ]] || fail "Verified LFS version marker is missing."
[[ -f "$ROOTFS/tools/.glitchcore-chapter6-complete" ]] || fail "ARM64 Chapter 6 completion marker is missing."
[[ -f "$ROOTFS/tools/.glitchcore-chroot-ready" ]] || fail "ARM64 Chapter 7 chroot-ready marker is missing."
[[ -d "$ROOTFS/tools-aarch64" && ! -L "$ROOTFS/tools-aarch64" ]] || fail "Isolated AArch64 cross-toolchain tree is missing."
[[ -f "$ROOTFS/CHAPTER-6-BUILD-INFO.txt" ]] || fail "ARM64 Chapter 6 provenance is missing."
[[ -f "$ROOTFS/CHAPTER-7-CHROOT-PREP-INFO.txt" ]] || fail "ARM64 Chapter 7 preparation provenance is missing."
grep -Fxq "TARGET=aarch64-lfs-linux-gnu" "$ROOTFS/CHAPTER-7-CHROOT-PREP-INFO.txt" || fail "Unexpected Chapter 7 target triplet."
grep -Fxq "CHROOT_SMOKE=passed" "$ROOTFS/CHAPTER-7-CHROOT-PREP-INFO.txt" || fail "ARM64 chroot smoke test is not recorded as passed."
[[ ! -e "$ROOTFS/lib64" && ! -L "$ROOTFS/lib64" ]] || fail "Refusing to package an x86_64 /lib64 loader directory."

ARCHIVE_PARENT_INPUT="$(dirname -- "$ARCHIVE_INPUT")"
[[ -d "$ARCHIVE_PARENT_INPUT" ]] || fail "Archive parent directory does not exist."
ARCHIVE_PARENT="$(realpath -e -- "$ARCHIVE_PARENT_INPUT")"
ARCHIVE="$ARCHIVE_PARENT/$(basename -- "$ARCHIVE_INPUT")"
[[ ! -e "$ARCHIVE" && ! -L "$ARCHIVE" ]] || fail "Refusing to overwrite an existing archive."
case "$ARCHIVE/" in "$ROOTFS/"*) fail "Archive must be outside the target rootfs." ;; esac

FILES=(
  LFS-VERSION
  lfs/sources/wget-list lfs/sources/md5sums lfs/tools lfs/tools-aarch64
  lfs/usr lfs/bin lfs/lib lfs/sbin
  lfs/etc lfs/var lfs/home lfs/root lfs/tmp lfs/run lfs/dev lfs/proc lfs/sys
  lfs/boot lfs/mnt lfs/opt lfs/srv lfs/media
  lfs/CHAPTER-6-BUILD-INFO.txt lfs/CHAPTER-7-CHROOT-PREP-INFO.txt
)
if [[ -f "$ROOTFS/tools/.glitchcore-chapter7-temporary-tools-complete" ]]; then
  [[ -s "$ROOTFS/CHAPTER-7-BUILD-INFO.txt" ]] || fail "Chapter 7 completion marker exists without provenance."
  FILES+=(lfs/CHAPTER-7-BUILD-INFO.txt)
fi
if [[ -f "$ROOTFS/tools/.glitchcore-ch8-glibc-complete" ]]; then
  [[ -s "$ROOTFS/CHAPTER-8-BUILD-INFO.txt" ]] || fail "Chapter 8 Glibc marker exists without Chapter 8 provenance."
  FILES+=(lfs/CHAPTER-8-BUILD-INFO.txt)
fi
if [[ -f "$ROOTFS/tools/.glitchcore-extra-libmd-complete" ]]; then
  [[ -s "$ROOTFS/usr/share/glitch-core/build-info/libmd-1.3.0.txt" ]] || fail "libmd marker exists without package provenance."
fi

umask 022
# Compress in parallel when pigz is available on the native runner. Keep
# the same gzip container so all existing checkpoint consumers can continue
# to restore archives with tar -xzf.
if command -v pigz >/dev/null 2>&1; then
  PIGZ_PROCS="${JOBS:-2}"
  [[ "$PIGZ_PROCS" =~ ^[1-9][0-9]*$ ]] || fail "JOBS must be a positive integer for pigz."
  tar --numeric-owner --use-compress-program="pigz -p $PIGZ_PROCS" -cf "$ARCHIVE" -C "$WORK_ROOT" "${FILES[@]}"
else
  tar --numeric-owner -czf "$ARCHIVE" -C "$WORK_ROOT" "${FILES[@]}"
fi
tar -tzf "$ARCHIVE" >/dev/null
test -s "$ARCHIVE"
chown -- "$OWNER_UID:$OWNER_GID" "$ARCHIVE"
chmod 0644 "$ARCHIVE"

echo "ARM64 LFS checkpoint packaged with numeric ownership and Unix permissions."
echo "Archive: $ARCHIVE"
echo "Archive owner: $OWNER_UID:$OWNER_GID"
echo "This is a CI rootfs checkpoint, not a bootable Raspberry Pi image."
