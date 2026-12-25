# GLITCH//CORE — initial desktop, audio and installer release gates

This plan is shared by the x86_64/MATE and ARM64/Raspberry Pi 5/LXQt
development tracks. It does not mark unbuilt components as complete.

## Audio

The current manifests identify audio as a hardware requirement, but no
native LFS audio package build or physical playback/capture test is complete.

The staged plan is in `config/audio-stack.txt`:
1. Configure the kernel's hardware-specific sound drivers.
2. Build ALSA userspace and utilities first.
3. Validate playback and capture on the actual device.
4. Add PipeWire, WirePlumber and the PulseAudio compatibility service.
5. Validate desktop volume controls and session startup.

Do not infer HDMI, analog or Bluetooth audio support from package installation
alone. On the 4 GiB Raspberry Pi 5, measure service memory before enabling optional
audio features.

## Graphical desktop

- x86_64: complete the native LFS base and package manager, then build the
  pinned Xorg/Mesa dependency closure, test `startx`, then install MATE.
- ARM64: complete Chapter 8 and native dpkg/APT, boot a console on the Pi,
  validate the BCM2712/RP1 display/input/DRM path, then build Qt and LXQt.
- Keep the display manager after a working manual X session.

The existing MATE and LXQt inventories are planning manifests, not installed
desktop environments. The existing xorgproto, xtrans and libdrm CI outputs
are staging artifacts, not merged into either target rootfs.

## Installer

**Calamares is not implemented yet.** It is a later release milestone, not a
dependency of the LFS base or APT.

Before adding it, the project needs:
- A reproducible live/install environment and a tested boot path.
- A complete, pinned Qt/Python/CMake/Boost/KPMcore dependency closure.
- A partition/filesystem plan with explicit target-disk confirmation.
- Reliable fstab, initramfs, kernel/firmware and GRUB installation.
- A failure-safe install log, validation before reboot and a recovery path.
- End-to-end tests in a VM before any physical-device installation.

Until those gates pass, use a documented manual installation/recovery route
for development images. Do not label an image Calamares-installable before
the complete install path has been tested.

## Release blockers common to both architectures

1. Final LFS userspace and a reproducible rootfs checkpoint.
2. dpkg and APT installed and tested inside that target rootfs.
3. A native OpenPGP verifier, GLITCH//CORE repository key and signed Release
   metadata, followed by update/install/upgrade/remove tests.
4. Working display, input, network and audio on the actual target.
5. A tested installer or documented manual deployment procedure.
6. Reproducible final image, checksum and rollback/recovery instructions.

 
## ARM64 Chapter 8 progress snapshot — 20 December 2026, 20:22 UTC

- The native ARM64 Chapter 7 checkpoint remains the verified input to Chapter 8.
- During the current Chapter 8 run [#50673389354](https://github.com/test123444678976/GLITCH-CORE/actions/runs/50673389354), the Chapter 7 rootfs passed runtime normalization. The actual AArch64 C++17 probe using `std::thread`, exception handling and `thread_local` passed before Glibc compilation.
- Chapter 8.3 Man-pages 6.18 and Chapter 8.4 IANA-etc 20260805 were installed into the working rootfs.
- The job is still inside the Chapter 8.5 Glibc 2.44 build/test step at this snapshot. No Glibc completion marker or Chapter 8 base artifact is confirmed yet.
- The ARM64 dpkg workflow must only start after a successful Chapter 8 base run has published `glitch-core-lfs-chapter8-base-arm64`. An earlier dispatch before that prerequisite existed failed at the checkpoint-selection step.
- Future ARM64 dpkg/APT checkpoint extraction uses `pigz`; archives retain the standard gzip-compatible `.tar.gz` format and numeric ownership.


## ARM64 Raspberry Pi 5 status snapshot — 25 December 2026

- The active hardware target is Raspberry Pi 5 (BCM2712, 4 GiB RAM), on branch
  `feature/arm64-raspberry-pi-5`.
- A Pi 5-specific target manifest, validator, image builder, static tests and
  CI workflow have been added. The image builder is not yet a tested physical
  boot image and refuses incomplete rootfs inputs.
- The initial kernel contract selects `kernel8.img` with a 4 KiB page-size
  target and the Pi 5 Device Tree. The Pi 5 EEPROM contains the boot firmware;
  Pi 4 `start4.elf`/`fixup4.dat` files are not used.
- Native ARM64 dpkg install/query/remove/purge smoke test and APT 3.0.4
  installation inside the LFS chroot passed in Actions run
  [#51575152696](https://github.com/test123444678976/GLITCH-CORE/actions/runs/51575152696).
  Signed repository metadata and live repository package lifecycle tests
  remain open.
- The 24 December audio workflow
  [#51578124768](https://github.com/test123444678976/GLITCH-CORE/actions/runs/51578124768)
  failed during Ncurses 6.6; ALSA build steps did not run.
- The Pi 5 CI workflow must pass before treating the new manifest and image
  builder as validated. Physical boot, networking, graphics and audio still
  require testing on the actual board.

## Pi 5 APT checkpoint — 25 December 2026

The Pi 5 development branch's native APT 3.0.4 workflow completed successfully:
[Actions run #51773209053](https://github.com/test123444678976/GLITCH-CORE/actions/runs/51773209053).
The native ARM64 dpkg lifecycle smoke test, OpenSSL 3.5.10, LZ4 1.11.1,
APT 3.0.4, CLI checks, safe repository defaults, and checkpoint packaging all
passed. Artifact: `glitch-core-lfs-chapter8-apt-cli-arm64`.

This verifies the native package-manager CLI checkpoint. It does not yet verify
a signed GLITCH//CORE repository, `apt update`, or full package operations
against published signed repository metadata. The Pi 5 audio workflow has now
been triggered from this checkpoint; the BCM2712 kernel and SD image remain
separate build and physical-hardware gates.
