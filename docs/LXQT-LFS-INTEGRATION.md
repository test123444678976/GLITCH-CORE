# GLITCH//CORE — LXQt integration for Raspberry Pi 4B

## Target
The ARM64 branch targets Raspberry Pi 4 Model B (BCM2711, Cortex-A72,
2 GiB RAM) and an independent LFS 13.1-systemd userspace. LXQt is the
desktop target for this branch. The package inventory is in
`config/lxqt-stack.txt`; the proposed dependency order is in
`config/lxqt-build-order.txt`.

These files are plans, not proof that Qt, X.Org, Mesa or LXQt has been built.

## Required order
1. Complete the AArch64 LFS toolchain and native target userspace.
2. Install and test native AArch64 dpkg and APT inside the target rootfs.
3. Build the Raspberry Pi kernel, firmware, Device Tree and boot partition.
4. Build the Pi-specific DRM/input stack and validate X.Org with startx.
5. Build Qt and then LXQt in dependency order.
6. Add a display manager only after the manual X/LXQt session works.

## Package management
The goal is to install LXQt manually through GLITCH//CORE's own APT
repository once APT/dpkg work in the target. Packages must be built for
AArch64 and the GLITCH//CORE filesystem/dependency model. Do not install
amd64 packages or use Debian as the base system.

## Memory discipline
The board has 2 GiB RAM. Keep the first desktop profile small:
- LXQt core, panel, session, terminal and PCManFM-Qt first.
- Defer heavyweight applications and optional background services.
- Measure idle memory, login peak and ordinary desktop use on the physical Pi.
- Keep software rendering available if VC4/V3D acceleration is not ready.

## Release gate
A successful manifest or package build is not a working desktop. The first
LXQt milestone passes only when the physical Pi boots the LFS rootfs,
starts the LXQt session, accepts keyboard/mouse input, displays HDMI output,
has working networking, and retains a recoverable SD-card image.
