# GLITCH//CORE Raspberry Pi 4B — Chapter 7 trigger

This file is the documented push trigger for `.github/workflows/arm64-pi4-chapter7.yml`.

## Verified input checkpoint

- Chapter 6 run: [#49370688269](https://github.com/test123444678976/GLITCH-CORE/actions/runs/49370688269)
- Branch: `feature/arm64-raspberry-pi-4b`
- Workflow: `Build GLITCH//CORE Raspberry Pi 4B ARM64 LFS Chapter 6`
- Result: completed successfully
- Artifact: `glitch-core-lfs-toolchain-chapter6-arm64`
- Artifact SHA-256: `c94be078346979a57d5bae2f621e79942915edd56fbe001f634f07b4860d6aee`

The Chapter 7 workflow validates the source run's branch, workflow name, completion status, conclusion, and artifact availability before downloading the checkpoint. It builds the eight LFS 13.1-systemd Chapter 7 temporary-tool packages inside the target chroot on a native ARM64 runner.

## Runtime library normalization fixes — 2026-12-16

The Chapter 7 chroot-preparation step has encountered two known GCC Pass 2 runtime outputs in `/usr/lib64`:
- `libgcc_s*`
- `libitm*`

The normalizer now accepts only the explicit runtime families `libstdc++*`, `libsupc++*`, `libgcc_s*`, and `libitm*`, moves them into `/usr/lib`, preserves symlinks, and rejects all unknown files and collisions. The regression test covers these families, empty-directory cleanup and fail-closed behavior.

A successful Chapter 7 run must still pass chroot preparation, native package builds, runtime checks, checkpoint packaging and artifact upload. The ARM64 APT/dpkg host-stage artifact is separate and does not count as installation in the target rootfs.

The x86_64 branch and `main` are not modified by the ARM64 Chapter 7 work.


## Retry after duplicate runtime collision fix — 2026-12-16

The latest Chapter 7 attempt passed all regression tests but stopped during normalization because GCC had already placed `libstdc++.a` in `/usr/lib` while a second copy existed in `/usr/lib64`. The normalizer keeps the canonical `/usr/lib` archive and preserves a second, non-identical static `.a` archive under a non-linker filename (`.arm64-lib64-duplicate`) instead of overwriting or discarding it. Identical regular files and equivalent symlinks are deduplicated; non-identical shared-library collisions still fail closed. Regression tests cover each case. This documentation update triggers a fresh native ARM64 Chapter 7 run.


## GCC module metadata collision fix — 2026-12-17

The next native Chapter 7 attempt passed its regression tests and reached rootfs normalization, then found a non-identical duplicate `libstdc++.modules.json` in `/usr/lib` and `/usr/lib64`. The normalizer now preserves a second GCC module metadata file under the explicit `.arm64-lib64-duplicate` suffix, while retaining the canonical file and continuing to reject non-identical shared-library collisions. Regression fixtures now verify both metadata copies remain intact. This update triggers a fresh Chapter 7 run.


## Versioned shared-library collision fix — 2026-12-17

The following Chapter 7 retry passed source validation and all regression tests, then found two non-identical GCC runtime files named `libstdc++.so.6.0.36` in `/usr/lib` and `/usr/lib64`. The normalizer now keeps the canonical `/usr/lib` runtime and preserves the secondary versioned shared-library file under `.arm64-lib64-duplicate`, just as it preserves secondary static archives and GCC module metadata. It never overwrites either file; symlink handling remains explicit, and unexpected files or non-identical collisions outside these known GCC runtime-file classes still fail closed. Regression fixtures verify that both shared-library copies remain intact. This update triggers another native ARM64 Chapter 7 attempt.


The regression fixture for the shared-library collision was updated in commit `f650554660e272300672942aaf2ba59421bc31e0` to assert that the canonical file and preserved secondary copy both survive. This final documentation touch queues a Chapter 7 retry against the synchronized regression suite.


## Final Chapter 7 verification correction — 2026-12-17

The latest native build completed all eight Chapter 7 package builds and reached final verification. The check incorrectly passed `makeinfo` (a shell wrapper) to `readelf`. The workflow now checks that `makeinfo` is executable while inspecting ELF headers only for actual AArch64 binaries. This is a validation-only correction; it does not weaken architecture checks for the compiled tools.


## Native libmd dependency preparation — 2026-12-17

The ARM64 branch now carries the same pinned upstream libmd 1.3.0 source and architecture-detecting LFS chroot builder as x86_64. The Chapter 7 workflow runs the libmd preflight fixture suite, including both amd64 and arm64 target-layout checks. The builder requires the completed Chapter 7 toolchain and native AArch64 runner for a real build; this workflow's regression test does not itself install libmd into the target rootfs. A separate native package build and artifact are still required before dpkg can use libmd on Raspberry Pi.


## Native LFS dpkg preflight added — 17 December 2026

The ARM64 branch now contains the generic architecture-detecting `build-lfs-dpkg.sh` and its preflight suite. The Chapter 7 workflow runs the test suite against amd64 and arm64 fixture rootfs layouts and validates the pinned dpkg 1.23.11 source archive. This is only a preflight: the real target dpkg build requires libmd plus the Chapter 8 zlib, bzip2 and xz target libraries, which are not yet all present in the Chapter 7 checkpoint. No dpkg installation in the Raspberry Pi rootfs is claimed yet.


## POSIX C++ runtime precedence fix — 18 December 2026

The Chapter 8.5 Glibc build compiled but its test link exposed unresolved `std::thread` symbols. Inspection of the Chapter 5 and Chapter 6 build logs identified the mismatch: Chapter 5's bootstrap libstdc++ was configured with the `single` thread model, while GCC Pass 2 in Chapter 6 detected `gthreads` and generated `gthr-default.h` from `gthr-posix.h`. Chapter 6 installs the correct shared runtime into `/usr/lib64`; the previous normalizer had retained the older Chapter 5 runtime in `/usr/lib`.

The ARM64 normalizer now promotes the Chapter 6 POSIX shared-library files into canonical `/usr/lib` and preserves the earlier Chapter 5 files with the suffix `.arm64-chapter5-runtime`. Static archives and module metadata continue to be preserved separately. The regression fixtures now prove the POSIX runtime wins while the prior runtime remains recoverable.

The Chapter 7 workflow additionally checks the target GCC thread model and compiles **and executes** a native `std::thread` smoke program on the AArch64 runner after normalization. This update triggers a fresh Chapter 7 build so that Chapter 8 will consume a corrected rootfs checkpoint.


## Chapter 7 native thread-test and GCC helper fixture corrections — 18 December 2026

The previous Chapter 7 retry correctly promoted the GCC Chapter 6 POSIX runtime and passed the earlier normalizer fixtures. The native thread smoke program then failed because it attempted to write its output binary into `/tmp`, which is not yet created in this rootfs. The workflow now writes and executes the binary under the already-existing `/sources` directory.

The normalizer's shared-library match is now limited to actual versioned ELF library names; GCC's `*-gdb.py` helper is explicitly excluded from that pattern. Where both directories contain a helper, the existing `/usr/lib` helper remains canonical and the secondary helper is preserved with the normal duplicate suffix. Regression fixtures now include the matching soname links as well as both GDB helper copies.

This update queues a fresh native ARM64 Chapter 7 build from the verified Chapter 6 checkpoint, after which the Chapter 8 base workflow can run again.


## GDB-helper fixture completion — 18 December 2026

The GDB-helper collision regression fixture now includes the required versioned libstdc++ soname links and the matching GCC `libgcc_s.so.1.1` runtime plus soname symlinks. The earlier failure was the fixture omitting a runtime required by the normalizer's final safety checks; the target runtime policy is unchanged. This documentation update queues a fresh Chapter 7 build using the complete fixture.


## GCC runtime regular-expression correction — 18 December 2026

The Chapter 6 runtime promotion check now escapes the literal plus signs in the `libstdc++` and `libsupc++` names. In Bash extended regular expressions, unescaped `+` characters are operators; the previous pattern therefore failed to recognize the valid numeric runtime filename `libstdc++.so.6.0.36`. The updated pattern accepts only actual numeric shared-library versions and continues to exclude `*-gdb.py` helpers. This update triggers a fresh ARM64 Chapter 7 build and its native POSIX `std::thread` smoke test.


## Native thread smoke execution path correction — 18 December 2026

The latest Chapter 7 attempt passed all ARM64 source, normalizer and regression tests, then compiled the native `std::thread` smoke executable into the existing `/sources` directory. One workflow command still attempted to execute it from `/tmp`, so the test stopped with a file-not-found error before the chroot preparation stage. The command now executes `/sources/glitchcore-arm64-thread-smoke` and removes both the source and binary after a successful run. This correction does not change the LFS rootfs or runtime normalization; it fixes the workflow's test path and queues a fresh Chapter 7 attempt.


## Rebuild Chapter 7 with verified POSIX libstdc++ SONAME — 19 December 2026

The latest Chapter 8.5 run exposed that /usr/lib/libstdc++.so.6 resolved to the archived Chapter 5 bootstrap runtime, which has no GLIBCXX symbol-version table or POSIX thread-state RTTI symbol. The Chapter 6 versioned runtime had been promoted, but the SONAME link could remain stale after normalization. The ARM64 normalizer now inspects the actual ELF dynamic symbols and version table, requires _ZTINSt6thread6_StateE@GLIBCXX_3.4.22, and rewrites libstdc++.so.6 to the verified Chapter 6 file. Its regression suite explicitly reproduces the stale-link scenario. Rebuild Chapter 7 from the verified Chapter 6 checkpoint, applying the corrected normalization before chroot preparation. Do not waive the Glibc C++ runtime smoke test.
