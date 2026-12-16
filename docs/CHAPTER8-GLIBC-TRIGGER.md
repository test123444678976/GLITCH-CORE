# GLITCH//CORE LFS Chapter 8.5 — Glibc 2.44

Starts the sequential Chapter 8.5 build from verified Chapter 8.4 run
45596825403. The builder verifies Glibc and both pinned patches against the
LFS md5sums manifest, applies the FHS and upstream-fixes patches, configures
the native LFS build, runs the complete critical Glibc test suite (allowing only the LFS-documented `io/tst-lchmod` chroot descriptor-path failure when its diagnostic matches), installs UTF-8 locales and records provenance.

No Chapter 8.5 checkpoint is published unless the complete test suite finishes with zero unexpected failures, the target libc and loader tools are present, and the completion marker is written.

Diagnostic rerun: preserve the complete make-check log and individual failing-test diagnostics as artifacts if the test suite fails. The chroot mounts devpts before make check and cleans up all mounts on exit.

The only accepted test-suite exception is `io/tst-lchmod`, which LFS 13.1 documents as a known chroot-environment failure. The builder requires that it be the sole failed test, requires at least 6000 passing tests, and checks the test output for the descriptor-path mismatch. Any other failure remains fatal.

Execution requested on 2026-12-07: start the Chapter 8.5 Glibc 2.44 build from the verified Chapter 8.4 IANA-etc checkpoint in workflow run 45596825403. Keep this x86_64 build isolated to feature/mate-desktop; do not merge into main.

Retry trigger (2026-12-16): execute Chapter 8.5 from the same verified Chapter 8.4 checkpoint run 45596825403. Do not mark Glibc complete unless the build, complete test suite, installation checks and Chapter 8.5 artifact all succeed.
