# GLITCH//CORE Raspberry Pi 4B — native ARM64 dpkg installation

This workflow consumes a successful Chapter 8 base checkpoint containing final Glibc, native libmd, Zlib, Bzip2 and Xz. It then builds dpkg 1.23.11 inside the AArch64 LFS chroot on a native ARM64 runner.

The workflow verifies the source SHA-256 from `config/package-manager-sources.lock`, runs preflight fixtures for amd64 and arm64, checks the target rootfs prerequisites, initializes `/var/lib/dpkg`, and verifies that `dpkg --print-architecture` reports `arm64`.

The artifact `glitch-core-lfs-chapter8-dpkg-arm64` is published only after the native dpkg binaries, database and provenance are verified. This is not yet a full APT integration or a bootable Raspberry Pi image.


## Native xxHash dependency added — 18 December 2026

The dpkg rootfs workflow now also installs xxHash 0.8.4 natively inside the target LFS chroot, after Ninja/Pkgconf and before dpkg. It verifies the pinned SHA-256, builds the target library and `xxhsum`, links and runs a native C consumer, and requires the completion marker in the final dpkg checkpoint. This prepares another mandatory APT 3.0.4 dependency; it does not mean APT itself is installed yet.
