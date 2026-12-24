#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILDER="$ROOT/scripts/image/build-x86_64-iso.sh"
bash -n "$BUILDER"
for option in CONFIG_BLK_DEV_LOOP CONFIG_BLK_DEV_SR CONFIG_ISO9660_FS CONFIG_SQUASHFS CONFIG_SQUASHFS_XZ CONFIG_OVERLAY_FS CONFIG_DEVTMPFS CONFIG_SCSI; do
  grep -Eq "^$option=y$" "$ROOT/config/kernel.config" || { echo "Missing kernel option: $option" >&2; exit 1; }
done
grep -Fq 'Rootfs must contain systemd' "$BUILDER"
grep -Fq 'apt-get' "$BUILDER"
grep -Fq 'mate-session' "$BUILDER"
grep -Fq 'aplay' "$BUILDER"
grep -Fq 'libGL.so.1' "$BUILDER"
grep -Fq 'Machine:.*(X86-64|Advanced Micro Devices X86-64)' "$BUILDER"
grep -Fq 'mksquashfs' "$BUILDER"
grep -Fq 'grub-mkrescue' "$BUILDER"
echo "x86_64 image-builder static checks: PASS"
