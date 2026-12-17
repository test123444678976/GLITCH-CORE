#!/usr/bin/env bash
set -Eeuo pipefail
CHECK_ONLY=0
if [[ "${1:-}" == --check-only ]]; then CHECK_ONLY=1; shift; fi
[[ $# == 1 ]] || { echo "Usage: $0 [--check-only] /absolute/LFS" >&2; exit 2; }
INPUT=$1 ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ARCHIVE=bc-7.0.3.tar.xz MARKER=.glitchcore-ch8-bc-complete JOBS="${JOBS:-2}"
fail(){ echo "ERROR: $*" >&2; exit 1; }
[[ "$INPUT" == /* && -d "$INPUT" && ! -L "$INPUT" ]] || fail "Unsafe LFS root."
LFS="$(realpath -e "$INPUT")"; [[ "$LFS" != / ]] || fail "Refusing host root."
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || fail "JOBS must be positive."
for p in sources tools usr/bin usr/lib dev proc sys run; do
  [[ -d "$LFS/$p" && ! -L "$LFS/$p" ]] || fail "Missing/unsafe directory: $p"
done
for m in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-man-pages-complete .glitchcore-ch8-iana-etc-complete .glitchcore-ch8-glibc-complete .glitchcore-ch8-zlib-complete .glitchcore-ch8-bzip2-complete .glitchcore-ch8-xz-complete .glitchcore-ch8-lz4-complete .glitchcore-ch8-zstd-complete .glitchcore-ch8-file-complete .glitchcore-ch8-readline-complete .glitchcore-ch8-pcre2-complete .glitchcore-ch8-m4-complete; do
  [[ -f "$LFS/tools/$m" && ! -L "$LFS/tools/$m" ]] || fail "Missing checkpoint: $m"
done
[[ -x "$LFS/usr/bin/bash" && -x "$LFS/usr/bin/make" && -x "$LFS/usr/bin/gcc" ]] || fail "Native LFS tools missing."
[[ -L "$LFS/bin" && "$(readlink "$LFS/bin")" == usr/bin ]] || fail "Unexpected merged-/usr layout."
bash "$ROOT/scripts/lfs/verify-lfs-archive.sh" "$LFS/sources" "$ARCHIVE" >/dev/null
listing="$(mktemp)"; trap 'rm -f "$listing"' EXIT
tar -tJf "$LFS/sources/$ARCHIVE" > "$listing" || fail "Cannot read BC archive."
grep -Fxq bc-7.0.3/configure "$listing" || fail "BC configure script missing."
rm -f "$listing"; trap - EXIT
if (( CHECK_ONLY )); then echo "Chapter 8 BC preflight: OK"; exit 0; fi
[[ "$(uname -s)" == Linux && "$(uname -m)" == x86_64 && "$(id -u)" == 0 ]] || fail "Requires root on Linux x86_64."
for c in mount umount mountpoint chroot realpath; do command -v "$c" >/dev/null || fail "Missing host command: $c"; done
[[ ! -e "$LFS/tools/$MARKER" ]] || { echo "BC already installed."; exit 0; }
for p in dev proc sys run; do mountpoint -q "$LFS/$p" && fail "Already mounted: $LFS/$p"; done
D=0 P=0 S=0 R=0
cleanup(){ local e=0; if ((R)); then umount "$LFS/run" && R=0 || e=1; fi; if ((S)); then umount "$LFS/sys" && S=0 || e=1; fi; if ((P)); then umount "$LFS/proc" && P=0 || e=1; fi; if ((D)); then umount "$LFS/dev" && D=0 || e=1; fi; return "$e"; }
finish(){ local s=$?; trap - EXIT; set +e; cleanup || s=1; exit "$s"; }
trap finish EXIT; trap 'exit 130' INT; trap 'exit 143' TERM
mount --bind /dev "$LFS/dev"; D=1
mount -t proc proc "$LFS/proc"; P=1
mount -t sysfs sysfs "$LFS/sys"; S=1
mount -t tmpfs tmpfs "$LFS/run"; R=1
chroot "$LFS" /usr/bin/env -i HOME=/root TERM=dumb PATH=/usr/bin:/usr/sbin LC_ALL=POSIX JOBS="$JOBS" /bin/bash --login -s <<'CHROOT'
set -Eeuo pipefail
cd /sources
[[ -s bc-7.0.3.tar.xz && ! -L bc-7.0.3.tar.xz ]] || { echo "Missing BC source." >&2; exit 1; }
rm -rf bc-7.0.3
tar -xf bc-7.0.3.tar.xz
cd bc-7.0.3
CC=gcc ./configure --prefix=/usr -G -O3 -r
# BC 7.0.3 passes C boolean keywords to UINT8_C(), whose implementation
# token-pastes an unsigned suffix. GCC 16 diagnoses the resulting falseUL /
# trueUL tokens. Normalize only the boolean arguments of the generated
# BC_PARSE_EXPR_ENTRY table to their equivalent integer constants.
if grep -Eq 'BC_PARSE_EXPR_ENTRY\\([^)]*(false|true)' src/data.c; then
  sed -i -E '/BC_PARSE_EXPR_ENTRY/s/\\bfalse\\b/0/g; /BC_PARSE_EXPR_ENTRY/s/\\btrue\\b/1/g' src/data.c
fi
if grep -Eq 'BC_PARSE_EXPR_ENTRY\\([^)]*(false|true)' src/data.c; then
  echo "BC expression-table boolean constants were not normalized." >&2
  exit 1
fi
make -j"$JOBS"
if ! make test > /sources/bc-7.0.3-make-test.log 2>&1; then
  tail -n 160 /sources/bc-7.0.3-make-test.log >&2 || true
  echo "BC make test failed; installation stopped." >&2
  exit 1
fi
make install
test -x /usr/bin/bc
/usr/bin/bc --version | /usr/bin/head -n 1
echo "GLITCH//CORE LFS Chapter 8 BC 7.0.3: PASSED"
CHROOT
cleanup || fail "Could not unmount all LFS virtual filesystems."
trap - EXIT INT TERM
{
 echo "GLITCH//CORE LFS 13.1-systemd Chapter 8 — BC 7.0.3"
 echo "Target: x86_64-lfs-linux-gnu"
 echo "JOBS: $JOBS"
 echo "BC MD5 (official LFS manifest): $(awk '$2=="bc-7.0.3.tar.xz"{print $1}' "$LFS/sources/md5sums")"
 echo "Test log: /sources/bc-7.0.3-make-test.log"
 echo "Status: BC 7.0.3 built, make test passed, installed and verified inside LFS chroot"
} >> "$LFS/CHAPTER-8-BUILD-INFO.txt"
touch "$LFS/tools/$MARKER"
echo "Chapter 8 BC 7.0.3: PASSED"
