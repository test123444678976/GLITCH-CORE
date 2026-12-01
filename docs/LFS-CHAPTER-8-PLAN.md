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

## Verified Chapter 8 progress — 2026-12-01

The following package checkpoints have completed successfully in GitHub Actions on `feature/mate-desktop`:

| LFS section | Package | Version | Successful run ID | Checkpoint |
|---|---|---:|---:|---|
| 8.5 | Glibc | 2.44 | `46410464207` | `glitch-core-lfs-chapter8-glibc-x86_64` |
| 8.6 | Zlib | 1.3.2 | `46452794411` | `glitch-core-lfs-chapter8-zlib-x86_64` |

The Zlib workflow restored and verified the Glibc checkpoint, built and tested Zlib inside the LFS chroot, checked the installation, packaged the Chapter 8.6 checkpoint, and uploaded the artifact. Its artifact was verified as present (artifact ID `15394744695`; approximately 5.73 GB; SHA-256 `8917e4988c8d2746e5eddb7e9c568fc7c9ea4f253dc4423cf1c140c570dee6ff`). The artifact expires on 2026-12-14, so it must be retained or regenerated before then if later stages still depend on it.

These are real package checkpoints, not a complete LFS system, finished rootfs, bootable graphical ISO, or completed APT integration.

## Current execution gate — Chapter 8.7 Bzip2

Workflow: `.github/workflows/lfs-chapter8-bzip2.yml`

Dispatch URL: https://github.com/test123444678976/GLITCH-CORE/actions/workflows/lfs-chapter8-bzip2.yml

Manual input:
- Branch: `feature/mate-desktop`
- `source_run_id`: `46452794411` (successful Chapter 8.6 Zlib run)

The workflow definition is also present on `main` so GitHub Actions can expose the manually triggered workflow in the UI. Its checkout explicitly uses `feature/mate-desktop` for the LFS source tree; the actual LFS build work remains on that feature branch.

**Status:** prepared and visible, but do not mark as started until a new Actions run appears. Do not start Chapter 8.8 until the Bzip2 workflow succeeds and its Chapter 8.7 checkpoint artifact is verified.

## Following stages — gated

| LFS section | Package | Version | Required source |
|---|---|---:|---|
| 8.8 | Xz | 5.8.3 | Successful Bzip2 run and checkpoint |
| 8.9 | LZ4 | 1.10.0 | Successful Xz run and checkpoint |
| 8.10 | Zstd | 1.5.7 | Successful LZ4 run and checkpoint |
| 8.11 | File | 5.48 | Successful Zstd run and checkpoint |

The workflow definitions for Bzip2, Xz, LZ4, Zstd, and File are present on `main` for Actions visibility and use `feature/mate-desktop` for the LFS checkout. The File workflow, builder, and preflight regression test have now been added on `feature/mate-desktop`; its dispatch remains gated on a successful Zstd artifact.

## Next engineering priorities

1. Run Chapter 8.7 Bzip2 and verify its job steps and uploaded checkpoint.
2. Use the resulting Bzip2 run ID as the source for Chapter 8.8 Xz.
3. Continue in manifest order, checking each checkpoint before dispatching the next stage.
4. Chapter 8.11 File is prepared with checksum/source-layout preflight, required Zstd marker validation, `make check`, install checks, a runtime smoke test, and checkpoint upload.
5. Keep this plan synchronized with actual Actions run IDs and artifact state; never copy planned or historical IDs into current status.
6. After the base LFS userspace is sufficiently complete, continue the separate systemd, kernel/boot, package-manager integration, and graphical milestones. Do not conflate these with Chapter 8 package success.

## Cross-project CI validation — 2026-12-01

General CI run #429 (46625264981, commit 48a17b3e130bfcd449cacc9d6154fda0a5cd97ae) completed successfully on feature/mate-desktop. The run validated pinned X.Org protocol headers, xtrans headers, MATE/desktop configuration, native dpkg/APT source builds, libdrm staging, and the combined bootstrap component bundle. It published these non-LFS staging artifacts: glitch-core-native-dpkg-apt-x86_64, glitch-core-bootstrap-components-x86_64, glitch-core-xorgproto-x86_64, glitch-core-xtrans-x86_64, and glitch-core-libdrm-x86_64.

This is a successful integration/CI validation, not a Chapter 8 Bzip2 run and not a complete LFS build. The Chapter 8.7 Bzip2 gate remains unchanged until its manually dispatched workflow produces a successful run and checkpoint.
