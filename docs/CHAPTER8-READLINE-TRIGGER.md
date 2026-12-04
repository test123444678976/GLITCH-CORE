# GLITCH//CORE — LFS Chapter 8.12 Readline trigger

This manual workflow must only be dispatched after a successful Chapter 8.11 File run has uploaded the artifact
`glitch-core-lfs-chapter8-file-x86_64`.

1. Open the [Readline workflow](https://github.com/test123444678976/GLITCH-CORE/actions/workflows/lfs-chapter8-readline.yml).
2. Select **Run workflow** on `feature/mate-desktop`.
3. Enter the run ID of the successful Chapter 8.11 File workflow.
4. Confirm the restore step verifies the File checkpoint and build provenance before Readline starts.

The builder follows the LFS 13.1-systemd Readline 8.3 instructions: applies the documented source fixes, configures with shared libraries and ncurses, builds with `SHLIB_LIBS="-lncursesw"`, and installs. The upstream LFS book does not define a Readline test suite, so the workflow compiles and runs a small program linked to `libreadline` as a runtime smoke test instead.

Do not dispatch this workflow until the Chapter 8.11 File checkpoint has been built and verified.

Reference: https://www.linuxfromscratch.org/lfs/view/13.1-systemd/chapter08/readline.html
