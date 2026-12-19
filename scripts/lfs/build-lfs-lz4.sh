#!/usr/bin/env bash
set -Eeuo pipefail

CHECK_ONLY=0
if [[ "${1:-}" == "--check-only" ]]; then CHECK_ONLY=1; shift; fi
[[ $# == 1 ]] || { echo "Usage: $0 [--check-only] /absolute/path/to/LFS-rootfs" >&2; exit 2; }
TARGET_INPUT="$1"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOCK="$ROOT/config/lfs-extra-sources.lock"
JOBS="${JOBS:-2}"
MARKER=.glitchcore-extra-lz4-complete
fail(){ echo "ERROR: $*" >&2; exit 1; }

[[ "$TARGET_INPUT" == /* && -d "$TARGET_INPUT" && ! -L "$TARGET_INPUT" ]] || fail "Target must be an absolute, existing, non-symlinked directory."
TARGET="$(realpath -e -- "$TARGET_INPUT")"
[[ "$TARGET" != / ]] || fail "Refusing host root."
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || fail "JOBS must be a positive integer."

entry="$(awk -F'|' '$1=="lz4"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "LZ4 source pin is missing or duplicated."
IFS='|' read -r name version archive url checksum extra <<< "$entry"
[[ "$version" == 1.11.1 && "$archive" == lz4-1.11.1.tar.gz && -z "${extra:-}" ]] || fail "Unexpected LZ4 source pin."
[[ "$checksum" == 683fed08a844ad012196381e40badf80c0bbe4962959761416d41c9e67d77ec7 ]] || fail "Unexpected LZ4 SHA-256 pin."

for relative in sources tools usr/bin usr/lib usr/include dev proc sys run; do
  [[ -d "$TARGET/$relative" && ! -L "$TARGET/$relative" ]] || fail "Missing or unsafe LFS directory: $relative"
done
for marker in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-glibc-complete; do
  [[ -f "$TARGET/tools/$marker" && ! -L "$TARGET/tools/$marker" ]] || fail "Required LFS checkpoint marker missing: $marker"
done
[[ -x "$TARGET/usr/bin/bash" && -x "$TARGET/usr/bin/gcc" && -x "$TARGET/usr/bin/make" && -x "$TARGET/usr/bin/env" ]] || fail "Native LFS bash, gcc, make or env is missing."

source_archive="$TARGET/sources/$archive"
[[ -f "$source_archive" && ! -L "$source_archive" ]] || fail "Missing or unsafe LZ4 source archive."
printf '%s  %s\n' "$checksum" "$source_archive" | sha256sum --check --status || fail "LZ4 source SHA-256 mismatch."
listing="$(mktemp)"
trap 'rm -f "$listing"' EXIT
tar -tzf "$source_archive" > "$listing" || fail "Cannot read LZ4 source archive."
grep -Fxq "lz4-$version/Makefile" "$listing" || fail "LZ4 Makefile missing from pinned archive."
grep -Fxq "lz4-$version/lib/lz4.h" "$listing" || fail "LZ4 public header missing from pinned archive."
rm -f "$listing"
trap - EXIT

source "$ROOT/scripts/lfs/native-lfs-architecture.sh"
TARGET_ARCH="$(glitchcore_lfs_detect_arch "$TARGET")"
TARGET_TRIPLET="$(glitchcore_lfs_triplet "$TARGET_ARCH")"

if (( CHECK_ONLY )); then
  echo "LFS LZ4 $version preflight: OK (target=$TARGET_ARCH, pinned source verified)."
  exit 0
fi

glitchcore_lfs_require_native_runner "$TARGET_ARCH" || fail "Build runner does not match native LFS target."
[[ "$(uname -s)" == Linux && "$(id -u)" -eq 0 ]] || fail "Native LFS build must run as root on Linux."
for cmd in mount umount mountpoint chroot realpath; do command -v "$cmd" >/dev/null 2>&1 || fail "Missing host command: $cmd"; done
if [[ -f "$TARGET/tools/$MARKER" ]]; then
  [[ -x "$TARGET/usr/bin/lz4" && -e "$TARGET/usr/lib/liblz4.so" && -s "$TARGET/usr/include/lz4.h" ]] || fail "LZ4 marker exists but required outputs are missing."
  "$TARGET/usr/bin/lz4" -V 2>&1 | grep -Fq "$version"
  echo "LFS LZ4 $version is already installed and verified."
  exit 0
fi
for relative in dev proc sys run; do
  mountpoint -q "$TARGET/$relative" && fail "Refusing to reuse an existing mount: $TARGET/$relative"
done

MOUNT_DEV=0 MOUNT_PROC=0 MOUNT_SYS=0 MOUNT_RUN=0
cleanup_mounts(){
  local failed=0
  if (( MOUNT_RUN )); then umount "$TARGET/run" && MOUNT_RUN=0 || failed=1; fi
  if (( MOUNT_SYS )); then umount "$TARGET/sys" && MOUNT_SYS=0 || failed=1; fi
  if (( MOUNT_PROC )); then umount "$TARGET/proc" && MOUNT_PROC=0 || failed=1; fi
  if (( MOUNT_DEV )); then umount "$TARGET/dev" && MOUNT_DEV=0 || failed=1; fi
  return "$failed"
}
cleanup_on_exit(){
  local status=$?
  trap - EXIT
  set +e
  cleanup_mounts || status=1
  exit "$status"
}
trap cleanup_on_exit EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
mount --bind /dev "$TARGET/dev"; MOUNT_DEV=1
mount -t proc proc "$TARGET/proc"; MOUNT_PROC=1
mount -t sysfs sysfs "$TARGET/sys"; MOUNT_SYS=1
mount -t tmpfs tmpfs "$TARGET/run"; MOUNT_RUN=1

chroot "$TARGET" /usr/bin/env -i HOME=/root TERM=dumb PATH=/usr/bin:/usr/sbin LC_ALL=POSIX JOBS="$JOBS" /bin/bash --login -s <<'CHROOT'
set -Eeuo pipefail
cd /sources
[[ -s lz4-1.11.1.tar.gz && ! -L lz4-1.11.1.tar.gz ]] || { echo "Missing LZ4 source archive." >&2; exit 1; }
rm -rf lz4-1.11.1
tar -xf lz4-1.11.1.tar.gz
cd lz4-1.11.1
make -j"$JOBS" BUILD_STATIC=no BUILD_SHARED=yes
make PREFIX=/usr LIBDIR=/usr/lib INCLUDEDIR=/usr/include BINDIR=/usr/bin DESTDIR=/ BUILD_STATIC=no BUILD_SHARED=yes install

test -x /usr/bin/lz4
test -e /usr/lib/liblz4.so
test -s /usr/include/lz4.h
/usr/bin/lz4 -V 2>&1 | grep -Fq "v1.11.1"

cat > /sources/.glitchcore-lz4-smoke.c <<'EOF'
#include <lz4.h>
#include <string.h>
int main(void)
{
    const char input[] = "GLITCH//CORE LZ4 runtime probe";
    char compressed[LZ4_COMPRESSBOUND(sizeof(input))];
    char output[sizeof(input)];
    int packed = LZ4_compress_default(input, compressed, (int)sizeof(input), (int)sizeof(compressed));
    if (packed <= 0) return 1;
    int unpacked = LZ4_decompress_safe(compressed, output, packed, (int)sizeof(output));
    return unpacked == (int)sizeof(input) && memcmp(input, output, sizeof(input)) == 0 ? 0 : 2;
}
EOF
/usr/bin/gcc /sources/.glitchcore-lz4-smoke.c -llz4 -o /sources/.glitchcore-lz4-smoke
/sources/.glitchcore-lz4-smoke
printf 'GLITCH//CORE LZ4 round-trip smoke test\n' > /sources/.glitchcore-lz4-smoke.txt
/usr/bin/lz4 -q -f /sources/.glitchcore-lz4-smoke.txt /sources/.glitchcore-lz4-smoke.txt.lz4
/usr/bin/lz4 -q -d -f /sources/.glitchcore-lz4-smoke.txt.lz4 /sources/.glitchcore-lz4-smoke.out
cmp /sources/.glitchcore-lz4-smoke.txt /sources/.glitchcore-lz4-smoke.out
rm -f /sources/.glitchcore-lz4-smoke.c /sources/.glitchcore-lz4-smoke /sources/.glitchcore-lz4-smoke.txt /sources/.glitchcore-lz4-smoke.txt.lz4 /sources/.glitchcore-lz4-smoke.out
echo "GLITCH//CORE LFS LZ4 1.11.1: PASSED"
CHROOT

cleanup_mounts || fail "Could not unmount all LFS virtual filesystems."
trap - EXIT INT TERM
install -d -m 0755 "$TARGET/usr/share/glitch-core/build-info"
{
  echo "GLITCH//CORE LFS APT compression dependency — LZ4 $version"
  echo "Target: $TARGET_TRIPLET"
  echo "Architecture: $TARGET_ARCH"
  echo "Source SHA-256: $checksum"
  echo "Status: compiled and installed inside native LFS chroot; shared-library C consumer and CLI round-trip tests passed"
} > "$TARGET/usr/share/glitch-core/build-info/lz4-$version.txt"
touch "$TARGET/tools/$MARKER"
echo "LFS LZ4 $version: PASSED (target=$TARGET_ARCH)"
CHROOT
