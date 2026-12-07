#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="$ROOT/scripts/lfs/build-arm64-toolchain-chapter6.sh"
LOCK="$ROOT/config/lfs-toolchain.lock"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$SCRIPT" || fail "ARM64 Chapter 6 builder has invalid Bash syntax."
test -s "$LOCK" || fail "Pinned LFS source contract is missing."

for required in \
  'aarch64-lfs-linux-gnu' \
  'tools-aarch64' \
  '.glitchcore-arm64-binutils-pass1-complete' \
  '.glitchcore-arm64-gcc-pass1-complete' \
  '.glitchcore-arm64-linux-headers-complete' \
  '.glitchcore-arm64-binutils-pass2-complete' \
  '.glitchcore-arm64-gcc-pass2-complete' \
  '.glitchcore-arm64-chapter6-complete' \
  '--with-arch=armv8-a' \
  '--with-tune=cortex-a72' \
  '--with-glibc-version=2.44' \
  'Machine:.*AArch64' \
  'target_configargs=gcc_cv_target_thread_file=posix'; do
  grep -Fq -- "$required" "$SCRIPT" || fail "Missing ARM64 Chapter 6 requirement: $required"
done

if grep -Fq 'config/i386/t-linux64' "$SCRIPT"; then
  fail "ARM64 GCC build must not apply the x86_64 multilib patch."
fi
if grep -Fq 'x86_64-lfs-linux-gnu' "$SCRIPT"; then
  fail "ARM64 Chapter 6 builder contains an x86_64 target triplet."
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/lfs/sources" "$tmp/lfs/tools-aarch64"
if LFS="$tmp/lfs" TOOLS="$tmp/lfs/tools-aarch64" LFS_TGT=x86_64-lfs-linux-gnu bash "$SCRIPT" >/dev/null 2>&1; then
  fail "ARM64 Chapter 6 builder accepted an x86_64 target."
fi
if LFS="$tmp/lfs" TOOLS="$tmp/lfs/tools-aarch64" LFS_TGT=aarch64-lfs-linux-gnu bash "$SCRIPT" >/dev/null 2>&1; then
  fail "ARM64 Chapter 6 builder accepted missing Chapter 5/header markers."
fi

echo "GLITCH//CORE ARM64 LFS Chapter 6 regression tests: OK"
