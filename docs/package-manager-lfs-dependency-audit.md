# GLITCH//CORE — LFS package-manager dependency audit

Status: engineering audit / planning document. This file does not claim that dpkg or APT has been built inside the target LFS rootfs.

Target: x86_64, LFS 13.1-systemd, branch `feature/mate-desktop`.

## Why the current CI artifacts are not enough

The current `scripts/lfs/build-dpkg.sh` and `scripts/lfs/build-apt.sh` compile with the Ubuntu CI host toolchain and install into isolated `DESTDIR` staging directories. Their provenance correctly records `install_mode=DESTDIR`. The staging audit explicitly does not prove compatibility with the LFS rootfs.

These scripts are useful host-side source/build checks, but they must not be used as the target installation path. A target builder must compile against libraries and headers inside the LFS system and install from inside a controlled chroot.

## Upstream dependency inventory

The lists below are derived from the upstream source package metadata for the exact pinned versions. Debian's build-dependency metadata is a reference inventory, not an instruction to use Debian binary packages or Debian as the GLITCH//CORE base. Some dependencies are conditional, test-only, documentation-only, or optional features; the target build must verify the actual upstream configure/CMake checks before selecting feature flags.

### dpkg 1.23.11

Upstream source metadata lists these principal build dependencies:

- pkgconf
- gettext (needed for NLS support)
- po4a (documentation/translation tooling)
- libmd
- zlib
- bzip2
- liblzma / Xz
- libzstd
- libselinux (platform-conditional)
- ncurses (used when building dselect)
- bzip2, xz-utils and zstd command-line tools for functional tests

The current Chapter 8 manifest already pins zlib 1.3.2, bzip2 1.0.8, Xz 5.8.3, Zstd 1.5.7, ncurses 6.6, gettext 1.0 and pkgconf 3.0.5. This is not proof that all corresponding target builders have completed successfully.

Important source-level details:
- dpkg probes libmd and its MD5 API; this must be resolved rather than silently ignored.
- SELinux and dselect are separately detected features. If GLITCH//CORE chooses to disable either, the exact supported configure option must be verified against the pinned 1.23.11 source before it is added to a build script.
- Keep the functional test suite enabled where its prerequisites are available; do not treat a successful compile alone as validation.

### APT 3.0.4 — exact source checks

The exact pinned APT 3.0.4 source has been checked against Debian's versioned source metadata and its own CMake files (links below). This replaces the earlier broad dependency list.

**Required by APT's CMake configuration:**
- CMake 3.13 or newer. CMake 4.5.1 is now pinned in `config/lfs-extra-sources.lock` with an architecture-neutral native LFS builder and preflight; target installation is pending the live dpkg workflows.
- Perl, plus the dpkg-architecture command used to determine the package architecture.
- The triehash executable; CMake stops with an error when it is absent.
- Berkeley DB 5.3.28; pinned with SHA-256 in `config/lfs-extra-sources.lock` and built natively by `scripts/lfs/build-lfs-berkeleydb.sh`. The target builder runs a native C put/get/version smoke test and `db_verify`; installation remains pending until the target checkpoint succeeds.
- OpenSSL; CMake calls find_package(OpenSSL REQUIRED).
- zlib, bzip2, Xz/LZMA and LZ4; all are required by CMake.
- xxHash 0.8.4; source is now pinned in `config/lfs-extra-sources.lock` and a native target builder/preflight exists at `scripts/lfs/build-lfs-xxhash.sh` / `scripts/lfs/test-lfs-xxhash.sh`. Target installation remains pending a successful rootfs build artifact.

**Optional feature libraries detected by CMake:**
- Zstandard, systemd, udev and libseccomp. The Debian 3.0.4 source control declares systemd/udev development dependencies for Linux and libseccomp for amd64/arm64, so the GLITCH//CORE profile should enable and verify these where possible rather than silently accepting a reduced feature set.

**HTTPS and repository signatures:**
- The APT 3.0.4 methods build links its http method against OpenSSL::SSL and creates the https transport link to that method. This source does not require cURL or GnuTLS for the HTTPS method.
- The Debian source metadata accepts sqv (>= 1.3.0) OR gpgv. The GLITCH//CORE target still needs one native OpenPGP verifier and a verified archive key before signed repository updates can be enabled.
- WITH_DOC=OFF can defer documentation-only tooling (DocBook/po4a/xsltproc). The initial target build may disable optional translations/tests only with the disabled features recorded explicitly; integration tests remain a separate release gate.

**Outstanding native dependencies before building APT in the target rootfs:**
1. CMake 3.13+ (not currently in the LFS Chapter 8 package list).
2. Berkeley DB development library and headers.
3. xxHash development library and headers.
4. triehash executable.
5. Native OpenPGP verifier (sqv or gpgv).
6. Confirm that systemd/udev development interfaces and libseccomp are present and enabled in the target profile.

OpenSSL, zlib, bzip2, Xz, LZ4, Zstd, systemd, Perl, Ninja and Pkgconf now have a native target bootstrap builder at `scripts/lfs/build-lfs-pkgconf.sh`, which tests Pkgconf's Ninja test suite and verifies `pkg-config` against zlib metadata. xxHash 0.8.4 has a pinned source and native target builder. The dpkg workflows now sequence these dependencies before dpkg, but successful target installation and checkpoint artifacts are still required. A manifest entry alone is not a completed target package.

**Do not list cURL, GnuTLS or libgcrypt as mandatory APT 3.0.4 build dependencies**: they are not in the exact source Build-Depends list or the CMake required-library checks used for the built-in HTTPS method.

## Required implementation sequence

1. Inspect the exact pinned source archives and record the configure/CMake feature checks for dpkg 1.23.11 and APT 3.0.4.
2. Compare each required library/tool against the LFS Chapter 8 manifest and actual build scripts/checkpoint markers. A manifest entry alone is not a completed package.
3. Add missing LFS-native dependency builders and source locks where needed. Keep versions pinned and verify archive checksums.
4. Implement a dpkg target builder that checks prerequisites, mounts only the required virtual filesystems, builds in the LFS chroot, runs tests, installs into the LFS root, validates executables/libraries, and writes a completion marker only after success.
5. Implement APT after its complete dependency set is present. Verify that HTTPS and OpenPGP verification are enabled for the intended repository transport/security model.
6. Test package lifecycle using a disposable local GLITCH//CORE repository and a harmless test package. Do not enable a public repository until signed Release metadata and trust-key handling are implemented and tested.
7. Make architecture an explicit input to configuration and package metadata. The future ARM64/LXQt Raspberry Pi edition must have its own native ARM64 package-manager build; do not reuse x86_64 binaries.

## Acceptance criteria

- No executable or shared library is copied from Ubuntu into the LFS target.
- The build records source version, source SHA-256, target architecture, configure/CMake options, test results and installation manifest.
- dpkg and APT executables run inside the target chroot and resolve libraries only from the target root.
- A local signed repository can be indexed and verified.
- A disposable package can be installed, queried, upgraded and removed with the target dpkg/APT.
- Negative tests prove that missing prerequisites, invalid checksums, wrong architecture, host-root paths and failed tests prevent installation and completion markers.

## References

- dpkg 1.23.11 source package metadata: https://fossies.org/linux/dpkg/debian/control
- dpkg 1.23.11 configure feature detection: https://sources.debian.org/src/dpkg/1.23.12/configure.ac/
- APT 3.0.4 source package metadata: https://sources.debian.org/src/apt/3.0.4/debian/control
- APT upstream README and integration-test guidance: https://sources.debian.org/src/apt/3.0.4/README.md

The dpkg configure reference currently available upstream is 1.23.12; any configure option taken from it must be checked against the exact pinned 1.23.11 archive before implementation.


## Follow-up verification — 26 November 2026

### Exact dpkg 1.23.11 libmd blocker

A second inspection of the exact dpkg 1.23.11 source archive confirms that libmd is not merely an optional enhancement for this pinned build profile:

- The exact 1.23.11 upstream `debian/control` lists `libmd-dev` as a build dependency.
- The exact 1.23.11 `m4/dpkg-libs.m4` defines `DPKG_LIB_MD`: it checks for `md5.h`, searches for `MD5Init` in libmd, and terminates configuration with `md5 digest functions not found` if no provider is available.
- The repository currently has no libmd source pin or Chapter 8 libmd builder. Therefore a native dpkg build cannot be responsibly implemented by simply reusing the existing host-side staging recipe.

The next concrete dependency task is to add and validate an LFS-native MD5 provider. The preferred path is a pinned libmd source build inside the LFS chroot, with its source checksum, install manifest, smoke test and completion marker. The builder must be based on the exact selected libmd release and its own upstream build instructions.

### Latest CI result for the audit commit

GitHub Actions run 45845142305 (commit `a90529d604667d9adf9ed59e61d2dd7b36e3551e`) completed successfully. All executed validation, host preflight, xorgproto, xtrans, host-side dpkg/APT staging, libdrm and artifact collection jobs succeeded.

The run explicitly skipped:
- rescue ISO build;
- LFS 13.1 source preparation;
- LFS Chapter 5 cross-toolchain build.

The dpkg/APT job's steps confirm that it compiled and staged both packages, audited the staged executables/provenance, smoke-tested them on the CI build host and uploaded staging artifacts. This remains a host-side result, not a target-LFS installation or graphical ISO.


### libmd source candidate identified

The upstream libmd release archive lists libmd 1.3.0 as the latest release available on 26 November 2026. Its signed-release announcement publishes the source archive SHA-256 `fc0f1eb6b6766470326f2c014693809190e67dba84274a6fbae9d4912d066706` and provides both FreeDesktop and Hadrons download locations. This is a suitable candidate pin for GLITCH//CORE, subject to verifying the archive contents, build system, install layout and test commands before adding a target builder. The source pin and builder have not yet been added to the repository.


## libmd 1.3.0 native LFS builder added — 17 December 2026

The repository now pins the upstream libmd 1.3.0 source archive in `config/lfs-extra-sources.lock` with SHA-256 `fc0f1eb6b6766470326f2c014693809190e67dba84274a6fbae9d4912d066706`. A native, architecture-detecting LFS chroot builder is available at `scripts/lfs/build-lfs-libmd.sh`. It requires the Chapter 7 temporary-tools checkpoint, verifies the source digest, builds and tests libmd in the target rootfs, installs it there, and compiles/runs a small MD5 consumer against the installed library before writing its completion marker. Preflight fixtures cover both amd64 and arm64. This is implementation scaffolding until the CI tests pass and a native target-rootfs build publishes an artifact; it does not yet mean libmd or dpkg/APT is installed in either GLITCH//CORE rootfs.


## Native target dpkg build scaffold — 17 December 2026

A new `scripts/lfs/build-lfs-dpkg.sh` now builds dpkg 1.23.11 inside the target LFS chroot. Its preflight requires the native libmd installation plus the LFS zlib, bzip2 and xz checkpoints, verifies the dpkg source archive against `config/package-manager-sources.lock`, and requires a native runner matching the target loader (amd64 or arm64). After installation it initializes the dpkg administrative database and queries the detected native architecture. The corresponding `scripts/lfs/test-lfs-dpkg.sh` checks both target layouts and fail-closed cases. The script scaffold is not yet a claim that dpkg is installed in either rootfs; that needs a successful native build workflow and artifact.


## Native Ninja, Pkgconf and xxHash build scaffolding — 18 December 2026

Both architecture branches now include:
- a target-rootfs bootstrap for Ninja 1.13.2 and Pkgconf 3.0.5, using the LFS Python/Meson bootstrap sequence and running the Pkgconf Ninja test suite;
- a source-locked xxHash 0.8.4 builder that installs library, headers and `xxhsum`, then compiles a native consumer and checks a file digest;
- dpkg workflow steps and preflight guards that require these native dependencies before compiling dpkg.

The cross-architecture fixture suites and x86_64 MATE/ARM64 target checks have been exercised, but the live target builds are still in progress. This note does not claim that xxHash, Pkgconf, dpkg or APT has been fully installed in either final rootfs until the respective workflow publishes and verifies its target checkpoint.


## Native CMake build scaffolding — 18 December 2026

Both architecture branches now pin CMake 4.5.1 from the official Kitware source archive (SHA-256 `a79bf33cbe05686fdf79c2bbbcfe5e8e62ad16d3d540fa737cbedfeed41fb69e`). The source builder `scripts/lfs/build-lfs-cmake.sh` compiles and installs CMake inside the native LFS chroot, then checks `cmake`, `ctest` and `cpack` and builds/runs a small C project through CMake/CTest. `scripts/lfs/test-lfs-cmake.sh` exercises both amd64 and arm64 source verification, target loader detection, missing-checkpoint, checksum, unsafe-path and host-root rejection.

The x86_64 and ARM64 dpkg workflows now sequence this CMake build after Pkgconf and xxHash, so the resulting dpkg checkpoint is intended to carry the CMake toolchain for the subsequent APT 3.0.4 build. This is scaffolded and queued; it is not yet a claim that CMake has been compiled into either final rootfs.


## Native Berkeley DB target builder — 18 December 2026

Both architecture branches now pin Berkeley DB 5.3.28 with SHA-256 `e0a992d740709892e81f9d93f06daf305cf73fb81b545afe72478043172c3628` and provide `scripts/lfs/build-lfs-berkeleydb.sh` plus `scripts/lfs/test-lfs-berkeleydb.sh`. The builder runs the upstream atomic-helper rename needed by modern GCC, builds the shared C/C++ libraries and utilities in the native target chroot, then compiles and executes a C put/get/version smoke test and validates the resulting database with `db_verify`.

The x86_64 and ARM64 dpkg workflows now sequence Berkeley DB after CMake and before dpkg, and require its marker and files in the resulting dpkg checkpoint. This ensures the later APT 3.0.4 stage can consume the native Berkeley DB build. The current workflow run must still pass before the installation is considered complete.
