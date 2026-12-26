# GLITCH//CORE — native x86_64 APT 3.0.4 trigger

This file starts the follow-on APT workflow on feature/mate-desktop. It restores only a successful native x86_64 dpkg checkpoint, builds OpenSSL and LZ4 inside the LFS rootfs, verifies the pinned upstream triehash script, then builds and installs APT 3.0.4 in the native LFS chroot. It initializes the target APT configuration with an empty sources.list and insecure repositories disabled.

The resulting checkpoint is an APT CLI milestone, not yet a signed-repository release. The workflow verifies apt-get, apt-cache, apt-config, HTTP method and dpkg architecture. It deliberately does not enable external Debian/Ubuntu sources or run apt-get update. APT Release signature verification and install/upgrade operations against a signed GLITCH//CORE archive remain blocked until a native OpenPGP verifier and signed repository metadata/key are implemented.

Trigger by updating this document only after a successful native x86_64 dpkg artifact exists. The workflow selects the latest successful run automatically, or accepts an explicit dpkg run ID when manually dispatched.


## Native x86_64 dpkg checkpoint published — 21 December 2026

Native x86_64 dpkg run `50875876685` completed successfully. It restored the verified libmd LFS checkpoint, built Ninja/Pkgconf, xxHash, CMake 4.5.1 and Berkeley DB 5.3.28 inside the target LFS chroot, then compiled and installed dpkg 1.23.11. The target's own dpkg executables and readable initial package database passed verification. The artifact `glitch-core-lfs-chapter8-dpkg-x86_64` is published (6,124,309,646 bytes). This update starts the native x86_64 APT 3.0.4 workflow from that artifact; APT itself is not yet installed until the new run passes its dependency builds, target CLI smoke tests and checkpoint upload.


## Final pre-Christmas APT run — 23 December 2026

Re-trigger the native x86_64 APT workflow using the verified, unexpired dpkg checkpoint from run `50875876685`. The workflow must pass its real temporary .deb install/query/remove/purge test, native OpenSSL and LZ4 builds, APT 3.0.4 compilation, CLI/TLS checks, and checkpoint packaging before this milestone is called complete.


## OpenSSL native builder shell correction — 23 December 2026

The APT workflow successfully restored the dpkg checkpoint and passed the real temporary .deb install/query/remove/purge smoke test. OpenSSL 3.5.10 compiled, passed its upstream test suite, and installed its headers, libraries, provider module and CLI. The post-install target SHA-256 smoke-test block then failed because a grep expression had an unterminated quote, and a duplicated trailing fragment remained after the first here-document terminator. Both shell defects are corrected in `scripts/lfs/build-lfs-openssl.sh`; the native builder regression test runs `bash -n` before expensive work. This update retriggers the APT workflow from the existing dpkg checkpoint.


## OpenSSL SHA-256 smoke-test correction — 23 December 2026

A final source inspection found that the previous OpenSSL shell correction had not fully separated the digest assertion from the cleanup command. The builder now requires the complete `SHA2-256(...) = <64 hex>` output line and removes the temporary probe files on the following command. This is committed as `8d921c7b3aaca30d0d68027c75fed0983c8b096d`; the push to this trigger document starts a fresh APT workflow so the corrected script is checked before the expensive native build.

<!-- CI retrigger 2026-12-24: Re-run native x86_64 APT after repairing OpenSSL smoke test -->


## LZ4 chroot terminator regression fix — 24 December 2026

The latest APT attempt restored dpkg and passed its native dpkg smoke test; OpenSSL and LZ4 compiled and installed successfully. The workflow then exposed a stray duplicate `CHROOT` token after the LZ4 chroot here-document, which caused Bash to try executing `CHROOT` as a command. The LZ4 builder now has exactly one here-document terminator, and its regression test explicitly checks that count. This update retriggers the native x86_64 APT build from the successful dpkg checkpoint.


<!-- CI retrigger 2026-12-24: Run native APT again after LZ4 builder and regression-test repair -->


<!-- CI retrigger 2026-12-24: final rerun after fixing stray LZ4 regression-test fragment -->

24 December 2026: rerun native x86_64 APT after repairing the LZ4 preflight regression test. The test now counts the single CHROOT terminator using a separate variable and no longer contains a duplicated test body.

24 December 2026 follow-up: LZ4 preflight test repaired. CHROOT delimiter count now uses a plain grep count without nested test parsing; duplicate trailing test body removed. Rerun after this commit validates the corrected test.

Final LZ4 regression assertion: the builder has one here-document, represented by two literal CHROOT markers (opening and closing). The preflight now expects exactly two matches.


<!-- CI retrigger 2026-12-26: execute the active x86_64 / Raspberry Pi 5 build pipeline after current fixes -->
