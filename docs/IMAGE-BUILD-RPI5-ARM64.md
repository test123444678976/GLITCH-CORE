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

The kernel starts from Raspberry Pi's `bcm2712_defconfig`, which normally
selects 16 KiB pages. `config/kernel-arm64-pi5.fragment` overrides the page
size to 4 KiB for the initial LFS userspace compatibility target while keeping
the BCM2712/RP1 platform configuration. Before packaging, the kernel workflow
must verify `CONFIG_ARM64_4K_PAGES=y` and confirm
`CONFIG_ARM64_16K_PAGES` is unset. The resulting kernel is named
`kernel_2712.img`, so the Pi 5 firmware selects the BCM2712-specific image.

## Required inputs

Set these environment variables before running the builder:

- `ROOTFS`: complete target rootfs containing systemd and native AArch64 APT
  and dpkg. The default console-first image does not require LXQt, ALSA or Mesa EGL.
  Set `REQUIRE_DESKTOP=1` only after those desktop/audio components are installed.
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


<!-- CI retrigger 2026-12-26: validate and assemble the console-first Raspberry Pi 5 SD image from current successful checkpoints -->


<!-- CI retrigger 2026-12-26: retry SD image assembly after excluding build-only rootfs tool/source directories -->
