# GLITCH//CORE LFS Chapter 8 — BC 7.0.3

This file triggers the sequential BC build on `feature/mate-desktop`.

Verified prerequisite:
- M4 run: [#49851378506](https://github.com/test123444678976/GLITCH-CORE/actions/runs/49851378506)
- Artifact: `glitch-core-lfs-chapter8-m4-x86_64`
- Result: successful build, `make check`, installation verification and checkpoint upload.

The BC workflow validates the source run, branch, workflow name and unexpired checkpoint before restoring it. It verifies all earlier Chapter 8 markers, runs the BC preflight and regression tests, builds BC 7.0.3 inside the LFS chroot, runs `make test`, verifies the installed executable, and publishes the next checkpoint.

BC is the next package in the Chapter 8 manifest after M4. This workflow does not claim a finished rootfs, installed APT, graphical desktop, or bootable ISO.


## Build trigger refresh — 2026-12-16

The Chapter 8.14 M4 checkpoint was verified in successful run [#49851378506](https://github.com/test123444678976/GLITCH-CORE/actions/runs/49851378506), with artifact `glitch-core-lfs-chapter8-m4-x86_64`. This update triggers the Chapter 8.15 BC workflow using that exact source run. BC must pass its own tests and publish a checkpoint before Chapter 8.16 Flex can begin.


The first BC attempt (#49868397353) stopped before checkpoint download because its workflow omitted `GH_TOKEN` from the source-provenance step. The workflow now supplies the Actions token explicitly. This refresh retriggers the same verified M4-to-BC chain; no package build result is inferred from the earlier failed run.


## GCC 16 compatibility retry — 2026-12-17

The latest BC attempt restored the verified M4 checkpoint and compiled several objects, then GCC 16 rejected generated tokens `falseUL` and `trueUL` in BC 7.0.3's `src/data.c`. The builder now narrowly normalizes those generated boolean constants to equivalent `0UL` and `1UL` before compilation, and the BC regression test asserts the compatibility patch is present. This documentation refresh triggers a new BC attempt from the same verified M4 checkpoint. No BC success is claimed until tests and artifact upload complete.


### Follow-up correction — 2026-12-17

The first compatibility edit targeted the post-expansion token spelling, but the offending text is present in the source as boolean arguments to `BC_PARSE_EXPR_ENTRY`. The builder now changes only those arguments from `false/true` to `0/1` before the C standard integer-constant macro expands them. The BC regression test checks for the exact targeted source transformation. This refresh starts a new attempt; the previous run is not counted as a pass.


## Checkpoint archive verification correction — 2026-12-17

BC 7.0.3 built successfully, passed `make test`, and was installed and verified inside the LFS chroot. Packaging also completed. The workflow then hit a `tar: stdout: write error` because `tar -tzf | grep -q` can trigger SIGPIPE under `pipefail`. It now writes the archive listing to a temporary file before checking the marker, avoiding that false failure. This refresh retries packaging from the verified M4 checkpoint.
