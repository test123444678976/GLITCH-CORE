#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="$ROOT/scripts/lfs/build-arm64-linux-headers.sh"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$SCRIPT" || fail "ARM64 kernel-header script has invalid Bash syntax."
for required in 'VERSION="7.1.8"' 'TARGET_ARCH' 'ARCH=arm64' 'make -C' 'verify-lfs-archive.sh' 'linux/version.h' 'asm/unistd.h'; do
  grep -Fq -- "$required" "$SCRIPT" || fail "Missing ARM64 header build safeguard: $required"
done
if grep -Fq 'ARCH=x86_64' "$SCRIPT"; then fail "ARM64 header recipe must not request x86_64 headers."; fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/lfs/sources"
printf 'fixture\n' > "$tmp/lfs/sources/md5sums"
if LFS="$tmp/lfs" TARGET_ARCH=x86_64 bash "$SCRIPT" >/dev/null 2>&1; then
  fail "ARM64 header recipe accepted TARGET_ARCH=x86_64."
fi
echo "GLITCH//CORE ARM64 Linux API header tests: OK"
