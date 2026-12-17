#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "\${BASH_SOURCE[0]}")/../.." && pwd)"
HELPER="$ROOT/scripts/lfs/native-lfs-architecture.sh"
fail(){ echo "ERROR: $*" >&2; exit 1; }
bash -n "$HELPER" || fail "Native LFS architecture helper has invalid Bash syntax."
# shellcheck source=/dev/null
source "$HELPER"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
for arch in amd64 arm64; do
  root="$T/$arch"
  mkdir -p "$root/usr/lib"
  if [[ "$arch" == arm64 ]]; then
    : > "$root/usr/lib/ld-linux-aarch64.so.1"
    expected=aarch64-lfs-linux-gnu
    expected_machine=aarch64
  else
    : > "$root/usr/lib/ld-linux-x86-64.so.2"
    expected=x86_64-lfs-linux-gnu
    expected_machine=x86_64
  fi
  [[ "$(glitchcore_lfs_detect_arch "$root")" == "$arch" ]] || fail "Failed to detect $arch from its loader."
  [[ "$(glitchcore_lfs_triplet "$arch")" == "$expected" ]] || fail "Wrong target triplet for $arch."
  if [[ "$(uname -m)" == "$expected_machine" ]]; then
    glitchcore_lfs_require_native_runner "$arch" || fail "Matching native runner rejected for $arch."
  else
    if glitchcore_lfs_require_native_runner "$arch" >/dev/null 2>&1; then
      fail "Mismatched runner was accepted for $arch."
    fi
  fi
done
if glitchcore_lfs_detect_arch "$T/empty" >/dev/null 2>&1; then fail "Missing target loader was accepted."; fi
if glitchcore_lfs_triplet mips >/dev/null 2>&1; then fail "Unsupported architecture was accepted."; fi
echo "Native LFS architecture detection and runner-gating tests: OK"
