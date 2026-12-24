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

## First manual-session configuration

After the AArch64 target rootfs contains the native LXQt session, X.Org,
xinit and D-Bus, run:

```bash
sudo bash scripts/lfs/install-lxqt-config.sh /absolute/path/to/arm64-rootfs
```

The installer preflights every required executable and the D-Bus unit before
changing the target. It creates `/etc/skel/.xinitrc` and `/root/.xinitrc`
only when absent, preserving existing user configuration. It enables D-Bus
and enables NetworkManager only when its service is present. It deliberately
does not install or enable SDDM/LightDM and does not change the default
systemd target.

After booting the target and logging in on a local console, run `startx`.
This is a configuration helper only: it does not compile or install Qt,
LXQt, X.Org, Mesa, firmware or kernel components. Physical HDMI, input,
network and graphics tests remain required.

Regression test (run as root):

```bash
sudo bash scripts/lfs/test-lxqt-config.sh
```

## Package management
The goal is to install LXQt manually through GLITCH//CORE's own APT
repository once APT/dpkg work in the target. Packages must be built for
AArch64 and the GLITCH//CORE filesystem/dependency model. Do not install
amd64 packages or use Debian as the base system.

## Raspberry Pi Mesa build helper

The ARM64 branch now includes
`scripts/lfs/build-mesa-target-arm64-pi4.sh`. It is a native-AArch64
chroot builder for the pinned Mesa source, selecting VC4/V3D/KMSRO plus
the software rasterizer fallback. It requires the target rootfs to already
contain GCC, Meson, Ninja, Python, pkg-config, libdrm development files and
ldconfig, and verifies that the target compiler reports an AArch64 triplet.

Example after those prerequisites and a checksum-verified source archive
are available:

```bash
sudo JOBS=2 bash scripts/lfs/build-mesa-target-arm64-pi4.sh \
  /absolute/path/to/arm64-rootfs \
  /absolute/path/to/verified-graphics-sources
```

The builder's regression test checks architecture and safety gates but does
not compile Mesa. A successful build still does not prove that the physical
Pi loads VC4/V3D or that hardware acceleration works; that requires testing
on the Raspberry Pi 4B itself.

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
