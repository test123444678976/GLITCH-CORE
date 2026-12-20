# GLITCH//CORE Raspberry Pi 4B — LFS Chapter 8.3–8.8 native ARM64 base

This workflow continues from a verified native ARM64 Chapter 7 rootfs checkpoint and builds the first final-system Chapter 8 foundation on a native AArch64 runner.

Build order:
1. Man-pages 6.18
2. IANA-etc 20260805
3. Glibc 2.44 (final Chapter 8 runtime)
4. libmd 1.3.0 (built only after final Glibc, required by dpkg)
5. Zlib 1.3.2
6. Bzip2 1.0.8
7. Xz 5.8.3

All package builders run inside the target LFS chroot except IANA-etc, which installs verified architecture-independent data files. The target rootfs is checked for its AArch64 loader, native library outputs, package markers and native GCC triplet before the checkpoint is packaged.

The input Chapter 7 run is selected automatically from the latest successful ARM64 workflow unless a specific run ID is supplied manually. Its branch, workflow name, result and artifact are verified before download.

The uploaded artifact is `glitch-core-lfs-chapter8-base-arm64`. It is a rootfs checkpoint for further package-manager work, not yet a bootable Pi image or complete distribution.


## Regression fixture corrections — 18 December 2026

The first Chapter 8 run restored the 4.34 GB Chapter 7 checkpoint, verified all nine official source archives against the LFS 13.1-systemd checksum manifest, and stopped during the architecture helper regression test. The regression script and helper had retained literal backslashes before Bash parameter expansion, causing the helper path to resolve incorrectly. Those expansions are now corrected. The IANA-etc install fixture also includes an AArch64 loader so it exercises the same native-runner gate as the Raspberry Pi build. This update reruns the complete native ARM64 Chapter 8.3–8.8 sequence, including final Glibc before libmd.


## Verified Chapter 7 checkpoint available — 18 December 2026

Native ARM64 Chapter 7 run `50290706511` completed successfully on `feature/arm64-raspberry-pi-4b`. All eight temporary Chapter 7 packages were built inside the native AArch64 LFS chroot, the native tool verification passed, and the checkpoint artifact `glitch-core-lfs-toolchain-chapter7-arm64` was uploaded (artifact ID `17225182025`). This trigger starts the Chapter 8.3–8.8 base workflow from that verified checkpoint. The resulting checkpoint is still an intermediate LFS rootfs, not a bootable Pi image.


## Glibc ARM64 test diagnostics enabled — 19 December 2026

The previous native ARM64 Glibc 2.44 build completed compilation but `make check` reported six failing tests. The build was correctly stopped and the rootfs checkpoint was not published. The Chapter 8 workflow now preserves the full Glibc test log, failed-test list and any collected test files as a short-retention diagnostic artifact even when the Glibc step fails. This update retriggers the native ARM64 Chapter 8 build so the exact failing tests can be identified before deciding whether any environment-specific exception is justified.


## Berkeley DB POSIX mutex probe update — 19 December 2026

The native Berkeley DB builder now passes `-pthread` in CFLAGS and LDFLAGS as well as selecting POSIX mutexes. This ensures configure probes the POSIX 1003.1 mutex API with the required thread compile/link flags. The build remains gated on a real native compile, C put/get/version smoke test and `db_verify`. The current Chapter 8 run did not reach libmd or Berkeley DB because the Glibc test suite reported six failures; those failures are being diagnosed from the preserved test artifact before the Chapter 8 checkpoint is retried.


## ARM64 Glibc C++ runtime preflight — 19 December 2026

The preserved Glibc 2.44 test artifact shows four NPTL C++ tests terminating with SIGTRAP and a fifth C++ thread-local test returning 127. Before spending another full Chapter 8 run on the 6,484-test suite, the native ARM64 Glibc builder now records the target GCC thread model and runs a small C++17 probe inside the LFS chroot. The probe exercises std::thread, exception handling and thread_local using the target /usr/lib runtime. It does not suppress or waive any Glibc test; it provides an earlier diagnostic if the Chapter 6 C++ runtime is incomplete.


## Preserve target C++ runtime probe output — 19 December 2026

The Chapter 8 failure-diagnostics artifact now also includes the target GCC thread-model report and C++ thread/exception smoke-test output. This ensures that a failure before Glibc's NPTL suite still leaves a retrievable diagnostic record. No Glibc test is skipped or reclassified.

## Inspect the exact target C++ runtime — 19 December 2026

The last native ARM64 attempt restored the successful Chapter 7 checkpoint, built Man-pages and IANA-etc, and stopped at the C++ thread/exception preflight because the dynamic loader reported an unversioned /usr/lib/libstdc++.so.6 and could not resolve the thread-state RTTI symbol. The Glibc builder now records the resolved library path, ELF header, full symbol-version table, the thread-state dynamic symbol, and the GCC runtime search paths in glibc-2.44-cxx-runtime-inspection.txt. The file is added to the failure-diagnostics artifact. This update reruns Chapter 8 from the verified Chapter 7 checkpoint; it does not bypass the C++ preflight or waive any Glibc tests.

## Verified corrected ARM64 Chapter 7 checkpoint — 20 December 2026

Native ARM64 Chapter 7 run [#50517954385](https://github.com/test123444678976/GLITCH-CORE/actions/runs/50517954385) completed successfully on `feature/arm64-raspberry-pi-4b`. All eight temporary packages passed their native AArch64 verification, and the checkpoint artifact `glitch-core-lfs-toolchain-chapter7-arm64` was uploaded (artifact ID `17322907076`, approximately 4.34 GB). This is the input for the next Chapter 8.3–8.8 native build.

Before spending time on the full Glibc build and test suite, the Chapter 8 restore step now checks that the Chapter 6 POSIX libstdc++ runtime actually exports `_ZTINSt6thread6_StateE` and the `GLIBCXX_3.4.22` version table. This catches any stale Chapter 5 SONAME link immediately after restoring the checkpoint. The workflow retains all Glibc tests; none are skipped or waived. The checkpoint remains an intermediate LFS rootfs, not a bootable Pi image.


## Chapter 8 restore preflight: avoid readelf/grep SIGPIPE and execute target C++ runtime — 20 December 2026

The latest Chapter 8 attempt restored and unpacked the published 4.34 GB Chapter 7 artifact, but stopped in the restore-time libstdc++ fast-fail check before any Chapter 8 source build. The check used `readelf | grep -q` under `pipefail`, which can report failure when grep exits early and readelf receives SIGPIPE. The restore check now captures the complete `readelf` outputs before checking for the Chapter 6 POSIX thread-state RTTI symbol and GLIBCXX version namespace, matching the safe validation style already used by the normalizer.

More importantly, the restore step now compiles and executes a native AArch64 C++17 probe inside the restored LFS chroot. It exercises `std::thread`, exception handling and `thread_local` before downloading/building Glibc. A failure is fatal and reports the exact checkpoint stage; no Glibc tests are skipped or waived. This retries Chapter 8 from the verified Chapter 7 artifact `17322907076`.


## Use the native C++ runtime test as the release gate — 20 December 2026

The restore-time inspection of Chapter 7 artifact `17322907076` confirms that the Chapter 6 versioned runtime `libstdc++.so.6.0.36` is promoted into `/usr/lib`, but the resolved shared object does not expose the particular internal RTTI name `_ZTINSt6thread6_StateE` in its dynamic symbol table. The previous workflow treated that name as mandatory and stopped before running the actual C++ program.

That symbol is now recorded as diagnostic information, not treated as an ABI release gate. The workflow retains the ELF header and complete symbol/version tables, then compiles and executes a native AArch64 C++17 program inside the restored LFS chroot. The program must pass `std::thread`, exception-unwinding and `thread_local` checks. Both compiler output and runtime output are saved as failure diagnostics. No Glibc test is skipped or waived; the Chapter 8 build proceeds only after the actual runtime probe passes.


## Keep GCC backup files outside ldconfig search paths — 20 December 2026

The Chapter 7 log showed `ldconfig -n /usr/lib` scanning the preserved `libstdc++` GDB helper backup as though it were part of the library directory. The old normalizer stored Chapter 5 runtime backups and /usr/lib64 duplicates beside the live libraries, under names that still began with `libstdc++`. These files are now moved to `/sources/arm64-runtime-backups/`, outside the dynamic-linker search path. The operation is idempotent and migrates backups already present in an existing Chapter 7 checkpoint.

The Chapter 8 restore step now runs the corrected normalizer immediately after unpacking the Chapter 7 artifact, repairing the SONAME link before the C++17 thread/exception/TLS probe. The regression suite checks that no backup suffix remains in `/usr/lib`, verifies preservation under the backup directory, exercises stale-SONAME recovery and runs the normalizer twice. This update retriggers the Chapter 8 workflow from artifact `17322907076`; no Glibc checks are skipped.
