#!/usr/bin/env bash
set -Eeuo pipefail
CHECK_ONLY=0
if [[ "${1:-}" == --check-only ]]; then CHECK_ONLY=1; shift; fi
[[ $# == 1 ]] || { echo "Usage: $0 [--check-only] /absolute/LFS" >&2; exit 2; }
INPUT=$1 ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ARCHIVE=pcre2-10.47.tar.bz2 MARKER=.glitchcore-ch8-pcre2-complete
fail(){ echo "ERROR: $*" >&2; exit 1; }
[[ "$INPUT" == /* && -d "$INPUT" && ! -L "$INPUT" ]] || fail "Unsafe LFS root."
LFS="$(realpath -e "$INPUT")"; [[ "$LFS" != / ]] || fail "Refusing host root."
for p in sources tools etc usr/bin usr/lib dev proc sys run; do [[ -d "$LFS/$p" && ! -L "$LFS/$p" ]] || fail "Missing/unsafe directory: $p"; done
for m in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-man-pages-complete .glitchcore-ch8-iana-etc-complete .glitchcore-ch8-glibc-complete .glitchcore-ch8-zlib-complete .glitchcore-ch8-bzip2-complete .glitchcore-ch8-xz-complete .glitchcore-ch8-lz4-complete .glitchcore-ch8-zstd-complete .glitchcore-ch8-file-complete .glitchcore-ch8-readline-complete; do [[ -f "$LFS/tools/$m" && ! -L "$LFS/tools/$m" ]] || fail "Missing checkpoint: $m"; done
[[ -x "$LFS/usr/bin/bash" && -x "$LFS/usr/bin/make" && -x "$LFS/usr/bin/gcc" ]] || fail "Native LFS tools missing."
[[ -L "$LFS/bin" && "$(readlink "$LFS/bin")" == usr/bin ]] || fail "Unexpected merged-/usr layout."
for lib in libncursesw.so libreadline.so libz.so libbz2.so; do [[ -e "$LFS/usr/lib/$lib" ]] || fail "Required shared library missing: $lib"; done
bash "$ROOT/scripts/lfs/verify-lfs-archive.sh" "$LFS/sources" "$ARCHIVE" >/dev/null
listing="$(mktemp)"; trap 'rm -f "$listing"' EXIT
tar -tjf "$LFS/sources/$ARCHIVE" > "$listing" || fail "Cannot read PCRE2 source archive."
for member in pcre2-10.47/configure pcre2-10.47/Makefile.in pcre2-10.47/src/pcre2.h.in; do
  grep -Fxq "$member" "$listing" || fail "Unexpected PCRE2 archive layout: $member missing."
done
rm -f "$listing"; trap - EXIT
if (( CHECK_ONLY )); then echo "Chapter 8.13 PCRE2 preflight: OK"; exit 0; fi
[[ "$(uname -s)" == Linux && "$(uname -m)" == x86_64 && "$(id -u)" == 0 ]] || fail "Requires root on Linux x86_64."
for c in mount umount mountpoint chroot realpath; do command -v "$c" >/dev/null || fail "Missing host command: $c"; done
[[ ! -e "$LFS/tools/$MARKER" ]] || { echo "PCRE2 already installed."; exit 0; }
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
[[ -s pcre2-10.47.tar.bz2 && ! -L pcre2-10.47.tar.bz2 ]] || { echo "Missing PCRE2 source." >&2; exit 1; }
rm -rf pcre2-10.47
tar -xf pcre2-10.47.tar.bz2
cd pcre2-10.47
./configure --prefix=/usr \
            --docdir=/usr/share/doc/pcre2-10.47 \
            --enable-unicode \
            --enable-jit \
            --enable-pcre2-16 \
            --enable-pcre2-32 \
            --enable-pcre2grep-libz \
            --enable-pcre2grep-libbz2 \
            --enable-pcre2test-libreadline \
            --disable-static
make
make check
make install
test -x /usr/bin/pcre2grep
test -x /usr/bin/pcre2test
test -x /usr/bin/pcre2-config
for lib in libpcre2-8.so libpcre2-16.so libpcre2-32.so; do test -e "/usr/lib/$lib"; done
/usr/bin/pcre2-config --version | grep -Fxq "10.47"
printf 'GLITCHCORE-PCRE2-smoke-test\n' > /tmp/glitchcore-pcre2-test.txt
/usr/bin/pcre2grep -q '^GLITCHCORE-PCRE2-smoke-test$' /tmp/glitchcore-pcre2-test.txt
rm -f /tmp/glitchcore-pcre2-test.txt
echo "GLITCH//CORE LFS Chapter 8.13 PCRE2 10.47: PASSED"
CHROOT
cleanup || fail "Could not unmount all LFS virtual filesystems."
trap - EXIT INT TERM
{
 echo "GLITCH//CORE LFS 13.1-systemd Chapter 8.13 — PCRE2 10.47"
 echo "Target: x86_64-lfs-linux-gnu"
 echo "PCRE2 MD5: $(awk '$2=="pcre2-10.47.tar.bz2"{print $1}' "$LFS/sources/md5sums")"
 echo "Status: PCRE2 10.47 built, make check passed, installed with Unicode/JIT/16-bit/32-bit, zlib/bzip2 grep and Readline test support; smoke-tested inside LFS chroot"
} >> "$LFS/CHAPTER-8-BUILD-INFO.txt"
touch "$LFS/tools/$MARKER"
echo "Chapter 8.13 PCRE2 10.47: PASSED"
