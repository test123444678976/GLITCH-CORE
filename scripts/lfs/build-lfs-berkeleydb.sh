#!/usr/bin/env bash
set -Eeuo pipefail

CHECK_ONLY=0
if [[ "${1:-}" == "--check-only" ]]; then CHECK_ONLY=1; shift; fi
[[ $# == 1 ]] || { echo "Usage: $0 [--check-only] /absolute/path/to/LFS-rootfs" >&2; exit 2; }
TARGET_INPUT="$1"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOCK="$ROOT/config/lfs-extra-sources.lock"
JOBS="${JOBS:-2}"
MARKER=.glitchcore-extra-berkeleydb-complete
fail(){ echo "ERROR: $*" >&2; exit 1; }

[[ "$TARGET_INPUT" == /* && -d "$TARGET_INPUT" && ! -L "$TARGET_INPUT" ]] || fail "Target must be an existing, non-symlinked absolute directory."
TARGET="$(realpath -e -- "$TARGET_INPUT")"
[[ "$TARGET" != / ]] || fail "Refusing to use the host root filesystem."
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || fail "JOBS must be a positive integer."

entry="$(awk -F'|' '$1=="berkeley-db"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "Berkeley DB source pin is missing or duplicated."
IFS='|' read -r name version archive url checksum extra <<< "$entry"
[[ "$version" == 5.3.28 && "$archive" == db-5.3.28.tar.gz && -z "${extra:-}" ]] || fail "Unexpected Berkeley DB source pin."
[[ "$checksum" =~ ^[0-9a-f]{64}$ ]] || fail "Invalid Berkeley DB SHA-256 pin."

for relative in sources tools usr/bin usr/lib usr/include dev proc sys run; do
  [[ -d "$TARGET/$relative" && ! -L "$TARGET/$relative" ]] || fail "Missing or unsafe LFS directory: $relative"
done
for marker in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-glibc-complete; do
  [[ -f "$TARGET/tools/$marker" && ! -L "$TARGET/tools/$marker" ]] || fail "Required LFS checkpoint marker missing: $marker"
done
[[ -x "$TARGET/usr/bin/bash" && -x "$TARGET/usr/bin/gcc" && -x "$TARGET/usr/bin/g++" && -x "$TARGET/usr/bin/make" && -x "$TARGET/usr/bin/env" ]] || fail "Native LFS bash, gcc, g++, make or env is missing."

source_archive="$TARGET/sources/$archive"
[[ -f "$source_archive" && ! -L "$source_archive" ]] || fail "Missing or unsafe source archive: $source_archive"
printf '%s  %s\n' "$checksum" "$source_archive" | sha256sum --check --status || fail "Berkeley DB source SHA-256 mismatch."

listing="$(mktemp)"
trap 'rm -f "$listing"' EXIT
tar -tzf "$source_archive" > "$listing" || fail "Cannot read Berkeley DB source archive."
for member in \
  db-5.3.28/dist/configure \
  db-5.3.28/src/dbinc/atomic.h; do
  grep -Fxq "$member" "$listing" || fail "Expected Berkeley DB source member is missing: $member"
done
rm -f "$listing"
trap - EXIT

source "$ROOT/scripts/lfs/native-lfs-architecture.sh"
TARGET_ARCH="$(glitchcore_lfs_detect_arch "$TARGET")"
TARGET_TRIPLET="$(glitchcore_lfs_triplet "$TARGET_ARCH")"

if (( CHECK_ONLY )); then
  echo "LFS Berkeley DB $version preflight: OK (target=$TARGET_ARCH, source SHA-256 verified)."
  exit 0
fi

glitchcore_lfs_require_native_runner "$TARGET_ARCH" || fail "Build runner does not match the native LFS target."
[[ "$(uname -s)" == Linux && "$(id -u)" -eq 0 ]] || fail "The native LFS build must run as root on Linux."
for cmd in mount umount mountpoint chroot realpath; do command -v "$cmd" >/dev/null 2>&1 || fail "Missing host command: $cmd"; done
if [[ -f "$TARGET/tools/$MARKER" ]]; then
  [[ -s "$TARGET/usr/include/db.h" && -e "$TARGET/usr/lib/libdb-5.3.so" && -e "$TARGET/usr/lib/libdb.so" ]] || fail "Berkeley DB marker exists but target headers or libraries are missing."
  echo "LFS Berkeley DB $version is already installed and verified."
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
# --build describes the native build machine, not the LFS target vendor
# triplet. Berkeley DB 5.3 ships an old config.sub that rejects the custom
# aarch64-lfs vendor component, so use canonical GNU host triplets here.
case "$(uname -m)" in
  x86_64) BUILD_TRIPLET=x86_64-pc-linux-gnu ;;
  aarch64) BUILD_TRIPLET=aarch64-unknown-linux-gnu ;;
  *) echo "Unsupported native build machine: $(uname -m)" >&2; exit 1 ;;
esac
cd /sources
[[ -s db-5.3.28.tar.gz && ! -L db-5.3.28.tar.gz ]] || { echo "Missing Berkeley DB source archive." >&2; exit 1; }
rm -rf db-5.3.28
tar -xf db-5.3.28.tar.gz
cd db-5.3.28
# The Berkeley DB release archive omits an explicit build_unix directory entry.
# Create the conventional out-of-tree build directory before running its
# configure script, as prescribed by the upstream BLFS build procedure.
mkdir -p build_unix

# GCC provides __atomic_compare_exchange as a built-in. Rename Berkeley DB's
# old internal helper to avoid a collision with current GCC toolchains.
atomic_header=src/dbinc/atomic.h
test -s "$atomic_header"
if grep -Fq '__atomic_compare_exchange(' "$atomic_header"; then
  sed -i 's/\(__atomic_compare_exchange\)/\1_db/g' "$atomic_header"
fi
grep -Fq '__atomic_compare_exchange_db(' "$atomic_header"
if grep -Fq '__atomic_compare_exchange(' "$atomic_header"; then
  echo "Berkeley DB GCC atomic helper rename did not apply cleanly." >&2
  exit 1
fi

cd build_unix
# The automatic Berkeley DB 5.3 shared-process pthread probe is unreliable
# with this LFS toolchain (it rejects the pthread interfaces despite the
# runtime being present). Select the upstream POSIX private-mutex backend
# explicitly using Berkeley DB's documented --with-mutex option: it supports
# concurrent threads within one process, but NOT process-shared locking for
# multiple processes opening one DB env.
# DB_THREAD is enabled in the native smoke test below to verify the selected
# thread-safe backend at runtime.
# Berkeley DB 5.3 relies on legacy unspecified-parameter callback types.
# GCC 15+ defaults to GNU C23, where empty parameter lists mean no arguments
# and make these old callback assignments incompatible. Pin only this legacy
# dependency to GNU C17; keep the rest of the LFS toolchain at its own default.
# Verify the target GCC executable and linker before entering the upstream
# configure probes. Do not rely on a possibly stale /usr/bin/cc alternative.
cat > /sources/.glitchcore-bdb-compiler-smoke.c <<'EOF'
#include <pthread.h>
static int token;
static void *worker(void *arg) { return arg; }
int main(void)
{
    pthread_t thread;
    void *result = 0;
    if (pthread_create(&thread, 0, worker, &token) != 0) return 1;
    if (pthread_join(thread, &result) != 0) return 2;
    return result == &token ? 0 : 3;
}
EOF
/usr/bin/gcc -std=gnu17 -pthread /sources/.glitchcore-bdb-compiler-smoke.c -o /sources/.glitchcore-bdb-compiler-smoke
test -x /sources/.glitchcore-bdb-compiler-smoke
/sources/.glitchcore-bdb-compiler-smoke
rm -f /sources/.glitchcore-bdb-compiler-smoke.c /sources/.glitchcore-bdb-compiler-smoke

if ! CC=/usr/bin/gcc CFLAGS="${CFLAGS:-} -std=gnu17 -pthread" LDFLAGS="${LDFLAGS:-} -pthread" LIBS="${LIBS:-} -lpthread" \
  ../dist/configure --build="$BUILD_TRIPLET" --prefix=/usr --libdir=/usr/lib \
    --enable-shared --disable-static --enable-compat185 --enable-dbm --enable-cxx \
    --enable-posixmutexes --with-mutex=POSIX/pthreads/private; then
  echo "Berkeley DB configure failed; complete config.log follows:" >&2
  if [[ -s config.log ]]; then cat config.log >&2; else echo "config.log was not created." >&2; fi
  exit 1
fi
make -j"$JOBS"
make docdir=/usr/share/doc/db-5.3.28 install

test -s /usr/include/db.h
test -e /usr/lib/libdb-5.3.so
test -e /usr/lib/libdb.so
test -x /usr/bin/db_dump
test -x /usr/bin/db_load
test -x /usr/bin/db_verify

cat > /sources/.glitchcore-berkeleydb-smoke.c <<'EOF'
#include <db.h>
#include <stdio.h>
#include <string.h>

int main(void)
{
    int major = 0, minor = 0, patch = 0;
    DB *db = NULL;
    DBT key = {0}, data = {0}, readback = {0};
    char value[] = "GLITCH//CORE Berkeley DB smoke test";
    char output[128] = {0};
    int rc;

    db_version(&major, &minor, &patch);
    if (major != 5 || minor != 3 || patch != 28) return 10;
    rc = db_create(&db, NULL, 0);
    if (rc != 0) return 11;
    rc = db->open(db, NULL, "/sources/.glitchcore-berkeleydb-smoke.db", NULL,
                  DB_BTREE, DB_CREATE | DB_TRUNCATE | DB_THREAD, 0600);
    if (rc != 0) return 12;

    key.data = (void *)"key";
    key.size = 3;
    data.data = value;
    data.size = (u_int32_t)strlen(value) + 1;
    rc = db->put(db, NULL, &key, &data, 0);
    if (rc != 0) return 13;

    readback.data = output;
    readback.ulen = sizeof(output);
    readback.flags = DB_DBT_USERMEM;
    rc = db->get(db, NULL, &key, &readback, 0);
    if (rc != 0 || strcmp(output, value) != 0) return 14;

    rc = db->close(db, 0);
    if (rc != 0) return 15;
    return 0;
}
EOF
/usr/bin/gcc /sources/.glitchcore-berkeleydb-smoke.c -ldb -o /sources/.glitchcore-berkeleydb-smoke
/sources/.glitchcore-berkeleydb-smoke
/usr/bin/db_verify /sources/.glitchcore-berkeleydb-smoke.db
rm -f /sources/.glitchcore-berkeleydb-smoke.c /sources/.glitchcore-berkeleydb-smoke /sources/.glitchcore-berkeleydb-smoke.db
echo "GLITCH//CORE LFS Berkeley DB 5.3.28: PASSED"
CHROOT

cleanup_mounts || fail "Could not unmount all LFS virtual filesystems."
trap - EXIT INT TERM
install -d -m 0755 "$TARGET/usr/share/glitch-core/build-info"
{
  echo "GLITCH//CORE LFS APT database dependency — Berkeley DB 5.3.28"
  echo "Target: $TARGET_TRIPLET"
  echo "Architecture: $TARGET_ARCH"
  echo "Source SHA-256: $checksum"
  echo "Atomic helper patch: __atomic_compare_exchange renamed to __atomic_compare_exchange_db"
  echo "Mutex backend: POSIX pthreads, thread-only (not process-shared)"
  echo "Status: compiled and installed inside native LFS chroot; native C put/get/version test and db_verify passed"
} > "$TARGET/usr/share/glitch-core/build-info/berkeley-db-5.3.28.txt"
touch "$TARGET/tools/$MARKER"
echo "LFS Berkeley DB 5.3.28: PASSED (target=$TARGET_ARCH)"
