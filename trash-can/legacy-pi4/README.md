# Archived Raspberry Pi 4B material

This folder contains Pi 4B-specific manifests, kernel fragments, boot image
builders, tests, and workflows inherited when the ARM64 branch was retargeted
to the user's actual hardware: Raspberry Pi 5 (4 GiB).

These files are retained for reference and recovery only. They are not active
inputs to the Raspberry Pi 5 build. The original
`feature/arm64-raspberry-pi-4b` branch remains unchanged.

Active Pi 5 target files are kept outside this archive:
- `config/arm64-raspberry-pi-5.txt`
- `config/kernel-arm64-pi5.fragment`
- `scripts/lfs/validate-arm64-pi5-target.sh`
- `scripts/image/build-rpi5-arm64-image.sh`
- `.github/workflows/arm64-pi5-validation.yml`
- `.github/workflows/arm64-pi5-apt.yml`
- `.github/workflows/arm64-pi5-kernel.yml`
