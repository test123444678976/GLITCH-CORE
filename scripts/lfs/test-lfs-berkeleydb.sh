#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILDER="$ROOT/scripts/lfs/build-lfs-berkeleydb.sh"
LOCK="$ROOT/config/lfs-extra-sources.lock"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$BUILDER" || fail "Berkeley DB native LFS builder has invalid Bash syntax."
[[ "$(grep -c '^CHROOTgrep -Fq -- '--with-mutex=POSIX/pthreads/private' "$BUILDER" || fail "Berkeley DB must explicitly select the supported POSIX thread-only mutex backend using its documented configure option."
grep -Fq -- '-std=gnu17' "$BUILDER" || fail "Berkeley DB 5.3 must be compiled in GNU C17 mode to preserve the legacy callback prototypes."
grep -Fq 'CC=/usr/bin/gcc' "$BUILDER" || fail "Berkeley DB configure must use the native LFS GCC explicitly."
grep -Fq '.glitchcore-bdb-compiler-smoke.c' "$BUILDER" || fail "Builder must run a target C compiler/linker smoke test before configure."
grep -Fq 'complete config.log follows' "$BUILDER" || fail "Builder must print config.log when configure fails."
grep -Fq 'DB_THREAD' "$BUILDER" || fail "Berkeley DB runtime smoke test does not exercise its thread-safe handle mode."
grep -Fq 'Mutex backend: POSIX pthreads, thread-only (not process-shared)' "$BUILDER" || fail "Berkeley DB build provenance does not disclose the mutex backend limitation."
entry="$(awk -F'|' '$1=="berkeley-db"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "Berkeley DB source pin missing or duplicated."
IFS='|' read -r name version archive url checksum extra <<< "$entry"
[[ "$version" == 5.3.28 && "$archive" == db-5.3.28.tar.gz && -z "${extra:-}" ]] || fail "Unexpected Berkeley DB source pin."
[[ "$checksum" == e0a992d740709892e81f9d93f06daf305cf73fb81b545afe72478043172c3628 ]] || fail "Unexpected Berkeley DB SHA-256."
command -v curl >/dev/null || fail "curl is required for Berkeley DB source verification."
command -v sha256sum >/dev/null || fail "sha256sum is required."

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

# GCC 15+ defaults to GNU C23; ensure the compatibility mode selected by
# the target builder is a real, supported dialect on the CI build host.
command -v gcc >/dev/null 2>&1 || fail "GCC is required to validate the Berkeley DB compatibility dialect."
cat > "$T/gnu17-smoke.c" <<'EOF'
static int legacy_callback() { return 0; }
int main(void) { return legacy_callback(); }
EOF
gcc -std=gnu17 -Wall -Werror "$T/gnu17-smoke.c" -o "$T/gnu17-smoke" || fail "The selected GNU C17 compatibility mode is not accepted by the CI compiler."
"$T/gnu17-smoke" || fail "The GNU C17 compiler smoke program did not execute successfully."
if [[ -n "${BERKELEY_DB_SOURCE_ARCHIVE:-}" ]]; then
  [[ -f "$BERKELEY_DB_SOURCE_ARCHIVE" && ! -L "$BERKELEY_DB_SOURCE_ARCHIVE" ]] || fail "BERKELEY_DB_SOURCE_ARCHIVE is not a regular file."
  cp -- "$BERKELEY_DB_SOURCE_ARCHIVE" "$T/$archive"
else
  curl --fail --location --retry 3 --retry-all-errors --connect-timeout 20 --max-time 240 --silent --show-error "$url" --output "$T/$archive"
fi
printf '%s  %s\n' "$checksum" "$T/$archive" | sha256sum --check --status || fail "Berkeley DB source archive does not match its pinned SHA-256."

for arch in amd64 arm64; do
  L="$T/$arch"
  mkdir -p "$L"/{sources,tools,usr/bin,usr/lib,usr/include,dev,proc,sys,run}
  touch "$L/tools/.glitchcore-chapter7-temporary-tools-complete" "$L/tools/.glitchcore-ch8-glibc-complete"
  for bin in bash gcc g++ make env; do
    printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$bin"
    chmod 0755 "$L/usr/bin/$bin"
  done
  if [[ "$arch" == arm64 ]]; then
    : > "$L/usr/lib/ld-linux-aarch64.so.1"
  else
    : > "$L/usr/lib/ld-linux-x86-64.so.2"
  fi
  cp "$T/$archive" "$L/sources/$archive"
  bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid $arch Berkeley DB preflight rejected."
  JOBS=3 bash "$BUILDER" --check-only "$L" >/dev/null || fail "JOBS override rejected for $arch."
  [[ ! -e "$L/tools/.glitchcore-extra-berkeleydb-complete" ]] || fail "Check-only wrote the Berkeley DB marker."
done

BAD="$T/bad-checksum"
cp -a "$T/amd64" "$BAD"
printf tamper >> "$BAD/sources/$archive"
if bash "$BUILDER" --check-only "$BAD" >/dev/null 2>&1; then fail "Modified Berkeley DB source archive was accepted."; fi

MISSING="$T/missing-glibc"
cp -a "$T/amd64" "$MISSING"
rm "$MISSING/tools/.glitchcore-ch8-glibc-complete"
if bash "$BUILDER" --check-only "$MISSING" >/dev/null 2>&1; then fail "Missing final Glibc marker was accepted."; fi

UNSAFE="$T/unsafe-root"
cp -a "$T/amd64" "$UNSAFE"
rm -rf "$UNSAFE/usr/lib"
ln -s /tmp "$UNSAFE/usr/lib"
if bash "$BUILDER" --check-only "$UNSAFE" >/dev/null 2>&1; then fail "Symlinked /usr/lib was accepted."; fi

if bash "$BUILDER" --check-only / >/dev/null 2>&1; then fail "Host root filesystem was accepted."; fi
echo "Native LFS Berkeley DB 5.3.28 preflight tests (amd64 + arm64): OK"
 "$BUILDER")" -eq 1 ]] || fail "Berkeley DB builder must have exactly one here-document terminator and no stray CHROOT command."
grep -Fq -- '--with-mutex=POSIX/pthreads/private' "$BUILDER" || fail "Berkeley DB must explicitly select the supported POSIX thread-only mutex backend using its documented configure option."
grep -Fq -- '-std=gnu17' "$BUILDER" || fail "Berkeley DB 5.3 must be compiled in GNU C17 mode to preserve the legacy callback prototypes."
grep -Fq 'CC=/usr/bin/gcc' "$BUILDER" || fail "Berkeley DB configure must use the native LFS GCC explicitly."
grep -Fq '.glitchcore-bdb-compiler-smoke.c' "$BUILDER" || fail "Builder must run a target C compiler/linker smoke test before configure."
grep -Fq 'complete config.log follows' "$BUILDER" || fail "Builder must print config.log when configure fails."
grep -Fq 'DB_THREAD' "$BUILDER" || fail "Berkeley DB runtime smoke test does not exercise its thread-safe handle mode."
grep -Fq 'Mutex backend: POSIX pthreads, thread-only (not process-shared)' "$BUILDER" || fail "Berkeley DB build provenance does not disclose the mutex backend limitation."
entry="$(awk -F'|' '$1=="berkeley-db"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "Berkeley DB source pin missing or duplicated."
IFS='|' read -r name version archive url checksum extra <<< "$entry"
[[ "$version" == 5.3.28 && "$archive" == db-5.3.28.tar.gz && -z "${extra:-}" ]] || fail "Unexpected Berkeley DB source pin."
[[ "$checksum" == e0a992d740709892e81f9d93f06daf305cf73fb81b545afe72478043172c3628 ]] || fail "Unexpected Berkeley DB SHA-256."
command -v curl >/dev/null || fail "curl is required for Berkeley DB source verification."
command -v sha256sum >/dev/null || fail "sha256sum is required."

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

# GCC 15+ defaults to GNU C23; ensure the compatibility mode selected by
# the target builder is a real, supported dialect on the CI build host.
command -v gcc >/dev/null 2>&1 || fail "GCC is required to validate the Berkeley DB compatibility dialect."
cat > "$T/gnu17-smoke.c" <<'EOF'
static int legacy_callback() { return 0; }
int main(void) { return legacy_callback(); }
EOF
gcc -std=gnu17 -Wall -Werror "$T/gnu17-smoke.c" -o "$T/gnu17-smoke" || fail "The selected GNU C17 compatibility mode is not accepted by the CI compiler."
"$T/gnu17-smoke" || fail "The GNU C17 compiler smoke program did not execute successfully."
if [[ -n "${BERKELEY_DB_SOURCE_ARCHIVE:-}" ]]; then
  [[ -f "$BERKELEY_DB_SOURCE_ARCHIVE" && ! -L "$BERKELEY_DB_SOURCE_ARCHIVE" ]] || fail "BERKELEY_DB_SOURCE_ARCHIVE is not a regular file."
  cp -- "$BERKELEY_DB_SOURCE_ARCHIVE" "$T/$archive"
else
  curl --fail --location --retry 3 --retry-all-errors --connect-timeout 20 --max-time 240 --silent --show-error "$url" --output "$T/$archive"
fi
printf '%s  %s\n' "$checksum" "$T/$archive" | sha256sum --check --status || fail "Berkeley DB source archive does not match its pinned SHA-256."

for arch in amd64 arm64; do
  L="$T/$arch"
  mkdir -p "$L"/{sources,tools,usr/bin,usr/lib,usr/include,dev,proc,sys,run}
  touch "$L/tools/.glitchcore-chapter7-temporary-tools-complete" "$L/tools/.glitchcore-ch8-glibc-complete"
  for bin in bash gcc g++ make env; do
    printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$bin"
    chmod 0755 "$L/usr/bin/$bin"
  done
  if [[ "$arch" == arm64 ]]; then
    : > "$L/usr/lib/ld-linux-aarch64.so.1"
  else
    : > "$L/usr/lib/ld-linux-x86-64.so.2"
  fi
  cp "$T/$archive" "$L/sources/$archive"
  bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid $arch Berkeley DB preflight rejected."
  JOBS=3 bash "$BUILDER" --check-only "$L" >/dev/null || fail "JOBS override rejected for $arch."
  [[ ! -e "$L/tools/.glitchcore-extra-berkeleydb-complete" ]] || fail "Check-only wrote the Berkeley DB marker."
done

BAD="$T/bad-checksum"
cp -a "$T/amd64" "$BAD"
printf tamper >> "$BAD/sources/$archive"
if bash "$BUILDER" --check-only "$BAD" >/dev/null 2>&1; then fail "Modified Berkeley DB source archive was accepted."; fi

MISSING="$T/missing-glibc"
cp -a "$T/amd64" "$MISSING"
rm "$MISSING/tools/.glitchcore-ch8-glibc-complete"
if bash "$BUILDER" --check-only "$MISSING" >/dev/null 2>&1; then fail "Missing final Glibc marker was accepted."; fi

UNSAFE="$T/unsafe-root"
cp -a "$T/amd64" "$UNSAFE"
rm -rf "$UNSAFE/usr/lib"
ln -s /tmp "$UNSAFE/usr/lib"
if bash "$BUILDER" --check-only "$UNSAFE" >/dev/null 2>&1; then fail "Symlinked /usr/lib was accepted."; fi

if bash "$BUILDER" --check-only / >/dev/null 2>&1; then fail "Host root filesystem was accepted."; fi
echo "Native LFS Berkeley DB 5.3.28 preflight tests (amd64 + arm64): OK"
