# GLITCH//CORE — LFS Chapter 8.8 Xz trigger

The Chapter 8.7 Bzip2 checkpoint was verified from successful GitHub Actions run
[46622543135](https://github.com/test123444678976/GLITCH-CORE/actions/runs/46622543135).
It published the artifact `glitch-core-lfs-chapter8-bzip2-x86_64`.

Pushing this document to `feature/mate-desktop` triggers the Chapter 8.8 Xz
workflow automatically. The workflow restores the Bzip2 checkpoint from run
`46622543135`, verifies the Chapter 8.7 markers and provenance, and only then
builds Xz 5.8.3 inside the LFS chroot.

The manual **Run workflow** option remains available and defaults to the same
verified Bzip2 run ID. Do not replace the source run ID unless another
successful Chapter 8.7 run has published the expected checkpoint artifact.

The builder follows the LFS 13.1-systemd Xz 5.8.3 recipe: configure with
shared-library-only output, run `make` and `make check`, install, and verify
the command-line tools and liblzma runtime library.

Reference:
https://www.linuxfromscratch.org/lfs/view/stable-systemd/chapter08/xz.html
