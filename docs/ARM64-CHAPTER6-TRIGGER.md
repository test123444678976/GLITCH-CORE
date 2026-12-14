# GLITCH//CORE Raspberry Pi 4B — LFS Chapter 6 build trigger

This file starts the ARM64 Chapter 6 workflow on `feature/arm64-raspberry-pi-4b`.

Verified prerequisite checkpoint:
- Complete AArch64 Chapter 5 cross-toolchain (Binutils + GCC Pass 1, Linux API headers, Glibc 2.44 and Libstdc++): Actions run `48813750725`, artifact `glitch-core-arm64-chapter5-cross-toolchain`.

The Chapter 6 workflow restores both artifacts into an isolated AArch64 LFS sysroot, downloads and verifies only the pinned Chapter 6 source archives, then builds the temporary target tools plus Binutils Pass 2 and GCC Pass 2 for `aarch64-lfs-linux-gnu`.

The target CPU flags are ARMv8-A / Cortex-A72. This checkpoint is not a bootable Raspberry Pi image; Chapter 7, target Glibc, kernel, firmware, rootfs, LXQt, Mesa and Pi boot validation remain separate milestones.

No files on `main` are changed by this workflow.

Implementation note: the Chapter 6 builder is architecture-isolated under `tools-aarch64`; it rejects x86_64 target triplets and deliberately omits the x86-only GCC `i386/t-linux64` patch.

Regression follow-up: Chapter 6 now uses consistently ARM64-prefixed Pass 2 completion markers and verifies that the installed Bash and GCC binaries are AArch64 ELF files. The regression test checks for the ELF inspection command without treating a regular-expression pattern as literal text.


Current handoff: the workflow uses Chapter 5 run `48813750725` by default for both push-triggered and manually dispatched runs. It verifies the source run's completion, success, branch and exact workflow name before restoring the artifact. The push to this trigger document starts Chapter 6 automatically.


Retry trigger after Chapter 6 regression-test contract update (2026-12-14): rerun the Chapter 6 workflow against the same successful prerequisite checkpoint `48813750725`.
