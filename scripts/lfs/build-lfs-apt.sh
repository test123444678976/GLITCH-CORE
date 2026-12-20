#!/usr/bin/env bash
set -Eeuo pipefail

CHECK_ONLY=0
if [[ "${1:-}" == "--check-only" ]]; then CHECK_ONLY=1; shift; fi
[[ $# == 1 ]] || { echo "Usage: $0 [--check-only] /absolute/path/to/LFS-rootfs" >&2; exit 2; }
TARGET_INPUT="$1"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOCK="$ROOT/config/package-manager-sources.lock"
JOBS="${JOBS:-2}"
MARKER=.glitchcore-ch8-apt-cli-complete
TRIEHASH_REV=e0bd5e08395bcd5ae105ad279d8d3ba67e8b738b
TRIEHASH_BLOB=b08bc6ec30006be3cfccd759e73df33743e4a09f
TRIEHASH_URL="https://raw.githubusercontent.com/julian-klode/triehash/$TRIEHASH_REV/triehash.pl"
fail(){ echo "ERROR: $*" >&2; exit 1; }

[[ "$TARGET_INPUT" == /* && -d "$TARGET_INPUT" && ! -L "$TARGET_INPUT" ]] || fail "Target must be an absolute, existing, non-symlinked directory."
TARGET="$(realpath -e -- "$TARGET_INPUT")"
[[ "$TARGET" != / ]] || fail "Refusing host root."
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || fail "JOBS must be a positive integer."

entry="$(awk -F'|' '$1=="apt"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "APT source pin is missing or duplicated."
IFS='|' read -r name version archive url checksum extra <<< "$entry"
[[ "$version" == 3.0.4 && "$archive" == apt_3.0.4.tar.xz && -z "${extra:-}" ]] || fail "Unexpected APT source pin."
[[ "$checksum" == e853aec49afbe520ebcd4dbcbc98e1c55262c6bf1c119cf43e6aec69752443c6 ]] || fail "Unexpected APT SHA-256 pin."

for relative in sources tools usr/bin usr/lib usr/include usr/share/dpkg dev proc sys run; do
  [[ -d "$TARGET/$relative" && ! -L "$TARGET/$relative" ]] || fail "Missing or unsafe LFS directory: $relative"
done
for marker in \
  .glitchcore-chapter7-temporary-tools-complete \
  .glitchcore-ch8-glibc-complete \
  .glitchcore-ch8-zlib-complete \
  .glitchcore-ch8-bzip2-complete \
  .glitchcore-ch8-xz-complete \
  .glitchcore-ch8-pkgconf-complete \
  .glitchcore-extra-xxhash-complete \
  .glitchcore-extra-cmake-complete \
  .glitchcore-extra-berkeleydb-complete \
  .glitchcore-extra-openssl-complete \
  .glitchcore-extra-lz4-complete \
  .glitchcore-ch8-dpkg-complete; do
  [[ -f "$TARGET/tools/$marker" && ! -L "$TARGET/tools/$marker" ]] || fail "Required LFS dependency marker missing: $marker"
done

for bin in bash gcc make env perl cmake ninja pkgconf dpkg dpkg-deb dpkg-query; do
  [[ -x "$TARGET/usr/bin/$bin" ]] || fail "Required native LFS executable missing: /usr/bin/$bin"
done
for header in db.h openssl/ssl.h lz4.h xxhash.h zlib.h bzlib.h lzma.h; do
  [[ -s "$TARGET/usr/include/$header" ]] || fail "Required native LFS development header missing: /usr/include/$header"
done
for library in libdb-5.3.so libcrypto.so libssl.so liblz4.so libxxhash.so libz.so libbz2.so liblzma.so; do
  [[ -e "$TARGET/usr/lib/$library" ]] || fail "Required native LFS shared library missing: /usr/lib/$library"
done

if [[ -e "$TARGET/usr/lib/ld-linux-aarch64.so.1" ]]; then
  TARGET_ARCH=arm64
elif [[ -e "$TARGET/usr/lib/ld-linux-x86-64.so.2" ]]; then
  TARGET_ARCH=amd64
else
  fail "Cannot identify LFS target architecture from its glibc loader."
fi

SOURCE="$TARGET/sources/$archive"
[[ -f "$SOURCE" && ! -L "$SOURCE" ]] || fail "Missing or unsafe APT source archive: $SOURCE"
printf '%s  %s\n' "$checksum" "$SOURCE" | sha256sum --check --status || fail "APT source SHA-256 mismatch."
listing="$(mktemp)"
trap 'rm -f "$listing"' EXIT
tar -tJf "$SOURCE" > "$listing" || fail "Cannot read APT source archive."
grep -Fxq "apt-$version/CMakeLists.txt" "$listing" || fail "APT CMakeLists.txt missing from pinned source archive."
rm -f "$listing"
trap - EXIT

for cmd in curl git perl sha256sum; do command -v "$cmd" >/dev/null 2>&1 || fail "Missing host command required to verify upstream triehash: $cmd"; done
TRIEHASH_TMP="$(mktemp)"
trap 'rm -f "$TRIEHASH_TMP"' EXIT
if [[ -n "${TRIEHASH_SOURCE_FILE:-}" ]]; then
  [[ -f "$TRIEHASH_SOURCE_FILE" && ! -L "$TRIEHASH_SOURCE_FILE" ]] || fail "TRIEHASH_SOURCE_FILE is not a regular file."
  cp -- "$TRIEHASH_SOURCE_FILE" "$TRIEHASH_TMP"
else
  curl --fail --location --retry 3 --retry-all-errors --connect-timeout 20 --max-time 120 --silent --show-error "$TRIEHASH_URL" --output "$TRIEHASH_TMP"
fi
actual_blob="$(git hash-object "$TRIEHASH_TMP")"
[[ "$actual_blob" == "$TRIEHASH_BLOB" ]] || fail "Downloaded triehash source does not match the pinned upstream Git blob."
perl -c "$TRIEHASH_TMP" >/dev/null 2>&1 || fail "Pinned upstream triehash Perl source failed syntax validation."

if (( CHECK_ONLY )); then
  echo "LFS APT $version preflight: OK (target=$TARGET_ARCH, APT source checksum and upstream triehash revision verified; no target files changed)."
  exit 0
fi

source "$ROOT/scripts/lfs/native-lfs-architecture.sh"
glitchcore_lfs_require_native_runner "$TARGET_ARCH" || fail "Build runner architecture does not match the LFS target."
[[ "$(uname -s)" == Linux && "$(id -u)" -eq 0 ]] || fail "Native LFS APT build must run as root on Linux."
for cmd in mount umount mountpoint chroot realpath install; do command -v "$cmd" >/dev/null 2>&1 || fail "Missing host command: $cmd"; done
if [[ -f "$TARGET/tools/$MARKER" ]]; then
  [[ -x "$TARGET/usr/bin/apt-get" && -x "$TARGET/usr/bin/apt-cache" ]] || fail "APT marker exists but apt executables are missing."
  "$TARGET/usr/bin/apt-get" --version | grep -Fq "apt $version"
  echo "LFS APT $version CLI is already installed and verified."
  exit 0
fi
for relative in dev proc sys run; do
  mountpoint -q "$TARGET/$relative" && fail "Refusing to reuse an existing mount: $TARGET/$relative"
done
for relative in usr/bin usr/share; do
  [[ ! -L "$TARGET/$relative" ]] || fail "Refusing symlinked target directory: /$relative"
done
if [[ -e "$TARGET/usr/share/glitch-core" ]]; then
  [[ -d "$TARGET/usr/share/glitch-core" && ! -L "$TARGET/usr/share/glitch-core" ]] || fail "Refusing an unsafe target /usr/share/glitch-core path."
fi
TRIEHASH_TARGET="$TARGET/usr/bin/triehash"
if [[ -e "$TRIEHASH_TARGET" || -L "$TRIEHASH_TARGET" ]]; then
  [[ -f "$TRIEHASH_TARGET" && ! -L "$TRIEHASH_TARGET" ]] || fail "Refusing an existing non-regular target triehash path."
  [[ "$(git hash-object "$TRIEHASH_TARGET")" == "$TRIEHASH_BLOB" ]] || fail "Existing target triehash differs from the pinned upstream source."
else
  install -m 0755 "$TRIEHASH_TMP" "$TRIEHASH_TARGET"
fi
install -d -m 0755 "$TARGET/usr/share/glitch-core/build-info"
{
  echo "Source: julian-klode/triehash"
  echo "Commit: $TRIEHASH_REV"
  echo "Git blob: $TRIEHASH_BLOB"
  echo "License: MIT"
  echo "Status: pinned upstream triehash installed for native APT build"
} > "$TARGET/usr/share/glitch-core/build-info/triehash.txt"
touch "$TARGET/tools/.glitchcore-extra-triehash-complete"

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

chroot "$TARGET" /usr/bin/env -i HOME=/root TERM=dumb PATH=/usr/bin:/usr/sbin LC_ALL=POSIX JOBS="$JOBS" TARGET_ARCH="$TARGET_ARCH" /bin/bash --login -s <<'CHROOT'
set -Eeuo pipefail
test -x /usr/bin/triehash
/usr/bin/perl -c /usr/bin/triehash
test -s /usr/share/dpkg/tupletable
cd /sources
[[ -s apt_3.0.4.tar.xz && ! -L apt_3.0.4.tar.xz ]] || { echo "Missing APT source archive." >&2; exit 1; }
rm -rf apt-3.0.4 .glitchcore-apt-build
tar -xf apt_3.0.4.tar.xz
test -f /sources/apt-3.0.4/CMakeLists.txt
cmake -S /sources/apt-3.0.4 -B /sources/.glitchcore-apt-build -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DCMAKE_INSTALL_LIBDIR=lib \
  -DCMAKE_INSTALL_LIBEXECDIR=lib \
  -DCMAKE_INSTALL_SYSCONFDIR=/etc \
  -DCMAKE_INSTALL_LOCALSTATEDIR=/var \
  -DCOMMON_ARCH="$TARGET_ARCH" \
  -DDPKG_DATADIR=/usr/share/dpkg \
  -DROOT_GROUP=root \
  -DWITH_DOC=OFF -DWITH_TESTS=OFF -DUSE_NLS=OFF
cmake --build /sources/.glitchcore-apt-build --parallel "$JOBS"
cmake --install /sources/.glitchcore-apt-build

test -x /usr/bin/apt-get
test -x /usr/bin/apt-cache
/usr/bin/apt-get --version | grep -Fq "apt 3.0.4"
/usr/bin/apt-cache --version | grep -Fq "apt 3.0.4"
/usr/bin/apt-config dump >/sources/apt-config-dump.txt
test -x /usr/lib/apt/methods/http
if [[ -x /usr/lib/apt/methods/https ]]; then
  echo "HTTPS method installed as a separate helper."
else
  # APT can ship HTTPS support through the common HTTP method; OpenSSL is
  # a required linked dependency, checked below, so do not invent a helper.
  http_method_deps="$(/usr/bin/ldd /usr/lib/apt/methods/http)"
  [[ "$http_method_deps" == *"libssl.so"* ]] || { echo "APT HTTP method is not linked against the required OpenSSL TLS library." >&2; exit 1; }
fi
/usr/bin/dpkg-query --admindir=/var/lib/dpkg -W >/dev/null
echo "GLITCH//CORE native LFS APT 3.0.4 CLI smoke tests: PASSED ($TARGET_ARCH)"
CHROOT

cleanup_mounts || fail "Could not unmount all LFS virtual filesystems."
trap - EXIT INT TERM
install -d -m 0755 "$TARGET/usr/share/glitch-core/build-info"
signature_verifier=unavailable
if [[ -x "$TARGET/usr/bin/sqv" ]]; then signature_verifier=sqv; elif [[ -x "$TARGET/usr/bin/gpgv" ]]; then signature_verifier=gpgv; fi
{
  echo "GLITCH//CORE native LFS package manager — APT $version"
  echo "Target architecture: $TARGET_ARCH"
  echo "Source SHA-256: $checksum"
  echo "Triehash revision: $TRIEHASH_REV"
  echo "Triehash Git blob: $TRIEHASH_BLOB"
  echo "Signature verifier present: $signature_verifier"
  echo "Default source list: empty; no external repository enabled"
  echo "Status: APT compiled and installed inside the native LFS chroot; apt-get, apt-cache, apt-config and HTTP method smoke tests passed"
  echo "Release-signature verification and package download/install integration remain pending until a native OpenPGP verifier and signed GLITCH//CORE repository are configured."
} > "$TARGET/usr/share/glitch-core/build-info/apt-$version.txt"
touch "$TARGET/tools/$MARKER"
echo "LFS APT $version CLI: PASSED (target=$TARGET_ARCH; signed repository integration still pending)"
