#!/usr/bin/env bash
set -Eeuo pipefail

CHECK_ONLY=0
if [[ "${1:-}" == "--check-only" ]]; then CHECK_ONLY=1; shift; fi
[[ $# == 1 ]] || { echo "Usage: $0 [--check-only] /absolute/path/to/LFS-rootfs" >&2; exit 2; }
TARGET_INPUT="$1"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOCK="$ROOT/config/lfs-extra-sources.lock"
JOBS="${JOBS:-2}"
MARKER=.glitchcore-extra-xxhash-complete
fail(){ echo "ERROR: $*" >&2; exit 1; }

[[ "$TARGET_INPUT" == /* && -d "$TARGET_INPUT" && ! -L "$TARGET_INPUT" ]] || fail "Target must be an existing, non-symlinked absolute directory."
TARGET="$(realpath -e -- "$TARGET_INPUT")"
[[ "$TARGET" != / ]] || fail "Refusing to use the host root filesystem."
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || fail "JOBS must be a positive integer."

entry="$(awk -F'|' '$1=="xxhash"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "xxHash source pin is missing or duplicated."
IFS='|' read -r name version archive url checksum extra <<< "$entry"
[[ "$version" == 0.8.4 && "$archive" == xxhash-0.8.4.tar.gz && -z "${extra:-}" ]] || fail "Unexpected xxHash source pin."
[[ "$checksum" =~ ^[0-9a-f]{64}$ ]] || fail "Invalid xxHash SHA-256 pin."

for relative in sources tools usr/bin usr/lib usr/include dev proc sys run; do
  [[ -d "$TARGET/$relative" && ! -L "$TARGET/$relative" ]] || fail "Missing or unsafe LFS directory: $relative"
done
for marker in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-glibc-complete; do
  [[ -f "$TARGET/tools/$marker" && ! -L "$TARGET/tools/$marker" ]] || fail "Required LFS checkpoint marker missing: $marker"
done
[[ -x "$TARGET/usr/bin/bash" && -x "$TARGET/usr/bin/gcc" && -x "$TARGET/usr/bin/make" && -x "$TARGET/usr/bin/env" ]] || fail "Native LFS bash, gcc, make or env is missing."

source_archive="$TARGET/sources/$archive"
[[ -f "$source_archive" && ! -L "$source_archive" ]] || fail "Missing or unsafe source archive: $source_archive"
printf '%s  %s\n' "$checksum" "$source_archive" | sha256sum --check --status || fail "xxHash source SHA-256 mismatch."

listing="$(mktemp)"
trap 'rm -f "$listing"' EXIT
tar -tzf "$source_archive" > "$listing" || fail "Cannot read xxHash source archive."
grep -Eq '^[^/]+/Makefile$' "$listing" || fail "xxHash Makefile is missing from source archive."
grep -Eq '^[^/]+/xxhash\.h$' "$listing" || fail "xxHash public header is missing from source archive."
grep -Eq '^[^/]+/xxh3\.h$' "$listing" || fail "xxHash XXH3 header is missing from source archive."
rm -f "$listing"
trap - EXIT

source "$ROOT/scripts/lfs/native-lfs-architecture.sh"
TARGET_ARCH="$(glitchcore_lfs_detect_arch "$TARGET")"
TARGET_TRIPLET="$(glitchcore_lfs_triplet "$TARGET_ARCH")"

if (( CHECK_ONLY )); then
  echo "LFS xxHash $version preflight: OK (target=$TARGET_ARCH, no mounts or writes performed)."
  exit 0
fi

glitchcore_lfs_require_native_runner "$TARGET_ARCH" || fail "Build runner does not match the native LFS target."
[[ "$(uname -s)" == Linux && "$(id -u)" -eq 0 ]] || fail "The native LFS build must run as root on Linux."
for cmd in mount umount mountpoint chroot realpath; do command -v "$cmd" >/dev/null 2>&1 || fail "Missing host command: $cmd"; done
if [[ -f "$TARGET/tools/$MARKER" ]]; then
  [[ -e "$TARGET/usr/lib/libxxhash.so" && -f "$TARGET/usr/include/xxhash.h" && -x "$TARGET/usr/bin/xxhsum" ]] || fail "xxHash marker exists but required outputs are missing."
  echo "LFS xxHash $version is already installed and verified."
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
[[ -s xxhash-0.8.4.tar.gz && ! -L xxhash-0.8.4.tar.gz ]] || { echo "Missing xxHash source archive." >&2; exit 1; }
rm -rf .xxhash-build
mkdir .xxhash-build
tar -xf xxhash-0.8.4.tar.gz -C .xxhash-build
source_dir="$(find .xxhash-build -mindepth 1 -maxdepth 1 -type d -print -quit)"
[[ -n "$source_dir" && -f "$source_dir/Makefile" && -s "$source_dir/xxhash.h" && -s "$source_dir/xxh3.h" ]] || {
  echo "Unexpected xxHash source archive layout." >&2
  exit 1
}
cd "$source_dir"
# Disable x86-specific dispatch so the same recipe remains valid on AArch64.
make -j"$JOBS" DISPATCH=0 LIBXXH_DISPATCH=0
make PREFIX=/usr EXEC_PREFIX=/usr LIBDIR=/usr/lib INCLUDEDIR=/usr/include BINDIR=/usr/bin PKGCONFIGDIR=/usr/lib/pkgconfig MANDIR=/usr/share/man/man1 DESTDIR=/ DISPATCH=0 LIBXXH_DISPATCH=0 install

test -x /usr/bin/xxhsum
test -s /usr/include/xxhash.h
test -s /usr/include/xxh3.h
test -e /usr/lib/libxxhash.so
cat > /tmp/glitchcore-xxhash-smoke.c <<'EOF'
#include <xxhash.h>
int main(void)
{
    volatile unsigned long long value = XXH64("GLITCH//CORE", 12, 0);
    (void)value;
    return 0;
}
EOF
/usr/bin/gcc /tmp/glitchcore-xxhash-smoke.c -lxxhash -o /tmp/glitchcore-xxhash-smoke
/tmp/glitchcore-xxhash-smoke
printf 'GLITCH//CORE xxHash smoke test\n' > /tmp/glitchcore-xxhash-smoke.txt
/usr/bin/xxhsum /tmp/glitchcore-xxhash-smoke.txt >/tmp/glitchcore-xxhash-digest.txt
test -s /tmp/glitchcore-xxhash-digest.txt
/usr/bin/xxhsum --version >/tmp/glitchcore-xxhash-version.txt 2>&1
grep -Fq '0.8.4' /tmp/glitchcore-xxhash-version.txt
rm -f /tmp/glitchcore-xxhash-smoke.c /tmp/glitchcore-xxhash-smoke /tmp/glitchcore-xxhash-smoke.txt /tmp/glitchcore-xxhash-digest.txt /tmp/glitchcore-xxhash-version.txt
echo "GLITCH//CORE LFS xxHash 0.8.4: PASSED"
CHROOT

cleanup_mounts || fail "Could not unmount all LFS virtual filesystems."
trap - EXIT INT TERM
install -d -m 0755 "$TARGET/usr/share/glitch-core/build-info"
{
  echo "GLITCH//CORE LFS package dependency — xxHash 0.8.4"
  echo "Target: $TARGET_TRIPLET"
  echo "Architecture: $TARGET_ARCH"
  echo "Source SHA-256: $checksum"
  echo "Status: compiled and installed inside native LFS chroot; libxxhash linked by a native consumer and xxhsum smoke test passed"
} > "$TARGET/usr/share/glitch-core/build-info/xxhash-0.8.4.txt"
touch "$TARGET/tools/$MARKER"
echo "LFS xxHash 0.8.4: PASSED (target=$TARGET_ARCH)"
