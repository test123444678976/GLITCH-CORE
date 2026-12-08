#!/usr/bin/env bash
set -Eeuo pipefail

# GLITCH//CORE — LFS 13.1-systemd Chapter 5 cross-toolchain completion for ARM64.
# Build host: x86_64 Linux. Target: aarch64-lfs-linux-gnu / Cortex-A72.
# Only target files are installed under LFS; target binaries are inspected, never run.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LFS="${LFS:-$ROOT/work-lfs-arm64/lfs}"
SOURCES="$LFS/sources"
TOOLS="${TOOLS:-$LFS/tools-aarch64}"
LFS_TGT="${LFS_TGT:-aarch64-lfs-linux-gnu}"
JOBS="${JOBS:-2}"
GLIBC_VERSION="2.44"
GCC_VERSION="16.2.0"

fail(){ echo "ERROR: $*" >&2; exit 1; }
log(){ echo; echo "==> $*"; }

[[ "$(uname -s)" == Linux ]] || fail "LFS builds require a Linux host."
[[ "$(uname -m)" == x86_64 ]] || fail "This workflow expects an x86_64 cross-build host."
[[ "$(id -u)" -ne 0 ]] || fail "Never run an LFS build as root."
[[ "$LFS_TGT" == aarch64-lfs-linux-gnu ]] || fail "Unexpected target triplet: $LFS_TGT"
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || fail "JOBS must be a positive integer."
[[ -d "$LFS" && -d "$SOURCES" && -d "$TOOLS" ]] || fail "Restored ARM64 LFS, sources, or tools directory is missing."
[[ -w "$LFS" && -w "$TOOLS" ]] || fail "The unprivileged runner user must own the LFS workspace."
[[ -s "$SOURCES/md5sums" ]] || fail "Official LFS 13.1-systemd checksum manifest is missing."

for cmd in tar make gcc g++ awk sed find patch readelf; do
  command -v "$cmd" >/dev/null 2>&1 || fail "Missing host command: $cmd"
done

for marker in .glitchcore-arm64-binutils-pass1-complete .glitchcore-arm64-gcc-pass1-complete; do
  [[ -f "$TOOLS/$marker" && ! -L "$TOOLS/$marker" ]] || fail "AArch64 Pass 1 checkpoint missing: $marker"
done
for header in linux/version.h linux/types.h asm/unistd.h asm/errno.h; do
  [[ -s "$LFS/usr/include/$header" ]] || fail "Restored ARM64 API header missing: $header"
done
touch "$TOOLS/.glitchcore-arm64-linux-headers-complete"

export LFS LFS_TGT
export PATH="$TOOLS/bin:$PATH"
export LC_ALL=POSIX
umask 022

verify_source(){
  local name="$1"
  bash "$ROOT/scripts/lfs/verify-lfs-archive.sh" "$SOURCES" "$name" >/dev/null
}
extract_source(){
  local name="$1" directory="$2"
  [[ "$directory" == "$SOURCES/"* && "$directory" != "$SOURCES" ]] || fail "Unsafe extraction path: $directory"
  [[ ! -L "$directory" ]] || fail "Refusing symlinked source directory: $directory"
  verify_source "$name"
  rm -rf -- "$directory"
  tar -xf "$SOURCES/$name" -C "$SOURCES"
  [[ -d "$directory" && ! -L "$directory" ]] || fail "Expected source directory missing: $directory"
}

prepare_lfs_layout(){
  mkdir -p "$LFS/etc" "$LFS/var" "$LFS/usr/bin" "$LFS/usr/lib" "$LFS/usr/sbin" "$LFS/usr/share"
  for path in bin lib sbin; do
    if [[ -L "$LFS/$path" ]]; then
      [[ "$(readlink "$LFS/$path")" == "usr/$path" ]] || fail "Unexpected merged-/usr symlink: $LFS/$path"
    elif [[ -e "$LFS/$path" ]]; then
      fail "Refusing to overwrite an existing non-symlink LFS path: $LFS/$path"
    else
      ln -s "usr/$path" "$LFS/$path"
    fi
  done
  # The AArch64 dynamic loader is installed in /usr/lib and exposed through /lib.
  # Do not create the x86_64-specific /lib64 loader symlink.
  [[ ! -e "$LFS/lib64/ld-linux-x86-64.so.2" ]] || fail "x86_64 dynamic loader found in ARM64 sysroot."
}

build_glibc(){
  local archive="glibc-$GLIBC_VERSION.tar.xz"
  local fhs="glibc-fhs-1.patch"
  local fixes="glibc-$GLIBC_VERSION-upstream_fixes-1.patch"
  local src="$SOURCES/glibc-$GLIBC_VERSION"

  if [[ -f "$TOOLS/.glitchcore-glibc-complete" ]]; then
    log "Cross Glibc $GLIBC_VERSION checkpoint already exists; verifying outputs."
  else
    log "Building cross Glibc $GLIBC_VERSION for $LFS_TGT"
    extract_source "$archive" "$src"
    verify_source "$fhs"
    verify_source "$fixes"
    cd "$src"
    patch -Np1 -i "$SOURCES/$fhs"
    patch -Np1 -i "$SOURCES/$fixes"
    mkdir -p build
    cd build
    printf 'rootsbindir=/usr/sbin\n' > configparms
    ../configure \
      --prefix=/usr \
      --host="$LFS_TGT" \
      --build="$(../scripts/config.guess)" \
      --disable-nscd \
      libc_cv_slibdir=/usr/lib \
      --enable-kernel=5.10
    # LFS recommends a serial Glibc build because parallel builds can fail intermittently.
    make
    make DESTDIR="$LFS" install
    [[ -f "$LFS/usr/bin/ldd" ]] || fail "Cross Glibc ldd script was not installed."
    sed '/RTLDLIST=/s@/usr@@g' -i "$LFS/usr/bin/ldd"
    touch "$TOOLS/.glitchcore-glibc-complete"
  fi

  # Verify the cross compiler links against the target C runtime without executing
  # the resulting AArch64 program on the x86_64 host.
  printf 'int main(void) { return 0; }\n' | "$LFS_TGT-gcc" -x c - -v -Wl,--verbose -o "$SOURCES/glibc-arm64-probe" > "$SOURCES/glibc-arm64-probe.log" 2>&1
  "$LFS_TGT-readelf" -h "$SOURCES/glibc-arm64-probe" | grep -Eq 'Machine:.*AArch64' || fail "Cross Glibc probe is not an AArch64 ELF."
  "$LFS_TGT-readelf" -l "$SOURCES/glibc-arm64-probe" | grep -Fq '/lib/ld-linux-aarch64.so.1' || fail "AArch64 dynamic loader path is incorrect."
  for file in crt1.o Scrt1.o crti.o crtn.o libc.so.6 ld-linux-aarch64.so.1; do
    [[ -s "$LFS/usr/lib/$file" ]] || fail "Target Glibc output is missing /usr/lib/$file"
  done
  grep -Fq "$LFS/usr/include" "$SOURCES/glibc-arm64-probe.log" || fail "Cross compiler is not using the LFS ARM64 headers."
  rm -f "$SOURCES/glibc-arm64-probe" "$SOURCES/glibc-arm64-probe.log"
  log "Cross Glibc $GLIBC_VERSION installed and verified as AArch64."
}

build_libstdcxx(){
  local src="$SOURCES/gcc-$GCC_VERSION"
  if [[ -f "$TOOLS/.glitchcore-libstdcxx-complete" ]]; then
    log "Target Libstdc++ checkpoint already exists; verifying output."
  else
    log "Building target Libstdc++ from GCC $GCC_VERSION"
    extract_source "gcc-$GCC_VERSION.tar.xz" "$src"
    mkdir -p "$src/build-libstdcxx"
    cd "$src/build-libstdcxx"
    ../libstdc++-v3/configure \
      --host="$LFS_TGT" \
      --build="$(../config.guess)" \
      CXX="$LFS_TGT-gcc" \
      --prefix=/usr \
      --libdir=/usr/lib \
      --with-toolexeclibdir=/usr/lib \
      --disable-multilib \
      --disable-nls \
      --disable-libstdcxx-pch \
      --with-gxx-include-dir="/tools-aarch64/$LFS_TGT/include/c++/$GCC_VERSION"
    make -j"$JOBS"
    make DESTDIR="$LFS" install
    rm -f "$LFS/usr/lib/libstdc++.la" "$LFS/usr/lib/libstdc++exp.la" "$LFS/usr/lib/libstdc++fs.la" "$LFS/usr/lib/libsupc++.la"
    touch "$TOOLS/.glitchcore-libstdcxx-complete"
  fi
  [[ -s "$LFS/usr/lib/libstdc++.so.6" ]] || fail "Target Libstdc++ shared library is missing from /usr/lib."
  [[ ! -e "$LFS/usr/lib64" && ! -L "$LFS/usr/lib64" ]] || fail "ARM64 Libstdc++ installation created forbidden /usr/lib64."
  [[ -d "$LFS/tools-aarch64/$LFS_TGT/include/c++/$GCC_VERSION" ]] || fail "Target Libstdc++ headers are missing from the isolated AArch64 toolchain path."
}

prepare_lfs_layout
build_glibc
build_libstdcxx

{
  echo "GLITCH//CORE LFS 13.1-systemd — Raspberry Pi 4B AArch64 Chapter 5"
  echo "Target: $LFS_TGT"
  echo "CPU: ARMv8-A / Cortex-A72"
  echo "Glibc: $GLIBC_VERSION"
  echo "GCC: $GCC_VERSION"
  echo "Stages: Binutils Pass 1, GCC Pass 1, Linux 7.1.8 API headers, Glibc, Libstdc++"
  echo "Status: AArch64 cross Glibc and Libstdc++ installed; cross-link sanity checks passed"
} > "$LFS/CHAPTER-5-ARM64-BUILD-INFO.txt"

test -f "$TOOLS/.glitchcore-arm64-binutils-pass1-complete"
test -f "$TOOLS/.glitchcore-arm64-gcc-pass1-complete"
test -f "$TOOLS/.glitchcore-arm64-linux-headers-complete"
test -f "$TOOLS/.glitchcore-glibc-complete"
test -f "$TOOLS/.glitchcore-libstdcxx-complete"
test -s "$LFS/usr/lib/libc.so.6"
test -s "$LFS/usr/lib/libstdc++.so.6"
test ! -e "$LFS/usr/lib64"
test ! -L "$LFS/usr/lib64"
test -s "$LFS/usr/lib/crt1.o"
test -s "$LFS/usr/lib/crti.o"
test -s "$LFS/usr/lib/crtn.o"
test -s "$LFS/usr/lib/ld-linux-aarch64.so.1"

log "LFS Chapter 5 ARM64 cross-toolchain completed and verified."
echo "This is not a bootable Raspberry Pi image; Chapter 6/7 and the final LFS system remain."
