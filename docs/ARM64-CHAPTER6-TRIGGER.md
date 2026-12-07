# GLITCH//CORE Raspberry Pi 4B — LFS Chapter 6 build trigger

This file starts the ARM64 Chapter 6 workflow on `feature/arm64-raspberry-pi-4b`.

Verified prerequisite checkpoints:
- AArch64 Binutils + GCC Pass 1: Actions run `47797212959`, artifact `glitch-core-arm64-toolchain-pass1`.
- Linux 7.1.8 AArch64 API headers: Actions run `47797212965`, artifact `glitch-core-arm64-linux-api-headers`.

The Chapter 6 workflow restores both artifacts into an isolated AArch64 LFS sysroot, downloads and verifies only the pinned Chapter 6 source archives, then builds the temporary target tools plus Binutils Pass 2 and GCC Pass 2 for `aarch64-lfs-linux-gnu`.

The target CPU flags are ARMv8-A / Cortex-A72. This checkpoint is not a bootable Raspberry Pi image; Chapter 7, target Glibc, kernel, firmware, rootfs, LXQt, Mesa and Pi boot validation remain separate milestones.

No files on `main` are changed by this workflow.

Implementation note: the Chapter 6 builder is architecture-isolated under `tools-aarch64`; it rejects x86_64 target triplets and deliberately omits the x86-only GCC `i386/t-linux64` patch.

Regression follow-up: Chapter 6 now uses consistently ARM64-prefixed Pass 2 completion markers and verifies that the installed Bash and GCC binaries are AArch64 ELF files. The regression test checks for the ELF inspection command without treating a regular-expression pattern as literal text.
