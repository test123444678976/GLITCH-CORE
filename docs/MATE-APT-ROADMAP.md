# GLITCH//CORE — LFS, MATE and APT roadmap

## Project direction

GLITCH//CORE is an independent x86_64 Linux distribution built from Linux
From Scratch (LFS) 13.1-systemd. Debian is not the base system. The BusyBox
ISO remains a separate rescue/bootstrap prototype while the LFS rootfs is
being built.

## Target desktop

- MATE as the primary desktop
- Marco, Caja and LightDM
- Xorg as the initial display server
- Mesa / DRM graphics stack
- NetworkManager and systemd

The logo, wallpaper and blue/purple/pink palette will be applied after the
graphical session is integrated and boots reliably.

## Graphics implementation status

- A first Mesa target-rootfs builder is now present at `scripts/lfs/build-mesa-target.sh`. It verifies the pinned Mesa source and performs the configure, compile and install from inside the LFS rootfs, rather than treating host-side staging as a target installation.
- Its initial x86_64 profile enables X11/Wayland, GLX/EGL/GBM, Gallium softpipe and virgl, while leaving LLVM and Vulkan disabled until their target dependencies are available. It requires Meson, Ninja, Python 3, pkg-config and libdrm development files already installed inside the LFS rootfs.
- The builder has safety/preflight regression tests wired into the MATE validation workflow. This is implementation scaffolding only: it has not yet run against a completed LFS rootfs, and it does not mean Mesa is installed or tested.
- MATE itself is still an inventory/configuration plan. The full MATE dependency set is not yet source-pinned and built inside the target rootfs. The next stages are target Xorg/Mesa validation, GTK dependencies, then MATE/Marco/Caja/LightDM builders and a real graphical boot test.

## Package management

APT and dpkg are being built from source as native GLITCH//CORE components.
Successful host-side staging does not count as installation in the LFS target
rootfs. They must still be installed and tested inside the same target rootfs
as the desktop.

The intended package source is a signed GLITCH//CORE repository. Compatibility
with arbitrary Debian packages is not promised: dependencies, filesystem
layout and maintainer scripts must match GLITCH//CORE.

## Verified CI snapshot — 25 November 2026, 12:45 UTC

- **Chapter 8.3 — Man-pages 6.18:** successful run
  [45586451667](https://github.com/test123444678976/GLITCH-CORE/actions/runs/45586451667).
  Installed inside the LFS chroot; artifact
  `glitch-core-lfs-chapter8-man-pages-x86_64` was published.
- **Chapter 8.4 — IANA-etc 20260805:** successful run
  [45596825403](https://github.com/test123444678976/GLITCH-CORE/actions/runs/45596825403).
  The Chapter 8.4 checkpoint artifact
  `glitch-core-lfs-chapter8-iana-etc-x86_64` was published (about 5.05 GB).
- **Chapter 8.5 — Glibc 2.44:** builder, preflight regression test and workflow
  were added on `feature/mate-desktop`. Workflow
  [45616626689](https://github.com/test123444678976/GLITCH-CORE/actions/runs/45616626689)
  has started; it restores the Chapter 8.4 checkpoint, validates source
  archives/patches and will run the critical Glibc test suite. No Glibc
  installation or Chapter 8.5 checkpoint is claimed until that run passes.
- **Chapter 8.6 — Zlib 1.3.2:** builder, regression tests and manual checkpoint workflow are prepared on `feature/mate-desktop`. It must wait for a successful Chapter 8.5 Glibc artifact; no Zlib target installation is claimed yet.
- **Chapter 8.7 — Bzip2 1.0.8:** LFS-recipe builder, source/patch checksum preflight, regression tests and a manual workflow consuming the Chapter 8.6 checkpoint have been added. The workflow has not been dispatched; no Bzip2 installation is claimed.
- **Chapter 8.8 — Xz 5.8.3:** LFS recipe-based builder, regression preflight, and manual checkpoint workflow are prepared. It is gated on a successful Chapter 8.7 Bzip2 checkpoint; it has not been built or installed yet. General CI validation passed in [45621352979](https://github.com/test123444678976/GLITCH-CORE/actions/runs/45621352979); this does not execute the LFS Xz build.
- **Chapter 8.9 — LZ4 1.10.0:** builder, regression preflight and manual checkpoint workflow are prepared. It follows the official LFS 13.1-systemd sequence and requires the Chapter 8.8 Xz checkpoint. It has not been built or installed yet. The regression test is now included in the general CI validation workflow.
- **Chapter 8.10 — Zstd 1.5.7:** builder, regression preflight and manual checkpoint workflow are prepared. It requires the Chapter 8.9 LZ4 checkpoint, runs the LFS `make check` suite, removes the static library, and performs a compression/decompression smoke test. It has not been built or installed yet.
- **CI regression coverage:** the general workflow now runs the Xz, LZ4 and Zstd preflight test scripts. Run [45623505236](https://github.com/test123444678976/GLITCH-CORE/actions/runs/45623505236) has passed MATE/configuration, native host-side APT/dpkg compilation, and xorgproto/xtrans/libdrm staging jobs; its artifact-collection job was still running at the last check. These outputs are not an LFS-installed desktop or package manager.
- **MATE configuration and integration checks:** passed, including
  [45616614484](https://github.com/test123444678976/GLITCH-CORE/actions/runs/45616614484).
  These are configuration and script checks, not a running desktop.
- **Graphics foundation staging:** xorgproto, xtrans and libdrm compiled and
  were published in
  [45596825370](https://github.com/test123444678976/GLITCH-CORE/actions/runs/45596825370).
  They remain host-side staging outputs, not installed in LFS.
- **APT/dpkg:** native source builds and artifact collection passed in
  [45596825370](https://github.com/test123444678976/GLITCH-CORE/actions/runs/45596825370)
  and [45597267054](https://github.com/test123444678976/GLITCH-CORE/actions/runs/45597267054).
  They are not yet installed in the LFS target rootfs.
- The Chapter 8 manifest validator checks package inventory/order only; it
  does not prove all 80 packages have been built.

## Milestones

1. Preserve the current BusyBox ISO as the rescue/bootstrap prototype.
2. Complete sequential LFS 13.1-systemd Chapter 8 package builds, restoring
   each verified checkpoint rather than rebuilding earlier stages.
3. Boot the completed LFS base in QEMU and validate kernel, systemd, storage,
   networking and essential services.
4. Build Xorg/Mesa/GTK dependencies against the LFS rootfs, then integrate
   MATE, Marco, Caja and LightDM.
5. Build and install dpkg and APT natively into that same LFS rootfs.
6. Create signed GLITCH//CORE repository metadata and test package
   installation, upgrade and removal.
7. Integrate the LFS rootfs and graphical session into a bootable ISO.
8. Test the ISO in QEMU and publish an experimental artifact with checksum
   and reproducible test instructions.

## Acceptance rule for the first graphical + APT test ISO

Do not announce a user-testable release until one downloadable ISO satisfies
all of these conditions:

- It boots the LFS-built system in QEMU, not only the BusyBox rescue image.
- A real MATE graphical session starts in the target rootfs.
- dpkg and APT are installed in that same target rootfs.
- APT refreshes the GLITCH//CORE repository index and installs a test package.
- The workflow publishes the ISO, SHA-256 checksum, run link and test steps.

Until then, report chapter checkpoints, host-side builds and configuration
validation as separate achievements. None is a complete graphical release.


## Verified CI status — 16 December 2026

This section supersedes the older November snapshot above.

### x86_64 — `feature/mate-desktop`

- LFS Chapter 5–7 toolchain: successful combined run [48569372335](https://github.com/test123444678976/GLITCH-CORE/actions/runs/48569372335), with Chapter 7 temporary-tools checkpoint.
- LFS Chapter 8.5 Glibc 2.44: successful run [47834150702](https://github.com/test123444678976/GLITCH-CORE/actions/runs/47834150702); artifact `glitch-core-lfs-chapter8-glibc-x86_64`.
- LFS Chapter 8.13 PCRE2 10.47: successful run [48807845971](https://github.com/test123444678976/GLITCH-CORE/actions/runs/48807845971); artifact `glitch-core-lfs-chapter8-pcre2-x86_64`.
- Chapter 8.14 M4 1.4.21: workflow [49851378506](https://github.com/test123444678976/GLITCH-CORE/actions/runs/49851378506) is in progress, restoring the verified PCRE2 checkpoint before building.
- Native x86_64 dpkg 1.23.11 and APT 3.0.4: source builds, staging audit, runtime smoke tests and artifact collection passed in [49850956180](https://github.com/test123444678976/GLITCH-CORE/actions/runs/49850956180). Artifact: `glitch-core-native-dpkg-apt-x86_64`.
- MATE, package-manager and graphics validation passed in [49851378362](https://github.com/test123444678976/GLITCH-CORE/actions/runs/49851378362).
- xorgproto, xtrans and libdrm are host-side staging outputs. Mesa has a target-rootfs builder and tests, but has not yet been installed in the LFS rootfs. MATE remains a configuration/integration plan, not an installed desktop.

### ARM64 — `feature/arm64-raspberry-pi-4b`

- Chapter 5 AArch64 cross-toolchain: successful run [48813750725](https://github.com/test123444678976/GLITCH-CORE/actions/runs/48813750725).
- Chapter 6 temporary AArch64 tools: successful run [49370688269](https://github.com/test123444678976/GLITCH-CORE/actions/runs/49370688269); artifact `glitch-core-lfs-toolchain-chapter6-arm64`.
- Chapter 7 native AArch64 build: first retry [49850704334](https://github.com/test123444678976/GLITCH-CORE/actions/runs/49850704334) exposed another known GCC runtime file, `libitm.a`, in `/usr/lib64`. The strict normalizer now explicitly permits only `libstdc++*`, `libsupc++*`, `libgcc_s*` and `libitm*`; retry [49851897582](https://github.com/test123444678976/GLITCH-CORE/actions/runs/49851897582) is in progress.
- Native AArch64 dpkg/APT source build: run [49851055549](https://github.com/test123444678976/GLITCH-CORE/actions/runs/49851055549) completed successfully. Artifact: `glitch-core-native-dpkg-apt-arm64`. This is a native ARM64 staging result; it is not yet installation into the ARM64 LFS rootfs.
- APT configuration now detects `amd64` or `arm64` from the target rootfs loader instead of hard-coding one architecture.

### Release boundary

Neither architecture is yet a finished bootable LFS desktop release. APT/dpkg must still be built/installed and tested inside each final target rootfs. MATE must be built and boot-tested on x86_64; LXQt must be built and boot-tested on the Raspberry Pi 4B ARM64 target. Do not equate host-side staging or green validation workflows with those release gates.

All development commits in this work remain on the two feature branches. The `main` branch has not been modified.
