# GLITCH//CORE x86_64 — native LFS libmd dependency

The libmd extra-package builder installs libmd 1.3.0 inside the target LFS rootfs and proves the MD5 API with a native consumer. It requires the Chapter 7 temporary-tools checkpoint; it does not copy host binaries.

Source: config/lfs-extra-sources.lock (upstream source, SHA-256 verified).

## Verified starting checkpoint

- Successful M4 run: #49851378506
- Artifact: glitch-core-lfs-chapter8-m4-x86_64

Dispatch .github/workflows/lfs-extra-libmd-x86_64.yml with that source run ID. The workflow uploads glitch-core-lfs-extra-libmd-x86_64 only after the target chroot build, make check, consumer link/run test and checkpoint verification succeed.

This artifact is a native LFS checkpoint, not a finished distribution or ISO.


This trigger file is also the push trigger for the x86_64 workflow. Updating it starts the verified M4-to-libmd rootfs build using run #49851378506.


## Retry after default input and X.Org mirror fixes — 17 December 2026

The x86_64 libmd workflow now uses the verified M4 checkpoint run #49851378506 for both manual dispatch and documentation-push triggers. The graphics source downloader gained bounded retries and an independently pinned xtrans fallback mirror; both sources are checked against the same SHA-256 before the archive is accepted. This update starts a fresh native libmd LFS build attempt.


## Checkpoint version metadata correction — 17 December 2026

The first full M4 restore reached target-rootfs verification and exposed a mismatch in this workflow's metadata key: the actual checkpoint writes `LFS_VERSION=13.1-systemd` (not `LFS_BOOK`). The restore check now matches the repository's real `LFS-VERSION` format. This update retriggers the native libmd build from the same verified M4 checkpoint.
