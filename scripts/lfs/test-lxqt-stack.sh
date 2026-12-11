#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fail(){ echo "ERROR: $*" >&2; exit 1; }
VALIDATOR="$ROOT/scripts/lfs/validate-lxqt-stack.sh"
bash -n "$VALIDATOR"
bash "$VALIDATOR"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
sed '/^lxqt-session$/d' "$ROOT/config/lxqt-stack.txt" > "$tmp/missing-session.txt"
if bash "$VALIDATOR" "$tmp/missing-session.txt" >/dev/null 2>&1; then
  fail "LXQt validator accepted a manifest without lxqt-session."
fi
cp "$ROOT/config/lxqt-stack.txt" "$tmp/duplicate.txt"
printf '\nqtbase\n' >> "$tmp/duplicate.txt"
if bash "$VALIDATOR" "$tmp/duplicate.txt" >/dev/null 2>&1; then
  fail "LXQt validator accepted a duplicate package."
fi
echo "LXQt stack manifest regression tests: OK"
echo "NOTE: tests validate inventory only; they do not compile Qt or launch LXQt."
