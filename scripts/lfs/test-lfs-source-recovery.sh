#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
HELPER="$ROOT/scripts/lfs/ensure-lfs-sources.sh"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$HELPER" || fail "LFS source recovery helper has invalid Bash syntax."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/sources"
printf 'verified fixture archive\n' > "$tmp/sources/fixture-1.0.tar.gz"
checksum="$(md5sum "$tmp/sources/fixture-1.0.tar.gz" | awk '{print $1}')"
printf '%s  fixture-1.0.tar.gz\n' "$checksum" > "$tmp/sources/md5sums"
printf 'https://example.invalid/fixture-1.0.tar.gz\n' > "$tmp/sources/wget-list.normalized"
bash "$HELPER" "$tmp/sources" >/dev/null ||
  fail "A complete checksum-valid source set was not accepted."
[[ -s "$tmp/sources/fixture-1.0.tar.gz" ]] ||
  fail "The recovery helper removed an existing valid archive."
echo "LFS source recovery regression tests: OK"
