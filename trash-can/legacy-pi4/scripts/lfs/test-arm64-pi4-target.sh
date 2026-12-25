#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
VALIDATOR="$ROOT/scripts/lfs/validate-arm64-pi4-target.sh"
MANIFEST="$ROOT/config/arm64-raspberry-pi-4b.txt"
fail(){ echo "ERROR: $*" >&2; exit 1; }
bash -n "$VALIDATOR" || fail "ARM64 validator has invalid shell syntax."
bash "$VALIDATOR"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
cp "$MANIFEST" "$T/manifest"
cp "$VALIDATOR" "$T/validator"
sed -i 's/^architecture=aarch64$/architecture=x86_64/' "$T/manifest"
# Run a relocated validator copy against a temporary project-shaped tree.
mkdir -p "$T/scripts/lfs" "$T/config"
cp "$T/validator" "$T/scripts/lfs/validate-arm64-pi4-target.sh"
cp "$T/manifest" "$T/config/arm64-raspberry-pi-4b.txt"
if bash "$T/scripts/lfs/validate-arm64-pi4-target.sh" >/dev/null 2>&1; then
  fail "Validator accepted a non-AArch64 target."
fi
echo "GLITCH//CORE ARM64 Raspberry Pi 4B manifest tests: OK"
