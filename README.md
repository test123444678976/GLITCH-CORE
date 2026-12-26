# GLITCH//CORE

Experimental independent x86_64 Linux distribution project.

## Current status (26 December 2026)

GLITCH//CORE is being developed as an independent Linux From Scratch (LFS)
13.1-systemd-based distribution. Debian is **not** the operating-system base.

The current bootable ISO is still a BusyBox rescue prototype. It is useful
for checking the kernel, GRUB and initramfs, but it is **not** the finished
desktop operating system. Native x86_64 APT 3.0.4 and dpkg have passed their
LFS target CLI and temporary package lifecycle checks; this does not yet make
the rescue ISO a complete LFS desktop image.

## Desktop target: MATE

The primary desktop target is **MATE**, replacing the earlier GNOME plan.
The intended stack includes:

- Xorg and Mesa graphics
- GTK 3, GLib, Cairo and Pango
- MATE session, panel, settings daemon and control center
- Marco window manager and Caja file manager
- LightDM with the GTK greeter
- D-Bus, systemd-logind, Polkit and NetworkManager
- GVFS, UDisks2, UPower, AccountsService and keyring/secret integration
- libinput and Xorg input support, with optional hardware-specific video drivers

The MATE and dedicated Xorg/Mesa graphics manifests, LightDM session files and guarded target-rootfs
configuration scripts are in this branch. The target installer enables
D-Bus and LightDM, and enables NetworkManager when its unit is present. They are configuration and
validation work only: **MATE has not yet been compiled into the target rootfs
or included in a bootable desktop ISO**.

After the complete desktop packages have been built and installed into a
target rootfs, inspect it with:

```bash
bash scripts/lfs/check-graphics-target.sh /absolute/path/to/target-rootfs
bash scripts/lfs/check-mate-target.sh /absolute/path/to/target-rootfs
bash scripts/lfs/install-mate-config.sh /absolute/path/to/target-rootfs
```

The installer refuses the host root filesystem and checks required desktop
components plus the Xorg/Mesa graphics files before changing the target. The
MATE target inspection also runs the graphics readiness gate.

## Package management: APT + dpkg target

The project targets native builds of **dpkg and APT** from upstream source,
compiled against the GLITCH//CORE LFS userspace. The intended package format
is .deb, with a GLITCH//CORE-owned signed repository and metadata.

This does **not** make GLITCH//CORE Debian-based. Debian/Ubuntu binary
packages and repositories must not be used as the system base or default
package source. See `config/package-manager.txt`.

Native APT 3.0.4 and dpkg have now both been installed inside the x86_64 LFS target rootfs by the successful 24 December workflow. The target CLI and security-safe repository defaults passed their CI checks. This is not yet a signed, network-backed package repository: signed Release metadata, OpenPGP verification, apt update, and full install/upgrade/remove tests against the GLITCH//CORE repository remain release gates.

## Native dpkg target integration milestone

Native dpkg 1.23.11 was compiled and installed inside the x86_64 LFS rootfs. The 24 December APT workflow restored the dpkg checkpoint and successfully exercised a temporary .deb install/query/remove/purge inside LFS before building OpenSSL, LZ4 and APT 3.0.4. The resulting APT CLI checkpoint was uploaded.

## Native APT target integration milestone

The native target-side APT 3.0.4 builder is implemented in
`scripts/lfs/build-lfs-apt.sh`, with fixture/source preflight tests in
`scripts/lfs/test-lfs-apt.sh`. Native OpenSSL 3.5.10 and LZ4 1.11.1 were
built and installed inside the LFS chroot. The 24 December workflow completed
successfully, verified the native APT CLI and safe defaults, and uploaded the
x86_64 APT checkpoint:
[run #51575146574](https://github.com/test123444678976/GLITCH-CORE/actions/runs/51575146574).
Signed repository verification and full package install/upgrade tests against
a signed GLITCH//CORE repository remain separate release gates.

## LFS milestones

- `scripts/build-lfs.sh` — downloads and verifies the official LFS 13.1-systemd source set.
- `scripts/lfs/check-host.sh` — read-only build-host preflight.
- `scripts/lfs/check-desktop-build-host.sh` — read-only preflight for the graphical build host (Meson, Ninja, CMake, GTK/MATE build tooling and available resources). The manual `build.yml` workflow installs these host tools and runs the check; this still does not compile the desktop.
- `scripts/lfs/build-toolchain-pass1.sh` — experimental Binutils/GCC cross-toolchain Pass 1.
- `scripts/lfs/verify-lfs-archive.sh` — verifies each LFS toolchain source archive against the official downloaded LFS checksum manifest immediately before extraction; rejects duplicate/missing entries and symlinked archives.
- `scripts/lfs/test-toolchain-pass1.sh` — regression tests for correct, incorrect, duplicate and missing checksums, symlink rejection and path traversal; included in the main CI validation job.
- `scripts/lfs/validate-mate-stack.sh` — validates the MATE target manifest.
- `config/graphics-stack.txt` — explicit Mesa, Xorg, protocol/library and input-stack inventory.
- `scripts/lfs/validate-graphics-stack.sh` and `test-graphics-stack.sh` — validate the graphics inventory and test missing/duplicate target rejection.
- `config/graphics-build-order.txt` — staged dependency order and release gates for reproducible Xorg/Mesa builds.
- `config/graphics-sources.lock` — initial partial source lock for Mesa 26.2.6, libdrm 2.4.134, Xorg server 21.1.25, xorgproto 2026.1 and xtrans 1.6.0, with HTTPS URLs and SHA-256 values.
- `docs/GRAPHICS-SOURCE-PINS.md` — provenance for the pinned archive checksums and remaining source-lock work.
- `scripts/lfs/validate-graphics-sources.sh` and `test-graphics-sources.sh` — validate pinned source metadata and reject unsafe or incomplete entries.
- `scripts/lfs/fetch-graphics-sources.sh` — download locked archives over HTTPS and verify SHA-256; supports selecting one package so build jobs do not fetch the entire partial lock unnecessarily.
- `scripts/lfs/build-xorgproto.sh` — compile the pinned xorgproto 2026.1 source with Meson/Ninja into an isolated DESTDIR staging tree (not directly into the target rootfs).
- `scripts/lfs/build-xtrans.sh` — compile the pinned X.Org xtrans 1.6.0 transport headers into an isolated host-side DESTDIR staging tree; this is a build checkpoint, not an LFS target install.
- `scripts/lfs/test-xtrans-build.sh` — regression checks for the xtrans source pin and build safeguards.
- `scripts/lfs/test-xorgproto-build.sh` — checks the xorgproto build pipeline safeguards.
- `.github/workflows/build.yml` — includes a dedicated xorgproto build job on the desktop feature branch and uploads its staged output as an artifact.
- `.github/workflows/graphics-sources.yml` — manually triggered workflow that uploads the verified partial source set as a short-lived artifact.
- `scripts/lfs/check-graphics-target.sh` and `test-graphics-target.sh` — inspect staged Xorg/Mesa file types and exercise standard/alternate layouts, missing components and safety guards with fixtures.
- `scripts/lfs/test-mate-config.sh` — tests MATE session configuration and safety guards.
- `scripts/lfs/check-mate-target.sh` — read-only inspection of an installed MATE target. It also checks GTK 3 runtime libraries, compiled GLib schemas and the LightDM GTK greeter executable.
- `scripts/lfs/test-mate-target.sh` — fixture-based regression tests for complete/incomplete desktop targets, GTK runtime and greeter detection.
- `scripts/lfs/validate-package-manager.sh` — validates the APT/dpkg integration plan.
- `config/package-manager-sources.lock` — pinned dpkg 1.23.11 and APT 3.0.4 source archives with SHA-256 digests; these are source-only inputs, not Debian binary packages.
- `scripts/lfs/validate-package-manager-sources.sh` and `fetch-package-manager-sources.sh` — validate and fetch the pinned native package-manager source archives.
- `scripts/lfs/build-dpkg.sh` and `build-apt.sh` — native source-build recipes that stage outputs with DESTDIR, without installing into the host or target rootfs.
- `scripts/lfs/test-package-manager-build.sh` — source-lock and build-recipe safety regression tests.
- `config/apt/apt.conf` and `config/apt/sources.list` — conservative target defaults with repositories disabled until the GLITCH//CORE signing key is installed.
- `scripts/lfs/install-package-manager-config.sh` — initializes APT/dpkg directories in an LFS target only after target-native dpkg and APT executables are present.
- `scripts/lfs/test-package-manager-config.sh` — fixture tests for target initialization and unsafe-root rejection.
- `scripts/lfs/build-libdrm.sh` — compiles the pinned libdrm prerequisite into an isolated staging tree.
- `.github/workflows/build.yml` — compiles dpkg/APT and libdrm into separate short-lived CI artifacts for review; CI runner packages are build dependencies only.

The graphics source lock is intentionally **partial**: it currently pins five upstream archives, not every dependency in the graphics inventory. xorgproto, xtrans and libdrm now have individual source-build recipes and CI artifacts; Mesa and Xorg still require their full dependency closure and target integration. The remaining packages, signatures, patches, build options and target dependency closure still need review before a complete Xorg/Mesa build can be enabled.

The LFS source preparation and cross-toolchain Pass 1 are intermediate
milestones. They do not yet produce a complete LFS userspace.

## Build and CI

GitHub Actions validates shell syntax, the MATE configuration and the
package-manager plan on pushes and pull requests. The expensive rescue ISO
build runs manually or on pushes to `main`. The manual workflow also offers
LFS source preparation and the experimental toolchain Pass 1.

A successful CI staging build is **not** proof that MATE or APT has been installed in the LFS target. A successful validation job is **not** proof that the full desktop has been built.
A successful rescue ISO job is **not** a desktop ISO.

## Test the current rescue ISO with QEMU

If QEMU is installed:

```bat
qemu-system-x86_64.exe -m 1024 -cdrom GLITCH-CORE.iso -boot d
```

## Architecture

- Target architecture: x86_64
- Intended base: LFS 13.1-systemd
- Desktop: MATE
- Display server: Xorg
- Login manager: LightDM
- Package management target: dpkg + APT, using GLITCH//CORE repositories
- Current bootable milestone: Linux kernel + static BusyBox + initramfs + GRUB

The GitHub-hosted Ubuntu runner is only a temporary build machine. It does
not install Ubuntu or Debian into GLITCH//CORE and does not install Linux on
your Windows computer.


## GLITCH application development (initial SDK)

The first host-side application SDK is available under `scripts/glitch-sdk/`.
It uses Python's standard library and defines an initial `.gcpkg` archive
format. The SDK currently validates source directories, creates application
archives and inspects archives without executing their contents.

Try the example app:

```bash
python3 scripts/glitch-sdk/glitch.py validate examples/apps/hello-world
python3 scripts/glitch-sdk/glitch.py pack examples/apps/hello-world --output /tmp/hello.gcpkg
python3 scripts/glitch-sdk/glitch.py inspect /tmp/hello.gcpkg
python3 examples/apps/hello-world/main.py
```

Run the SDK regression tests:

```bash
python3 scripts/glitch-sdk/test-sdk.py
```

Application metadata lives in `glitch-app.json`. See
`config/app-package-format.txt` for the v1 package contract.

**Current limitation:** this is developer tooling, not an OS package installer.
There is no system-wide installation, signature verification, dependency
resolver, sandbox or application store yet. Do not treat untrusted packages
as safe to execute. The SDK is not yet integrated into the rescue ISO.


### First graphical application: GLITCH//CORE Settings

The GTK 3 developer preview is in `examples/apps/settings/`. It includes
System, Appearance and About pages, with an in-window light/dark preview and
accent-color selector. The appearance controls affect only the preview and
are not persisted or applied to system settings.

It requires GTK 3 and PyGObject, which are not part of the current BusyBox
rescue ISO. The CI validation compiles its Python source, validates its app
manifest, packages it with the SDK and inspects the resulting archive.


## 24 December 2026 — verified package-manager milestone

The native x86_64 APT 3.0.4 installation workflow passed on 24 December 2026.
The temporary dpkg package lifecycle smoke test, OpenSSL/LZ4 builds, APT
installation, CLI checks and safe repository defaults all completed
successfully. This is a package-manager checkpoint in a partial LFS chroot,
not a complete bootable LFS rootfs: systemd, the full Chapter 8 base, Xorg,
Mesa and MATE still need to be built and integrated. The workflow uploaded
a target-native APT checkpoint:
[Actions run #51575146574](https://github.com/test123444678976/GLITCH-CORE/actions/runs/51575146574).

The follow-on audio workflow did not complete: Ncurses reached the staged
install and then the target-side post-install validation returned exit code 1.
ALSA steps were skipped. The failure must be diagnosed and the workflow rerun;
audio remains an open target milestone:
[Actions run #51578115271](https://github.com/test123444678976/GLITCH-CORE/actions/runs/51578115271).

## 26 December 2026 — current LFS coverage and CI status

The native x86_64 APT 3.0.4 checkpoint passed in Actions run
[#51994609972](https://github.com/test123444678976/GLITCH-CORE/actions/runs/51994609972).
This remains a partial LFS chroot, not a bootable system. The Chapter 8
inventory contains 80 packages; an audit of this branch currently finds
explicit per-package build scripts for 17 of those entries. The remaining
package builders and their dependency checkpoints must be implemented before
claiming a complete Chapter 8 base or starting a final systemd integration.

The ALSA/Ncurses pipeline has been repaired after its regression test exposed
an unset packager variable, duplicated test content and a checksum-manifest
formatting error. A fresh native x86_64 audio workflow is queued:
[Actions run #52002222533](https://github.com/test123444678976/GLITCH-CORE/actions/runs/52002222533).
MATE validation passed after the test-harness cleanup, but this is preflight
validation only; MATE itself is not yet compiled or installed.
