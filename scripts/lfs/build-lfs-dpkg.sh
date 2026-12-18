#!/usr/bin/env bash
set -Eeuo pipefail

CHECK_ONLY=0
if [[ "${1:-}" == "--check-only" ]]; then CHECK_ONLY=1; shift; fi
[[ $# == 1 ]] || { echo "Usage: $0 [--check-only] /absolute/path/to/LFS-rootfs" >&2; exit 2; }
TARGET_INPUT="$1"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOCK="$ROOT/config/package-manager-sources.lock"
FIX_HELPER="$ROOT/scripts/lfs/fix-dpkg-1.23.11-gcc16.sh"
JOBS="${JOBS:-2}"
MARKER=.glitchcore-ch8-dpkg-complete
fail(){ echo "ERROR: $*" >&2; exit 1; }

[[ "$TARGET_INPUT" == /* && -d "$TARGET_INPUT" && ! -L "$TARGET_INPUT" ]] || fail "Target must be an existing, non-symlinked absolute directory."
TARGET="$(realpath -e -- "$TARGET_INPUT")"
[[ "$TARGET" != / ]] || fail "Refusing to use the host root filesystem."
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || fail "JOBS must be a positive integer."

entry="$(awk -F'|' '$1=="dpkg"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "dpkg source pin is missing or duplicated."
IFS='|' read -r name version archive url checksum extra <<< "$entry"
[[ "$version" == 1.23.11 && "$archive" == dpkg_1.23.11.tar.xz && -z "${extra:-}" ]] || fail "Unexpected dpkg source pin."
[[ "$checksum" =~ ^[0-9a-f]{64}$ ]] || fail "Invalid dpkg SHA-256 pin."
[[ -f "$FIX_HELPER" && ! -L "$FIX_HELPER" ]] || fail "Native dpkg GCC 16 compatibility helper is missing."

for relative in sources tools usr/bin usr/lib usr/include dev proc sys run; do
  [[ -d "$TARGET/$relative" && ! -L "$TARGET/$relative" ]] || fail "Missing or unsafe LFS directory: $relative"
done
for marker in .glitchcore-extra-libmd-complete .glitchcore-ch8-pkgconf-complete .glitchcore-extra-xxhash-complete .glitchcore-ch8-zlib-complete .glitchcore-ch8-bzip2-complete .glitchcore-ch8-xz-complete; do
  [[ -f "$TARGET/tools/$marker" && ! -L "$TARGET/tools/$marker" ]] || fail "Required LFS dependency marker missing: $marker"
done
[[ -x "$TARGET/usr/bin/bash" && -x "$TARGET/usr/bin/gcc" && -x "$TARGET/usr/bin/make" && -x "$TARGET/usr/bin/env" && -x "$TARGET/usr/bin/perl" ]] || fail "Native LFS bash, gcc, make, env or perl is missing."
[[ -s "$TARGET/usr/include/md5.h" && -e "$TARGET/usr/lib/libmd.so.0" ]] || fail "Native LFS libmd headers or shared library are missing."
[[ -x "$TARGET/usr/bin/pkgconf" && -x "$TARGET/usr/bin/pkg-config" ]] || fail "Native LFS pkgconf/pkg-config is missing."
[[ -x "$TARGET/usr/bin/xxhsum" && -s "$TARGET/usr/include/xxhash.h" && -e "$TARGET/usr/lib/libxxhash.so" ]] || fail "Native LFS xxHash executable, headers or library are missing."
for library in libz.so libbz2.so liblzma.so; do
  [[ -e "$TARGET/usr/lib/$library" ]] || fail "Required target library is missing: /usr/lib/$library"
done

if [[ -e "$TARGET/usr/lib/ld-linux-aarch64.so.1" ]]; then
  TARGET_ARCH=arm64
  TARGET_TRIPLET=aarch64-lfs-linux-gnu
elif [[ -e "$TARGET/usr/lib/ld-linux-x86-64.so.2" ]]; then
  TARGET_ARCH=amd64
  TARGET_TRIPLET=x86_64-lfs-linux-gnu
else
  fail "Cannot identify the LFS target architecture from its glibc loader."
fi

FIX_HELPER_SHA256="$(sha256sum "$FIX_HELPER" | awk '{print $1}')"
SOURCE="$TARGET/sources/$archive"
[[ -f "$SOURCE" && ! -L "$SOURCE" ]] || fail "Missing or unsafe source archive: $SOURCE"
printf '%s  %s\n' "$checksum" "$SOURCE" | sha256sum --check --status || fail "dpkg source SHA-256 mismatch."

listing="$(mktemp)"
trap 'rm -f "$listing"' EXIT
tar -tJf "$SOURCE" > "$listing" || fail "Cannot read dpkg source archive."
grep -Fxq "dpkg-$version/configure" "$listing" || fail "dpkg configure script is missing from the pinned archive."
rm -f "$listing"
trap - EXIT

if (( CHECK_ONLY )); then
  echo "LFS dpkg $version preflight: OK (target=$TARGET_ARCH, no mounts or writes performed)."
  exit 0
fi

[[ "$(uname -s)" == Linux && "$(id -u)" -eq 0 ]] || fail "The native LFS build must run as root on Linux."
case "$TARGET_ARCH:$(uname -m)" in
  amd64:x86_64|arm64:aarch64) ;;
  *) fail "Native runner architecture does not match LFS target $TARGET_TRIPLET." ;;
esac
for cmd in mount umount mountpoint chroot realpath; do command -v "$cmd" >/dev/null 2>&1 || fail "Missing host command: $cmd"; done
if [[ -f "$TARGET/tools/$MARKER" ]]; then
  [[ -x "$TARGET/usr/bin/dpkg" && -x "$TARGET/usr/bin/dpkg-deb" && -x "$TARGET/usr/bin/dpkg-query" ]] || fail "dpkg marker exists but executables are missing."
  echo "LFS dpkg $version is already installed and verified."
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

FIX_HELPER_TARGET="$TARGET/sources/.glitchcore-fix-dpkg-gcc16.sh"
[[ ! -L "$FIX_HELPER_TARGET" ]] || fail "Refusing to overwrite a symlinked dpkg compatibility helper path."
install -m 0755 "$FIX_HELPER" "$FIX_HELPER_TARGET"
chroot "$TARGET" /usr/bin/env -i HOME=/root TERM=dumb PATH=/usr/bin:/usr/sbin LC_ALL=POSIX JOBS="$JOBS" /bin/bash --login -s <<'CHROOT'
set -Eeuo pipefail
cd /sources
[[ -s dpkg_1.23.11.tar.xz && ! -L dpkg_1.23.11.tar.xz ]] || { echo "Missing dpkg source archive." >&2; exit 1; }
rm -rf dpkg-1.23.11
tar -xf dpkg_1.23.11.tar.xz
cd dpkg-1.23.11
/bin/bash /sources/.glitchcore-fix-dpkg-gcc16.sh /sources/dpkg-1.23.11
./configure --prefix=/usr --sysconfdir=/etc --localstatedir=/var --disable-nls
make -j"$JOBS"
make install

test -x /usr/bin/dpkg
test -x /usr/bin/dpkg-deb
test -x /usr/bin/dpkg-query
mkdir -p /etc/dpkg/dpkg.cfg.d \
  /var/lib/dpkg/alternatives /var/lib/dpkg/info /var/lib/dpkg/parts \
  /var/lib/dpkg/updates /var/lib/dpkg/triggers
touch /var/lib/dpkg/status /var/lib/dpkg/available
native_arch="$(/usr/bin/dpkg --admindir=/var/lib/dpkg --print-architecture)"
case "$native_arch" in
  amd64|arm64) ;;
  *) echo "Unexpected dpkg native architecture: $native_arch" >&2; exit 1 ;;
esac
/usr/bin/dpkg --version > /tmp/dpkg-version.txt
/usr/bin/dpkg-deb --version > /tmp/dpkg-deb-version.txt
/usr/bin/head -n 1 /tmp/dpkg-version.txt
/usr/bin/head -n 1 /tmp/dpkg-deb-version.txt
/usr/bin/dpkg-query --admindir=/var/lib/dpkg -W >/dev/null
echo "GLITCH//CORE LFS dpkg 1.23.11: PASSED ($native_arch)"
CHROOT

rm -f -- "$TARGET/sources/.glitchcore-fix-dpkg-gcc16.sh"
cleanup_mounts || fail "Could not unmount all LFS virtual filesystems."
trap - EXIT INT TERM
install -d -m 0755 "$TARGET/usr/share/glitch-core/build-info"
{
  echo "GLITCH//CORE LFS package manager — dpkg 1.23.11"
  echo "Target: $TARGET_TRIPLET"
  echo "Architecture: $TARGET_ARCH"
  echo "Source SHA-256: $checksum"
  echo "Source compatibility fix: explicit stdlib.h include for GCC 16"
  echo "Compatibility helper SHA-256: $FIX_HELPER_SHA256"
  echo "Status: compiled and installed inside native LFS chroot; dpkg database initialized and queried"
} > "$TARGET/usr/share/glitch-core/build-info/dpkg-1.23.11.txt"
touch "$TARGET/tools/$MARKER"
echo "LFS dpkg 1.23.11: PASSED (target=$TARGET_ARCH)"
