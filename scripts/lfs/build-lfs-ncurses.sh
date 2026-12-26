#!/usr/bin/env bash
set -Eeuo pipefail

CHECK_ONLY=0
if [[ "${1:-}" == "--check-only" ]]; then CHECK_ONLY=1; shift; fi
[[ $# == 1 ]] || { echo "Usage: $0 [--check-only] /absolute/path/to/LFS-rootfs" >&2; exit 2; }
TARGET_INPUT="$1"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
JOBS="${JOBS:-2}"
MARKER=.glitchcore-extra-ncurses-complete
ARCHIVE=ncurses-6.6.tar.gz
fail(){ echo "ERROR: $*" >&2; exit 1; }

[[ "$TARGET_INPUT" == /* && -d "$TARGET_INPUT" && ! -L "$TARGET_INPUT" ]] || fail "Target must be an absolute, existing, non-symlinked directory."
TARGET="$(realpath -e -- "$TARGET_INPUT")"
[[ "$TARGET" != / ]] || fail "Refusing to use the host root filesystem."
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || fail "JOBS must be a positive integer."

for relative in sources tools usr/bin usr/lib usr/include dev proc sys run; do
  [[ -d "$TARGET/$relative" && ! -L "$TARGET/$relative" ]] || fail "Missing or unsafe LFS directory: $relative"
done
for marker in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-glibc-complete; do
  [[ -f "$TARGET/tools/$marker" && ! -L "$TARGET/tools/$marker" ]] || fail "Required final LFS base marker missing: $marker"
done
for bin in bash gcc g++ make gawk env cp sed tar pkgconf; do
  [[ -x "$TARGET/usr/bin/$bin" ]] || fail "Required native LFS executable missing: /usr/bin/$bin"
done
[[ -s "$TARGET/sources/md5sums" && ! -L "$TARGET/sources/md5sums" ]] || fail "Official LFS checksum manifest missing."

mapfile -t ncurses_sums < <(awk -v archive="$ARCHIVE" '$2==archive{print $1}' "$TARGET/sources/md5sums")
[[ "${#ncurses_sums[@]}" -eq 1 ]] || fail "Expected exactly one official MD5 entry for $ARCHIVE."
EXPECTED_MD5="${ncurses_sums[0]}"
[[ "$EXPECTED_MD5" =~ ^[[:xdigit:]]{32}$ ]] || fail "Invalid official ncurses MD5."

SOURCE_ARCHIVE="$TARGET/sources/$ARCHIVE"
[[ -f "$SOURCE_ARCHIVE" && ! -L "$SOURCE_ARCHIVE" ]] || fail "Missing or unsafe ncurses source archive."
printf '%s  %s\n' "$EXPECTED_MD5" "$SOURCE_ARCHIVE" | md5sum --check --status || fail "Ncurses source does not match the official LFS checksum manifest."
listing="$(mktemp)"
trap 'rm -f "$listing"' EXIT
tar -tzf "$SOURCE_ARCHIVE" > "$listing" || fail "Cannot read ncurses source archive."
grep -Fxq 'ncurses-6.6/configure' "$listing" || fail "Ncurses configure script missing."
grep -Fxq 'ncurses-6.6/misc/terminfo.src' "$listing" || fail "Ncurses terminfo source missing."
rm -f "$listing"
trap - EXIT

source "$ROOT/scripts/lfs/native-lfs-architecture.sh"
TARGET_ARCH="$(glitchcore_lfs_detect_arch "$TARGET")"
TARGET_TRIPLET="$(glitchcore_lfs_triplet "$TARGET_ARCH")"

if (( CHECK_ONLY )); then
  echo "LFS Ncurses 6.6 preflight: OK (target=$TARGET_ARCH, official LFS MD5 verified)."
  exit 0
fi

glitchcore_lfs_require_native_runner "$TARGET_ARCH" || fail "Build runner does not match the native LFS target."
[[ "$(uname -s)" == Linux && "$(id -u)" -eq 0 ]] || fail "Native LFS Ncurses build must run as root on Linux."
for cmd in mount umount mountpoint chroot realpath install; do command -v "$cmd" >/dev/null 2>&1 || fail "Missing host command: $cmd"; done
if [[ -f "$TARGET/tools/$MARKER" ]]; then
  [[ -s "$TARGET/usr/include/ncursesw/curses.h" && -e "$TARGET/usr/lib/libncursesw.so" && -e "$TARGET/usr/lib/libncurses.so" && -x "$TARGET/usr/bin/tic" && -s "$TARGET/usr/share/terminfo/x/xterm-256color" && -s "$TARGET/usr/lib/pkgconfig/ncursesw.pc" ]] || fail "Ncurses marker exists but required outputs are missing."
  echo "LFS Ncurses 6.6 is already installed and verified."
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
[[ -s ncurses-6.6.tar.gz && ! -L ncurses-6.6.tar.gz ]] || { echo "Missing ncurses 6.6 source archive." >&2; exit 1; }
rm -rf ncurses-6.6
tar -xf ncurses-6.6.tar.gz
cd ncurses-6.6

./configure --prefix=/usr \
  --mandir=/usr/share/man \
  --with-manpage-format=normal \
  --with-shared \
  --without-debug \
  --without-normal \
  --with-cxx-shared \
  --enable-pc-files \
  --with-pkg-config-libdir=/usr/lib/pkgconfig

make -j"$JOBS"
DEST=/sources/ncurses-6.6/dest
rm -rf "$DEST"
mkdir -p "$DEST"
make DESTDIR="$DEST" install

test -s "$DEST/usr/include/curses.h"
sed -e 's/^#if.*XOPEN.*$/#if 1/' -i "$DEST/usr/include/curses.h"
# Replace installed libraries only after the staging tree is complete, avoiding
# in-place truncation of a library that may be mapped by the running shell.
cp --remove-destination -a "$DEST"/* /
# Ncurses installs its public headers in /usr/include. Provide the conventional
# ncursesw/ include prefix used by pkg-config consumers without duplicating files.
install -d -m 0755 /usr/include/ncursesw
for header in curses.h unctrl.h ncurses_dll.h term.h termcap.h term_entry.h eti.h menu.h panel.h cursesapp.h cursesf.h cursesm.h cursesp.h cursesw.h cursslk.h; do
  if [[ -s "/usr/include/$header" ]]; then
    ln -sfn "../$header" "/usr/include/ncursesw/$header"
  fi
done
if [[ -e /usr/lib/libncurses.so && ! -L /usr/lib/libncurses.so ]]; then
  echo "Refusing to replace non-symlink /usr/lib/libncurses.so" >&2
  exit 1
fi
ln -sfnv libncursesw.so.6.6 /usr/lib/libncurses.so

test -s /usr/include/ncursesw/curses.h
test -s /usr/include/curses.h
test -e /usr/lib/libncursesw.so
test -L /usr/lib/libncurses.so
test -e /usr/lib/libformw.so
test -e /usr/lib/libmenuw.so
test -e /usr/lib/libpanelw.so
test -x /usr/bin/tic
test -x /usr/bin/infocmp
test -s /usr/share/terminfo/x/xterm-256color
test -s /usr/lib/pkgconfig/ncursesw.pc
ncurses_version="$(/usr/bin/pkgconf --modversion ncursesw)"
case "$ncurses_version" in
  6.6|6.6.*) ;;
  *) echo "Unexpected Ncurses version from pkg-config: $ncurses_version" >&2; exit 1 ;;
esac

# Exercise the installed terminfo database and wide-character shared library
# through a small native consumer. No terminal hardware is required for this test.
cat > /sources/.glitchcore-ncurses-smoke.c <<'EOF'
#include <stdio.h>
#include <stdlib.h>
#include <curses.h>
#include <term.h>
#include <unistd.h>
int main(void)
{
    int error = 0;
    if (setupterm("xterm-256color", STDOUT_FILENO, &error) != 0) return 1;
    if (error <= 0) return 2;
    if (tigetnum("cols") != 80) return 3;
    if (tigetstr("clear") == NULL || tigetstr("clear") == (char *)-1) return 4;
    puts("GLITCH//CORE Ncurses terminfo smoke test: OK");
    return 0;
}
EOF
/usr/bin/gcc /sources/.glitchcore-ncurses-smoke.c -o /sources/.glitchcore-ncurses-smoke \
  $(/usr/bin/pkgconf --cflags --libs ncursesw)
TERMINFO=/usr/share/terminfo /sources/.glitchcore-ncurses-smoke | grep -Fxq "GLITCH//CORE Ncurses terminfo smoke test: OK"
test "$(/usr/bin/tput -T xterm-256color cols)" = 80
/usr/bin/infocmp -x xterm-256color >/sources/.glitchcore-ncurses-infocmp.txt
test -s /sources/.glitchcore-ncurses-infocmp.txt
rm -rf "$DEST" /sources/.glitchcore-ncurses-smoke.c /sources/.glitchcore-ncurses-smoke /sources/.glitchcore-ncurses-infocmp.txt
echo "GLITCH//CORE native Ncurses 6.6: PASSED"
CHROOT

cleanup_mounts || fail "Could not unmount all LFS virtual filesystems."
trap - EXIT INT TERM
install -d -m 0755 "$TARGET/usr/share/glitch-core/build-info"
{
  echo "GLITCH//CORE terminal/audio build dependency — Ncurses 6.6"
  echo "Target: $TARGET_TRIPLET"
  echo "Architecture: $TARGET_ARCH"
  echo "Official LFS MD5: $EXPECTED_MD5"
  echo "Status: compiled natively; shared wide-character libraries, terminfo database, pkg-config metadata, C consumer and tput/infocmp tests passed"
  echo "Audio hardware: not tested by this Ncurses build."
} > "$TARGET/usr/share/glitch-core/build-info/ncurses-6.6.txt"
touch "$TARGET/tools/$MARKER"
echo "LFS Ncurses 6.6: PASSED (target=$TARGET_ARCH)"
