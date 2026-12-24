# GLITCH//CORE Raspberry Pi 4B — native ARM64 dpkg installation

This workflow consumes a successful Chapter 8 base checkpoint containing final Glibc, native libmd, Zlib, Bzip2 and Xz. It then builds dpkg 1.23.11 inside the AArch64 LFS chroot on a native ARM64 runner.

The workflow verifies the source SHA-256 from `config/package-manager-sources.lock`, runs preflight fixtures for amd64 and arm64, checks the target rootfs prerequisites, initializes `/var/lib/dpkg`, and verifies that `dpkg --print-architecture` reports `arm64`.

The artifact `glitch-core-lfs-chapter8-dpkg-arm64` is published only after the native dpkg binaries, database and provenance are verified. This is not yet a full APT integration or a bootable Raspberry Pi image.


## Native xxHash dependency added — 18 December 2026

The dpkg rootfs workflow now also installs xxHash 0.8.4 natively inside the target LFS chroot, after Ninja/Pkgconf and before dpkg. It verifies the pinned SHA-256, builds the target library and `xxhsum`, links and runs a native C consumer, and requires the completion marker in the final dpkg checkpoint. This prepares another mandatory APT 3.0.4 dependency; it does not mean APT itself is installed yet.


## Berkeley DB 5.3 native build and heredoc cleanup — 20 December 2026

The common Berkeley DB 5.3.28 native builder now completes its GNU C17 compilation and pthread setup with one explicit target compiler. Its rootfs C test uses `DB_THREAD`, then verifies the database with `db_verify`. The x86_64 run proved those steps pass; its final shell failure was caused by a duplicate standalone `CHROOT` line after the host-side provenance block. The same duplicate line was present in the ARM64 copy and has now been removed here as well. The Berkeley DB test script checks for exactly one heredoc terminator, so both architecture branches detect this class of shell error before the expensive build.


## Chapter 8 checkpoint selection and dpkg database validation — 21 December 2026

Native ARM64 Chapter 8 run `50673389354` completed successfully, including final Glibc 2.44, native libmd 1.3.0, Zlib, Bzip2 and Xz, and published `glitch-core-lfs-chapter8-base-arm64` (about 5.15 GB). The first dpkg attempt stopped before download because its selector queried the Chapter 8 run list with a status filter that failed to select the available successful checkpoint. The selector now searches the completed results by exact workflow path, branch, conclusion and workflow name, and verifies the artifact before download; it also has the known-good Chapter 8 run as a fallback which is subjected to the same verification.

A fresh dpkg database may have an empty `status` file before the first .deb is registered. ARM64 verification therefore checks that the file exists and is readable through the target `dpkg-query`, rather than requiring it to contain a fabricated package entry. This documentation update retriggers the native ARM64 dpkg workflow against the verified Chapter 8 rootfs.


## ARM64 Ninja/Pkgconf bootstrap source archives — 21 December 2026

The latest native ARM64 dpkg attempt selected and restored the successful Chapter 8 rootfs, then failed at the Ninja/Pkgconf prerequisite because the Chapter 8 artifact did not contain the three temporary build-tool source archives. The dpkg workflow now downloads Ninja 1.13.2, Meson 1.12.0 and Pkgconf 3.0.5 from the exact URLs in the rootfs's official LFS `wget-list`, requires exactly one URL per filename, and verifies each archive against the official LFS `md5sums` manifest using `verify-lfs-archive.sh` before entering the native target chroot. No target files are installed from the host. This documentation update triggers a fresh ARM64 dpkg run from the verified Chapter 8 base.


## ARM64 CMake bootstrap OpenSSL dependency fix — 21 December 2026

The latest native ARM64 dpkg run restored the verified Chapter 8 rootfs, built Ninja/Pkgconf and xxHash successfully, then reached CMake 4.5.1 and failed during its initial configure because CMake's bundled curl required OpenSSL headers/libraries that are intentionally not installed until the APT dependency stage. The x86_64 CMake build already succeeded with `-DCMAKE_USE_OPENSSL=OFF`; the ARM64 builder now uses the same explicit bootstrap option, and its regression test requires that option to be present. This keeps the build-tool stage independent of OpenSSL while the separate native APT workflow later builds OpenSSL 3.5.10 for HTTPS support. This documentation update triggers a fresh ARM64 dpkg attempt from the verified Chapter 8 base.


## Final pre-Christmas ARM64 dpkg retry — 23 December 2026

Re-run native ARM64 dpkg installation from the verified and unexpired Chapter 8 base checkpoint `50673389354`. Require the native ARM64 runner assertion, all build prerequisite checks, dpkg architecture/database validation, the real temporary .deb install/query/remove/purge smoke test, and publication of `glitch-core-lfs-chapter8-dpkg-arm64`. Only after that checkpoint succeeds should `.github/workflows/arm64-pi4-apt.yml` be triggered.


## Berkeley DB ARM64 configure triplet correction — 23 December 2026

The latest native ARM64 run restored Chapter 8 and successfully built Ninja/Pkgconf, xxHash and CMake. Berkeley DB 5.3.28 reached its upstream configure step but the release's bundled 2011 `config.guess` could not identify the modern hosted Linux kernel, so configure stopped before compilation. The builder now passes the verified target triplet from `native-lfs-architecture.sh` explicitly as `--build="$BUILD_TRIPLET"` inside the target chroot, and the regression test requires this argument. This avoids relying on the obsolete bundled guess script and preserves native AArch64 compilation. This update retriggers ARM64 dpkg from the existing Chapter 8 checkpoint.


## Berkeley DB regression-test grep correction — 23 December 2026

The ARM64 target validation caught a test-harness issue before any expensive compilation: GNU grep interpreted the configure option beginning with `--` as its own command-line option. The regression test now uses grep's explicit end-of-options marker (`--`) before the literal pattern. The Berkeley DB builder itself already passes the explicit target triplet. This documentation update starts another native ARM64 dpkg run.


## Berkeley DB regression assertion cleanup — 23 December 2026

The ARM64 Berkeley DB regression test now checks the native `--build` triplet and the explicit `/usr/bin/gcc` selection as two independent assertions. This removes a duplicated unreachable failure clause and makes a compiler-selection regression fail with the correct diagnostic. The change is committed as `54296303e259619a925d768a955833425a1057a8`; this document update starts a fresh native ARM64 dpkg run.

<!-- CI retrigger 2026-12-24: Re-run native ARM64 dpkg after correcting Berkeley DB build triplet -->
