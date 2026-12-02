#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
BUILDER="$ROOT/scripts/lfs/build-chapter8-zstd.sh"
WORKFLOW="$ROOT/.github/workflows/lfs-chapter8-zstd.yml"
fail(){ echo "ERROR: $*" >&2; exit 1; }
[[ -s "$WORKFLOW" ]] || fail "Workflow is missing or empty."
grep -Fq 'run-id: ${{ env.SOURCE_RUN_ID }}' "$WORKFLOW" || fail "Workflow does not use the validated upstream run ID."
grep -Fq "SOURCE_RUN_ID: \${{ inputs.source_run_id || 'SET_AFTER_LZ4_SUCCESS' }}" "$WORKFLOW" || fail "Workflow does not define its upstream run ID."
grep -Fq '[[ "$SOURCE_RUN_ID" =~ ^[0-9]+$ ]]' "$WORKFLOW" || fail "Workflow accepts non-numeric source run IDs."
bash -n "$BUILDER" || fail "Invalid builder syntax."
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
L="$T/lfs"; mkdir -p "$L"/{sources,tools,etc,usr/bin,usr/lib,dev,proc,sys,run}
for m in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-man-pages-complete .glitchcore-ch8-iana-etc-complete .glitchcore-ch8-glibc-complete .glitchcore-ch8-zlib-complete .glitchcore-ch8-bzip2-complete .glitchcore-ch8-xz-complete .glitchcore-ch8-lz4-complete; do touch "$L/tools/$m"; done
for b in bash make gcc; do printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$b"; chmod 755 "$L/usr/bin/$b"; done
ln -s usr/bin "$L/bin"
mkdir -p "$T/src/zstd-1.5.7/build/cmake"
printf '# fixture\n' > "$T/src/zstd-1.5.7/build/cmake/CMakeLists.txt"
tar -czf "$L/sources/zstd-1.5.7.tar.gz" -C "$T/src" zstd-1.5.7
(cd "$L/sources" && md5sum zstd-1.5.7.tar.gz > md5sums)
bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid preflight rejected."
[[ ! -e "$L/tools/.glitchcore-ch8-zstd-complete" ]] || fail "Check-only wrote marker."
cp -a "$L" "$T/no-lz4"; rm "$T/no-lz4/tools/.glitchcore-ch8-lz4-complete"
if bash "$BUILDER" --check-only "$T/no-lz4" >/dev/null 2>&1; then fail "Missing LZ4 checkpoint accepted."; fi
cp -a "$L" "$T/bad-sum"; echo tamper >> "$T/bad-sum/sources/zstd-1.5.7.tar.gz"
if bash "$BUILDER" --check-only "$T/bad-sum" >/dev/null 2>&1; then fail "Bad checksum accepted."; fi
grep -Fq 'docs/CHAPTER8-ZSTD-TRIGGER.md' "$WORKFLOW" || fail "Workflow lacks its documented automatic trigger."
echo "Chapter 8.10 Zstd preflight tests: OK"
