#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail(){ echo "ERROR: $*" >&2; exit 1; }
WORKFLOW="$ROOT/.github/workflows/lfs-chapter8-bc.yml"
BUILDER="$ROOT/scripts/lfs/build-chapter8-bc.sh"
[[ -s "$WORKFLOW" ]] || fail "BC workflow is missing."
grep -Fq 'glitch-core-lfs-chapter8-m4-x86_64' "$WORKFLOW" || fail "BC workflow does not consume M4 checkpoint."
grep -Fq '49851378506' "$WORKFLOW" || fail "BC workflow source run ID is not verified M4 run."
bash -n "$BUILDER" || fail "Invalid BC builder syntax."
grep -Fq "BC_PARSE_EXPR_ENTRY" "$BUILDER" || fail "BC expression-table compatibility patch is missing."
grep -Fq "sed -i -E" "$BUILDER" || fail "BC expression-table normalization command is missing."
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
L="$T/lfs"; mkdir -p "$L"/{sources,tools,usr/bin,usr/lib,dev,proc,sys,run}
for marker in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-man-pages-complete .glitchcore-ch8-iana-etc-complete .glitchcore-ch8-glibc-complete .glitchcore-ch8-zlib-complete .glitchcore-ch8-bzip2-complete .glitchcore-ch8-xz-complete .glitchcore-ch8-lz4-complete .glitchcore-ch8-zstd-complete .glitchcore-ch8-file-complete .glitchcore-ch8-readline-complete .glitchcore-ch8-pcre2-complete .glitchcore-ch8-m4-complete; do touch "$L/tools/$marker"; done
for b in bash make gcc; do printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$b"; chmod 755 "$L/usr/bin/$b"; done
ln -s usr/bin "$L/bin"
mkdir -p "$T/src/bc-7.0.3"; printf '#!/bin/sh\nexit 0\n' > "$T/src/bc-7.0.3/configure"
tar -cJf "$L/sources/bc-7.0.3.tar.xz" -C "$T/src" bc-7.0.3
(cd "$L/sources" && md5sum bc-7.0.3.tar.xz > md5sums)
bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid BC preflight rejected."
JOBS=3 bash "$BUILDER" --check-only "$L" >/dev/null || fail "JOBS override rejected."
if JOBS=0 bash "$BUILDER" --check-only "$L" >/dev/null 2>&1; then fail "Invalid JOBS accepted."; fi
[[ ! -e "$L/tools/.glitchcore-ch8-bc-complete" ]] || fail "Check-only wrote completion marker."
cp -a "$L" "$T/missing-m4"; rm "$T/missing-m4/tools/.glitchcore-ch8-m4-complete"
if bash "$BUILDER" --check-only "$T/missing-m4" >/dev/null 2>&1; then fail "Missing M4 checkpoint accepted."; fi
cp -a "$L" "$T/bad-checksum"; printf 'tamper' >> "$T/bad-checksum/sources/bc-7.0.3.tar.xz"
if bash "$BUILDER" --check-only "$T/bad-checksum" >/dev/null 2>&1; then fail "Bad BC checksum accepted."; fi
echo "Chapter 8 BC preflight tests: OK"
