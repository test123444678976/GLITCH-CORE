# GLITCH//CORE x86_64 — native Ncurses and ALSA installation

Workflow: `.github/workflows/lfs-extra-alsa-x86_64.yml`

Run this workflow manually from GitHub Actions after a successful native
x86_64 dpkg LFS workflow has published
`glitch-core-lfs-chapter8-dpkg-x86_64`. It accepts an optional `dpkg_run_id`;
when omitted, it selects the latest successful run with the expected workflow
name, branch, conclusion and non-expired artifact.

The workflow restores the target rootfs, verifies its architecture and
checkpoint markers, builds Ncurses 6.6 natively inside the LFS chroot, then
builds ALSA Library 1.2.16.1 and ALSA Utilities 1.2.16. Both libraries and
utilities are compiled and tested against the target LFS libraries; no
Ubuntu/Debian binary is copied into the target.

The uploaded artifact is
`glitch-core-lfs-chapter8-alsa-x86_64`. It is an updated rootfs checkpoint,
not a bootable ISO and not proof of working audio hardware.

CI verifies the installed headers, shared libraries, terminfo database,
native C consumer, and utilities such as `aplay`, `arecord`, `amixer`,
`alsamixer` and `speaker-test`. **Actual playback and recording are not
tested by the GitHub runner.** HDMI/analog device enumeration and audio
output/capture must be tested on the physical target before audio is marked
working.

The workflow deliberately does not install PipeWire or WirePlumber yet.
Those services should follow successful ALSA device tests and desktop-session
integration.

24 December 2026: start the native x86_64 audio stage from the verified APT CLI checkpoint. Successful source APT workflow: 51564643822 (glitch-core-lfs-chapter8-apt-cli-x86_64). This stage builds Ncurses 6.6, ALSA Library and ALSA Utilities inside the LFS rootfs; real hardware playback remains a later Pi/PC test.

24 December 2026 follow-up: the first Ncurses run exposed a missing compatibility include prefix (`/usr/include/ncursesw`). The builder now creates relative header links under that prefix after staging Ncurses, and its regression test checks this behavior. The audio workflow is retriggered from this fix; ALSA still awaits a successful Ncurses stage.

25 December 2026 diagnostic update: the latest x86_64 audio workflow reached the Ncurses source-verification step and exited before compilation. The workflow now prints the exact LFS source URL, number of matching checksum entries, and a visible checksum result so the next run identifies whether the restored checkpoint has a missing or mismatched Ncurses checksum. The Ncurses 6.6 version check now accepts upstream patch-level version strings such as 6.6.20251230.

25 December 2026: corrected an over-escaped slash in the workflow's awk URL matcher; the source-selection step now matches the official ncurses-6.6 URL and will report checksum failures explicitly.

Checksum diagnostic follow-up: corrected the checksum input line to emit a real newline, rather than a literal backslash-n in the filename field.

25 December 2026: the ALSA Utilities build now smoke-tests only non-interactive version commands and checks the interactive mixer executable is present without requiring a TTY or sound device. This avoids treating a headless CI environment as a hardware playback failure.

<!-- CI retrigger 2026-12-26: execute the active x86_64 / Raspberry Pi 5 build pipeline after current fixes -->

<!-- CI retrigger 2026-12-26: retry ALSA after removing the duplicate trailing CHROOT command and adding a terminator regression check -->

<!-- CI retrigger 2026-12-26: retry after correcting the CHROOT regression assertion itself -->

Retrigger native x86_64 ALSA checkpoint after test harness repair.

Retry ALSA after correcting the source-checksum manifest newline.

31 December 2026: retrigger the native x86_64 Ncurses/ALSA checkpoint after fixing the artifact upload path. The previous run completed build, verification and checkpoint packaging; only the upload step failed. This artifact remains a rootfs checkpoint, not an ISO or hardware-audio certification.
