#!/usr/bin/env bash
set -Eeuo pipefail

CHECK_ONLY=0
if [[ "${1:-}" == "--check-only" ]]; then CHECK_ONLY=1; shift; fi
[[ $# == 1 ]] || { echo "Usage: $0 [--check-only] /absolute/path/to/LFS-rootfs" >&2; exit 2; }
TARGET_INPUT="$1"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOCK="$ROOT/config/lfs-extra-sources.lock"
JOBS="${JOBS:-2}"
MARKER=.glitchcore-extra-openssl-complete
fail(){ echo "ERROR: $*" >&2; exit 1; }

[[ "$TARGET_INPUT" == /* && -d "$TARGET_INPUT" && ! -L "$TARGET_INPUT" ]] || fail "Target must be an absolute, existing, non-symlinked directory."
TARGET="$(realpath -e -- "$TARGET_INPUT")"
[[ "$TARGET" != / ]] || fail "Refusing host root."
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || fail "JOBS must be a positive integer."

entry="$(awk -F'|' '$1=="openssl"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "OpenSSL source pin is missing or duplicated."
IFS='|' read -r name version archive url checksum extra <<< "$entry"
[[ "$version" == 3.5.10 && "$archive" == openssl-3.5.10.tar.gz && -z "${extra:-}" ]] || fail "Unexpected OpenSSL source pin."
[[ "$checksum" == 809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03 ]] || fail "Unexpected OpenSSL SHA-256 pin."

for relative in sources tools usr/bin usr/lib usr/include dev proc sys run; do
  [[ -d "$TARGET/$relative" && ! -L "$TARGET/$relative" ]] || fail "Missing or unsafe LFS directory: $relative"
done
for marker in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-glibc-complete .glitchcore-ch8-zlib-complete; do
  [[ -f "$TARGET/tools/$marker" && ! -L "$TARGET/tools/$marker" ]] || fail "Required LFS checkpoint marker missing: $marker"
done
[[ -x "$TARGET/usr/bin/bash" && -x "$TARGET/usr/bin/gcc" && -x "$TARGET/usr/bin/make" && -x "$TARGET/usr/bin/env" && -x "$TARGET/usr/bin/perl" ]] || fail "Native LFS bash, gcc, make, env or perl is missing."
[[ -s "$TARGET/usr/include/zlib.h" && -e "$TARGET/usr/lib/libz.so" ]] || fail "Native LFS zlib headers or shared library are missing."

source_archive="$TARGET/sources/$archive"
[[ -f "$source_archive" && ! -L "$source_archive" ]] || fail "Missing or unsafe OpenSSL source archive."
printf '%s  %s\n' "$checksum" "$source_archive" | sha256sum --check --status || fail "OpenSSL source SHA-256 mismatch."
listing="$(mktemp)"
trap 'rm -f "$listing"' EXIT
tar -tzf "$source_archive" > "$listing" || fail "Cannot read OpenSSL source archive."
grep -Fxq "openssl-$version/Configure" "$listing" || fail "OpenSSL Configure script missing from pinned source archive."
grep -Fxq "openssl-$version/INSTALL.md" "$listing" || fail "OpenSSL install documentation missing from pinned source archive."
rm -f "$listing"
trap - EXIT

source "$ROOT/scripts/lfs/native-lfs-architecture.sh"
TARGET_ARCH="$(glitchcore_lfs_detect_arch "$TARGET")"
TARGET_TRIPLET="$(glitchcore_lfs_triplet "$TARGET_ARCH")"

if (( CHECK_ONLY )); then
  echo "LFS OpenSSL $version preflight: OK (target=$TARGET_ARCH, pinned source verified)."
  exit 0
fi

glitchcore_lfs_require_native_runner "$TARGET_ARCH" || fail "Build runner does not match native LFS target."
[[ "$(uname -s)" == Linux && "$(id -u)" -eq 0 ]] || fail "Native LFS build must run as root on Linux."
for cmd in mount umount mountpoint chroot realpath; do command -v "$cmd" >/dev/null 2>&1 || fail "Missing host command: $cmd"; done
if [[ -f "$TARGET/tools/$MARKER" ]]; then
  [[ -x "$TARGET/usr/bin/openssl" && -e "$TARGET/usr/lib/libcrypto.so" && -e "$TARGET/usr/lib/libssl.so" ]] || fail "OpenSSL marker exists but required outputs are missing."
  "$TARGET/usr/bin/openssl" version | grep -Eq '^OpenSSL 3[.]5[.]10([[:space:]]|$)'
  echo "LFS OpenSSL $version is already installed and verified."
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
[[ -s openssl-3.5.10.tar.gz && ! -L openssl-3.5.10.tar.gz ]] || { echo "Missing OpenSSL source archive." >&2; exit 1; }
rm -rf openssl-3.5.10
tar -xf openssl-3.5.10.tar.gz
cd openssl-3.5.10
case "$(uname -m)" in
  x86_64) platform=linux-x86_64 ;;
  aarch64) platform=linux-aarch64 ;;
  *) echo "Unsupported native OpenSSL target architecture: $(uname -m)" >&2; exit 1 ;;
esac
./Configure "$platform" --prefix=/usr --openssldir=/etc/ssl --libdir=lib shared zlib-dynamic
make -j"$JOBS"
make test
make install_sw install_ssldirs

test -x /usr/bin/openssl
test -e /usr/lib/libcrypto.so
test -e /usr/lib/libssl.so
test -s /usr/include/openssl/ssl.h
/usr/bin/openssl version | grep -Eq '^OpenSSL 3[.]5[.]10([[:space:]]|$)'
/usr/bin/openssl list -providers -provider default | grep -Fq "default"

printf 'GLITCH//CORE OpenSSL native runtime probe\n' > /sources/.glitchcore-openssl-smoke.txt
/usr/bin/openssl dgst -sha256 /sources/.glitchcore-openssl-smoke.txt > /sources/.glitchcore-openssl-smoke.digest
grep -Eq '^SHA2-256[(].+[)]= [0-9a-f]{64}
rm -f /sources/.glitchcore-openssl-smoke.txt /sources/.glitchcore-openssl-smoke.digest
echo "GLITCH//CORE LFS OpenSSL 3.5.10: PASSED"
CHROOT

cleanup_mounts || fail "Could not unmount all LFS virtual filesystems."
trap - EXIT INT TERM
install -d -m 0755 "$TARGET/usr/share/glitch-core/build-info"
{
  echo "GLITCH//CORE LFS APT HTTPS dependency — OpenSSL $version"
  echo "Target: $TARGET_TRIPLET"
  echo "Architecture: $TARGET_ARCH"
  echo "Source SHA-256: $checksum"
  echo "Status: compiled, make test passed, installed in native LFS chroot; default provider and SHA-256 runtime probe passed"
} > "$TARGET/usr/share/glitch-core/build-info/openssl-$version.txt"
touch "$TARGET/tools/$MARKER"
echo "LFS OpenSSL $version: PASSED (target=$TARGET_ARCH)"
CHROOT
 /sources/.glitchcore-openssl-smoke.digest
rm -f /sources/.glitchcore-openssl-smoke.txt /sources/.glitchcore-openssl-smoke.digest
echo "GLITCH//CORE LFS OpenSSL 3.5.10: PASSED"
CHROOT

cleanup_mounts || fail "Could not unmount all LFS virtual filesystems."
trap - EXIT INT TERM
install -d -m 0755 "$TARGET/usr/share/glitch-core/build-info"
{
  echo "GLITCH//CORE LFS APT HTTPS dependency — OpenSSL $version"
  echo "Target: $TARGET_TRIPLET"
  echo "Architecture: $TARGET_ARCH"
  echo "Source SHA-256: $checksum"
  echo "Status: compiled, make test passed, installed in native LFS chroot; default provider and SHA-256 runtime probe passed"
} > "$TARGET/usr/share/glitch-core/build-info/openssl-$version.txt"
touch "$TARGET/tools/$MARKER"
echo "LFS OpenSSL $version: PASSED (target=$TARGET_ARCH)"
CHROOT
