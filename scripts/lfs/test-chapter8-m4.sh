#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail(){ echo "ERROR: $*" >&2; exit 1; }
WORKFLOW="$ROOT/.github/workflows/lfs-chapter8-m4.yml"
BUILDER="$ROOT/scripts/lfs/build-chapter8-m4.sh"
[[ -s "$WORKFLOW" ]] || fail "M4 workflow is missing."
grep -Fq 'glitch-core-lfs-chapter8-pcre2-x86_64' "$WORKFLOW" || fail "M4 workflow does not consume the PCRE2 checkpoint."
grep -Fq '48807845971' "$WORKFLOW" || fail "M4 workflow source run ID is not the verified PCRE2 run."
bash -n "$BUILDER" || fail "Invalid M4 builder syntax."
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
L="$T/lfs"; mkdir -p "$L"/{sources,tools,etc,usr/bin,usr/lib,dev,proc,sys,run}
for marker in \
 .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-man-pages-complete \
 .glitchcore-ch8-iana-etc-complete .glitchcore-ch8-glibc-complete \
 .glitchcore-ch8-zlib-complete .glitchcore-ch8-bzip2-complete \
 .glitchcore-ch8-xz-complete .glitchcore-ch8-lz4-complete \
 .glitchcore-ch8-zstd-complete .glitchcore-ch8-file-complete \
 .glitchcore-ch8-readline-complete .glitchcore-ch8-pcre2-complete; do
 touch "$L/tools/$marker"
done
for b in bash make gcc; do printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$b"; chmod 755 "$L/usr/bin/$b"; done
ln -s usr/bin "$L/bin"
mkdir -p "$T/src/m4-1.4.21"
printf 'all:\n\t@true\n' > "$T/src/m4-1.4.21/Makefile.in"
printf '#!/bin/sh\nexit 0\n' > "$T/src/m4-1.4.21/configure"
tar -cJf "$L/sources/m4-1.4.21.tar.xz" -C "$T/src" m4-1.4.21
(cd "$L/sources" && md5sum m4-1.4.21.tar.xz > md5sums)
bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid M4 preflight rejected."
JOBS=3 bash "$BUILDER" --check-only "$L" >/dev/null || fail "Explicit JOBS override rejected."
if JOBS=0 bash "$BUILDER" --check-only "$L" >/dev/null 2>&1; then fail "Invalid JOBS accepted."; fi
[[ ! -e "$L/tools/.glitchcore-ch8-m4-complete" ]] || fail "Check-only wrote completion marker."
cp -a "$L" "$T/missing-pcre2"
rm "$T/missing-pcre2/tools/.glitchcore-ch8-pcre2-complete"
if bash "$BUILDER" --check-only "$T/missing-pcre2" >/dev/null 2>&1; then fail "Missing PCRE2 checkpoint accepted."; fi
cp -a "$L" "$T/bad-checksum"
printf 'tamper' >> "$T/bad-checksum/sources/m4-1.4.21.tar.xz"
if bash "$BUILDER" --check-only "$T/bad-checksum" >/dev/null 2>&1; then fail "Bad M4 checksum accepted."; fi
echo "Chapter 8.14 M4 preflight tests: OK"
