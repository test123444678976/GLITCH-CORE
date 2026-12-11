# Archived files on the ARM64 Raspberry Pi branch

This folder contains files moved out of the active ARM64 build path.
They were **moved, not deleted**, so the x86_64/MATE work remains available
for reference and can be restored or adapted later.

## Layout

- `config/x86_64/` — x86_64 graphics configuration that has been replaced
  by the Raspberry Pi graphics manifests in `config/`.
- `docs/x86_64/` — x86_64/MATE roadmaps, LFS notes and Chapter 8 workflow
  trigger documents.
- `scripts/x86_64/` — x86_64 BusyBox rescue ISO builder and configuration.
- `scripts/lfs/x86_64/` — x86_64-specific LFS toolchain, chroot and Mesa
  build helpers.
- `.github/workflows/x86_64/` — x86_64 LFS and rescue workflows.
- The original `config/`, `docs/`, `scripts/` and workflow subpaths are
  preserved beneath `trash-can/` where practical.

## Restoration policy

Do not run archived scripts from this branch as part of the Raspberry Pi
pipeline. To restore one, first check its architecture assumptions, update
its paths and tests, then move it back into the active tree. The active ARM64
pipeline is documented in the root `README.md` and `docs/ARM64-CHAPTER7-IMPLEMENTATION.md`.
