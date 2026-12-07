#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="$ROOT/scripts/lfs/build-arm64-toolchain-pass1.sh"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$SCRIPT" || fail "AArch64 Pass 1 script has invalid Bash syntax."

for required in \
  'aarch64-lfs-linux-gnu' \
  '--with-arch=armv8-a' \
  '--with-tune=cortex-a72' \
  '.glitchcore-arm64-binutils-pass1-complete' \
  '.glitchcore-arm64-gcc-pass1-complete' \
  'Machine:.*AArch64' \
  'readelf -h'; do
  grep -Fq -- "$required" "$SCRIPT" || fail "Missing ARM64 cross-build requirement: $required"
done

if grep -Fq 'config/i386/t-linux64' "$SCRIPT"; then
  fail "ARM64 build must not apply the x86_64 GCC multilib patch."
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/lfs/sources" "$tmp/lfs/tools"
if LFS="$tmp/lfs" TOOLS="$tmp/lfs/tools" LFS_TGT=x86_64-lfs-linux-gnu bash "$SCRIPT" >/dev/null 2>&1; then
  fail "ARM64 build accepted an x86_64 target triplet."
fi

echo "GLITCH//CORE ARM64 cross-toolchain Pass 1 tests: OK"
