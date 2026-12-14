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
  'readelf -h' \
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


if grep -Fq '"$LFS/usr/bin/gcc" -dumpmachine' "$SCRIPT"; then
  fail "Chapter 6 must not execute the AArch64 GCC binary on the x86_64 build host."
fi
if grep -Fq '"$LFS/usr/bin/bash" --version' "$SCRIPT" || grep -Fq '"$LFS/usr/bin/make" --version' "$SCRIPT"; then
  fail "Chapter 6 must inspect target ELF files without executing AArch64 target binaries."
fi
for required in \
  'readelf -h "$LFS/usr/bin/bash"' \
  'readelf -h "$LFS/usr/bin/gcc"' \
  'readelf -h "$LFS/usr/bin/make"' \
  '.glitchcore-glibc-complete' \
  '.glitchcore-libstdcxx-complete'; do
  grep -Fq -- "$required" "$SCRIPT" || fail "Missing cross-build safety or Chapter 5 dependency: $required"
done


for required in \
  'HOST_TOOLS="${HOST_TOOLS:-${LFS%/lfs}/host-tools}"' \
  '../configure --prefix="$HOST_TOOLS" AWK=gawk' \
  'install -m755 progs/tic "$HOST_TOOLS/bin"'; do
  grep -Fq -- "$required" "$SCRIPT" || fail "Host/target toolchain isolation is missing: $required"
done
if grep -Fq 'install -m755 progs/tic "$TOOLS/bin"' "$SCRIPT"; then
  fail "The host x86_64 ncurses tic must not be stored in the AArch64 target-tool prefix."
fi

# The manual Chapter 6 workflow must reject blank and non-numeric source run IDs
# before attempting to download an artifact.
CH6_WORKFLOW="$ROOT/.github/workflows/arm64-pi4-chapter6.yml"
test -s "$CH6_WORKFLOW" || fail "ARM64 Chapter 6 workflow is missing."
grep -Fq "CHAPTER5_RUN_ID: \${{ inputs.chapter5_run_id || '48813750725' }}" "$CH6_WORKFLOW" || fail "Chapter 6 workflow does not provide a verified push-trigger fallback for the Chapter 5 run ID."
grep -Fq '[[ "$CHAPTER5_RUN_ID" =~ ^[0-9]+$ ]]' "$CH6_WORKFLOW" || fail "Chapter 6 workflow accepts non-numeric source run IDs."
grep -Fq 'required: true' "$CH6_WORKFLOW" || fail "Chapter 6 source run ID must be required."
grep -Fq "run-id: \${{ inputs.chapter5_run_id || '48813750725' }}" "$CH6_WORKFLOW" || fail "Chapter 6 artifact download does not use the verified Chapter 5 fallback run ID."
grep -Fq 'run_json="$(gh api "repos/$GITHUB_REPOSITORY/actions/runs/$CHAPTER5_RUN_ID")"' "$CH6_WORKFLOW" || fail "Chapter 6 does not inspect the source run metadata."
grep -Fq 'and .status == "completed"' "$CH6_WORKFLOW" || fail "Chapter 6 does not require a completed source run."
grep -Fq 'and .conclusion == "success"' "$CH6_WORKFLOW" || fail "Chapter 6 does not require a successful source run."
grep -Fq 'and .head_branch == "feature/arm64-raspberry-pi-4b"' "$CH6_WORKFLOW" || fail "Chapter 6 does not enforce the ARM64 feature branch."
grep -Fq 'and .name == "Build GLITCH//CORE Raspberry Pi 4B ARM64 LFS Chapter 5 cross-toolchain"' "$CH6_WORKFLOW" || fail "Chapter 6 does not enforce the correct Chapter 5 workflow."
echo "GLITCH//CORE ARM64 LFS Chapter 6 regression tests: OK"
