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

The Chapter 7 build runs on a native ARM64 GitHub Actions runner and builds the eight LFS Chapter 7 temporary-tool packages inside the target chroot. It does not imply that APT/dpkg or LXQt are installed.

## Runtime library normalization

Before preparing the Chapter 7 chroot, the workflow runs
`normalize-arm64-libstdcxx-libdir.sh`. This relocates only the expected
`libstdc++*` and `libsupc++*` runtime files into `/usr/lib`, removes
an empty `/usr/lib64` directory, and fails closed if unexpected files or
collisions are found. The regression test covers both the empty-directory
case and rejection of unknown content.
