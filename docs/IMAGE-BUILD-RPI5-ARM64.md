# GLITCH//CORE — Raspberry Pi 5 ARM64 image builder

The Pi 5 image builder is `scripts/image/build-rpi5-arm64-image.sh`.
It creates a two-partition SD-card image from an already complete ARM64 LFS
rootfs, matching kernel modules, and Raspberry Pi 5 boot files.

## Boot contract

- Board: Raspberry Pi 5 / BCM2712.
- Device Tree: `bcm2712-rpi-5-b.dtb`.
- Initial kernel: `kernel_2712.img`, explicitly selected in `config.txt`.
- Kernel page-size target: 4 KiB, matching the initial compatibility target
  for the existing AArch64 LFS userspace.
- Boot firmware: held in the Pi 5 EEPROM. Do not copy Pi 4
  `start4.elf` or `fixup4.dat` into the Pi 5 boot partition.
- A non-empty `config.txt` is mandatory.

The Pi 5 optimised `kernel_2712.img` uses the BCM2712 kernel configuration
and a 16 KiB page-size path. It is intentionally not selected by this first
image builder until the LFS userspace has passed a 16 KiB page-size audit.
The generic 64-bit `kernel_2712.img` is supported on BCM2712 and provides the
conservative first-hardware-test path.

## Required inputs

Set these environment variables before running the builder:

- `ROOTFS`: complete target rootfs containing systemd, native AArch64 APT
  and dpkg, LXQt session, ALSA utilities and Mesa EGL.
- `BOOT_FILES_DIR`: directory containing `kernel_2712.img`,
  `bcm2712-rpi-5-b.dtb`, and the matching `overlays/` directory.
- `KERNEL_MODULES_DIR`: modules installed by the exact kernel build used
  for `kernel_2712.img`.
- Optional: `OUT`, `IMAGE_SIZE_MIB`, and `WORK`.

Run as root on a Linux build host with sfdisk, losetup, mkfs.vfat, mkfs.ext4,
rsync, readelf and standard mount tools installed.

Example:

```bash
sudo env \
  ROOTFS=/path/to/arm64-rootfs \
  BOOT_FILES_DIR=/path/to/pi5-boot-files \
  KERNEL_MODULES_DIR=/path/to/pi5-modules \
  bash scripts/image/build-rpi5-arm64-image.sh
```

The default image is console-first: it requires systemd, native APT/dpkg and a
matching Pi 5 kernel/boot tree, but does not require LXQt, ALSA or Mesa yet.
Set `REQUIRE_DESKTOP=1` only for a later desktop image after LXQt, ALSA and
Mesa are integrated. The builder uses partition UUIDs (PARTUUID) for root and
boot mounts. It does not download firmware or compile a kernel. A successful
image build still requires a physical Pi 5 boot and hardware test.

## Validation

Run:

```bash
bash scripts/lfs/validate-arm64-pi5-target.sh
bash scripts/lfs/test-arm64-pi5-target.sh
bash scripts/image/test-rpi5-image-builder.sh
```
