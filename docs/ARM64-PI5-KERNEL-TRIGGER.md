# GLITCH//CORE Raspberry Pi 5 kernel build

Workflow: `.github/workflows/arm64-pi5-kernel.yml`.

The workflow builds the Raspberry Pi downstream kernel from pinned commit
`ba32401d1a428be5a16e4900d03ec8334f8e5a42`, using
`bcm2712_defconfig` plus `config/kernel-arm64-pi5.fragment`.

The BCM2712 upstream defconfig defaults to 16 KiB pages. The GLITCH//CORE
fragment deliberately selects 4 KiB pages for the first LFS userspace
compatibility target, and CI verifies the final kernel `.config` after
`olddefconfig`. The output is named `kernel_2712.img`, contains the Pi 5
Device Tree, and includes modules built from the same kernel source.

The initial artifact includes only the base Device Tree; optional overlays
are deferred until display/audio use-cases are validated. This is a kernel
artifact, not a complete bootable OS image. The SD image builder still needs a
complete AArch64 LFS rootfs containing systemd and native APT/dpkg.

Official references:
- https://www.raspberrypi.com/documentation/computers/config_txt.html
- https://www.raspberrypi.com/documentation/computers/linux_kernel.html

Kernel workflow definition is now present; this commit triggers the pinned BCM2712 kernel build.

Kernel workflow now stores its source checkout under the workspace so the runner path is valid at job scope.

Kernel config follow-up: VC4 and V3D remain loadable modules (`=m`) as in the Raspberry Pi BCM2712 defconfig; the kernel workflow now checks these exact module settings.

The kernel fragment now explicitly enables the Pi 5 microSD/SDHCI path, ext4/MBR root partition support, and the RP1 MACB Ethernet driver. These are checked after `olddefconfig` so the first boot can mount the root filesystem without an initramfs.

Kernel workflow staging fix: create the workspace parent directory and output directory before cloning the pinned source or writing build provenance.


<!-- CI retrigger 2026-12-26: execute the active x86_64 / Raspberry Pi 5 build pipeline after current fixes -->
