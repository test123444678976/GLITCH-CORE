#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
BUILDER="$ROOT/scripts/lfs/build-chapter8-readline.sh"
WORKFLOW="$ROOT/.github/workflows/lfs-chapter8-readline.yml"
fail(){ echo "ERROR: $*" >&2; exit 1; }
[[ -s "$WORKFLOW" ]] || fail "Readline workflow is missing or empty."
grep -Fq 'run-id: ${{ inputs.source_run_id }}' "$WORKFLOW" || fail "Workflow does not use the supplied File run ID."
grep -Fq 'SOURCE_RUN_ID: ${{ inputs.source_run_id }}' "$WORKFLOW" || fail "Workflow does not validate its source run ID."
grep -Fq '[[ "$SOURCE_RUN_ID" =~ ^[0-9]+$ ]]' "$WORKFLOW" || fail "Workflow accepts non-numeric source run IDs."
grep -Fq 'tar -tzf "$archive" > "$listing"' "$WORKFLOW" || fail "Workflow must capture the full checkpoint listing."
bash -n "$BUILDER" || fail "Invalid builder syntax."
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
L="$T/lfs"; mkdir -p "$L"/{sources,tools,etc,usr/bin,usr/lib,dev,proc,sys,run}
for m in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-man-pages-complete .glitchcore-ch8-iana-etc-complete .glitchcore-ch8-glibc-complete .glitchcore-ch8-zlib-complete .glitchcore-ch8-bzip2-complete .glitchcore-ch8-xz-complete .glitchcore-ch8-lz4-complete .glitchcore-ch8-zstd-complete .glitchcore-ch8-file-complete; do touch "$L/tools/$m"; done
for b in bash make gcc; do printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$b"; chmod 755 "$L/usr/bin/$b"; done
ln -s usr/bin "$L/bin"
printf "fixture\\n" > "$L/usr/lib/libncursesw.so"; 
mkdir -p "$T/src/readline-8.3/support"
for f in Makefile.in input.c support/shlib-install support/shobj-conf; do printf '# fixture\n' > "$T/src/readline-8.3/$f"; done
tar -czf "$L/sources/readline-8.3.tar.gz" -C "$T/src" readline-8.3
(cd "$L/sources" && md5sum readline-8.3.tar.gz > md5sums)
bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid Readline preflight rejected."
[[ ! -e "$L/tools/.glitchcore-ch8-readline-complete" ]] || fail "Check-only wrote completion marker."
cp -a "$L" "$T/no-file"; rm "$T/no-file/tools/.glitchcore-ch8-file-complete"
if bash "$BUILDER" --check-only "$T/no-file" >/dev/null 2>&1; then fail "Missing File checkpoint accepted."; fi
cp -a "$L" "$T/no-ncurses"; rm "$T/no-ncurses/usr/lib/libncursesw.so"
if bash "$BUILDER" --check-only "$T/no-ncurses" >/dev/null 2>&1; then fail "Missing ncursesw library accepted."; fi
cp -a "$L" "$T/bad-sum"; echo tamper >> "$T/bad-sum/sources/readline-8.3.tar.gz"
if bash "$BUILDER" --check-only "$T/bad-sum" >/dev/null 2>&1; then fail "Bad source checksum accepted."; fi
echo "Chapter 8.12 Readline preflight tests: OK"
