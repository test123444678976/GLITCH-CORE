# GLITCH//CORE — Raspberry Pi 5 ARM64 development branch

This branch is the active **GLITCH//CORE ARM64 hardware target for Raspberry Pi 5 (4 GiB RAM)**. It was created from the previous Pi 4B ARM64 development branch so that the original work remains available without being overwritten.

## System identity

- Independent Linux From Scratch 13.1-systemd userspace.
- AArch64 LP64 target: `aarch64-lfs-linux-gnu`.
- Native package management: APT 3.0.4 + dpkg built for ARM64.
- Desktop goal: LXQt.
- Display stack goal: X.Org + Mesa with Pi 5 BCM2712/RP1 support.
- This is not a Debian-based distribution. Debian source archives may be used as upstream source inputs, but Debian/Ubuntu binary packages are not the base.

## Hardware target and boot strategy

- Board: Raspberry Pi 5, 4 GiB RAM.
- SoC/CPU: BCM2712 / Cortex-A76.
- Device Tree: `bcm2712-rpi-5-b.dtb`.
- Initial kernel image: `kernel_2712.img`, explicitly selected in `config.txt`.
- Initial kernel page-size target: 4 KiB, avoiding an unverified 16 KiB userspace assumption.
- Boot firmware: held in the Pi 5 EEPROM. Pi 4 `start4.elf` and `fixup4.dat` files must not be copied to the Pi 5 boot partition.
- A non-empty `config.txt` is required.

The kernel starts from Raspberry Pi's `bcm2712_defconfig`, with `config/kernel-arm64-pi5.fragment` overriding the default page-size selection to 4 KiB for the initial LFS userspace compatibility target. The build must verify the final `.config` before packaging `kernel_2712.img`.

## Verified package-manager progress — 24 December 2026

The native ARM64 APT workflow completed successfully on the Pi 5 development branch in GitHub Actions:

- Native ARM64 dpkg checkpoint restored and verified.
- A temporary native `.deb` was installed, queried, removed and purged inside the LFS chroot.
- OpenSSL 3.5.10 and LZ4 1.11.1 were built and installed natively.
- APT 3.0.4 was built and installed inside the native ARM64 LFS chroot.
- APT CLI and security-safe repository defaults were checked.
- The resulting native ARM64 APT CLI checkpoint was uploaded.

Pi 5 branch run: [#51773209053](https://github.com/test123444678976/GLITCH-CORE/actions/runs/51773209053). The resulting artifact `glitch-core-lfs-chapter8-apt-cli-arm64` is available for the Pi 5 audio and image workflows. The original generic ARM64 bootstrap run is [#51575152696](https://github.com/test123444678976/GLITCH-CORE/actions/runs/51575152696).

This is a major package-manager milestone, not a complete bootable target rootfs. The checkpoint currently contains native APT/dpkg but does **not** contain the systemd executable or `/sbin/init`; the first SD-image workflow correctly refused to package it as a bootable system (run [#51994935275](https://github.com/test123444678976/GLITCH-CORE/actions/runs/51994935275)). Signed repository metadata, `apt update`, installation/upgrading from a live GLITCH//CORE repository, and the complete LFS Chapter 8 base are also still open. Keep repositories disabled until the project signing key and signed Release metadata are ready.

## Audio progress

The 24 December ARM64 audio workflow restored the successful APT checkpoint but failed while building Ncurses 6.6. ALSA stages were therefore skipped. Audio is not yet a completed target feature; inspect and fix the Ncurses build before retrying ALSA.

Run: [#51578124768](https://github.com/test123444678976/GLITCH-CORE/actions/runs/51578124768).

## ARM64 LFS bootstrap and Pi 5 development

The first native AArch64 LFS Chapter 7 and package-manager checkpoints were
produced by the legacy ARM64 bootstrap pipeline. Its verified APT/dpkg
checkpoint is reusable as generic AArch64 userspace input; it is not Pi 4
firmware or a Pi 4 kernel.

Pi 4 board manifests, kernel fragments, image builders, and legacy workflow
definitions have been moved to `trash-can/legacy-pi4/` on this branch. The
original Pi 4 development branch remains unchanged. Active Pi 5 board support
lives in the Pi 5 manifest, BCM2712 kernel fragment, Pi 5 image builder, and
Pi 5-specific Actions workflows.

The generic LFS helpers retained for ARM64 include
`scripts/lfs/prepare-arm64-chroot-rootfs.sh`,
`scripts/lfs/build-arm64-toolchain-chapter5.sh`,
`scripts/lfs/build-arm64-toolchain-chapter6.sh`,
`scripts/lfs/build-arm64-toolchain-chapter7.sh`, and
`scripts/lfs/package-arm64-chroot-checkpoint.sh`.

## Raspberry Pi 5 image builder

- Target manifest: `config/arm64-raspberry-pi-5.txt`.
- Kernel fragment: `config/kernel-arm64-pi5.fragment` (BCM2712 defconfig, 4 KiB initial userspace page-size target).
- Target validator: `scripts/lfs/validate-arm64-pi5-target.sh`.
- Manifest regression test: `scripts/lfs/test-arm64-pi5-target.sh`.
- Image builder: `scripts/image/build-rpi5-arm64-image.sh`.
- Image-builder test: `scripts/image/test-rpi5-image-builder.sh`.
- Build and boot requirements: `docs/IMAGE-BUILD-RPI5-ARM64.md`.
- CI validation: `.github/workflows/arm64-pi5-validation.yml`.
- Pinned kernel build: `.github/workflows/arm64-pi5-kernel.yml`.
- End-to-end console SD image assembly: `.github/workflows/arm64-pi5-image.yml` (artifact: `glitch-core-rpi5-sd-image-console-arm64`).
- Physical boot checklist: `docs/RPI5-FIRST-BOOT-CHECKLIST.md`.

The image builder intentionally refuses incomplete base inputs. Its default is a console-first image requiring systemd, native APT/dpkg and matching Pi 5 kernel, Device Tree, overlays and kernel modules. LXQt, ALSA and Mesa are optional until `REQUIRE_DESKTOP=1` is selected for a later graphical image. The builder uses PARTUUID mounts and does not turn a partial toolchain checkpoint into a bootable system.

## APT, dpkg and LXQt

The source pins are in `config/package-manager-sources.lock`. The APT 3.0.4 and dpkg ARM64 build path has passed the native CI installation checkpoint described above. Signed repository verification and full package lifecycle tests against a signed repository remain release gates.

LXQt inventories and build order are in `config/lxqt-stack.txt` and `config/lxqt-build-order.txt`. These are planning manifests, not proof that the desktop is installed. Build the Qt/X.Org/Mesa dependency closure only after the base system and package manager are stable.

## Release gates still open

1. Complete the missing LFS Chapter 8 base, including systemd and `/sbin/init`, on the Pi 5 target rootfs.
2. Reproduce the successful native ARM64 APT checkpoint and keep the signed repository disabled until Release metadata is ready.
3. Complete ALSA userspace and validate audio on the physical Pi 5; a duplicate trailing `CHROOT` command in the ALSA builder has been fixed and the retry is running.
4. Build and validate the Pi 5 kernel, modules, Device Tree and boot configuration. The pinned BCM2712 kernel workflow uses Raspberry Pi Linux commit `ba32401d1a428be5a16e4900d03ec8334f8e5a42`.
5. Assemble a console-first SD image only after the rootfs contains systemd, `/sbin/init`, APT/dpkg and matching Pi 5 kernel artifacts.
6. Validate USB, Ethernet, Wi-Fi, Bluetooth, HDMI/display and RP1 paths on hardware.
7. Complete signed repository metadata and APT update/install/upgrade/remove tests.
8. Integrate X.Org/Mesa and LXQt, then test a graphical session.
9. Add Calamares only after the live/install environment, partitioning and recovery paths are independently tested.

## Archive policy

Pi 4-specific material remains available in the inherited history and legacy branch. Files specific to x86_64/MATE remain under `trash-can/` on this ARM64 branch rather than being deleted. The x86_64 branch remains the place for active MATE development. The repository `main` branch is not modified by this work.

## 26 December 2026 — current Pi 5 LFS coverage and CI status

The native ARM64 APT 3.0.4 checkpoint verification passed in Actions run
[#51994838592](https://github.com/test123444678976/GLITCH-CORE/actions/runs/51994838592),
and the BCM2712 kernel, modules and Device Trees passed in run
[#51994621852](https://github.com/test123444678976/GLITCH-CORE/actions/runs/51994621852).
The 80-package Chapter 8 inventory currently has explicit per-package build
scripts for 14 entries on this branch. The other package builders, including
the dependencies required before systemd, remain outstanding. The existing
APT artifact is not a complete bootable rootfs.

The ALSA/Ncurses pipeline regression tests were repaired after CI identified
an unset packager variable, duplicated test content and a checksum-manifest
formatting error. A fresh native Pi 5 ARM64 audio workflow is queued:
[Actions run #52002227605](https://github.com/test123444678976/GLITCH-CORE/actions/runs/52002227605).

The console SD-image workflow correctly refuses to package the current
checkpoint because systemd and /sbin/init are absent. Do not treat the
failed image attempt as an image artifact:
[Actions run #51994935275](https://github.com/test123444678976/GLITCH-CORE/actions/runs/51994935275).
