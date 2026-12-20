# GLITCH//CORE — initial desktop, audio and installer release gates

This plan is shared by the x86_64/MATE and ARM64/Raspberry Pi 4B/LXQt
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
alone. On the 2 GiB Pi, measure service memory before enabling optional audio
features.

## Graphical desktop

- x86_64: complete the native LFS base and package manager, then build the
  pinned Xorg/Mesa dependency closure, test `startx`, then install MATE.
- ARM64: complete Chapter 8 and native dpkg/APT, boot a console on the Pi,
  validate the BCM2711 display/input/DRM path, then build Qt and LXQt.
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

 
## CI progress snapshot — 20 December 2026, 20:22 UTC

- Successful x86_64 integration/staging workflow: [run #50674981253](https://github.com/test123444678976/GLITCH-CORE/actions/runs/50674981253).
- Native host-side dpkg 1.23.11 and APT 3.0.4 compiled, smoke-tested, audited and uploaded as `glitch-core-native-dpkg-apt-x86_64`. This remains a staging artifact; it is not proof of installation inside the LFS rootfs.
- Pinned `libdrm`, `xorgproto` and `xtrans` builds completed, and the combined bootstrap component bundle was uploaded.
- MATE, graphics manifests, SDK, package-manager and shell validation all passed in that run.
- Native x86_64 LFS dpkg installation is being retried from the verified libmd checkpoint in [run #50675016381](https://github.com/test123444678976/GLITCH-CORE/actions/runs/50675016381). At this snapshot, checkpoint restoration is still in progress; Berkeley DB, dpkg installation and the new final checkpoint are not yet confirmed.
- The main branch was not changed by this work.


## Native x86_64 dpkg pipeline update — 20 December 2026, 20:25 UTC

Run [#50675016381](https://github.com/test123444678976/GLITCH-CORE/actions/runs/50675016381) successfully restored and verified the native libmd LFS checkpoint. Native in-rootfs builds and checks for Ninja 1.13.2, Pkgconf 3.0.5 and xxHash 0.8.4 completed. CMake 4.5.1 is currently building; Berkeley DB 5.3.28 and dpkg 1.23.11 remain queued behind it. The dpkg artifact is not yet published.
