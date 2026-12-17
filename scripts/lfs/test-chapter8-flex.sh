#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail(){ echo "ERROR: $*" >&2; exit 1; }
WORKFLOW="$ROOT/.github/workflows/lfs-chapter8-flex.yml"
BUILDER="$ROOT/scripts/lfs/build-chapter8-flex.sh"
[[ -s "$WORKFLOW" ]] || fail "Flex workflow is missing."
grep -Fq 'glitch-core-lfs-chapter8-bc-x86_64' "$WORKFLOW" || fail "Flex workflow does not consume the BC checkpoint."
grep -Fq 'source_run_id' "$WORKFLOW" || fail "Flex workflow has no verified source-run input."
grep -Fq 'flex-checkpoint-list.txt' "$WORKFLOW" || fail "Flex workflow does not safely verify its checkpoint archive listing."
if grep -Fq 'tar -tzf "$archive" | grep' "$WORKFLOW"; then fail "Flex workflow still uses a pipefail-prone tar/grep pipeline."; fi
bash -n "$BUILDER" || fail "Invalid Flex builder syntax."
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
L="$T/lfs"; mkdir -p "$L"/{sources,tools,usr/bin,usr/lib,dev,proc,sys,run}
for marker in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-man-pages-complete .glitchcore-ch8-iana-etc-complete .glitchcore-ch8-glibc-complete .glitchcore-ch8-zlib-complete .glitchcore-ch8-bzip2-complete .glitchcore-ch8-xz-complete .glitchcore-ch8-lz4-complete .glitchcore-ch8-zstd-complete .glitchcore-ch8-file-complete .glitchcore-ch8-readline-complete .glitchcore-ch8-pcre2-complete .glitchcore-ch8-m4-complete .glitchcore-ch8-bc-complete; do touch "$L/tools/$marker"; done
for b in bash make gcc; do printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$b"; chmod 755 "$L/usr/bin/$b"; done
ln -s usr/bin "$L/bin"
mkdir -p "$T/src/flex-2.6.4"; printf '#!/bin/sh\nexit 0\n' > "$T/src/flex-2.6.4/configure"; printf 'all:\n\t@true\n' > "$T/src/flex-2.6.4/Makefile.in"
tar -czf "$L/sources/flex-2.6.4.tar.gz" -C "$T/src" flex-2.6.4
(cd "$L/sources" && md5sum flex-2.6.4.tar.gz > md5sums)
bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid Flex preflight rejected."
JOBS=3 bash "$BUILDER" --check-only "$L" >/dev/null || fail "JOBS override rejected."
if JOBS=0 bash "$BUILDER" --check-only "$L" >/dev/null 2>&1; then fail "Invalid JOBS accepted."; fi
[[ ! -e "$L/tools/.glitchcore-ch8-flex-complete" ]] || fail "Check-only wrote completion marker."
cp -a "$L" "$T/missing-bc"; rm "$T/missing-bc/tools/.glitchcore-ch8-bc-complete"
if bash "$BUILDER" --check-only "$T/missing-bc" >/dev/null 2>&1; then fail "Missing BC checkpoint accepted."; fi
cp -a "$L" "$T/bad-checksum"; printf 'tamper' >> "$T/bad-checksum/sources/flex-2.6.4.tar.gz"
if bash "$BUILDER" --check-only "$T/bad-checksum" >/dev/null 2>&1; then fail "Bad Flex checksum accepted."; fi
echo "Chapter 8 Flex preflight tests: OK"
