#!/usr/bin/env bash
set -Eeuo pipefail

# Create a Raspberry Pi 5 SD-card image from a COMPLETE ARM64 LFS rootfs.
# The Pi 5 bcm2712_defconfig kernel is built with a verified 4 KiB page-size override.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ROOTFS="${ROOTFS:-}"
BOOT_FILES_DIR="${BOOT_FILES_DIR:-}"
KERNEL_MODULES_DIR="${KERNEL_MODULES_DIR:-}"
OUT="${OUT:-$ROOT/dist/GLITCH-CORE-RPi5-arm64.img}"
IMAGE_SIZE_MIB="${IMAGE_SIZE_MIB:-4096}"
WORK="${WORK:-$ROOT/work/rpi5-image}"

die(){ echo "ERROR: $*" >&2; exit 1; }
need(){ command -v "$1" >/dev/null 2>&1 || die "Missing host tool: $1"; }

[[ $EUID -eq 0 ]] || die "Run as root (for loop devices and filesystem creation)."
[[ -n "$ROOTFS" && -d "$ROOTFS" ]] || die "Set ROOTFS to the completed ARM64 LFS root filesystem directory."
[[ -n "$BOOT_FILES_DIR" && -d "$BOOT_FILES_DIR" ]] || die "Set BOOT_FILES_DIR to Raspberry Pi 5 kernel, Device Tree and overlay files."
[[ -n "$KERNEL_MODULES_DIR" && -d "$KERNEL_MODULES_DIR" ]] || die "Set KERNEL_MODULES_DIR to the matching kernel modules directory."
[[ "$IMAGE_SIZE_MIB" =~ ^[0-9]+$ ]] && (( IMAGE_SIZE_MIB >= 2048 )) || die "IMAGE_SIZE_MIB must be an integer >= 2048."

for tool in sfdisk losetup mkfs.vfat mkfs.ext4 mount mountpoint umount rsync readelf; do need "$tool"; done
INIT="$ROOTFS/usr/lib/systemd/systemd"
[[ -x "$INIT" ]] || INIT="$ROOTFS/lib/systemd/systemd"
[[ -x "$INIT" ]] || die "Rootfs is not a complete systemd installation."
[[ -x "$ROOTFS/sbin/init" ]] || die "Rootfs must provide /sbin/init."
[[ -x "$ROOTFS/usr/bin/dpkg" && -x "$ROOTFS/usr/bin/apt-get" ]] || die "Rootfs must contain native APT and dpkg."
readelf -h "$ROOTFS/usr/bin/dpkg" | grep -Eq 'Machine:.*AArch64' || die "dpkg is not AArch64 ELF."
readelf -h "$ROOTFS/usr/bin/apt-get" | grep -Eq 'Machine:.*AArch64' || die "apt-get is not AArch64 ELF."

# The first hardware image is console-first. Opt into the later desktop/audio
# release gate with REQUIRE_DESKTOP=1 once those components are integrated.
REQUIRE_DESKTOP="${REQUIRE_DESKTOP:-0}"
case "$REQUIRE_DESKTOP" in
  0) ;;
  1)
    [[ -x "$ROOTFS/usr/bin/lxqt-session" ]] || die "Desktop image requires the LXQt session."
    [[ -x "$ROOTFS/usr/bin/aplay" ]] || die "Desktop image requires ALSA userspace (aplay)."
    [[ -e "$ROOTFS/usr/lib/libEGL.so.1" ]] || die "Desktop image requires the Mesa EGL runtime."
    ;;
  *) die "REQUIRE_DESKTOP must be 0 or 1." ;;
esac

for f in kernel_2712.img bcm2712-rpi-5-b.dtb; do
  [[ -s "$BOOT_FILES_DIR/$f" ]] || die "Missing Pi 5 boot file: $BOOT_FILES_DIR/$f"
done
[[ -d "$BOOT_FILES_DIR/overlays" ]] || die "Missing Raspberry Pi 5 device-tree overlays directory."
[[ -s "$BOOT_FILES_DIR/overlays/README" || -n "$(find "$BOOT_FILES_DIR/overlays" -maxdepth 1 -type f -print -quit)" ]] || die "Pi 5 overlays directory is empty."
# Pi 5 boot firmware is bootloader-EEPROM-resident; reject accidental Pi 4 firmware copies.
[[ ! -e "$BOOT_FILES_DIR/start4.elf" && ! -e "$BOOT_FILES_DIR/fixup4.dat" ]] || die "Pi 5 boot files must not include Pi 4 start4.elf/fixup4.dat."

mkdir -p "$(dirname "$OUT")" "$WORK"
rm -f "$OUT"
truncate -s "${IMAGE_SIZE_MIB}M" "$OUT"
sfdisk "$OUT" <<'PARTITIONS'
label: dos
unit: sectors

start=2048, size=1048576, type=c, bootable
start=1050624, type=83
PARTITIONS

BOOT_PARTUUID="$(sfdisk --part-uuid "$OUT" 1)"
ROOT_PARTUUID="$(sfdisk --part-uuid "$OUT" 2)"
[[ -n "$BOOT_PARTUUID" && -n "$ROOT_PARTUUID" ]] || die "Could not read generated partition UUIDs."

BOOT_MNT="$WORK/boot"
ROOT_MNT="$WORK/root"
mkdir -p "$BOOT_MNT" "$ROOT_MNT"
LOOP=""
LOOP="$(losetup --find --show --partscan "$OUT")"
cleanup(){
  if mountpoint -q "$BOOT_MNT"; then umount "$BOOT_MNT" || true; fi
  if mountpoint -q "$ROOT_MNT"; then umount "$ROOT_MNT" || true; fi
  if [[ -n "${LOOP:-}" ]]; then losetup -d "$LOOP" || true; fi
}
trap cleanup EXIT
udevadm settle || true
for part in "${LOOP}p1" "${LOOP}p2"; do
  for _ in {1..20}; do [[ -b "$part" ]] && break; sleep 0.25; done
  [[ -b "$part" ]] || die "Partition device did not appear: $part"
done

mkfs.vfat -F 32 -n GLITCHBOOT "${LOOP}p1"
mkfs.ext4 -F -L GLITCHROOT "${LOOP}p2"
mount "${LOOP}p1" "$BOOT_MNT"
mount "${LOOP}p2" "$ROOT_MNT"

rsync -aHAX --numeric-ids "$ROOTFS/" "$ROOT_MNT/"
mkdir -p "$ROOT_MNT/lib/modules"
rsync -aHAX "$KERNEL_MODULES_DIR/" "$ROOT_MNT/lib/modules/"
install -m 0644 "$BOOT_FILES_DIR/kernel_2712.img" "$BOOT_MNT/kernel_2712.img"
install -m 0644 "$BOOT_FILES_DIR/bcm2712-rpi-5-b.dtb" "$BOOT_MNT/bcm2712-rpi-5-b.dtb"
rsync -a "$BOOT_FILES_DIR/overlays/" "$BOOT_MNT/overlays/"

# Raspberry Pi 5 requires config.txt. Explicitly select the 4 KiB kernel.
cat > "$BOOT_MNT/config.txt" <<'CONFIG'
# GLITCH//CORE Raspberry Pi 5 (BCM2712)
arm_64bit=1
enable_uart=1
kernel=kernel_2712.img
device_tree=bcm2712-rpi-5-b.dtb
disable_overscan=1
CONFIG

cat > "$BOOT_MNT/cmdline.txt" <<CMDLINE
console=serial0,115200 console=tty1 root=PARTUUID=${ROOT_PARTUUID} rootfstype=ext4 fsck.repair=yes rootwait rw
CMDLINE

mkdir -p "$ROOT_MNT/boot/firmware" "$ROOT_MNT/etc"
touch "$ROOT_MNT/etc/fstab"
if ! grep -Fq "PARTUUID=${BOOT_PARTUUID} /boot/firmware" "$ROOT_MNT/etc/fstab"; then
  printf 'PARTUUID=%s  /boot/firmware  vfat  defaults  0  2\n' "$BOOT_PARTUUID" >> "$ROOT_MNT/etc/fstab"
fi
sync
cleanup
trap - EXIT
LOOP=""
[[ -s "$OUT" ]] || die "Image output was not created."
echo "Created: $OUT"
ls -lh "$OUT"
