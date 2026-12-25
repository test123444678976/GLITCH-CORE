#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILDER="$ROOT/scripts/image/build-rpi5-arm64-image.sh"
bash -n "$BUILDER"
for token in 'kernel=kernel_2712.img' 'bcm2712-rpi-5-b.dtb' 'root=PARTUUID=' 'config.txt' 'EEPROM'; do
  grep -Fq "$token" "$BUILDER" || { echo "Missing Pi 5 image contract: $token" >&2; exit 1; }
done
grep -Fq 'Machine:.*AArch64' "$BUILDER"
grep -Fq 'complete systemd installation' "$BUILDER"
grep -Fq 'usr/bin/apt-get' "$BUILDER"
grep -Fq 'REQUIRE_DESKTOP' "$BUILDER"
grep -Fq 'usr/bin/lxqt-session' "$BUILDER"
grep -Fq 'usr/bin/aplay' "$BUILDER"
grep -Fq 'libEGL.so.1' "$BUILDER"
grep -Fq 'PARTUUID=' "$BUILDER"
grep -Fq 'cat > "$BOOT_MNT/cmdline.txt" <<CMDLINE' "$BUILDER"
if grep -Fq 'cat > "$BOOT_MNT/cmdline.txt" <<\'CMDLINE\'' "$BUILDER"; then echo "cmdline heredoc must expand the generated PARTUUID" >&2; exit 1; fi
grep -Fq 'KERNEL_MODULES_DIR' "$BUILDER"
grep -Fq 'losetup --find --show --partscan' "$BUILDER"
grep -Fq 'rsync -aHAX --numeric-ids' "$BUILDER"
grep -Fq 'start4.elf' "$BUILDER"
echo "Raspberry Pi 5 image-builder static checks: PASS"

# Regression: Pi 5 boot firmware resides in EEPROM; Pi 4 firmware blobs are rejected.
