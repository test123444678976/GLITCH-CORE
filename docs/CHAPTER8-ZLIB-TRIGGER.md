# GLITCH//CORE — LFS Chapter 8.6 Zlib trigger

This file starts the Chapter 8.6 Zlib build on `feature/mate-desktop`.

The workflow restores the verified Chapter 8.5 Glibc checkpoint from run `46410464207`, checks its completion markers and provenance, runs the Zlib regression/preflight tests, builds Zlib 1.3.2 inside the LFS chroot, verifies the shared library and headers, then uploads a Chapter 8.6 checkpoint.

The source run ID is pinned to the successful Glibc run for this automatic trigger. Manual workflow dispatch remains available for later checkpoint runs.

Do not start Chapter 8.7 Bzip2 until the Zlib workflow completes successfully and publishes `glitch-core-lfs-chapter8-zlib-x86_64`.

Reference: https://www.linuxfromscratch.org/lfs/view/stable-systemd/chapter08/zlib.html
