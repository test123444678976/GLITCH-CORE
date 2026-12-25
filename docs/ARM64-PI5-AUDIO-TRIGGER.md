# GLITCH//CORE Raspberry Pi 5 audio build

Manual workflow: `.github/workflows/arm64-pi5-audio.yml`.

Run only after `.github/workflows/arm64-pi5-apt.yml` has completed successfully and published `glitch-core-lfs-chapter8-apt-cli-arm64`. The audio workflow rebuilds Ncurses 6.6 and ALSA inside the native AArch64 LFS rootfs. Physical sound output must still be verified on the Raspberry Pi 5.
