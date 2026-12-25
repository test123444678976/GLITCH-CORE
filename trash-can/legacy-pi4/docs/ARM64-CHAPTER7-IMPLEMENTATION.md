# GLITCH//CORE Raspberry Pi 4B — Chapter 7 native AArch64 plan

The ARM64 Chapter 7 build is intentionally separate from the x86_64 recovery workflow.

## Target and execution model

- Hardware target: Raspberry Pi 4 Model B, BCM2711, Cortex-A72.
- LFS book: 13.1-systemd.
- Target triplet: `aarch64-lfs-linux-gnu`.
- Build runner: GitHub-hosted `ubuntu-24.04-arm` (native AArch64 Linux).
- The x86_64 runner may cross-build and inspect AArch64 ELF files in Chapters 5 and 6. It must not execute target binaries.
- Chapter 7 runs after restoring the Chapter 6 artifact on a native ARM64 runner. The chroot smoke test runs the AArch64 Bash and GCC natively.

## Added implementation

- `scripts/lfs/prepare-arm64-chroot-rootfs.sh`: ARM64-specific rootfs layout, AArch64 ELF guards, loader path checks and native chroot smoke test.
- `scripts/lfs/build-arm64-toolchain-chapter7.sh`: native AArch64 Chapter 7 build of the eight temporary packages.
- `scripts/lfs/test-arm64-toolchain-chapter7.sh`: native runner, rootfs, loader, architecture and source-manifest regression tests.
- `scripts/lfs/package-arm64-chroot-checkpoint.sh`: root-owned checkpoint archive preserving numeric ownership and modes, including the isolated `tools-aarch64` tree.
- `scripts/lfs/test-package-arm64-chroot-checkpoint.sh`: archive path, ownership, permissions and architecture-layout fixture tests.
- `.github/workflows/arm64-pi4-chapter7.yml`: native ARM64 workflow consuming the successful Chapter 6 artifact and uploading the Chapter 7 checkpoint.

## Chapter 7 package set

The workflow restores these official LFS 13.1-systemd sources from the Chapter 6 checkpoint, downloads the eight Chapter 7 archives via the official `wget-list`, and validates each archive against the official `md5sums` manifest:

`gettext-1.0`, `bison-3.8.2`, `perl-5.44.0`, `zlib-1.3.2`, `mpdecimal-4.0.1`, `Python-3.14.7`, `texinfo-7.3`, and `util-linux-2.42.2`.

## Release boundary

The Chapter 7 artifact is a native ARM64 temporary-tools checkpoint, not a finished OS, desktop, kernel or Raspberry Pi boot image. Later LFS chapters, systemd, kernel/firmware, rootfs integration, APT/dpkg installation, LXQt, Mesa and physical Pi boot testing remain separate release gates.

The x86_64 branch and `main` are not modified by the ARM64 Chapter 7 work.
