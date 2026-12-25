#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
VALIDATOR="$ROOT/scripts/lfs/validate-arm64-pi5-target.sh"
MANIFEST="$ROOT/config/arm64-raspberry-pi-5.txt"
fail(){ echo "ERROR: $*" >&2; exit 1; }
bash -n "$VALIDATOR" || fail "ARM64 Pi 5 validator has invalid shell syntax."
bash "$VALIDATOR"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
mkdir -p "$T/scripts/lfs" "$T/config"
cp "$VALIDATOR" "$T/scripts/lfs/validate-arm64-pi5-target.sh"
cp "$MANIFEST" "$T/config/arm64-raspberry-pi-5.txt"
sed -i 's/^soc=BCM2712$/soc=BCM2711/' "$T/config/arm64-raspberry-pi-5.txt"
if bash "$T/scripts/lfs/validate-arm64-pi5-target.sh" >/dev/null 2>&1; then
  fail "Validator accepted a Pi 4 SoC for the Pi 5 target."
fi
cp "$MANIFEST" "$T/config/arm64-raspberry-pi-5.txt"
sed -i '/^config_txt_required=non-empty$/d' "$T/config/arm64-raspberry-pi-5.txt"
if bash "$T/scripts/lfs/validate-arm64-pi5-target.sh" >/dev/null 2>&1; then
  fail "Validator accepted a target without the required non-empty config.txt contract."
fi
cp "$MANIFEST" "$T/config/arm64-raspberry-pi-5.txt"
sed -i 's/^kernel=kernel_2712.img$/kernel=kernel8.img/' "$T/config/arm64-raspberry-pi-5.txt"
if bash "$T/scripts/lfs/validate-arm64-pi5-target.sh" >/dev/null 2>&1; then
  fail "Validator accepted the wrong Pi 5 kernel image name."
fi
cp "$MANIFEST" "$T/config/arm64-raspberry-pi-5.txt"
sed -i 's/^defconfig=bcm2712_defconfig$/defconfig=bcm2711_defconfig/' "$T/config/arm64-raspberry-pi-5.txt"
if bash "$T/scripts/lfs/validate-arm64-pi5-target.sh" >/dev/null 2>&1; then
  fail "Validator accepted the wrong Pi 5 kernel defconfig."
fi
echo "GLITCH//CORE ARM64 Raspberry Pi 5 manifest tests: OK"
