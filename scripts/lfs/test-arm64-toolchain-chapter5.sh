#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="$ROOT/scripts/lfs/build-arm64-toolchain-chapter5.sh"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$SCRIPT" || fail "ARM64 Chapter 5 builder has invalid Bash syntax."
grep -Fq 'TOOLCHAIN_RUN_ID: ${{ inputs.toolchain_run_id ||' "$ROOT/.github/workflows/arm64-pi4-chapter5.yml" || fail "Chapter 5 workflow does not select the verified Pass 1 run."
grep -Fq 'HEADERS_RUN_ID: ${{ inputs.headers_run_id ||' "$ROOT/.github/workflows/arm64-pi4-chapter5.yml" || fail "Chapter 5 workflow does not select the verified headers run."
grep -Fq 'and .conclusion == "success"' "$ROOT/.github/workflows/arm64-pi4-chapter5.yml" || fail "Chapter 5 workflow does not require successful source runs."
grep -Fq 'and .head_branch == "feature/arm64-raspberry-pi-4b"' "$ROOT/.github/workflows/arm64-pi4-chapter5.yml" || fail "Chapter 5 workflow does not enforce the ARM64 source branch."
bash -n "$ROOT/scripts/lfs/normalize-arm64-libstdcxx-libdir.sh" || fail "ARM64 Libstdc++ normalizer has invalid Bash syntax."
bash "$ROOT/scripts/lfs/test-normalize-arm64-libstdcxx-libdir.sh"
grep -Fq 'bash "$ROOT/scripts/lfs/normalize-arm64-libstdcxx-libdir.sh" "$LFS"' "$SCRIPT" || fail "Chapter 5 builder does not normalize the GCC Libstdc++ runtime path."
install_line="$(grep -n 'make DESTDIR="$LFS" install' "$SCRIPT" | tail -n 1 | cut -d: -f1)"
normalize_line="$(grep -n 'bash "$ROOT/scripts/lfs/normalize-arm64-libstdcxx-libdir.sh" "$LFS"' "$SCRIPT" | tail -n 1 | cut -d: -f1)"
[[ -n "$install_line" && -n "$normalize_line" && "$normalize_line" -gt "$install_line" ]] || fail "Libstdc++ normalization must run after its installation, not after Glibc."
for required in \
  'aarch64-lfs-linux-gnu' \
  'GLIBC_VERSION="2.44"' \
  'GCC_VERSION="16.2.0"' \
  '.glitchcore-arm64-binutils-pass1-complete' \
  '.glitchcore-arm64-gcc-pass1-complete' \
  '.glitchcore-glibc-complete' \
  '.glitchcore-libstdcxx-complete' \
  '--host="$LFS_TGT"' \
  'libc_cv_slibdir=/usr/lib' \
  '--enable-kernel=5.10' \
  '--with-gxx-include-dir="/tools-aarch64/' \
  '--libdir=/usr/lib' \
  '--with-toolexeclibdir=/usr/lib' \
  'test ! -e "$LFS/usr/lib64"' \
  'test ! -L "$LFS/usr/lib64"' \
  'ld-linux-aarch64.so.1' \
  'Machine:.*AArch64'; do
  grep -Fq -- "$required" "$SCRIPT" || fail "Missing Chapter 5 ARM64 requirement: $required"
done

if grep -Fq 'x86_64-lfs-linux-gnu' "$SCRIPT"; then
  fail "ARM64 Chapter 5 builder contains an x86_64 target triplet."
fi
if grep -Fq 'ln -sfv ../lib/ld-linux-x86-64.so.2' "$SCRIPT"; then
  fail "ARM64 Chapter 5 builder attempts to create the x86_64 dynamic-loader symlink."
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/lfs/sources" "$tmp/lfs/tools-aarch64/bin" "$tmp/lfs/usr/include"
if LFS="$tmp/lfs" TOOLS="$tmp/lfs/tools-aarch64" LFS_TGT=x86_64-lfs-linux-gnu bash "$SCRIPT" >/dev/null 2>&1; then
  fail "ARM64 Chapter 5 builder accepted an x86_64 target."
fi
if LFS="$tmp/lfs" TOOLS="$tmp/lfs/tools-aarch64" LFS_TGT=aarch64-lfs-linux-gnu bash "$SCRIPT" >/dev/null 2>&1; then
  fail "ARM64 Chapter 5 builder accepted missing Pass 1/header markers."
fi

echo "GLITCH//CORE ARM64 LFS Chapter 5 regression tests: OK"
