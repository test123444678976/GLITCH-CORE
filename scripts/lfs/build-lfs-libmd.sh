#!/usr/bin/env bash
set -Eeuo pipefail

CHECK_ONLY=0
if [[ "${1:-}" == "--check-only" ]]; then CHECK_ONLY=1; shift; fi
[[ $# == 1 ]] || { echo "Usage: $0 [--check-only] /absolute/path/to/LFS-rootfs" >&2; exit 2; }
TARGET_INPUT="$1"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOCK="$ROOT/config/lfs-extra-sources.lock"
JOBS="${JOBS:-2}"
MARKER=.glitchcore-extra-libmd-complete
fail(){ echo "ERROR: $*" >&2; exit 1; }

[[ "$TARGET_INPUT" == /* && -d "$TARGET_INPUT" && ! -L "$TARGET_INPUT" ]] || fail "Target must be an existing, non-symlinked absolute directory."
TARGET="$(realpath -e -- "$TARGET_INPUT")"
[[ "$TARGET" != / ]] || fail "Refusing to use the host root filesystem."
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || fail "JOBS must be a positive integer."

entry="$(awk -F'|' '$1=="libmd"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "libmd source pin is missing or duplicated."
IFS='|' read -r name version archive url checksum <<< "$entry"
[[ "$version" == 1.3.0 && "$archive" == libmd-1.3.0.tar.xz ]] || fail "Unexpected libmd source pin."
[[ "$checksum" =~ ^[0-9a-f]{64}$ ]] || fail "Invalid libmd SHA-256 pin."

for relative in sources tools usr/bin usr/lib dev proc sys run; do
  [[ -d "$TARGET/$relative" && ! -L "$TARGET/$relative" ]] || fail "Missing or unsafe LFS directory: $relative"
done
for marker in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-glibc-complete; do
  [[ -f "$TARGET/tools/$marker" && ! -L "$TARGET/tools/$marker" ]] || fail "Required LFS checkpoint marker missing: $marker"
done
[[ -x "$TARGET/usr/bin/bash" && -x "$TARGET/usr/bin/gcc" && -x "$TARGET/usr/bin/make" && -x "$TARGET/usr/bin/env" ]] || fail "Native LFS bash, gcc, make or env is missing."

if [[ -e "$TARGET/usr/lib/ld-linux-aarch64.so.1" ]]; then
  TARGET_ARCH=arm64
  TARGET_TRIPLET=aarch64-lfs-linux-gnu
elif [[ -e "$TARGET/usr/lib/ld-linux-x86-64.so.2" ]]; then
  TARGET_ARCH=amd64
  TARGET_TRIPLET=x86_64-lfs-linux-gnu
else
  fail "Cannot identify the LFS target architecture from its glibc loader."
fi

SOURCE="$TARGET/sources/$archive"
[[ -f "$SOURCE" && ! -L "$SOURCE" ]] || fail "Missing or unsafe source archive: $SOURCE"
printf '%s  %s\n' "$checksum" "$SOURCE" | sha256sum --check --status || fail "libmd source SHA-256 mismatch."

listing="$(mktemp)"
trap 'rm -f "$listing"' EXIT
tar -tJf "$SOURCE" > "$listing" || fail "Cannot read libmd source archive."
grep -Fxq "libmd-$version/configure" "$listing" || fail "libmd configure script is missing."
grep -Fxq "libmd-$version/Makefile.in" "$listing" || fail "libmd Makefile.in is missing."
rm -f "$listing"
trap - EXIT

if (( CHECK_ONLY )); then
  echo "LFS libmd $version preflight: OK (target=$TARGET_ARCH, no mounts or writes performed)."
  exit 0
fi

[[ "$(uname -s)" == Linux && "$(id -u)" -eq 0 ]] || fail "The native LFS build must run as root on Linux."
case "$TARGET_ARCH:$(uname -m)" in
  amd64:x86_64|arm64:aarch64) ;;
  *) fail "Native runner architecture does not match LFS target $TARGET_TRIPLET." ;;
esac
for cmd in mount umount mountpoint chroot realpath; do command -v "$cmd" >/dev/null 2>&1 || fail "Missing host command: $cmd"; done
if [[ -f "$TARGET/tools/$MARKER" ]]; then
  [[ -e "$TARGET/usr/lib/libmd.so.0" && -f "$TARGET/usr/include/md5.h" ]] || fail "libmd marker exists but required outputs are missing."
  echo "LFS libmd $version is already installed and verified."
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
[[ -s libmd-1.3.0.tar.xz && ! -L libmd-1.3.0.tar.xz ]] || { echo "Missing libmd source archive." >&2; exit 1; }
rm -rf libmd-1.3.0
tar -xf libmd-1.3.0.tar.xz
cd libmd-1.3.0
./configure --prefix=/usr --disable-static
make -j"$JOBS"
if ! make check > /sources/libmd-1.3.0-make-check.log 2>&1; then
  tail -n 160 /sources/libmd-1.3.0-make-check.log >&2 || true
  echo "libmd make check failed; installation stopped." >&2
  exit 1
fi
make install
test -f /usr/include/md5.h
test -e /usr/lib/libmd.so.0
cat > /tmp/glitchcore-libmd-smoke.c <<'EOF'
#include <md5.h>
int main(void)
{
    MD5_CTX context;
    unsigned char digest[MD5_DIGEST_LENGTH];
    MD5Init(&context);
    MD5Update(&context, "GLITCH//CORE", 12);
    MD5Final(digest, &context);
    return 0;
}
EOF
/usr/bin/gcc /tmp/glitchcore-libmd-smoke.c -lmd -o /tmp/glitchcore-libmd-smoke
/tmp/glitchcore-libmd-smoke
rm -f /tmp/glitchcore-libmd-smoke.c /tmp/glitchcore-libmd-smoke
echo "GLITCH//CORE LFS libmd 1.3.0: PASSED"
CHROOT

cleanup_mounts || fail "Could not unmount all LFS virtual filesystems."
trap - EXIT INT TERM
install -d -m 0755 "$TARGET/usr/share/glitch-core/build-info"
{
  echo "GLITCH//CORE LFS extra package — libmd 1.3.0"
  echo "Target: $TARGET_TRIPLET"
  echo "Architecture: $TARGET_ARCH"
  echo "Source SHA-256: $checksum"
  echo "Test log: /sources/libmd-1.3.0-make-check.log"
  echo "Status: built, make check passed, installed and linked by an LFS-native consumer"
} > "$TARGET/usr/share/glitch-core/build-info/libmd-1.3.0.txt"
touch "$TARGET/tools/$MARKER"
echo "LFS libmd 1.3.0: PASSED (target=$TARGET_ARCH)"
