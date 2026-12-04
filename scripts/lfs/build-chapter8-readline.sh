#!/usr/bin/env bash
set -Eeuo pipefail
CHECK_ONLY=0
if [[ "${1:-}" == --check-only ]]; then CHECK_ONLY=1; shift; fi
[[ $# == 1 ]] || { echo "Usage: $0 [--check-only] /absolute/LFS" >&2; exit 2; }
INPUT=$1 ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ARCHIVE=readline-8.3.tar.gz MARKER=.glitchcore-ch8-readline-complete
fail(){ echo "ERROR: $*" >&2; exit 1; }
[[ "$INPUT" == /* && -d "$INPUT" && ! -L "$INPUT" ]] || fail "Unsafe LFS root."
LFS="$(realpath -e "$INPUT")"; [[ "$LFS" != / ]] || fail "Refusing host root."
for p in sources tools etc usr/bin usr/lib dev proc sys run; do [[ -d "$LFS/$p" && ! -L "$LFS/$p" ]] || fail "Missing/unsafe directory: $p"; done
for m in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-man-pages-complete .glitchcore-ch8-iana-etc-complete .glitchcore-ch8-glibc-complete .glitchcore-ch8-zlib-complete .glitchcore-ch8-bzip2-complete .glitchcore-ch8-xz-complete .glitchcore-ch8-lz4-complete .glitchcore-ch8-zstd-complete .glitchcore-ch8-file-complete; do [[ -f "$LFS/tools/$m" && ! -L "$LFS/tools/$m" ]] || fail "Missing checkpoint: $m"; done
[[ -x "$LFS/usr/bin/bash" && -x "$LFS/usr/bin/make" && -x "$LFS/usr/bin/gcc" ]] || fail "Native LFS tools missing."
[[ -L "$LFS/bin" && "$(readlink "$LFS/bin")" == usr/bin ]] || fail "Unexpected merged-/usr layout."
[[ -s "$LFS/usr/lib/libncursesw.so" || -L "$LFS/usr/lib/libncursesw.so" ]] || fail "Ncurses wide-character shared library is missing."
bash "$ROOT/scripts/lfs/verify-lfs-archive.sh" "$LFS/sources" "$ARCHIVE" >/dev/null
listing="$(mktemp)"; trap 'rm -f "$listing"' EXIT
tar -tzf "$LFS/sources/$ARCHIVE" > "$listing" || fail "Cannot read Readline source archive."
for member in readline-8.3/Makefile.in readline-8.3/input.c readline-8.3/support/shlib-install readline-8.3/support/shobj-conf; do
  grep -Fxq "$member" "$listing" || fail "Unexpected Readline archive layout: $member missing."
done
rm -f "$listing"; trap - EXIT
if (( CHECK_ONLY )); then echo "Chapter 8.12 Readline preflight: OK"; exit 0; fi
[[ "$(uname -s)" == Linux && "$(uname -m)" == x86_64 && "$(id -u)" == 0 ]] || fail "Requires root on Linux x86_64."
for c in mount umount mountpoint chroot realpath; do command -v "$c" >/dev/null || fail "Missing host command: $c"; done
[[ ! -e "$LFS/tools/$MARKER" ]] || { echo "Readline already installed."; exit 0; }
for p in dev proc sys run; do mountpoint -q "$LFS/$p" && fail "Already mounted: $LFS/$p"; done
D=0 P=0 S=0 R=0
cleanup(){ local e=0; if ((R)); then umount "$LFS/run" && R=0 || e=1; fi; if ((S)); then umount "$LFS/sys" && S=0 || e=1; fi; if ((P)); then umount "$LFS/proc" && P=0 || e=1; fi; if ((D)); then umount "$LFS/dev" && D=0 || e=1; fi; return "$e"; }
finish(){ local s=$?; trap - EXIT; set +e; cleanup || s=1; exit "$s"; }
trap finish EXIT; trap 'exit 130' INT; trap 'exit 143' TERM
mount --bind /dev "$LFS/dev"; D=1
mount -t proc proc "$LFS/proc"; P=1
mount -t sysfs sysfs "$LFS/sys"; S=1
mount -t tmpfs tmpfs "$LFS/run"; R=1
chroot "$LFS" /usr/bin/env -i HOME=/root TERM=dumb PATH=/usr/bin:/usr/sbin LC_ALL=POSIX /bin/bash --login -s <<'CHROOT'
set -Eeuo pipefail
cd /sources
[[ -s readline-8.3.tar.gz && ! -L readline-8.3.tar.gz ]] || { echo "Missing Readline source." >&2; exit 1; }
rm -rf readline-8.3
tar -xf readline-8.3.tar.gz
cd readline-8.3
sed -i '/MV.*old/d' Makefile.in
sed -i '/{OLDSUFF}/c:' support/shlib-install
sed -i 's/-Wl,-rpath,[^ ]*//' support/shobj-conf
sed -e '270a\\
    else\\
        chars_avail = 1;' \\
    -e '288i\\
        result = -1;' \\
    -i.orig input.c
./configure --prefix=/usr --disable-static --with-curses --docdir=/usr/share/doc/readline-8.3
make SHLIB_LIBS="-lncursesw"
# LFS 13.1 does not define a test suite for Readline.
make install
test -s /usr/include/readline/readline.h
test -e /usr/lib/libreadline.so
test -e /usr/lib/libhistory.so
cat > /tmp/glitchcore-readline-smoke.c <<'EOF'
#include <stdio.h>
#include <readline/readline.h>
int main(void) {
    if (rl_library_version == NULL) return 1;
    puts(rl_library_version);
    return 0;
}
EOF
/usr/bin/gcc /tmp/glitchcore-readline-smoke.c -lreadline -o /tmp/glitchcore-readline-smoke
/tmp/glitchcore-readline-smoke | grep -Fxq "8.3"
rm -f /tmp/glitchcore-readline-smoke.c /tmp/glitchcore-readline-smoke
echo "GLITCH//CORE LFS Chapter 8.12 Readline 8.3: PASSED"
CHROOT
cleanup || fail "Could not unmount all LFS virtual filesystems."
trap - EXIT INT TERM
{
 echo "GLITCH//CORE LFS 13.1-systemd Chapter 8.12 — Readline 8.3"
 echo "Target: x86_64-lfs-linux-gnu"
 echo "Readline MD5: $(awk '$2=="readline-8.3.tar.gz"{print $1}' "$LFS/sources/md5sums")"
 echo "Status: Readline 8.3 built, installed and shared-library smoke-tested inside LFS chroot; upstream LFS defines no test suite"
} >> "$LFS/CHAPTER-8-BUILD-INFO.txt"
touch "$LFS/tools/$MARKER"
echo "Chapter 8.12 Readline 8.3: PASSED"
