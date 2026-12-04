#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
BUILDER="$ROOT/scripts/lfs/build-chapter8-pcre2.sh"
WORKFLOW="$ROOT/.github/workflows/lfs-chapter8-pcre2.yml"
fail(){ echo "ERROR: $*" >&2; exit 1; }
[[ -s "$WORKFLOW" ]] || fail "PCRE2 workflow is missing or empty."
grep -Fq 'run-id: ${{ inputs.source_run_id }}' "$WORKFLOW" || fail "Workflow does not use the supplied Readline run ID."
grep -Fq 'SOURCE_RUN_ID: ${{ inputs.source_run_id }}' "$WORKFLOW" || fail "Workflow does not validate its source run ID."
grep -Fq '[[ "$SOURCE_RUN_ID" =~ ^[0-9]+$ ]]' "$WORKFLOW" || fail "Workflow accepts non-numeric source run IDs."
grep -Fq 'tar -tjf "$LFS/sources/pcre2-10.47.tar.bz2" > "$listing"' "$BUILDER" || fail "Builder must safely capture the bzip2 archive listing."
bash -n "$BUILDER" || fail "Invalid builder syntax."
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
L="$T/lfs"; mkdir -p "$L"/{sources,tools,etc,usr/bin,usr/lib,dev,proc,sys,run}
for m in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-man-pages-complete .glitchcore-ch8-iana-etc-complete .glitchcore-ch8-glibc-complete .glitchcore-ch8-zlib-complete .glitchcore-ch8-bzip2-complete .glitchcore-ch8-xz-complete .glitchcore-ch8-lz4-complete .glitchcore-ch8-zstd-complete .glitchcore-ch8-file-complete .glitchcore-ch8-readline-complete; do touch "$L/tools/$m"; done
for b in bash make gcc; do printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$b"; chmod 755 "$L/usr/bin/$b"; done
ln -s usr/bin "$L/bin"
for lib in libncursesw.so libreadline.so libz.so libbz2.so; do : > "$L/usr/lib/$lib"; done
mkdir -p "$T/src/pcre2-10.47/src"
for f in configure Makefile.in src/pcre2.h.in; do printf '# fixture\n' > "$T/src/pcre2-10.47/$f"; done
tar -cjf "$L/sources/pcre2-10.47.tar.bz2" -C "$T/src" pcre2-10.47
(cd "$L/sources" && md5sum pcre2-10.47.tar.bz2 > md5sums)
bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid PCRE2 preflight rejected."
[[ ! -e "$L/tools/.glitchcore-ch8-pcre2-complete" ]] || fail "Check-only wrote completion marker."
cp -a "$L" "$T/no-readline"; rm "$T/no-readline/tools/.glitchcore-ch8-readline-complete"
if bash "$BUILDER" --check-only "$T/no-readline" >/dev/null 2>&1; then fail "Missing Readline checkpoint accepted."; fi
cp -a "$L" "$T/no-zlib"; rm "$T/no-zlib/usr/lib/libz.so"
if bash "$BUILDER" --check-only "$T/no-zlib" >/dev/null 2>&1; then fail "Missing zlib library accepted."; fi
cp -a "$L" "$T/bad-sum"; echo tamper >> "$T/bad-sum/sources/pcre2-10.47.tar.bz2"
if bash "$BUILDER" --check-only "$T/bad-sum" >/dev/null 2>&1; then fail "Bad source checksum accepted."; fi
echo "Chapter 8.13 PCRE2 preflight tests: OK"
