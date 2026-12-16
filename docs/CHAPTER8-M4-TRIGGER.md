# GLITCH//CORE LFS Chapter 8.14 — M4 1.4.21

This file starts the sequential M4 build on `feature/mate-desktop`.

Verified prerequisite:
- Chapter 8.13 PCRE2 run: [#48807845971](https://github.com/test123444678976/GLITCH-CORE/actions/runs/48807845971)
- Artifact: `glitch-core-lfs-chapter8-pcre2-x86_64`
- Result: successful build, `make check`, installation verification and checkpoint upload.

The M4 workflow verifies the source run, branch, workflow name and unexpired checkpoint before restoring it. It then verifies all previous Chapter 8 markers, runs the M4 preflight, builds M4 1.4.21 inside the LFS chroot, runs `make check`, installs it, and publishes the Chapter 8.14 checkpoint.

This is an LFS package checkpoint, not a finished rootfs or bootable desktop.
