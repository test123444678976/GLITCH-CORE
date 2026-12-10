# GLITCH//CORE — LFS Chapter 8.12 Readline trigger

Branch: `feature/mate-desktop`

## Verified input checkpoint

The Chapter 8.11 File build completed successfully in Actions run
[#48032765285](https://github.com/test123444678976/GLITCH-CORE/actions/runs/48032765285).
The uploaded artifact is `glitch-core-lfs-chapter8-file-x86_64`.

## Start the Readline build

The workflow supports:

- **Push trigger:** update this document on `feature/mate-desktop`; it uses the verified File run above.
- **Manual dispatch:** open the [Readline workflow](https://github.com/test123444678976/GLITCH-CORE/actions/workflows/lfs-chapter8-readline.yml), select `feature/mate-desktop`, and provide `48032765285` as `source_run_id`.

Before downloading the checkpoint, the workflow confirms that the source run is completed successfully, belongs to `feature/mate-desktop`, and is the Chapter 8.11 File workflow. It then restores and verifies the Chapter 8.11 marker and build record.

## Build and verification

The builder follows the LFS 13.1-systemd Readline 8.3 instructions: applies the documented source fixes, configures shared libraries with ncurses, builds with `SHLIB_LIBS="-lncursesw"`, and installs inside the LFS chroot. The upstream LFS book does not define a Readline test suite, so the workflow compiles and runs a small program linked to `libreadline` as a runtime smoke test.

The resulting artifact is `glitch-core-lfs-chapter8-readline-x86_64`. Do not advance to Chapter 8.13 until this build succeeds and its checkpoint artifact is verified.

Reference: https://www.linuxfromscratch.org/lfs/view/13.1-systemd/chapter08/readline.html
