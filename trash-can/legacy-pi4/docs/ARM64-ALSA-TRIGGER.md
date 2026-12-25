# GLITCH//CORE Raspberry Pi 4B — native ARM64 Ncurses and ALSA installation

Workflow: `.github/workflows/arm64-pi4-alsa.yml`

Run this workflow manually from GitHub Actions after a successful native
ARM64 dpkg LFS workflow has published
`glitch-core-lfs-chapter8-dpkg-arm64`. It accepts an optional `dpkg_run_id`;
when omitted, it selects the latest successful ARM64 run with the expected
workflow name, branch, conclusion and non-expired artifact.

The workflow asserts a native AArch64 runner, restores the target rootfs,
verifies the loader, ELF architecture and checkpoint markers, builds Ncurses
6.6 natively inside the LFS chroot, then builds ALSA Library 1.2.16.1 and ALSA
Utilities 1.2.16. No Ubuntu/Debian binary is copied into the target.

The uploaded artifact is
`glitch-core-lfs-chapter8-alsa-arm64`. It is an updated ARM64 rootfs
checkpoint, not a bootable Raspberry Pi SD image and not proof of working
audio hardware.

CI verifies the installed headers, shared libraries, terminfo database,
native C consumer and ALSA utilities. **Actual playback and recording are
not tested by the GitHub runner.** HDMI/analog device enumeration and
playback/capture must be validated on the physical Raspberry Pi 4B before
audio is marked working.

PipeWire and WirePlumber remain a later step after ALSA hardware validation
and LXQt session integration. The 2 GiB memory budget must be measured before
enabling optional audio services.

24 December 2026: start the native Raspberry Pi 4B ARM64 audio stage from the verified APT CLI checkpoint. Successful source APT workflow: 51567394846 (glitch-core-lfs-chapter8-apt-cli-arm64). This stage builds Ncurses 6.6, ALSA Library and ALSA Utilities inside the ARM64 LFS rootfs; real hardware playback remains a later Pi test.

24 December 2026 follow-up: the first Ncurses run exposed a missing compatibility include prefix (`/usr/include/ncursesw`). The builder now creates relative header links under that prefix after staging Ncurses, and its regression test checks this behavior. The ARM64 audio workflow is retriggered from this fix; ALSA still awaits a successful Ncurses stage.
