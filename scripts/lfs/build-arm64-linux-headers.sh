#!/usr/bin/env bash
set -Eeuo pipefail

# GLITCH//CORE — Linux 7.1.8 API headers for the AArch64 LFS sysroot.
# This installs only exported kernel headers, not a kernel or modules.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LFS="${LFS:-$ROOT/work-lfs-arm64/lfs}"
SOURCES="$LFS/sources"
STAGE="$LFS/.arm64-linux-headers-stage"
TARGET_ARCH="${TARGET_ARCH:-arm64}"
JOBS="${JOBS:-2}"
VERSION="7.1.8"

fail(){ echo "ERROR: $*" >&2; exit 1; }
log(){ echo; echo "==> $*"; }

[[ "$(uname -s)" == "Linux" ]] || fail "Kernel headers must be built on Linux."
[[ "$(id -u)" -ne 0 ]] || fail "Do not run the LFS headers build as root."
[[ "$TARGET_ARCH" == "arm64" ]] || fail "This recipe only exports AArch64 headers (TARGET_ARCH=arm64)."
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || fail "JOBS must be a positive integer."
[[ -d "$LFS" && -d "$SOURCES" && -w "$LFS" ]] || fail "LFS and sources directories must exist and be writable."
[[ -s "$SOURCES/md5sums" ]] || fail "Official LFS checksum manifest is missing."

for cmd in make tar find install cp; do
  command -v "$cmd" >/dev/null 2>&1 || fail "Missing host command: $cmd"
done

mapfile -t archives < <(find "$SOURCES" -maxdepth 1 -type f -name "linux-$VERSION.tar.*" -print | LC_ALL=C sort)
(( ${#archives[@]} == 1 )) || fail "Expected exactly one Linux $VERSION source archive; found ${#archives[@]}."
archive="${archives[0]}"
bash "$ROOT/scripts/lfs/verify-lfs-archive.sh" "$SOURCES" "$(basename "$archive")"

src="$SOURCES/linux-$VERSION"
[[ ! -L "$src" ]] || fail "Refusing symlinked kernel source directory."
rm -rf -- "$src" "$STAGE"
log "Extracting verified Linux $VERSION sources"
tar -xf "$archive" -C "$SOURCES"
[[ -d "$src" && ! -L "$src" ]] || fail "Kernel source directory was not extracted."

log "Generating exported ARM64 kernel headers"
make -C "$src" ARCH=arm64 mrproper
make -C "$src" ARCH=arm64 -j"$JOBS" headers

mkdir -p "$STAGE"
cp -a "$src/usr/include/." "$STAGE/"
find "$STAGE" -type f ! -name '*.h' -delete

for header in linux/version.h linux/types.h asm/unistd.h asm/errno.h; do
  [[ -s "$STAGE/$header" ]] || fail "Expected exported ARM64 header missing: $header"
done

install -d "$LFS/usr/include"
cp -a "$STAGE/." "$LFS/usr/include/"

for header in linux/version.h linux/types.h asm/unistd.h asm/errno.h; do
  [[ -s "$LFS/usr/include/$header" ]] || fail "Installed ARM64 header missing: $header"
done

rm -rf -- "$STAGE"
log "Linux $VERSION AArch64 API headers installed into the isolated LFS sysroot."
echo "This is a headers checkpoint only; it is not a kernel image, rootfs or bootable Pi system."
