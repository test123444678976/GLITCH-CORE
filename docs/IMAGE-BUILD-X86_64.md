# GLITCH//CORE x86_64 LFS ISO builder

This builder creates a **live/test ISO from a completed native x86_64 LFS rootfs**. It does not turn the old BusyBox rescue prototype or a Chapter 8 toolchain checkpoint into a desktop OS.

## Required inputs

- `ROOTFS`: final x86_64 rootfs with systemd at `/usr/lib/systemd/systemd` (or `/lib/systemd/systemd`), `/sbin/init`, `/usr/bin/apt-get`, and `/usr/bin/dpkg`, `/usr/bin/mate-session`, `/usr/bin/aplay`, and `/usr/lib/libGL.so.1` (Mesa/OpenGL runtime).
- `KERNEL_IMAGE`: built x86_64 `bzImage`.
- `KERNEL_CONFIG`: exact kernel `.config`, with loop, SCSI CD-ROM, ISO9660, SquashFS (XZ), devtmpfs and OverlayFS enabled.
- `BUSYBOX_STATIC`: statically linked BusyBox containing `sh`, `mount`, `switch_root` and `sleep`.

Host tools: `mksquashfs`, `grub-mkrescue`, `xorriso`, `cpio`, `gzip`, `readelf`, `file`.

Run as root to preserve LFS ownership:

```bash
sudo env ROOTFS="$PWD/work-lfs/final-rootfs" \
  KERNEL_IMAGE="$PWD/work/linux/arch/x86/boot/bzImage" \
  KERNEL_CONFIG="$PWD/work/linux/.config" \
  BUSYBOX_STATIC=/usr/bin/busybox \
  OUT="$PWD/dist/GLITCH-CORE-x86_64.iso" \
  bash scripts/image/build-x86_64-iso.sh
```

The ISO boots a small initramfs, mounts the ISO's SquashFS rootfs read-only, overlays writable tmpfs and switches to the LFS systemd root. It fails closed if the systemd/APT/dpkg/architecture/kernel prerequisites are missing.

**Current limitation:** existing APT/dpkg workflows create Chapter 8 package-manager checkpoints, not the complete systemd + MATE + Mesa + ALSA rootfs required above. The builder is ready for that final rootfs but cannot honestly produce a complete desktop ISO from those partial checkpoints.
