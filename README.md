# GLITCH//CORE — Raspberry Pi 4B ARM64 development branch

This branch is dedicated to **GLITCH//CORE ARM64 for Raspberry Pi 4 Model B**.
The board target is BCM2711 / Cortex-A72 with 2 GiB RAM.

## System identity

- Independent Linux From Scratch 13.1-systemd userspace.
- AArch64 LP64 target: `aarch64-lfs-linux-gnu`.
- Native package management goal: APT + dpkg built for ARM64.
- Desktop goal: LXQt, selected for the Pi's 2 GiB memory budget.
- Display stack goal: X.Org + Mesa with Raspberry Pi VC4/V3D support.
- This is not a Debian-based distribution. Debian source archives may be used
  as upstream source inputs, but Debian/Ubuntu binary packages are not the base.

## Priority and hardware milestone

ARM64 is the primary GLITCH//CORE development priority through 1 January 2027.
The Raspberry Pi 4B is expected on 25 December 2026. Before that date the
priority is to advance the native AArch64 toolchain, LFS temporary tools,
rootfs preparation, and native APT/dpkg readiness. The first hardware target
is a reliable systemd console boot; LXQt can be installed manually later
once APT/dpkg work inside the target rootfs.

## Native Chapter 8 and package-manager progress

The native ARM64 Chapter 8 base, including final Glibc 2.44, libmd, Zlib, Bzip2 and Xz, completed successfully and published the rootfs checkpoint used by the dpkg build. Native ARM64 dpkg prerequisites Ninja/Pkgconf and xxHash have passed in the current run. CMake 4.5.1 is being rebuilt with its bundled OpenSSL dependency disabled; Berkeley DB and dpkg follow. **dpkg and APT are not yet installed in the ARM64 target rootfs.** The next APT workflow includes a real temporary .deb install/query/remove/purge smoke test before compiling APT 3.0.4.

## Native APT target integration milestone

The native target-side APT 3.0.4 builder is implemented in
`scripts/lfs/build-lfs-apt.sh`, with fixture/source preflight tests in
`scripts/lfs/test-lfs-apt.sh`. Native OpenSSL 3.5.10 and LZ4 1.11.1 build
recipes are available for AArch64. The ARM64 workflow will restore a successful
native dpkg checkpoint and compile these dependencies and APT inside the LFS
chroot. **APT is not yet installed or usable in the target until that workflow
succeeds.** The initial milestone is CLI validation with an empty source list;
signed repository verification and package install/upgrade tests remain
separate release gates.

## ARM64 build pipeline

- `.github/workflows/arm64-pi4-chapter5.yml` — AArch64 cross-toolchain,
  including Glibc and Libstdc++.
- `.github/workflows/arm64-pi4-chapter6.yml` — Chapter 6 temporary AArch64
  tools.
- `.github/workflows/arm64-pi4-chapter7.yml` — native AArch64 Chapter 7
  temporary tools and chroot checkpoint.
- `.github/workflows/arm64-pi4-validation.yml` and
  `.github/workflows/arm64-pi4-chapter7-validation.yml` — regression tests.
- `scripts/lfs/prepare-arm64-chroot-rootfs.sh` — prepares the ARM64 chroot.
- `scripts/lfs/build-arm64-toolchain-chapter5.sh`,
  `build-arm64-toolchain-chapter6.sh`, and
  `build-arm64-toolchain-chapter7.sh` — target-specific LFS builders.

A passing validation workflow proves only that its checks pass. It does not
mean a complete ARM64 rootfs, bootable SD image, or graphical desktop exists.

## APT and dpkg

The source pins are in `config/package-manager-sources.lock`. The build
scripts `scripts/lfs/build-apt.sh` and `build-dpkg.sh` now accept native
Linux x86_64 or AArch64 build hosts and record the resulting package
architecture. On an ARM64 runner they stage ARM64 executables; on an x86_64
runner they stage amd64 executables.

These scripts currently create isolated DESTDIR staging trees. That is not
the same as installing and testing APT/dpkg inside the ARM64 LFS rootfs.
The ARM64 target is configured as `arm64` in `config/package-manager.txt`
and `config/apt/apt.conf`. Do not advertise APT as usable until native
ARM64 dpkg and APT have been installed in the target and package operations
have passed there.

## LXQt

- Target inventory: `config/lxqt-stack.txt`
- Proposed build order: `config/lxqt-build-order.txt`
- Integration and release gates: `docs/LXQT-LFS-INTEGRATION.md`

These are planning manifests, not completed package builds. Build the
graphics stack and Qt dependencies only after the target base and package
manager are ready. Keep the first session minimal and measure memory on the
physical 2 GiB board.

## Raspberry Pi boot requirements

The target configuration is in `config/arm64-raspberry-pi-4b.txt`.
The Pi 4 uses its on-board EEPROM bootloader, a FAT32 boot partition, a
matching kernel image and BCM2711 Device Tree, and an ext4 root partition.
Firmware, kernel, overlays, Wi-Fi firmware and boot configuration must be
validated against the selected Raspberry Pi firmware/kernel revisions.

## Archive policy

Files that are specific to the x86_64/MATE delivery track have been moved
under `trash-can/` on this branch rather than deleted. They remain available
for reference but are not part of the ARM64 build path. The x86_64 branch
remains the place for active MATE development. The repository `main`
branch is not modified by this ARM64 cleanup.
