#!/usr/bin/env bash
set -Eeuo pipefail

# GLITCH//CORE — real AArch64 cross-toolchain Pass 1 for Raspberry Pi 4B.
# Build host: x86_64 Linux runner. Target: aarch64-lfs-linux-gnu.
# This stage creates Binutils + GCC Pass 1 only; it is not a bootable system.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LFS="${LFS:-$ROOT/work-lfs-arm64/lfs}"
SOURCES="$LFS/sources"
TOOLS="${TOOLS:-$LFS/tools-aarch64}"
LFS_TGT="${LFS_TGT:-aarch64-lfs-linux-gnu}"
JOBS="${JOBS:-2}"
STAGE="${1:-all}"

BINUTILS_VERSION="2.47"
GCC_VERSION="16.2.0"
GMP_VERSION="6.3.0"
MPFR_VERSION="4.2.2"
MPC_VERSION="1.4.1"

fail() { echo "ERROR: $*" >&2; exit 1; }
log() { echo; echo "==> $*"; }

[[ "$(uname -s)" == "Linux" ]] || fail "The cross-toolchain build host must be Linux."
[[ "$(uname -m)" == "x86_64" ]] || fail "This CI recipe expects an x86_64 Linux build host."
[[ "$(id -u)" -ne 0 ]] || fail "Do not run the LFS build as root."
[[ "$LFS_TGT" == "aarch64-lfs-linux-gnu" ]] || fail "Unexpected target triplet: $LFS_TGT"
[[ "$STAGE" == "all" || "$STAGE" == "binutils" || "$STAGE" == "gcc" ]] || fail "Usage: $0 [binutils|gcc|all]"
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || fail "JOBS must be a positive integer."
[[ -d "$LFS" && -d "$SOURCES" && -d "$TOOLS" ]] || fail "LFS, sources and tools directories must exist."
[[ -w "$LFS" && -w "$TOOLS" ]] || fail "The unprivileged build user must be able to write to LFS and tools."
[[ -s "$SOURCES/md5sums" ]] || fail "The verified LFS 13.1-systemd checksum manifest is missing."

for cmd in tar xz make gcc g++ ld awk sed find readelf; do
    command -v "$cmd" >/dev/null 2>&1 || fail "Missing host command: $cmd"
done

export LFS LFS_TGT
export PATH="$TOOLS/bin:$PATH"
export LC_ALL=POSIX
umask 022

archive() {
    local pattern="$1"
    local -a matches=()
    mapfile -t matches < <(find "$SOURCES" -maxdepth 1 -type f -name "$pattern" -print | LC_ALL=C sort)
    (( ${#matches[@]} == 1 )) || fail "Expected exactly one archive matching $pattern; found ${#matches[@]}."
    local found="${matches[0]}"
    bash "$ROOT/scripts/lfs/verify-lfs-archive.sh" "$SOURCES" "$(basename "$found")" >/dev/null
    printf '%s\n' "$found"
}

extract_once() {
    local archive_path="$1"
    local expected_dir="$2"
    [[ "$expected_dir" == "$SOURCES/"* && "$expected_dir" != "$SOURCES" ]] || fail "Refusing extraction outside sources: $expected_dir"
    [[ ! -L "$expected_dir" ]] || fail "Refusing symlinked source directory: $expected_dir"
    rm -rf -- "$expected_dir"
    log "Extracting verified $(basename "$archive_path")"
    tar -xf "$archive_path" -C "$SOURCES"
    [[ -d "$expected_dir" && ! -L "$expected_dir" ]] || fail "Expected source directory missing: $expected_dir"
}

build_binutils() {
    local src="$SOURCES/binutils-$BINUTILS_VERSION"
    if [[ -f "$TOOLS/.glitchcore-arm64-binutils-pass1-complete" ]]; then
        log "AArch64 Binutils Pass 1 already complete; skipping."
        return
    fi
    extract_once "$(archive "binutils-$BINUTILS_VERSION.tar.*")" "$src"
    mkdir -p "$src/build"
    cd "$src/build"

    log "Configuring Binutils $BINUTILS_VERSION for $LFS_TGT"
    ../configure \
        --prefix="$TOOLS" \
        --with-sysroot="$LFS" \
        --target="$LFS_TGT" \
        --disable-nls \
        --enable-gprofng=no \
        --disable-werror \
        --enable-new-dtags \
        --enable-default-hash-style=gnu

    make -j"$JOBS"
    make install
    "$TOOLS/bin/$LFS_TGT-ld" --version >/dev/null
    touch "$TOOLS/.glitchcore-arm64-binutils-pass1-complete"
    log "AArch64 Binutils Pass 1 completed."
}

build_gcc() {
    local src="$SOURCES/gcc-$GCC_VERSION"
    [[ -f "$TOOLS/.glitchcore-arm64-binutils-pass1-complete" ]] || fail "Build AArch64 Binutils Pass 1 before GCC."
    if [[ -f "$TOOLS/.glitchcore-arm64-gcc-pass1-complete" ]]; then
        log "AArch64 GCC Pass 1 already complete; skipping."
        return
    fi

    extract_once "$(archive "gcc-$GCC_VERSION.tar.*")" "$src"
    for dep in "mpfr-$MPFR_VERSION" "gmp-$GMP_VERSION" "mpc-$MPC_VERSION"; do
        case "$dep" in
            "mpfr-$MPFR_VERSION") pattern="mpfr-$MPFR_VERSION.tar.*" ;;
            "gmp-$GMP_VERSION") pattern="gmp-$GMP_VERSION.tar.*" ;;
            "mpc-$MPC_VERSION") pattern="mpc-$MPC_VERSION.tar.*" ;;
        esac
        extract_once "$(archive "$pattern")" "$SOURCES/$dep"
        mv "$SOURCES/$dep" "$src/${dep%%-*}"
    done

    mkdir -p "$src/build"
    cd "$src/build"
    log "Configuring GCC $GCC_VERSION Pass 1 for Raspberry Pi 4B (ARMv8-A / Cortex-A72)"
    ../configure \
        --target="$LFS_TGT" \
        --prefix="$TOOLS" \
        --with-glibc-version=2.44 \
        --with-sysroot="$LFS" \
        --with-newlib \
        --without-headers \
        --with-arch=armv8-a \
        --with-tune=cortex-a72 \
        --enable-default-pie \
        --enable-default-ssp \
        --disable-fixincludes \
        --disable-nls \
        --disable-shared \
        --disable-multilib \
        --disable-threads \
        --disable-libatomic \
        --disable-libgomp \
        --disable-libquadmath \
        --disable-libssp \
        --disable-libvtv \
        --disable-libstdcxx \
        --enable-languages=c,c++

    make -j"$JOBS"
    make install

    local compiler="$TOOLS/bin/$LFS_TGT-gcc"
    [[ -x "$compiler" ]] || fail "AArch64 cross GCC was not installed."
    local include_dir
    include_dir="$("$compiler" -print-file-name=include)"
    [[ -d "$include_dir" ]] || fail "GCC internal include directory is missing."
    cat ../gcc/limitx.h ../gcc/glimits.h ../gcc/limity.h > "$include_dir/limits.h"

    "$compiler" -dumpmachine | grep -Fx "$LFS_TGT" >/dev/null
    printf 'int glitchcore_arm64_probe(void) { return 64; }\n' > "$LFS/arm64-toolchain-probe.c"
    "$compiler" -c "$LFS/arm64-toolchain-probe.c" -o "$LFS/arm64-toolchain-probe.o"
    readelf -h "$LFS/arm64-toolchain-probe.o" | grep -Eq 'Machine:.*AArch64' || fail "Cross GCC did not produce an AArch64 object."
    rm -f "$LFS/arm64-toolchain-probe.c" "$LFS/arm64-toolchain-probe.o"

    touch "$TOOLS/.glitchcore-arm64-gcc-pass1-complete"
    log "AArch64 GCC Pass 1 completed and emitted an AArch64 ELF object."
}

log "GLITCH//CORE — Raspberry Pi 4B AArch64 Chapter 5 Pass 1"
echo "Build host: $(uname -m)"
echo "Target:     $LFS_TGT"
echo "LFS:        $LFS"
echo "Sources:    $SOURCES"
echo "Tools:      $TOOLS"
echo "Jobs:       $JOBS"
echo "Stage:      $STAGE"

if [[ "$STAGE" == "binutils" || "$STAGE" == "all" ]]; then build_binutils; fi
if [[ "$STAGE" == "gcc" || "$STAGE" == "all" ]]; then build_gcc; fi

log "AArch64 Pass 1 finished."
echo "This checkpoint contains cross Binutils and GCC Pass 1 only."
echo "Linux headers, target Glibc, Chapter 6/7, kernel, rootfs and Pi boot image are still outstanding."
