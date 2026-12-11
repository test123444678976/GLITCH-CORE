# GLITCH//CORE — LFS Chapter 8.6 Zlib trigger

This file starts the Chapter 8.6 Zlib build on `feature/mate-desktop`.

The workflow restores the verified Chapter 8.5 Glibc checkpoint from run `46410464207`, checks its completion markers and provenance, runs the Zlib regression/preflight tests, builds Zlib 1.3.2 inside the LFS chroot, verifies the shared library and headers, then uploads a Chapter 8.6 checkpoint.

The source run ID is pinned to the successful Glibc run for this automatic trigger. Manual workflow dispatch remains available for later checkpoint runs.

Do not start Chapter 8.7 Bzip2 until the Zlib workflow completes successfully and publishes `glitch-core-lfs-chapter8-zlib-x86_64`.

Reference: https://www.linuxfromscratch.org/lfs/view/stable-systemd/chapter08/zlib.html

The regression test accepts both supported source-run-ID wiring forms: a direct `inputs.source_run_id` artifact input, or the workflow's `SOURCE_RUN_ID` environment variable passed to `actions/download-artifact`. The test checks the YAML expressions as literal text so Bash cannot interpret GitHub Actions `${{ ... }}` expressions as shell substitutions.

Checkpoint packaging validates the archive by writing the complete `tar -tzf` listing to a temporary file before checking the Zlib completion marker. This avoids an early-exit `grep -q` closing the pipe while `tar` is still writing under `pipefail`.
