#!/usr/bin/env bash
set -Eeuo pipefail
CHECK_ONLY=0
if [[ "${1:-}" == --check-only ]]; then CHECK_ONLY=1; shift; fi
[[ $# == 1 ]] || { echo "Usage: $0 [--check-only] /absolute/LFS" >&2; exit 2; }
INPUT=$1 ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ARCHIVE=glibc-2.44.tar.xz FHS=glibc-fhs-1.patch FIXES=glibc-2.44-upstream_fixes-1.patch
MARKER=.glitchcore-ch8-glibc-complete JOBS="${JOBS:-2}"
fail(){ echo "ERROR: $*" >&2; exit 1; }
[[ "$INPUT" == /* && -d "$INPUT" && ! -L "$INPUT" ]] || fail "Unsafe LFS root."
LFS="$(realpath -e "$INPUT")"; [[ "$LFS" != / ]] || fail "Refusing host root."
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || fail "JOBS must be positive."
for p in sources tools etc usr/bin usr/share dev dev/pts proc sys run; do
  [[ -d "$LFS/$p" && ! -L "$LFS/$p" ]] || fail "Missing/unsafe directory: $p"
done
for m in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-man-pages-complete .glitchcore-ch8-iana-etc-complete; do
  [[ -f "$LFS/tools/$m" && ! -L "$LFS/tools/$m" ]] || fail "Missing checkpoint: $m"
done
[[ -x "$LFS/usr/bin/bash" && -x "$LFS/usr/bin/make" && -x "$LFS/usr/bin/gcc" ]] || fail "Native LFS tools missing."
[[ -L "$LFS/bin" && "$(readlink "$LFS/bin")" == usr/bin ]] || fail "Unexpected merged-/usr layout."
for f in "$ARCHIVE" "$FHS" "$FIXES"; do bash "$ROOT/scripts/lfs/verify-lfs-archive.sh" "$LFS/sources" "$f" >/dev/null; done
listing="$(mktemp)"; trap 'rm -f "$listing"' EXIT
tar -tJf "$LFS/sources/$ARCHIVE" > "$listing" || fail "Cannot read Glibc archive."
grep -Fxq glibc-2.44/Makefile "$listing" || fail "Unexpected Glibc archive layout."
grep -Fxq glibc-2.44/configure "$listing" || fail "Glibc configure script missing."
rm -f "$listing"; trap - EXIT
if (( CHECK_ONLY )); then echo "Chapter 8.5 Glibc preflight: OK"; exit 0; fi
source "$ROOT/scripts/lfs/native-lfs-architecture.sh"
TARGET_ARCH="$(glitchcore_lfs_detect_arch "$LFS")"
TARGET_TRIPLET="$(glitchcore_lfs_triplet "$TARGET_ARCH")"
glitchcore_lfs_require_native_runner "$TARGET_ARCH" || fail "Build runner does not match the native LFS target."
[[ "$(id -u)" -eq 0 ]] || fail "Requires root."
for c in mount umount mountpoint chroot realpath sha256sum; do command -v "$c" >/dev/null || fail "Missing host command: $c"; done
[[ ! -e "$LFS/tools/$MARKER" ]] || { echo "Glibc already installed."; exit 0; }
for p in dev dev/pts proc sys run; do mountpoint -q "$LFS/$p" && fail "Already mounted: $LFS/$p"; done
D=0 DPTS=0 P=0 S=0 R=0
cleanup(){ local e=0; if ((R)); then umount "$LFS/run" && R=0 || e=1; fi; if ((S)); then umount "$LFS/sys" && S=0 || e=1; fi; if ((P)); then umount "$LFS/proc" && P=0 || e=1; fi; if ((DPTS)); then umount "$LFS/dev/pts" && DPTS=0 || e=1; fi; if ((D)); then umount "$LFS/dev" && D=0 || e=1; fi; return "$e"; }
finish(){ local s=$?; trap - EXIT; set +e; cleanup || s=1; exit "$s"; }
trap finish EXIT; trap 'exit 130' INT; trap 'exit 143' TERM
mount --bind /dev "$LFS/dev"; D=1
mount -t devpts devpts -o gid=5,mode=0620 "$LFS/dev/pts"; DPTS=1
mount -t proc proc "$LFS/proc"; P=1
mount -t sysfs sysfs "$LFS/sys"; S=1
mount -t tmpfs tmpfs "$LFS/run"; R=1
chroot "$LFS" /usr/bin/env -i HOME=/root TERM=dumb PATH=/usr/bin:/usr/sbin LC_ALL=POSIX JOBS="$JOBS" /bin/bash --login -s <<'CHROOT'
set -Eeuo pipefail
cd /sources
# Validate the target C++ runtime before Glibc's NPTL C++ tests. This catches
# missing POSIX thread support, exception-unwinding problems or TLS failures
# in the Chapter 6 GCC/libstdc++ checkpoint with a small, reproducible probe.
# Preserve ELF/version-table and actual search-path diagnostics so a failed
# smoke test identifies the exact runtime file selected by the target loader.
{
  echo "libstdc++ symlink:"
  /usr/bin/readlink -v /usr/lib/libstdc++.so.6
  echo "libstdc++ resolved path:"
  /usr/bin/readlink -e /usr/lib/libstdc++.so.6
  echo "libstdc++ ELF header:"
  /usr/bin/readelf -h /usr/lib/libstdc++.so.6
  echo "libstdc++ symbol-version table:"
  /usr/bin/readelf --version-info /usr/lib/libstdc++.so.6
  echo "thread-state RTTI dynamic symbol:"
  /usr/bin/readelf --dyn-syms --wide /usr/lib/libstdc++.so.6 | /usr/bin/grep -F '_ZTINSt6thread6_StateE' || true
  echo "compiler-selected libstdc++ path:"
  /usr/bin/g++ -print-file-name=libstdc++.so.6
  echo "compiler search directories:"
  /usr/bin/g++ -print-search-dirs
} > /sources/glibc-2.44-cxx-runtime-inspection.txt 2>&1
{
  /usr/bin/g++ --version
  /usr/bin/g++ -v
} > /sources/glibc-2.44-cxx-toolchain.txt 2>&1
cat > /sources/.glitchcore-glibc-cxx-smoke.cc <<'EOF'
#include <atomic>
#include <stdexcept>
#include <thread>

thread_local int thread_value = 0;

int main()
{
    std::atomic<int> result{0};
    std::thread worker([&] {
        thread_value = 41;
        try {
            throw std::runtime_error("GLITCH//CORE C++ exception probe");
        } catch (const std::runtime_error &) {
            result.store(thread_value + 1);
        }
    });
    worker.join();
    return result.load() == 42 ? 0 : 1;
}
EOF
if ! /usr/bin/g++ -std=c++17 -pthread /sources/.glitchcore-glibc-cxx-smoke.cc -o /sources/.glitchcore-glibc-cxx-smoke; then
  echo "Target C++ thread/exception probe failed to compile." >&2
  cat /sources/glibc-2.44-cxx-toolchain.txt >&2
  exit 1
fi
if ! LD_LIBRARY_PATH=/usr/lib /sources/.glitchcore-glibc-cxx-smoke > /sources/glibc-2.44-cxx-smoke.log 2>&1; then
  echo "Target C++ thread/exception probe failed to run." >&2
  cat /sources/glibc-2.44-cxx-smoke.log >&2 || true
  cat /sources/glibc-2.44-cxx-runtime-inspection.txt >&2 || true
  cat /sources/glibc-2.44-cxx-toolchain.txt >&2
  exit 1
fi
rm -f /sources/.glitchcore-glibc-cxx-smoke.cc /sources/.glitchcore-glibc-cxx-smoke
for f in glibc-2.44.tar.xz glibc-fhs-1.patch glibc-2.44-upstream_fixes-1.patch; do [[ -s "$f" && ! -L "$f" ]] || { echo "Missing source: $f" >&2; exit 1; }; done
rm -rf glibc-2.44
tar -xf glibc-2.44.tar.xz
cd glibc-2.44
patch -Np1 -i ../glibc-fhs-1.patch
patch -Np1 -i ../glibc-2.44-upstream_fixes-1.patch
mkdir -p build && cd build
../configure --prefix=/usr --disable-werror --disable-nscd libc_cv_slibdir=/usr/lib --enable-stack-protector=strong --enable-kernel=5.10
make -j"$JOBS"
# Run the complete critical test suite. LFS 13.1 documents io/tst-lchmod
# as a known failure in the chroot environment; accept only that exact,
# diagnosed descriptor-path mismatch. Every other failure remains fatal.
set +e
make check > /sources/glibc-2.44-make-check.log 2>&1
check_status=$?
set -e
failed_list=/sources/glibc-2.44-failed-tests.txt
failed_manifest=/tmp/glibc-2.44-failed-tests.manifest
awk '/^FAIL: / { print $2 }' /sources/glibc-2.44-make-check.log > "$failed_list"
if (( check_status != 0 )); then
  : > "$failed_manifest"
  while IFS= read -r test_name; do
    [[ -n "$test_name" ]] || continue
    for suffix in out test-result; do
      test_file="$test_name.$suffix"
      [[ ! -f "$test_file" ]] || printf '%s\n' "$test_file" >> "$failed_manifest"
    done
  done < "$failed_list"
  if [[ -s "$failed_manifest" ]]; then
    tar -czf /sources/glibc-2.44-failed-tests.tar.gz -T "$failed_manifest" || true
  fi
  rm -f "$failed_manifest"
  pass_count=$(awk '/^[[:space:]]*[0-9]+ PASS$/ { print $1 }' /sources/glibc-2.44-make-check.log | tail -n 1)
  if [[ "$(wc -l < "$failed_list")" -eq 1 ]] &&
     [[ "$(cat "$failed_list")" == "io/tst-lchmod" ]] &&
     [[ "$pass_count" =~ ^[0-9]+$ ]] && (( pass_count >= 6000 )) &&
     grep -Fq "Differences found in descriptor set" io/tst-lchmod.out; then
    echo "NOTICE: accepting the single LFS-documented io/tst-lchmod chroot descriptor-path failure ($pass_count tests passed)." >&2
  else
    tail -n 160 /sources/glibc-2.44-make-check.log >&2 || true
    echo "Glibc make check has an unexpected failure; installation stopped." >&2
    exit 1
  fi
else
  [[ ! -s "$failed_list" ]] || {
    echo "Glibc make check returned success but reported failed tests; installation stopped." >&2
    exit 1
  }
fi
rm -f "$failed_list"
touch /etc/ld.so.conf
sed '/test-installation/s@$(PERL)@echo not running@' -i ../Makefile
make install
sed '/RTLDLIST=/s@/usr@@g' -i /usr/bin/ldd
localedef -i C -f UTF-8 C.UTF-8
localedef -i en_US -f UTF-8 en_US.UTF-8
localedef -i pt_PT -f UTF-8 pt_PT.UTF-8
cat > /etc/nsswitch.conf <<'EOF'
passwd: files
group: files
shadow: files
hosts: files dns
networks: files
protocols: files
services: files
ethers: files
rpc: files
EOF
mkdir -p /etc/ld.so.conf.d
cat > /etc/ld.so.conf <<'EOF'
/usr/local/lib
/opt/lib
include /etc/ld.so.conf.d/*.conf
EOF
/usr/bin/getent passwd root >/dev/null
/sbin/ldconfig
test -s /usr/lib/libc.so.6
test -x /sbin/ldconfig
test -x /usr/bin/localedef
/usr/bin/ldd --version >/dev/null
echo "GLITCH//CORE LFS Chapter 8.5 Glibc 2.44: PASSED"
CHROOT
cleanup || fail "Could not unmount all LFS virtual filesystems."
trap - EXIT INT TERM
{
 echo "GLITCH//CORE LFS 13.1-systemd Chapter 8.5 — Glibc 2.44"
 echo "Target: $TARGET_TRIPLET"
 echo "JOBS: $JOBS"
 echo "Glibc SHA256: $(sha256sum "$LFS/sources/$ARCHIVE" | awk '{print $1}')"
 echo "FHS patch SHA256: $(sha256sum "$LFS/sources/$FHS" | awk '{print $1}')"
 echo "Upstream fixes SHA256: $(sha256sum "$LFS/sources/$FIXES" | awk '{print $1}')"
 echo "Test log: /sources/glibc-2.44-make-check.log"
 echo "Status: Glibc 2.44 built, full make check completed (only LFS-documented io/tst-lchmod chroot exception permitted), installed and verified inside LFS chroot"
} >> "$LFS/CHAPTER-8-BUILD-INFO.txt"
touch "$LFS/tools/$MARKER"
echo "Chapter 8.5 Glibc 2.44: PASSED"
