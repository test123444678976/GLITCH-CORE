#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILDER="$ROOT/scripts/image/build-rpi4-arm64-image.sh"
bash -n "$BUILDER"
for token in 'arm_64bit=1' 'kernel=kernel8.img' 'root=/dev/mmcblk0p2' 'bcm2711-rpi-4-b.dtb' 'start4.elf' 'fixup4.dat'; do
  grep -Fq "$token" "$BUILDER" || { echo "Missing Pi 4 image contract: $token" >&2; exit 1; }
done
grep -Fq 'Machine:.*AArch64' "$BUILDER"
grep -Fq 'complete systemd installation' "$BUILDER"
grep -Fq 'usr/bin/apt-get' "$BUILDER"
grep -Fq 'usr/bin/lxqt-session' "$BUILDER"
grep -Fq 'usr/bin/aplay' "$BUILDER"
grep -Fq 'libEGL.so.1' "$BUILDER"
grep -Fq 'KERNEL_MODULES_DIR' "$BUILDER"
grep -Fq 'losetup --find --show --partscan' "$BUILDER"
grep -Fq 'rsync -aHAX --numeric-ids' "$BUILDER"
echo "Raspberry Pi 4B image-builder static checks: PASS"
