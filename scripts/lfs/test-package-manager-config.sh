#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="$ROOT/scripts/lfs/install-package-manager-config.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$SCRIPT"
make_target(){
  local target="$1" loader="$2"
  mkdir -p "$target/etc" "$target/usr/bin" "$target/usr/lib"
  for bin in dpkg dpkg-deb apt-get apt-cache; do
    printf '#!/bin/sh\nexit 0\n' > "$target/usr/bin/$bin"
    chmod +x "$target/usr/bin/$bin"
  done
  : > "$target/usr/lib/$loader"
}

ARM="$TMP/arm64"
make_target "$ARM" ld-linux-aarch64.so.1
bash "$SCRIPT" "$ARM"
[[ -s "$ARM/etc/apt/apt.conf" ]] || fail "APT configuration was not installed."
grep -Fq 'APT::Architecture "arm64";' "$ARM/etc/apt/apt.conf" || fail "ARM64 target was not configured as arm64."
[[ -s "$ARM/etc/apt/sources.list" ]] || fail "APT sources list was not installed."
[[ -f "$ARM/var/lib/dpkg/status" ]] || fail "dpkg status database was not initialized."
[[ -d "$ARM/var/lib/apt/lists/partial" ]] || fail "APT partial-list directory is missing."
grep -Fq 'Acquire::AllowInsecureRepositories "false";' "$ARM/etc/apt/apt.conf" || fail "APT must reject insecure repositories by default."
grep -Fq 'Acquire::Check-Valid-Until "true";' "$ARM/etc/apt/apt.conf" || fail "APT must enforce Release metadata validity windows."
grep -Fq 'Acquire::https::Verify-Peer "true";' "$ARM/etc/apt/apt.conf" || fail "APT must verify HTTPS certificate peers."
grep -Fq 'Acquire::https::Verify-Host "true";' "$ARM/etc/apt/apt.conf" || fail "APT must verify HTTPS hostnames."
grep -Fq 'APT::Get::AllowUnauthenticated "false";' "$ARM/etc/apt/apt.conf" || fail "APT must reject unauthenticated packages by default."
if grep -Eq '^[[:space:]]*deb(-src)?[[:space:]]' "$ARM/etc/apt/sources.list"; then fail "An external repository must not be enabled by default."; fi

AMD="$TMP/amd64"
make_target "$AMD" ld-linux-x86-64.so.2
bash "$SCRIPT" "$AMD"
grep -Fq 'APT::Architecture "amd64";' "$AMD/etc/apt/apt.conf" || fail "x86_64 target was not configured as amd64."

# Explicit architecture override is validated and must not accept arbitrary values.
if bash "$SCRIPT" "$ARM" i386 >/dev/null 2>&1; then fail "Accepted an unsupported target architecture."; fi

# Existing target path components must not redirect writes outside the rootfs.
for component in etc var; do
  linked="$TMP/symlink-$component"
  outside="$TMP/outside-$component"
  make_target "$linked" ld-linux-aarch64.so.1
  mkdir -p "$outside"
  rm -rf "$linked/$component"
  ln -s "$outside" "$linked/$component"
  if bash "$SCRIPT" "$linked" >/dev/null 2>&1; then fail "Accepted a symlinked target $component directory."; fi
  [[ -z "$(find "$outside" -mindepth 1 -print -quit)" ]] || fail "Wrote package-manager configuration outside the target through $component symlink."
done

INCOMPLETE="$TMP/incomplete"
mkdir -p "$INCOMPLETE/etc" "$INCOMPLETE/usr/bin" "$INCOMPLETE/usr/lib"
: > "$INCOMPLETE/usr/lib/ld-linux-aarch64.so.1"
if bash "$SCRIPT" "$INCOMPLETE" >/dev/null 2>&1; then fail "Accepted a target without native dpkg/APT executables."; fi
[[ ! -e "$INCOMPLETE/etc/apt" ]] || fail "Wrote APT configuration into an incomplete target."

ln -s / "$TMP/root-link"
if bash "$SCRIPT" "$TMP/root-link" >/dev/null 2>&1; then fail "Accepted a symlink resolving to the host root."; fi

echo "APT/dpkg target configuration tests: OK"
echo "Verified automatic amd64/arm64 detection, native-binary gate, safe defaults, empty repository list and host-root protection."
