#!/usr/bin/env bash
set -Eeuo pipefail

CHECK_ONLY=0
if [[ "${1:-}" == "--check-only" ]]; then CHECK_ONLY=1; shift; fi
[[ $# == 1 ]] || { echo "Usage: $0 [--check-only] /absolute/path/to/LFS-rootfs" >&2; exit 2; }
TARGET_INPUT="$1"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOCK="$ROOT/config/lfs-extra-sources.lock"
JOBS="${JOBS:-2}"
MARKER=.glitchcore-extra-cmake-complete
fail(){ echo "ERROR: $*" >&2; exit 1; }

[[ "$TARGET_INPUT" == /* && -d "$TARGET_INPUT" && ! -L "$TARGET_INPUT" ]] || fail "Target must be an existing, non-symlinked absolute directory."
TARGET="$(realpath -e -- "$TARGET_INPUT")"
[[ "$TARGET" != / ]] || fail "Refusing to use the host root filesystem."
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || fail "JOBS must be a positive integer."

entry="$(awk -F'|' '$1=="cmake"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "CMake source pin is missing or duplicated."
IFS='|' read -r name version archive url checksum extra <<< "$entry"
[[ "$version" == 4.5.1 && "$archive" == cmake-4.5.1.tar.gz && -z "${extra:-}" ]] || fail "Unexpected CMake source pin."
[[ "$checksum" =~ ^[0-9a-f]{64}$ ]] || fail "Invalid CMake SHA-256 pin."

for relative in sources tools usr/bin usr/lib usr/include dev proc sys run; do
  [[ -d "$TARGET/$relative" && ! -L "$TARGET/$relative" ]] || fail "Missing or unsafe LFS directory: $relative"
done
for marker in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-glibc-complete; do
  [[ -f "$TARGET/tools/$marker" && ! -L "$TARGET/tools/$marker" ]] || fail "Required LFS checkpoint marker missing: $marker"
done
[[ -x "$TARGET/usr/bin/bash" && -x "$TARGET/usr/bin/gcc" && -x "$TARGET/usr/bin/g++" && -x "$TARGET/usr/bin/make" && -x "$TARGET/usr/bin/env" ]] || fail "Native LFS bash, gcc, g++, make or env is missing."

source_archive="$TARGET/sources/$archive"
[[ -f "$source_archive" && ! -L "$source_archive" ]] || fail "Missing or unsafe source archive: $source_archive"
printf '%s  %s\n' "$checksum" "$source_archive" | sha256sum --check --status || fail "CMake source SHA-256 mismatch."

listing="$(mktemp)"
trap 'rm -f "$listing"' EXIT
tar -tzf "$source_archive" > "$listing" || fail "Cannot read CMake source archive."
grep -Fxq "cmake-$version/bootstrap" "$listing" || fail "CMake bootstrap script is missing from source archive."
grep -Fxq "cmake-$version/CMakeLists.txt" "$listing" || fail "Top-level CMakeLists.txt is missing from source archive."
rm -f "$listing"
trap - EXIT

source "$ROOT/scripts/lfs/native-lfs-architecture.sh"
TARGET_ARCH="$(glitchcore_lfs_detect_arch "$TARGET")"
TARGET_TRIPLET="$(glitchcore_lfs_triplet "$TARGET_ARCH")"

if (( CHECK_ONLY )); then
  echo "LFS CMake $version preflight: OK (target=$TARGET_ARCH, source SHA-256 verified)."
  exit 0
fi

glitchcore_lfs_require_native_runner "$TARGET_ARCH" || fail "Build runner does not match the native LFS target."
[[ "$(uname -s)" == Linux && "$(id -u)" -eq 0 ]] || fail "The native LFS build must run as root on Linux."
for cmd in mount umount mountpoint chroot realpath; do command -v "$cmd" >/dev/null 2>&1 || fail "Missing host command: $cmd"; done
if [[ -f "$TARGET/tools/$MARKER" ]]; then
  [[ -x "$TARGET/usr/bin/cmake" && -x "$TARGET/usr/bin/ctest" && -x "$TARGET/usr/bin/cpack" ]] || fail "CMake marker exists but required tools are missing."
  "$TARGET/usr/bin/cmake" --version | grep -Fxq "cmake version $version" || fail "Installed CMake version does not match its completion marker."
  echo "LFS CMake $version is already installed and verified."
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
[[ -s cmake-4.5.1.tar.gz && ! -L cmake-4.5.1.tar.gz ]] || { echo "Missing CMake source archive." >&2; exit 1; }
rm -rf cmake-4.5.1
tar -xf cmake-4.5.1.tar.gz
cd cmake-4.5.1

# Build from the pinned source with the target GCC toolchain. Do not copy
# CMake executables or libraries from the GitHub runner into the LFS root.
./bootstrap --prefix=/usr --parallel="$JOBS" -- -DCMAKE_USE_OPENSSL=OFF
make -j"$JOBS"
make install

test -x /usr/bin/cmake
test -x /usr/bin/ctest
test -x /usr/bin/cpack
/usr/bin/cmake --version | grep -Fxq "cmake version 4.5.1"
/usr/bin/ctest --version | grep -Fxq "ctest version 4.5.1"
/usr/bin/cpack --version | grep -Fxq "cpack version 4.5.1"

smoke=/sources/.glitchcore-cmake-smoke
rm -rf "$smoke"
mkdir -p "$smoke"
cat > "$smoke/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.13)
project(GLITCHCORECMakeSmoke LANGUAGES C CXX)
enable_testing()
add_executable(glitchcore-cmake-smoke main.c)
add_test(NAME native-cmake-smoke COMMAND glitchcore-cmake-smoke)
EOF
cat > "$smoke/main.c" <<'EOF'
#include <stdio.h>
int main(void)
{
    puts("GLITCH//CORE CMake native smoke test");
    return 0;
}
EOF
/usr/bin/cmake -S "$smoke" -B "$smoke/build" -DCMAKE_BUILD_TYPE=Release
/usr/bin/cmake --build "$smoke/build" --parallel "$JOBS"
/usr/bin/ctest --test-dir "$smoke/build" --output-on-failure
"$smoke/build/glitchcore-cmake-smoke" | grep -Fxq "GLITCH//CORE CMake native smoke test"
rm -rf "$smoke"
echo "GLITCH//CORE LFS CMake 4.5.1: PASSED"
CHROOT

cleanup_mounts || fail "Could not unmount all LFS virtual filesystems."
trap - EXIT INT TERM
install -d -m 0755 "$TARGET/usr/share/glitch-core/build-info"
{
  echo "GLITCH//CORE LFS APT build tool — CMake 4.5.1"
  echo "Target: $TARGET_TRIPLET"
  echo "Architecture: $TARGET_ARCH"
  echo "Source SHA-256: $checksum"
  echo "Status: compiled and installed inside native LFS chroot; cmake/ctest/cpack versions and native C/C++ project test passed"
} > "$TARGET/usr/share/glitch-core/build-info/cmake-4.5.1.txt"
touch "$TARGET/tools/$MARKER"
echo "LFS CMake 4.5.1: PASSED (target=$TARGET_ARCH)"
