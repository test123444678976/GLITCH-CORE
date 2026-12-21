# GLITCH//CORE x86_64 — native LFS dpkg installation

This workflow consumes a successful native libmd rootfs checkpoint and builds dpkg 1.23.11 inside the target LFS chroot. It does not use Ubuntu's dpkg binaries and does not install host packages into the target.

The builder requires libmd plus the LFS zlib, bzip2 and xz checkpoints. It configures and compiles dpkg in the target, installs it under /usr, initializes the administrative database at /var/lib/dpkg, and verifies the native architecture.

## Source checkpoint

The workflow selects the latest successful run of `lfs-extra-libmd-x86_64.yml` when triggered by a documentation push. A manual run may provide a specific `libmd_run_id`.

The artifact `glitch-core-lfs-chapter8-dpkg-x86_64` is published only after the installed dpkg executables, native architecture, initialized database and packaged checkpoint are verified.

This is not yet a complete APT installation: apt-get, apt-cache, repository metadata and signed repository integration remain separate work.


## Native libmd checkpoint published — 18 December 2026

The native x86_64 libmd workflow completed successfully in run [#50075834844](https://github.com/test123444678976/GLITCH-CORE/actions/runs/50075834844). Its artifact `glitch-core-lfs-extra-libmd-x86_64` is published (5,785,559,257 bytes) and passed the target-rootfs library and native consumer checks. This update triggers the dpkg 1.23.11 build from that checkpoint.


## x86_64 checkpoint metadata key correction — 18 December 2026

The first native dpkg attempt restored and checksum-verified the 5.79 GB libmd artifact, then stopped at the checkpoint metadata assertion. The actual x86_64 LFS source preparation writes `LFS_VERSION=13.1-systemd` (not `LFS_BOOK`); the restore guard now checks the key written by `scripts/build-lfs.sh`. This update retriggers dpkg from the same verified native libmd checkpoint.


## Native Pkgconf prerequisite added — 18 December 2026

The first target dpkg build reached configure and stopped because the LFS rootfs had no `pkg-config`. Both x86_64 and ARM64 dpkg workflows now first build Ninja 1.13.2 natively from the LFS Python bootstrap, then build Pkgconf 3.0.5 with its Meson bootstrap inside the same target rootfs, run the upstream Ninja test suite, install `pkgconf` and the `pkg-config` symlink, and verify zlib metadata through the new tool.

The dpkg builder now refuses to run without the Pkgconf completion marker and native executable. This documentation update triggers a fresh x86_64 dpkg build from the verified libmd checkpoint.


## Native xxHash dependency added — 18 December 2026

The dpkg rootfs workflow now also installs xxHash 0.8.4 natively inside the target LFS chroot, after Ninja/Pkgconf and before dpkg. It verifies the pinned SHA-256, builds the target library and `xxhsum`, links and runs a native C consumer, and requires the completion marker in the final dpkg checkpoint. This prepares another mandatory APT 3.0.4 dependency; it does not mean APT itself is installed yet.


## xxHash 0.8.4 added to the native dpkg checkpoint — 18 December 2026

The x86_64 dpkg workflow now downloads and verifies xxHash 0.8.4 from the pinned SHA-256 lock, builds it inside the LFS rootfs, runs its native shared-library consumer and `xxhsum` smoke test, and requires the xxHash marker before dpkg. The resulting dpkg checkpoint will include libmd, Pkgconf, xxHash, zlib, bzip2 and Xz for the next APT integration stage.


## xxHash target install verification fix — 18 December 2026

The first xxHash 0.8.4 build compiled and installed the library and command-line tool, but the final smoke check was too strict about the filename used to label standard input. The builder now sends a named input file to `xxhsum`, verifies a non-empty digest and the reported 0.8.4 version, and pins all install directories explicitly to the LFS merged-`/usr` layout (`/usr/lib`, `/usr/include`, `/usr/bin`). The dpkg preflight fixtures also include the xxHash marker, header, library and executable.

This update triggers a fresh x86_64 dpkg run from the verified native libmd checkpoint. It will install Ninja/Pkgconf, xxHash and dpkg inside the target LFS rootfs; APT itself remains a separate build/integration step.


## xxHash version smoke-test stream correction — 18 December 2026

The latest native xxHash target build compiled and installed the library, headers and `xxhsum`; its only remaining failure was the final version check because `xxhsum --version` writes its version line to stderr. The builder now captures both stdout and stderr. The x86_64 dpkg workflow is retriggered from the verified libmd rootfs checkpoint and must still complete the xxHash and dpkg target checks before publishing the dpkg artifact.


## Native CMake and GCC 16 compatibility update — 18 December 2026

The target dpkg workflow now builds CMake 4.5.1 natively inside the LFS rootfs after Ninja/Pkgconf and xxHash, and verifies `cmake`, `ctest` and `cpack` before packaging the dpkg checkpoint. CMake's pinned source and native builder are also covered by the architecture-neutral preflight tests.

The latest native dpkg attempt reached the dpkg 1.23.11 compilation after successfully building Ninja/Pkgconf and xxHash, but GCC 16 rejected `free()` in `lib/dpkg/log.c` because that source file omitted `<stdlib.h>`. Both architecture branches now carry a narrow, idempotent source-compatibility helper that adds the missing standard header only when the expected include anchor and `free(log_file)` call are present. Regression tests cover the exact patch, idempotence, unexpected source layouts, symlink rejection and host-root rejection. The dpkg builder checks and records the helper and its SHA-256 before applying it within the LFS chroot.

This trigger starts a fresh x86_64 target dpkg build with CMake 4.5.1 and the GCC 16 source fix. The dpkg artifact will still be published only after the actual build, tests, native architecture checks and database initialization pass. APT itself is not yet installed.


## Retry after checksum-manifest newline correction — 18 December 2026

A native x86_64 dpkg attempt restored the libmd rootfs and successfully built Ninja 1.13.2, Pkgconf 3.0.5 and xxHash 0.8.4. It then stopped at CMake source verification because the workflow emitted a literal backslash-n in the checksum manifest path. The checksum itself and source URL were not reported as invalid. The x86_64 and ARM64 dpkg workflows have both been corrected to emit the standard checksum line ending. This commit intentionally retriggers the x86_64 workflow; no dpkg or APT target-installation success is claimed yet.


## CMake bootstrap OpenSSL host-dependency correction — 19 December 2026

The latest native x86_64 dpkg pipeline restored the verified libmd checkpoint and passed Ninja, Pkgconf and xxHash. CMake 4.5.1 configuration then stopped because the target LFS rootfs does not yet contain OpenSSL development files. The CMake bootstrap is now explicitly configured with `-DCMAKE_USE_OPENSSL=OFF` for this build-tool stage; this does not claim that OpenSSL is present in GLITCH//CORE or remove the requirement to provide TLS support for the eventual APT/repository stack. This documentation update retriggers the native dpkg pipeline.


## Berkeley DB 5.3.28 POSIX mutex selection — 19 December 2026

The first native x86_64 Berkeley DB build reached its configure stage after CMake 4.5.1 completed, but Berkeley DB selected the removed UNIX/FCNTL mutex implementation and stopped with an explicit configure error. The native LFS builder now passes the upstream-supported `--enable-posixmutexes` option so Berkeley DB uses the POSIX pthread mutex interface available in the LFS Glibc. This is applied to both x86_64 and ARM64 builders; it does not skip the database build or its native put/get/version and db_verify checks. This documentation update retriggers the x86_64 dpkg pipeline from the verified libmd checkpoint.


## Berkeley DB POSIX mutex probe — 19 December 2026

The first retry selected POSIX mutexes but Berkeley DB's configure probe could not detect the POSIX 1003.1 mutex interfaces. The native LFS configure invocation now supplies `-pthread` in both CFLAGS and LDFLAGS, so the feature probe uses the compiler and linker thread semantics required by the POSIX mutex API. The actual build and native database smoke tests remain mandatory. This update retriggers the x86_64 dpkg pipeline.


## Berkeley DB pthread library link correction — 19 December 2026

The POSIX mutex configure probe still failed after adding the compiler's `-pthread` mode. Berkeley DB 5.3's installation guidance notes that forcing POSIX mutexes may also require the pthread library on the configure link line. The native LFS builder now explicitly supplies `LIBS=-lpthread` alongside `-pthread` and `--enable-posixmutexes`. The next run will verify whether the final LFS Glibc provides the expected pthread link interface; no database build success is claimed until the native smoke test passes.

## Explicit Berkeley DB thread-only POSIX mutex backend — 19 December 2026

The latest native configure run still rejected Berkeley DB 5.3's automatic POSIX mutex probes even with -pthread and -lpthread. The builder now selects Berkeley DB's upstream-recognized POSIX/pthreads/private backend explicitly. This supports threads within one process, not multiple processes sharing the same Berkeley DB environment; that limitation is recorded in the rootfs build-info. The runtime smoke test now opens the database with DB_THREAD and still requires a successful native put/get/version test plus db_verify. This documentation update retriggers the native x86_64 dpkg workflow; it does not claim that dpkg or APT is installed yet.

## Berkeley DB GCC 15/16 C23 callback compatibility — 19 December 2026

The latest native x86_64 dpkg run completed Ninja, Pkgconf and xxHash and got past the CMake bootstrap, but the native Berkeley DB 5.3.28 compile failed in `src/env/env_config.c`: GCC treated legacy callback pointers as incompatible because GCC 15+ defaults to GNU C23, where empty parameter lists now mean no parameters. The fix is narrowly scoped to Berkeley DB: compile this legacy source in GNU C17 mode (`-std=gnu17`), keep the documented private POSIX pthread mutex backend (`--with-mutex=POSIX/pthreads/private`), and retain the `DB_THREAD` put/get smoke test plus `db_verify`. This does not disable compiler warnings globally or bypass the DB checks. The workflow is retriggered from the existing verified native libmd rootfs checkpoint; dpkg is not yet installed until the run succeeds.


## Berkeley DB compiler probe and configure diagnostics — 20 December 2026

The latest native x86_64 dpkg retry built Ninja, Pkgconf, xxHash and CMake successfully. Berkeley DB 5.3.28 reached its configure step with the documented private POSIX pthread mutex backend and GNU C17 compatibility mode, but the configure script could not create its first test executable. The builder now forces the target compiler to `/usr/bin/gcc`, compiles and executes a small native pthread create/join program before configure, and prints the complete Berkeley DB `config.log` if configure still fails. This separates a target compiler/linker problem from Berkeley DB's own probes and preserves the exact failure evidence. It does not weaken compiler checks or bypass the Berkeley DB put/get and `db_verify` tests. This update retriggers the native dpkg workflow from the verified libmd checkpoint.


## Supersede pre-GNU17 native dpkg attempts — 20 December 2026

A previous retry was queued behind an attempt created before the compiler dialect correction. The x86_64 native dpkg workflow now allows the newest attempt to supersede older runs in the same concurrency group, preventing a known-obsolete Berkeley DB C23/GNU14 configuration from delaying the corrected GNU C17 build. The current target build still starts from the verified native libmd checkpoint and retains all native build and runtime tests.


## Berkeley DB target build passed; remove duplicate chroot terminator — 20 December 2026

The latest native x86_64 dpkg run compiled and installed Berkeley DB 5.3.28 inside the LFS rootfs. Its C smoke test passed with `DB_THREAD`, the native put/get/version checks passed, and `db_verify` succeeded. The workflow then failed only after the Berkeley DB builder had completed because a second, stray `CHROOT` line remained after the host-side checkpoint marker/provenance section. That duplicate terminator is removed, and the Berkeley DB regression suite now requires exactly one here-document terminator so this shell error cannot recur. This update retriggers dpkg from the verified libmd checkpoint; the next run should re-build the same database dependency, then continue to dpkg itself.


## Retry after Berkeley DB target install succeeded but shell terminator failed — 20 December 2026

The latest native x86_64 LFS run reached the actual Berkeley DB 5.3.28 installation. The shared libraries and utilities installed into the target; the native C smoke test passed with `DB_THREAD`, the put/get/version checks passed, and `db_verify` reported successful verification. The job then exited 127 because the builder had one extra standalone `CHROOT` line after its host-side provenance block. That stray command is removed. The Berkeley DB regression script now also checks the builder has exactly one heredoc terminator, and its own shell syntax was corrected on both architecture branches. This update starts a fresh dpkg build from the verified native libmd checkpoint.


## Berkeley DB preflight test deduplication — 20 December 2026

The native Berkeley DB target build itself passed (GNU C17, POSIX pthreads, DB_THREAD put/get/version test and db_verify). The subsequent regression run exposed a duplicate tail block in `test-lfs-berkeleydb.sh`: the intended single-CHROOT guard was present near the top, but an incomplete repeated copy had been appended after the final test summary. The duplicate tail is removed; the script now ends immediately after its success summary while retaining all intended source-pin, compiler-dialect, target-preflight and single-heredoc checks. This update retriggers the native x86_64 dpkg workflow and the project validation on the corrected branch.


## dpkg installed successfully; make final rootfs verification diagnostic — 20 December 2026

Native x86_64 run [#50675016381](https://github.com/test123444678976/GLITCH-CORE/actions/runs/50675016381) reached the end of `build-lfs-dpkg.sh`: dpkg 1.23.11 compiled and installed inside the LFS rootfs, initialized `/var/lib/dpkg/status`, reported architecture `amd64`, and the builder wrote its completion marker. The following workflow verification step failed with exit code 1 but did not print which assertion was false. It did not reach checkpoint packaging or artifact upload.

The verification step now reports each marker, executable, library, architecture and build-info check independently. The CMake version check captures output before matching it, avoiding a fragile pipe under `pipefail`. On failure the step prints the exact dpkg provenance file. This update reruns the native workflow from the verified libmd checkpoint; the compiler, CMake and Berkeley DB builds still need to pass again before a successful dpkg checkpoint is published.


## Hosted Ubuntu Microsoft feed 403 workaround — 20 December 2026

A recent x86_64 host-side staging run failed before compiling dpkg/APT because `apt-get update` received HTTP 403 from the runner image's third-party `packages.microsoft.com` feed. GLITCH//CORE's build dependencies are available from the Ubuntu archive; the Microsoft feed is not required. The x86_64 dpkg, APT and package-manager staging workflows now disable only that feed within the ephemeral GitHub-hosted runner before updating/installing host build tools. No repository configuration is changed in the LFS target rootfs, and no Microsoft/Ubuntu binary is copied into GLITCH//CORE. The native dpkg workflow is retriggered with the diagnostic final verification step.

 
## Fresh dpkg status database is valid — 21 December 2026

The latest native x86_64 dpkg run completed the full LFS compile/install stage, then the separate workflow verification failed solely because it required `/var/lib/dpkg/status` to be non-empty. A fresh dpkg installation with no .deb packages registered is allowed to have an empty status file. The verification now checks that the file exists and that the target's own `dpkg-query --admindir=/var/lib/dpkg -W` can read it. This preserves the real database-readability check without inventing a package record for the LFS base. The docs trigger starts a fresh native x86_64 build from the verified libmd checkpoint.
