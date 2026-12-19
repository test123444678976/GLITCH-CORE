# GLITCH//CORE — native x86_64 APT 3.0.4 trigger

This file starts the follow-on APT workflow on feature/mate-desktop. It restores only a successful native x86_64 dpkg checkpoint, builds OpenSSL and LZ4 inside the LFS rootfs, verifies the pinned upstream triehash script, then builds and installs APT 3.0.4 in the native LFS chroot. It initializes the target APT configuration with an empty sources.list and insecure repositories disabled.

The resulting checkpoint is an APT CLI milestone, not yet a signed-repository release. The workflow verifies apt-get, apt-cache, apt-config, HTTP method and dpkg architecture. It deliberately does not enable external Debian/Ubuntu sources or run apt-get update. APT Release signature verification and install/upgrade operations against a signed GLITCH//CORE archive remain blocked until a native OpenPGP verifier and signed repository metadata/key are implemented.

Trigger by updating this document only after a successful native x86_64 dpkg artifact exists. The workflow selects the latest successful run automatically, or accepts an explicit dpkg run ID when manually dispatched.
