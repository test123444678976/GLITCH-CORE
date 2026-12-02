# GLITCH//CORE — LFS Chapter 8.9 LZ4 1.10.0

Branch: `feature/mate-desktop`

The Chapter 8.8 Xz checkpoint was verified from successful GitHub Actions run
[46689002557](https://github.com/test123444678976/GLITCH-CORE/actions/runs/46689002557).
It published the artifact `glitch-core-lfs-chapter8-xz-x86_64`.

Updating this document on `feature/mate-desktop` triggers the Chapter 8.9 LZ4
workflow automatically. The workflow restores the Xz checkpoint from run
`46689002557`, verifies the Chapter 8.8 markers and provenance, and only then
builds LZ4 1.10.0 inside the LFS chroot.

The manual **Run workflow** option remains available and defaults to the same
verified Xz run ID. Do not replace the source run ID unless another successful
Chapter 8.8 run has published the expected checkpoint artifact.

The builder follows the LFS 13.1-systemd recipe:
`make BUILD_STATIC=no PREFIX=/usr`, `make -j1 check`, and
`make BUILD_STATIC=no PREFIX=/usr install`. It then verifies the shared
library and command-line compatibility links, and runs a compression /
decompression smoke test.

The checkpoint is uploaded as
`glitch-core-lfs-chapter8-lz4-x86_64` only after all checks pass.

The final archive listing is now written to a temporary file before checking
the LZ4 marker. This avoids an early-closing grep pipe being treated as a
checkpoint packaging failure under `pipefail`.

Reference:
https://www.linuxfromscratch.org/lfs/view/stable-systemd/chapter08/lz4.html
