#!/usr/bin/env bash
set -Eeuo pipefail

CHECK_ONLY=0
if [[ "${1:-}" == "--check-only" ]]; then CHECK_ONLY=1; shift; fi
[[ $# == 1 ]] || { echo "Usage: $0 [--check-only] /absolute/path/to/LFS-rootfs" >&2; exit 2; }
TARGET_INPUT="$1"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
JOBS="${JOBS:-2}"
NINJA_MARKER=.glitchcore-ch8-ninja-complete
PKGCONF_MARKER=.glitchcore-ch8-pkgconf-complete
fail(){ echo "ERROR: $*" >&2; exit 1; }

[[ "$TARGET_INPUT" == /* && -d "$TARGET_INPUT" && ! -L "$TARGET_INPUT" ]] || fail "Target must be an existing, non-symlinked absolute directory."
TARGET="$(realpath -e -- "$TARGET_INPUT")"
[[ "$TARGET" != / ]] || fail "Refusing to use the host root filesystem."
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || fail "JOBS must be a positive integer."

for relative in sources tools usr/bin usr/lib usr/include dev proc sys run; do
  [[ -d "$TARGET/$relative" && ! -L "$TARGET/$relative" ]] || fail "Missing or unsafe LFS directory: $relative"
done
for marker in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-glibc-complete; do
  [[ -f "$TARGET/tools/$marker" && ! -L "$TARGET/tools/$marker" ]] || fail "Required LFS checkpoint marker missing: $marker"
done
[[ -x "$TARGET/usr/bin/bash" && -x "$TARGET/usr/bin/gcc" && -x "$TARGET/usr/bin/g++" && -x "$TARGET/usr/bin/python3" && -x "$TARGET/usr/bin/env" ]] || fail "Native LFS bash, gcc, g++, python3 or env is missing."

for archive in ninja-1.13.2.tar.gz meson-1.12.0.tar.gz pkgconf-3.0.5.tar.xz; do
  [[ -f "$TARGET/sources/$archive" && ! -L "$TARGET/sources/$archive" ]] || fail "Missing or unsafe source archive: $archive"
  bash "$ROOT/scripts/lfs/verify-lfs-archive.sh" "$TARGET/sources" "$archive" >/dev/null
done

check_archive_entry(){
  local archive="$1" member="$2" listing
  listing="$(mktemp)"
  if [[ "$archive" == *.xz ]]; then
    tar -tJf "$TARGET/sources/$archive" > "$listing" || { rm -f "$listing"; fail "Cannot read source archive: $archive"; }
  else
    tar -tzf "$TARGET/sources/$archive" > "$listing" || { rm -f "$listing"; fail "Cannot read source archive: $archive"; }
  fi
  grep -Fxq "$member" "$listing" || { rm -f "$listing"; fail "Expected source member is missing: $archive:$member"; }
  rm -f "$listing"
}
check_archive_entry ninja-1.13.2.tar.gz ninja-1.13.2/configure.py
check_archive_entry meson-1.12.0.tar.gz meson-1.12.0/meson.py
check_archive_entry pkgconf-3.0.5.tar.xz pkgconf-3.0.5/meson.build

source "$ROOT/scripts/lfs/native-lfs-architecture.sh"
TARGET_ARCH="$(glitchcore_lfs_detect_arch "$TARGET")"
TARGET_TRIPLET="$(glitchcore_lfs_triplet "$TARGET_ARCH")"

if (( CHECK_ONLY )); then
  echo "LFS Ninja 1.13.2 + Pkgconf 3.0.5 preflight: OK (target=$TARGET_ARCH, sources verified)."
  exit 0
fi

glitchcore_lfs_require_native_runner "$TARGET_ARCH" || fail "Build runner does not match the native LFS target."
[[ "$(uname -s)" == Linux && "$(id -u)" -eq 0 ]] || fail "The native LFS build must run as root on Linux."
for cmd in mount umount mountpoint chroot realpath; do command -v "$cmd" >/dev/null 2>&1 || fail "Missing host command: $cmd"; done
if [[ -f "$TARGET/tools/$PKGCONF_MARKER" ]]; then
  [[ -x "$TARGET/usr/bin/ninja" && -x "$TARGET/usr/bin/pkgconf" && -L "$TARGET/usr/bin/pkg-config" ]] || fail "Pkgconf marker exists but installed tools are missing."
  echo "LFS Pkgconf 3.0.5 is already installed and verified."
  exit 0
fi
if [[ -f "$TARGET/tools/$NINJA_MARKER" ]]; then
  [[ -x "$TARGET/usr/bin/ninja" ]] || fail "Ninja marker exists but /usr/bin/ninja is missing."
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

if [[ ! -x /usr/bin/ninja ]]; then
  rm -rf ninja-1.13.2
  tar -xf ninja-1.13.2.tar.gz
  cd ninja-1.13.2
  python3 configure.py --bootstrap --verbose
  test -x ninja
  install -vm755 ninja /usr/bin/ninja
  install -vDm644 misc/bash-completion /usr/share/bash-completion/completions/ninja
  install -vDm644 misc/zsh-completion /usr/share/zsh/site-functions/_ninja
  /usr/bin/ninja --version | grep -Fxq "1.13.2"
  cd /sources
fi

rm -rf pkgconf-3.0.5
tar -xf pkgconf-3.0.5.tar.xz
cd pkgconf-3.0.5
# LFS 13.1 uses the Meson source tree here to break the circular Meson dependency.
tar -xf ../meson-1.12.0.tar.gz
mkdir -p build
cd build
python3 ../meson-1.12.0/meson.py setup --prefix=/usr --buildtype=release ..
/usr/bin/ninja -j"$JOBS"
/usr/bin/ninja test
/usr/bin/ninja install

if [[ -d /usr/share/doc/pkgconf && ! -e /usr/share/doc/pkgconf-3.0.5 ]]; then
  mv /usr/share/doc/pkgconf /usr/share/doc/pkgconf-3.0.5
fi
mkdir -p /usr/share/man/man1
ln -sfv pkgconf /usr/bin/pkg-config
ln -sfv pkgconf.1 /usr/share/man/man1/pkg-config.1

test -x /usr/bin/ninja
test -x /usr/bin/pkgconf
test -L /usr/bin/pkg-config
test "$(readlink /usr/bin/pkg-config)" = pkgconf
test -s /usr/lib/libpkgconf.so
test -s /usr/share/man/man1/pkgconf.1
test "$(/usr/bin/pkgconf --version)" = 3.0.5
test "$(/usr/bin/pkg-config --version)" = 3.0.5
/usr/bin/pkg-config --exists zlib
/usr/bin/pkg-config --modversion zlib | grep -Fxq 1.3.2
echo "GLITCH//CORE LFS Ninja 1.13.2 + Pkgconf 3.0.5: PASSED"
CHROOT

cleanup_mounts || fail "Could not unmount all LFS virtual filesystems."
trap - EXIT INT TERM
install -d -m 0755 "$TARGET/usr/share/glitch-core/build-info"
{
  echo "GLITCH//CORE LFS package-manager bootstrap"
  echo "Target: $TARGET_TRIPLET"
  echo "Architecture: $TARGET_ARCH"
  echo "Sources: Ninja 1.13.2, Meson 1.12.0 bootstrap, Pkgconf 3.0.5"
  echo "Source integrity: all three archives verified against the official LFS md5sums manifest"
  echo "Status: native Ninja bootstrap completed; Pkgconf ninja test passed; pkgconf and pkg-config installed and queried zlib metadata"
} > "$TARGET/usr/share/glitch-core/build-info/pkgconf-3.0.5.txt"
touch "$TARGET/tools/$NINJA_MARKER" "$TARGET/tools/$PKGCONF_MARKER"
echo "LFS Ninja 1.13.2 + Pkgconf 3.0.5: PASSED (target=$TARGET_ARCH)"
