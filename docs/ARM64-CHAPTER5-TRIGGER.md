# GLITCH//CORE Raspberry Pi 4B — LFS Chapter 5 ARM64 cross-toolchain

This document triggers the Chapter 5 cross-toolchain completion workflow on `feature/arm64-raspberry-pi-4b`.

Verified prerequisites:
- AArch64 Binutils + GCC Pass 1: Actions run `47797212959`, artifact `glitch-core-arm64-toolchain-pass1`.
- Linux 7.1.8 AArch64 API headers: Actions run `47797212965`, artifact `glitch-core-arm64-linux-api-headers`.

The workflow restores these separate checkpoints into an isolated AArch64 LFS sysroot, downloads the official LFS 13.1-systemd Glibc 2.44, GCC 16.2.0 source and the two pinned Glibc patches, verifies every file against the official LFS checksum manifest, then builds target Glibc and Libstdc++.

Target details:
- Triplet: `aarch64-lfs-linux-gnu`
- CPU tuning: ARMv8-A / Cortex-A72 (Raspberry Pi 4 Model B)
- Cross compiler prefix location: `/tools-aarch64` in the isolated ARM64 sysroot
- AArch64 dynamic loader: `/lib/ld-linux-aarch64.so.1`

The Chapter 5 artifact is `glitch-core-arm64-chapter5-cross-toolchain`. Chapter 6 must restore this completed artifact; it must not attempt to rebuild against Pass 1 and headers alone.

Cross-built ARM64 executables are inspected as AArch64 ELF files but are never executed on the x86_64 build runner. Their first execution belongs inside the target chroot in Chapter 7.

This checkpoint is not a bootable Raspberry Pi image. Chapter 6/7, final Glibc/systemd, kernel, firmware, rootfs, LXQt, Mesa and Pi boot validation remain separate milestones.

No files on `main` or the x86_64 `feature/mate-desktop` branch are changed by this workflow.

Regression-test update: the ARM64 Chapter 5 test now allows the builder to explicitly reject the x86_64 loader path while still forbidding creation of an x86_64 loader symlink. The official source downloads and checksum-verification step passed in the first workflow attempt; the build is being retried with the narrowed assertion.

Libstdc++ layout correction: the Chapter 5 log showed that GCC's libstdc++ sub-build still expanded its runtime path to `/usr/lib/../lib64`, even though the configure invocation supplied `--libdir=/usr/lib` and `--with-toolexeclibdir=/usr/lib`. The builder now runs a dedicated, tested normalization step immediately after the Libstdc++ installation (not after Glibc): it accepts only `libstdc++*` and `libsupc++*` outputs, moves them into `/usr/lib` without replacing existing files, repairs any GDB helper path, removes empty `/usr/lib64`, and fails closed on unexpected content. The previous failure was caused by invoking this normalizer before Libstdc++ had been installed; the regression test now checks the ordering. This keeps the merged-/usr ARM64 sysroot consistent with the AArch64 loader under `/usr/lib`.


Cross-GCC verification correction (11 December 2026): the final Chapter 5
verification now invokes the compiler from the isolated `$TOOLS/bin`
directory. The previous run completed Glibc and Libstdc++ installation and
normalization, then failed only because the final check searched PATH instead
of the checkpoint's compiler directory. A new run is required to verify the
corrected workflow and publish the checkpoint.
