# GLITCH//CORE Raspberry Pi 4B — LFS Chapter 8.3–8.8 native ARM64 base

This workflow continues from a verified native ARM64 Chapter 7 rootfs checkpoint and builds the first final-system Chapter 8 foundation on a native AArch64 runner.

Build order:
1. Man-pages 6.18
2. IANA-etc 20260805
3. Glibc 2.44 (final Chapter 8 runtime)
4. libmd 1.3.0 (built only after final Glibc, required by dpkg)
5. Zlib 1.3.2
6. Bzip2 1.0.8
7. Xz 5.8.3

All package builders run inside the target LFS chroot except IANA-etc, which installs verified architecture-independent data files. The target rootfs is checked for its AArch64 loader, native library outputs, package markers and native GCC triplet before the checkpoint is packaged.

The input Chapter 7 run is selected automatically from the latest successful ARM64 workflow unless a specific run ID is supplied manually. Its branch, workflow name, result and artifact are verified before download.

The uploaded artifact is `glitch-core-lfs-chapter8-base-arm64`. It is a rootfs checkpoint for further package-manager work, not yet a bootable Pi image or complete distribution.
