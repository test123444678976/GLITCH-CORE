# GLITCH//CORE Raspberry Pi 4B — Chapter 7 trigger

This file is the documented push trigger for `.github/workflows/arm64-pi4-chapter7.yml`.

## Verified input checkpoint

- Chapter 6 run: [#49370688269](https://github.com/test123444678976/GLITCH-CORE/actions/runs/49370688269)
- Branch: `feature/arm64-raspberry-pi-4b`
- Workflow: `Build GLITCH//CORE Raspberry Pi 4B ARM64 LFS Chapter 6`
- Result: completed successfully
- Artifact: `glitch-core-lfs-toolchain-chapter6-arm64`
- Artifact SHA-256: `c94be078346979a57d5bae2f621e79942915edd56fbe001f634f07b4860d6aee`

The Chapter 7 workflow validates the source run's branch, workflow name, completion status, conclusion, and artifact availability before downloading the checkpoint. Manual dispatch may override the run ID; push-triggered runs use the verified run above.

The Chapter 7 build runs on a native ARM64 runner and builds the eight LFS 13.1-systemd Chapter 7 temporary-tool packages inside the target chroot. It does not imply that APT/dpkg or LXQt are installed.

## Runtime library normalization fix — 2026-12-16

The 2026-12-15 Chapter 7 run stopped before chroot preparation because GCC Pass 2 had installed `libgcc_s.so` in `/usr/lib64`. This is a known GCC runtime library family, not arbitrary content. The strict normalizer now accepts only `libstdc++*`, `libsupc++*`, and `libgcc_s*`, moves them into `/usr/lib`, preserves symlinks, verifies both `libstdc++.so.6` and `libgcc_s.so.1`, and continues to reject all unknown files and collisions.

Regression tests now cover the GCC runtime library and its symlink chain, as well as the existing C++ library and fail-closed cases.

The x86_64 branch and `main` are not modified by the ARM64 Chapter 7 work.
