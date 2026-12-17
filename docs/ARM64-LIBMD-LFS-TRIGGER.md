# GLITCH//CORE Raspberry Pi 4B — native ARM64 LFS libmd dependency

The ARM64 branch carries the same pinned libmd 1.3.0 source and architecture-detecting LFS builder. A real package build must run on ubuntu-24.04-arm and inside the AArch64 LFS chroot; no x86_64 executable or library is copied into the Pi rootfs.

Source: config/lfs-extra-sources.lock (upstream source, SHA-256 verified).

## Starting checkpoint

Dispatch .github/workflows/arm64-pi4-extra-libmd.yml using the run ID of a successful workflow named "Build GLITCH//CORE Raspberry Pi 4B ARM64 LFS Chapter 7 on native ARM64". It must contain artifact glitch-core-lfs-toolchain-chapter7-arm64.

The workflow uploads glitch-core-lfs-extra-libmd-arm64 only after the AArch64 build, make check, native consumer link/run test and checkpoint verification succeed.

This artifact is an LFS rootfs checkpoint, not a bootable Raspberry Pi image or completed distribution.
