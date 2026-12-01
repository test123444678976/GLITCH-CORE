# GLITCH//CORE — LFS Chapter 8.11 File trigger

This manual workflow must only be dispatched after a successful Chapter 8.10 Zstd run has uploaded the artifact
`glitch-core-lfs-chapter8-zstd-x86_64`.

1. Open the [File workflow](https://github.com/test123444678976/GLITCH-CORE/actions/workflows/lfs-chapter8-file.yml).
2. Select **Run workflow** on `feature/mate-desktop`.
3. Enter the run ID of the successful Chapter 8.10 Zstd workflow.
4. Confirm that the restore step verifies the Zstd checkpoint and provenance before the File build starts.

The builder follows the LFS 13.1-systemd File 5.48 instructions: configure with `--prefix=/usr`, compile, run `make check`, install, and smoke-test the `file` utility and `libmagic` shared library inside the LFS chroot.

Do not dispatch this workflow until the Chapter 8.10 Zstd checkpoint has been built and verified.

Reference: https://www.linuxfromscratch.org/lfs/view/stable-systemd/chapter08/file.html
