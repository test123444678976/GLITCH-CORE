# GLITCH//CORE ARM64 — native APT 3.0.4 trigger

This file starts the follow-on Raspberry Pi 4B workflow on feature/arm64-raspberry-pi-4b. It restores only a successful native ARM64 dpkg checkpoint, builds OpenSSL and LZ4 inside the AArch64 LFS rootfs, verifies the pinned upstream triehash script, then builds and installs APT 3.0.4 using the native ARM64 LFS toolchain.

The workflow initializes APT with architecture arm64, an empty sources.list and insecure repositories disabled. It verifies apt-get, apt-cache, apt-config, the HTTP method and dpkg architecture. It deliberately does not enable Debian/Ubuntu sources or run apt-get update.

This is an APT CLI milestone, not a signed-repository release. Release-signature verification and package install/upgrade against a signed GLITCH//CORE archive remain pending until a native OpenPGP verifier and signed repository metadata/key are implemented.

Trigger by updating this document only after a successful native ARM64 dpkg artifact exists. The workflow selects the latest successful ARM64 dpkg run automatically, or accepts an explicit dpkg run ID when manually dispatched.


## LZ4 chroot terminator regression fix — 24 December 2026

The native ARM64 dpkg checkpoint is published and verified. Inspection found the same stray duplicate `CHROOT` token after the LZ4 chroot here-document in the shared native builder. The builder now has exactly one here-document terminator, and its regression test checks that count. This update retriggers the native ARM64 APT build from the successful dpkg checkpoint.


<!-- CI retrigger 2026-12-24: Run native APT again after LZ4 builder and regression-test repair -->


<!-- CI retrigger 2026-12-24: final rerun after fixing stray LZ4 regression-test fragment -->
