# GLITCH//CORE ARM64 — native APT 3.0.4 trigger

This file starts the follow-on Raspberry Pi 4B workflow on feature/arm64-raspberry-pi-4b. It restores only a successful native ARM64 dpkg checkpoint, builds OpenSSL and LZ4 inside the AArch64 LFS rootfs, verifies the pinned upstream triehash script, then builds and installs APT 3.0.4 using the native ARM64 LFS toolchain.

The workflow initializes APT with architecture arm64, an empty sources.list and insecure repositories disabled. It verifies apt-get, apt-cache, apt-config, the HTTP method and dpkg architecture. It deliberately does not enable Debian/Ubuntu sources or run apt-get update.

This is an APT CLI milestone, not a signed-repository release. Release-signature verification and package install/upgrade against a signed GLITCH//CORE archive remain pending until a native OpenPGP verifier and signed repository metadata/key are implemented.

Trigger by updating this document only after a successful native ARM64 dpkg artifact exists. The workflow selects the latest successful ARM64 dpkg run automatically, or accepts an explicit dpkg run ID when manually dispatched.


## LZ4 chroot terminator regression fix — 24 December 2026

The native ARM64 dpkg checkpoint is published and verified. Inspection found the same stray duplicate `CHROOT` token after the LZ4 chroot here-document in the shared native builder. The builder now has exactly one here-document terminator, and its regression test checks that count. This update retriggers the native ARM64 APT build from the successful dpkg checkpoint.


<!-- CI retrigger 2026-12-24: Run native APT again after LZ4 builder and regression-test repair -->


<!-- CI retrigger 2026-12-24: final rerun after fixing stray LZ4 regression-test fragment -->

## OpenSSL native chroot builder repair — 24 December 2026

Inspection of the ARM64 OpenSSL builder found a malformed SHA-256 smoke-test command and duplicated chroot here-document tail. The ARM64 builder has been aligned with the already validated native multi-architecture implementation, and the regression test now checks the digest pattern, digest file, and single here-document.

<!-- CI retrigger 2026-12-24: rerun native ARM64 APT after OpenSSL builder repair -->

24 December 2026: rerun native ARM64 APT after synchronizing the LZ4 preflight regression test with x86_64. This is a verification rerun; the previous ARM64 APT 3.0.4 installation completed successfully.

24 December 2026 follow-up: LZ4 preflight test repaired. CHROOT delimiter count now uses a plain grep count without nested test parsing; duplicate trailing test body removed. Rerun after this commit validates the corrected test.

Final LZ4 regression assertion: the builder has one here-document, represented by two literal CHROOT markers (opening and closing). The preflight now expects exactly two matches.
