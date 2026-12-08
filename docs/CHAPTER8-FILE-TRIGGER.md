# GLITCH//CORE — LFS Chapter 8.11 File 5.48

Branch: `feature/mate-desktop`

## Verified input checkpoint

The Chapter 8.10 Zstd build completed successfully in Actions run
[#47906535042](https://github.com/test123444678976/GLITCH-CORE/actions/runs/47906535042).
Its artifact, `glitch-core-lfs-chapter8-zstd-x86_64`, was checked and is
currently available.

## Start the File build

The File workflow now has two supported triggers:

- **Push trigger:** update this document on `feature/mate-desktop`. The
  workflow uses the verified Zstd run ID above.
- **Manual dispatch:** open
  [GLITCH//CORE LFS Chapter 8.11 File](https://github.com/test123444678976/GLITCH-CORE/actions/workflows/lfs-chapter8-file.yml),
  choose `feature/mate-desktop`, and enter `47906535042` as
  `source_run_id`.

Before downloading, the workflow confirms that the supplied source run is
completed successfully, belongs to `feature/mate-desktop`, and is the
Chapter 8.10 Zstd workflow. It then restores the Zstd checkpoint and verifies
the Chapter 7 and Chapter 8.3–8.10 completion markers and provenance before
building File.

## Build and verification

The builder follows the LFS 13.1-systemd File 5.48 recipe:

1. Verify the source archive checksum and expected source-tree layout.
2. Configure with `--prefix=/usr`, compile, and run `make check`.
3. Install inside the restored LFS chroot.
4. Smoke-test `file` and the `libmagic` shared library.
5. Package and upload `glitch-core-lfs-chapter8-file-x86_64`.

Do not advance beyond Chapter 8.11 until the build succeeds and the resulting
checkpoint artifact is verified. This is still a build checkpoint, not a
complete or bootable GLITCH//CORE system.
