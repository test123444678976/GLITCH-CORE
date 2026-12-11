# GLITCH//CORE — LFS Chapter 8.13 PCRE2 10.47

This workflow is intentionally manual and must run on `feature/mate-desktop`.

## Prerequisites

1. Chapter 8.10 Zstd must have a successful checkpoint artifact.
2. Chapter 8.11 File must have a successful checkpoint artifact.
3. Chapter 8.12 Readline must have a successful checkpoint artifact named `glitch-core-lfs-chapter8-readline-x86_64`.

## Trigger

Open the [PCRE2 workflow](https://github.com/test123444678976/GLITCH-CORE/actions/workflows/lfs-chapter8-pcre2.yml), select **Run workflow**, choose `feature/mate-desktop`, and enter the successful Readline run ID in `source_run_id`.

The workflow verifies the exact successful Readline run, branch and workflow provenance, restores its Chapter 8.12 checkpoint, runs the PCRE2 preflight tests, builds PCRE2 10.47 inside the LFS chroot, runs `make check`, verifies the installed 8/16/32-bit libraries and command-line tools, then publishes a 14-day checkpoint artifact. The current successful Readline source run is `48569585074`.

Do not start this workflow until the Readline artifact exists. The workflow does not build missing earlier chapters automatically.
