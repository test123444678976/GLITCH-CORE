# GLITCH//CORE LFS Chapter 8.16 — Flex 2.6.4

This is the next Chapter 8 package after BC 7.0.3, following
`config/lfs-chapter8-build-order.txt`.

## Entry gate

Run `.github/workflows/lfs-chapter8-flex.yml` manually only after the BC
workflow has completed successfully and published
`glitch-core-lfs-chapter8-bc-x86_64`. Supply that successful BC workflow run
ID as `source_run_id`. The workflow independently verifies the run name,
branch, success conclusion, and unexpired checkpoint artifact before download.

The builder restores the previous LFS checkpoint, requires all Chapter 8
completion markers through BC, verifies the official Flex archive checksum,
builds and tests Flex inside the x86_64 LFS chroot, installs the `lex`
symlink, and packages a new checkpoint with numeric ownership.

A host-side Flex installation or an unverified BC artifact is not accepted.
This stage does not represent a complete LFS rootfs, installed APT, MATE
desktop, or bootable ISO.
