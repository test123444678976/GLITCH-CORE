# GLITCH//CORE Raspberry Pi 4B ARM64 SD image builder

This script creates a **raw SD-card image** for Raspberry Pi 4 Model B. It does not create an x86 ISO and it deliberately refuses partial LFS/toolchain checkpoints.

## Required inputs

- `ROOTFS`: complete native AArch64 LFS rootfs with systemd, native APT/dpkg, LXQt, Mesa EGL and ALSA userspace.
- `KERNEL_MODULES_DIR`: module directory matching the supplied `kernel8.img` (for example the built kernel version directory).
- `BOOT_FILES_DIR`: Raspberry Pi 4 boot files: `kernel8.img`, `bcm2711-rpi-4-b.dtb`, `start4.elf`, `fixup4.dat`, and the `overlays/` directory.
- Host tools: `sfdisk`, `losetup`, `mkfs.vfat`, `mkfs.ext4`, `mount`, `mountpoint`, `rsync`, `readelf`, `udevadm`.

Run on a Linux host as root:

```bash
sudo env ROOTFS="$PWD/work-lfs-arm64/final-rootfs" \
  BOOT_FILES_DIR="$PWD/raspberry-pi-boot-files" \
  OUT="$PWD/dist/GLITCH-CORE-RPi4-arm64.img" \
  bash scripts/image/build-rpi4-arm64-image.sh
```

The result has a FAT32 firmware partition and an ext4 LFS root partition. The matching kernel modules are copied into `/lib/modules`. The rootfs must include systemd, APT/dpkg, LXQt, Mesa EGL and ALSA userspace. The boot configuration selects 64-bit mode and the Pi 4 kernel; the rootfs is preserved with numeric ownership, ACLs, xattrs and symlinks. Existing `/etc/fstab` entries are retained and the firmware mount is added only if missing.

After creation, write the image to a spare SD card using Raspberry Pi Imager or another trusted imaging utility. **Writing an image erases the selected card.** Do not use the card containing your only copy of important data.

**Current limitation:** the ARM64 Chapter 8 and dpkg/APT jobs currently produce intermediate package-manager rootfs checkpoints, not the complete systemd + LXQt rootfs or a verified Pi kernel/firmware bundle. The image builder will reject those partial inputs. A successful script-validation workflow is not proof of a bootable Pi image.
