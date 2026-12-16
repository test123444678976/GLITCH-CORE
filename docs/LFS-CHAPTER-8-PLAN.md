# GLITCH//CORE — LFS 13.1-systemd Chapter 8 plan

## Purpose

Chapter 8 transitions from temporary chroot tools to the real GLITCH//CORE base userspace. It follows the official LFS 13.1-systemd package sequence. It is not the MATE desktop build and it does not make the distribution Debian-based.

## Entry gate

Do not start a package stage until the immediately preceding checkpoint has been uploaded and verified. Every stage must restore the previous checkpoint, verify its completion marker and provenance, build inside the target LFS chroot, run package-specific checks, and publish a new checkpoint.

## Chapter 8 inventory

`config/lfs-chapter8-build-order.txt` records the official Chapter 8 package order and pinned versions. The validator checks row format, contiguous ordering, duplicates, the LFS book version, and critical version pins.

Reference: https://www.linuxfromscratch.org/lfs/view/stable-systemd/chapter08/chapter08.html

## Build and checkpoint rules

1. Restore the previous tar checkpoint without losing numeric ownership, permissions, symlinks, or hidden completion markers.
2. Verify the previous chapter/package completion marker and provenance before modifying the restored rootfs.
3. Build each package inside the target chroot, following its LFS 13.1-systemd recipe and the manifest order.
4. Write a completion marker only after installation and required smoke checks succeed.
5. Preserve build logs, source checksums, build options, and provenance in the checkpoint.
6. Verify required rootfs files and package-specific runtime/linker state.
7. Create the checkpoint with numeric ownership and preserve permissions/symlinks; document runtime filesystem recreation where pseudo-filesystems are not archived.
8. Upload the artifact and verify its name, run association, expiry, and availability before advancing.

## Boundaries

- The rescue ISO remains a BusyBox prototype until a later rootfs/boot integration milestone.
- MATE, Xorg, Mesa, LightDM, and graphical applications are separate later stages.
- dpkg and APT are the intended native GLITCH//CORE package-management layer. CI-host binaries must never be copied into the target as target-native builds.
- The official LFS book remains the build reference. No Debian/Ubuntu root filesystem or binary package base is introduced.

## Verified Chapter 8 progress — 2026-12-08

The following Chapter 8 builds completed successfully on
`feature/mate-desktop`. Each checkpoint artifact was checked in Actions and
is currently available:

| LFS section | Package | Version | Successful run ID | Checkpoint artifact |
|---|---|---:|---:|---|
| 8.5 | Glibc | 2.44 | `47834150702` | `glitch-core-lfs-chapter8-glibc-x86_64` |
| 8.6 | Zlib | 1.3.2 | `46452794411` | `glitch-core-lfs-chapter8-zlib-x86_64` |
| 8.7 | Bzip2 | 1.0.8 | `46622543135` | `glitch-core-lfs-chapter8-bzip2-x86_64` |
| 8.8 | Xz | 5.8.3 | `46689002557` | `glitch-core-lfs-chapter8-xz-x86_64` |
| 8.9 | LZ4 | 1.10.0 | `46858685687` | `glitch-core-lfs-chapter8-lz4-x86_64` |
| 8.10 | Zstd | 1.5.7 | `47906535042` | `glitch-core-lfs-chapter8-zstd-x86_64` |

These are real build checkpoints, not a complete LFS system, finished
rootfs, bootable graphical ISO, or completed APT integration.

## Verified Chapter 8.11 File checkpoint — 2026-12-08

- Successful Actions run: [`48032765285`](https://github.com/test123444678976/GLITCH-CORE/actions/runs/48032765285)
- Branch: `feature/mate-desktop`
- Artifact: `glitch-core-lfs-chapter8-file-x86_64`
- Artifact size: approximately 5.37 GiB (5,766,040,294 bytes)
- Result: build, package checks, checkpoint packaging, and upload completed successfully.

This is a Chapter 8.11 checkpoint, not a complete LFS system or bootable image.

## Current execution gate — Chapter 8.12 Readline

Workflow: `.github/workflows/lfs-chapter8-readline.yml`

The verified source is File run `48032765285`. The Readline workflow now
supports a push trigger from `docs/CHAPTER8-READLINE-TRIGGER.md` and manual
dispatch. Before downloading, it checks that the source run succeeded and
belongs to the expected branch and File workflow.

Do not advance to Chapter 8.13 until Readline succeeds and its checkpoint
artifact is verified.

## Next engineering priorities

1. Complete Chapter 8.12 Readline 8.3 from the verified File checkpoint.
2. Continue in the exact order recorded in
   `config/lfs-chapter8-build-order.txt`; require each immediately preceding
   checkpoint and artifact before starting the next package.
3. Repair the independent x86_64 full LFS source-preparation failure by
   recovering any missing source archives against the official MD5 manifest.
4. Keep the LFS base build separate from the later systemd, kernel/boot,
   native APT/dpkg integration, and MATE graphical milestones.

## Cross-project CI validation — 2026-12-01

General CI run #429 (46625264981, commit 48a17b3e130bfcd449cacc9d6154fda0a5cd97ae) completed successfully on feature/mate-desktop. The run validated pinned X.Org protocol headers, xtrans headers, MATE/desktop configuration, native dpkg/APT source builds, libdrm staging, and the combined bootstrap component bundle. It published these non-LFS staging artifacts: glitch-core-native-dpkg-apt-x86_64, glitch-core-bootstrap-components-x86_64, glitch-core-xorgproto-x86_64, glitch-core-xtrans-x86_64, and glitch-core-libdrm-x86_64.

This is a successful integration/CI validation, not a Chapter 8 Bzip2 run and not a complete LFS build. The Chapter 8.7 Bzip2 gate remains unchanged until its manually dispatched workflow produces a successful run and checkpoint.


## Chapter 8.14 M4 verified — 2026-12-16

- Chapter 8.13 PCRE2 10.47 completed successfully in run [48807845971](https://github.com/test123444678976/GLITCH-CORE/actions/runs/48807845971), with artifact `glitch-core-lfs-chapter8-pcre2-x86_64`.
- Chapter 8.14 M4 1.4.21 completed successfully in run [49851378506](https://github.com/test123444678976/GLITCH-CORE/actions/runs/49851378506).
- The workflow restored the verified PCRE2 checkpoint, built M4 inside the LFS chroot, passed `make check`, verified installation, and published artifact `glitch-core-lfs-chapter8-m4-x86_64` (about 5.78 GB; unexpired at verification).
- Next package in the manifest: BC 7.0.3, followed by Flex 2.6.4. No BC builder/checkpoint is claimed yet.

This confirms the M4 package checkpoint only; it is not a complete LFS rootfs, installed APT, graphical desktop, or bootable ISO.
