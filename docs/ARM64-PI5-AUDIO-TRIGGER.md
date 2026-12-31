# GLITCH//CORE Raspberry Pi 5 audio build

Manual workflow: `.github/workflows/arm64-pi5-audio.yml`.

Run only after `.github/workflows/arm64-pi5-apt.yml` has completed successfully and published `glitch-core-lfs-chapter8-apt-cli-arm64`. The audio workflow rebuilds Ncurses 6.6 and ALSA inside the native AArch64 LFS rootfs. Physical sound output must still be verified on the Raspberry Pi 5.

## Trigger record — 25 December 2026

The Pi 5-native APT 3.0.4 checkpoint completed successfully in Actions run
[#51773209053](https://github.com/test123444678976/GLITCH-CORE/actions/runs/51773209053)
and published artifact `glitch-core-lfs-chapter8-apt-cli-arm64`.
This commit triggers the Pi 5 Ncurses/ALSA build against that checkpoint.

<!-- CI retrigger 2026-12-26: execute the active x86_64 / Raspberry Pi 5 build pipeline after current fixes -->

<!-- CI retrigger 2026-12-26: retry ALSA after removing the duplicate trailing CHROOT command and adding a terminator regression check -->

<!-- CI retrigger 2026-12-26: retry after correcting the CHROOT regression assertion itself -->

Retrigger native Raspberry Pi 5 ARM64 ALSA checkpoint after test harness repair.

Retry Raspberry Pi 5 ALSA after correcting the source-checksum manifest newline.

31 December 2026: retrigger the native Raspberry Pi 5 Ncurses/ALSA checkpoint after fixing the artifact upload path. The previous run completed build, verification and checkpoint packaging; only the upload step failed. Physical Raspberry Pi 5 audio output still requires a hardware test.
