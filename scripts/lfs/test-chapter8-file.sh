#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
BUILDER="$ROOT/scripts/lfs/build-chapter8-file.sh"
WORKFLOW="$ROOT/.github/workflows/lfs-chapter8-file.yml"
fail(){ echo "ERROR: $*" >&2; exit 1; }
[[ -s "$WORKFLOW" ]] || fail "File workflow is missing or empty."
grep -Fq 'run-id: ${{ inputs.source_run_id ||' "$WORKFLOW" || fail "Workflow does not use the verified Zstd run ID."
grep -Fq '47906535042' "$WORKFLOW" || fail "Workflow does not reference the verified Zstd run ID."
grep -Fq 'SOURCE_RUN_ID: ${{ inputs.source_run_id ||' "$WORKFLOW" || fail "Workflow does not validate its verified source run ID."
grep -Fq '[[ "$SOURCE_RUN_ID" =~ ^[0-9]+$ ]]' "$WORKFLOW" || fail "Workflow accepts non-numeric source run IDs."
grep -Fq 'paths: [ "docs/CHAPTER8-FILE-TRIGGER.md" ]' "$WORKFLOW" || fail "Workflow is not push-triggered by the File trigger document."
grep -Fq 'default: "47906535042"' "$WORKFLOW" || fail "Workflow default is not the verified successful Zstd run."
grep -Fq 'run_json="$(gh api "repos/$GITHUB_REPOSITORY/actions/runs/$SOURCE_RUN_ID")"' "$WORKFLOW" || fail "Workflow does not inspect the source run metadata."
grep -Fq 'and .status == "completed"' "$WORKFLOW" || fail "Workflow does not require a completed source run."
grep -Fq 'and .conclusion == "success"' "$WORKFLOW" || fail "Workflow does not require a successful source run."
grep -Fq 'and .head_branch == "feature/mate-desktop"' "$WORKFLOW" || fail "Workflow does not enforce the x86_64 feature branch."
grep -Fq 'and .name == "GLITCH//CORE LFS Chapter 8.10 Zstd"' "$WORKFLOW" || fail "Workflow does not enforce the Zstd source workflow."
grep -Fq 'tar -tzf "$archive" > "$listing"' "$WORKFLOW" || fail "Workflow must capture the full checkpoint listing before marker matching."
grep -Fq 'grep -Fxq "lfs/tools/.glitchcore-ch8-file-complete" "$listing"' "$WORKFLOW" || fail "Workflow checkpoint marker validation is missing."
bash -n "$BUILDER" || fail "Invalid builder syntax."
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
L="$T/lfs"; mkdir -p "$L"/{sources,tools,etc,usr/bin,usr/lib,dev,proc,sys,run}
for m in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-man-pages-complete .glitchcore-ch8-iana-etc-complete .glitchcore-ch8-glibc-complete .glitchcore-ch8-zlib-complete .glitchcore-ch8-bzip2-complete .glitchcore-ch8-xz-complete .glitchcore-ch8-lz4-complete .glitchcore-ch8-zstd-complete; do touch "$L/tools/$m"; done
for b in bash make gcc; do printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$b"; chmod 755 "$L/usr/bin/$b"; done
ln -s usr/bin "$L/bin"
mkdir -p "$T/src/file-5.48"
printf '#!/bin/sh\nexit 0\n' > "$T/src/file-5.48/configure"
printf 'all:\n\t@true\n' > "$T/src/file-5.48/Makefile.in"
tar -czf "$L/sources/file-5.48.tar.gz" -C "$T/src" file-5.48
(cd "$L/sources" && md5sum file-5.48.tar.gz > md5sums)
bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid preflight rejected."
[[ ! -e "$L/tools/.glitchcore-ch8-file-complete" ]] || fail "Check-only wrote marker."
cp -a "$L" "$T/no-zstd"; rm "$T/no-zstd/tools/.glitchcore-ch8-zstd-complete"
if bash "$BUILDER" --check-only "$T/no-zstd" >/dev/null 2>&1; then fail "Missing Zstd checkpoint accepted."; fi
cp -a "$L" "$T/bad-sum"; echo tamper >> "$T/bad-sum/sources/file-5.48.tar.gz"
if bash "$BUILDER" --check-only "$T/bad-sum" >/dev/null 2>&1; then fail "Bad checksum accepted."; fi
echo "Chapter 8.11 File preflight tests: OK"
