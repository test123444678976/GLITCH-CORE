# GLITCH//CORE — LFS Chapter 8.10 Zstd 1.5.7

Branch: `feature/mate-desktop`

The Chapter 8.9 LZ4 checkpoint is now available from successful Actions run
[#46858685687](https://github.com/test123444678976/GLITCH-CORE/actions/runs/46858685687).
Its artifact is named `glitch-core-lfs-chapter8-lz4-x86_64`.

Push-triggered build: updating this document on `feature/mate-desktop` starts the Zstd workflow using the verified run ID above. Manual dispatch remains available.

The workflow consumes that artifact. It restores the checkpoint,
verifies Chapter 7 and Chapter 8.3–8.9 markers and provenance, runs the Zstd
preflight regression suite, then builds Zstd inside the restored LFS chroot.

The builder follows LFS 13.1-systemd:
`make prefix=/usr`, `make check`, `make prefix=/usr install`, and removes
`/usr/lib/libzstd.a`. LFS notes that some test output may say "failed";
only actual `FAIL` results are test failures, and the test suite must pass.

The workflow uploads `glitch-core-lfs-chapter8-zstd-x86_64` only after
installation checks and a compression/decompression smoke test pass. The
checkpoint listing is captured to a file before marker matching, avoiding
a SIGPIPE failure under `pipefail`.

## Dispatch

In GitHub, open Actions → **GLITCH//CORE LFS Chapter 8.10 Zstd** → Run workflow.
Select branch `feature/mate-desktop` and enter `46858685687` as
`source_run_id`. Do not use a different run unless it is a successful
Chapter 8.9 run containing the LZ4 checkpoint artifact.

Regression follow-up: the Zstd preflight test now accepts the workflow's validated default source-run fallback as well as manual dispatch input. The restored LZ4 checkpoint remains verified before the build proceeds.
