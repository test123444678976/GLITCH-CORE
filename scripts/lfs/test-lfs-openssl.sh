#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILDER="$ROOT/scripts/lfs/build-lfs-openssl.sh"
LOCK="$ROOT/config/lfs-extra-sources.lock"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$BUILDER" || fail "OpenSSL native LFS builder has invalid Bash syntax."
expected_probe="grep -Eq '^SHA2-256[(].+[)]= [0-9a-f]{64}\entry="$(awk -F'|' '$1=="openssl"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "OpenSSL source pin missing or duplicated."
IFS='|' read -r name version archive url checksum extra <<< "$entry"
[[ "$version" == 3.5.10 && "$archive" == openssl-3.5.10.tar.gz && -z "${extra:-}" ]] || fail "Unexpected OpenSSL source pin."
[[ "$checksum" == 809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03 ]] || fail "Unexpected OpenSSL SHA-256."
command -v curl >/dev/null || fail "curl is required for OpenSSL source verification."
command -v sha256sum >/dev/null || fail "sha256sum is required."

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
if [[ -n "${OPENSSL_SOURCE_ARCHIVE:-}" ]]; then
  [[ -f "$OPENSSL_SOURCE_ARCHIVE" && ! -L "$OPENSSL_SOURCE_ARCHIVE" ]] || fail "OPENSSL_SOURCE_ARCHIVE is not a regular file."
  cp -- "$OPENSSL_SOURCE_ARCHIVE" "$T/$archive"
else
  curl --fail --location --retry 3 --retry-all-errors --connect-timeout 20 --max-time 300 --silent --show-error "$url" --output "$T/$archive"
fi
printf '%s  %s\n' "$checksum" "$T/$archive" | sha256sum --check --status || fail "OpenSSL source archive does not match pinned SHA-256."

for arch in amd64 arm64; do
  L="$T/$arch"
  mkdir -p "$L"/{sources,tools,usr/bin,usr/lib,usr/include,dev,proc,sys,run}
  touch "$L/tools/.glitchcore-chapter7-temporary-tools-complete" "$L/tools/.glitchcore-ch8-glibc-complete" "$L/tools/.glitchcore-ch8-zlib-complete"
  for bin in bash gcc make env perl; do
    printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$bin"
    chmod 0755 "$L/usr/bin/$bin"
  done
  printf '/* zlib public API test fixture */\n' > "$L/usr/include/zlib.h"
  : > "$L/usr/lib/libz.so"
  if [[ "$arch" == arm64 ]]; then : > "$L/usr/lib/ld-linux-aarch64.so.1"; else : > "$L/usr/lib/ld-linux-x86-64.so.2"; fi
  cp "$T/$archive" "$L/sources/$archive"
  bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid $arch OpenSSL preflight rejected."
  JOBS=3 bash "$BUILDER" --check-only "$L" >/dev/null || fail "JOBS override rejected for $arch."
  [[ ! -e "$L/tools/.glitchcore-extra-openssl-complete" ]] || fail "Check-only wrote the OpenSSL marker."
done

BAD="$T/bad-checksum"
cp -a "$T/amd64" "$BAD"
printf tamper >> "$BAD/sources/$archive"
if bash "$BUILDER" --check-only "$BAD" >/dev/null 2>&1; then fail "Modified OpenSSL source archive was accepted."; fi

MISSING="$T/missing-zlib"
cp -a "$T/amd64" "$MISSING"
rm "$MISSING/tools/.glitchcore-ch8-zlib-complete"
if bash "$BUILDER" --check-only "$MISSING" >/dev/null 2>&1; then fail "Missing zlib checkpoint was accepted."; fi

UNSAFE="$T/unsafe-root"
cp -a "$T/amd64" "$UNSAFE"
rm -rf "$UNSAFE/usr/lib"
ln -s /tmp "$UNSAFE/usr/lib"
if bash "$BUILDER" --check-only "$UNSAFE" >/dev/null 2>&1; then fail "Symlinked /usr/lib was accepted."; fi
if bash "$BUILDER" --check-only / >/dev/null 2>&1; then fail "Host root was accepted."; fi
echo "Native LFS OpenSSL 3.5.10 preflight tests (amd64 + arm64): OK"
 /sources/.glitchcore-openssl-smoke.digest"
grep -Fqx "$expected_probe" "$BUILDER" || fail "OpenSSL runtime SHA-256 smoke test is malformed."
[[ "$(grep -c "^CHROOT$" "$BUILDER")" -eq 1 ]] || fail "OpenSSL builder must contain exactly one chroot heredoc terminator."
[[ "$(grep -c "<<'CHROOT'" "$BUILDER")" -eq 1 ]] || fail "OpenSSL builder must contain exactly one chroot heredoc."
entry="$(awk -F'|' '$1=="openssl"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "OpenSSL source pin missing or duplicated."
IFS='|' read -r name version archive url checksum extra <<< "$entry"
[[ "$version" == 3.5.10 && "$archive" == openssl-3.5.10.tar.gz && -z "${extra:-}" ]] || fail "Unexpected OpenSSL source pin."
[[ "$checksum" == 809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03 ]] || fail "Unexpected OpenSSL SHA-256."
command -v curl >/dev/null || fail "curl is required for OpenSSL source verification."
command -v sha256sum >/dev/null || fail "sha256sum is required."

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
if [[ -n "${OPENSSL_SOURCE_ARCHIVE:-}" ]]; then
  [[ -f "$OPENSSL_SOURCE_ARCHIVE" && ! -L "$OPENSSL_SOURCE_ARCHIVE" ]] || fail "OPENSSL_SOURCE_ARCHIVE is not a regular file."
  cp -- "$OPENSSL_SOURCE_ARCHIVE" "$T/$archive"
else
  curl --fail --location --retry 3 --retry-all-errors --connect-timeout 20 --max-time 300 --silent --show-error "$url" --output "$T/$archive"
fi
printf '%s  %s\n' "$checksum" "$T/$archive" | sha256sum --check --status || fail "OpenSSL source archive does not match pinned SHA-256."

for arch in amd64 arm64; do
  L="$T/$arch"
  mkdir -p "$L"/{sources,tools,usr/bin,usr/lib,usr/include,dev,proc,sys,run}
  touch "$L/tools/.glitchcore-chapter7-temporary-tools-complete" "$L/tools/.glitchcore-ch8-glibc-complete" "$L/tools/.glitchcore-ch8-zlib-complete"
  for bin in bash gcc make env perl; do
    printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$bin"
    chmod 0755 "$L/usr/bin/$bin"
  done
  printf '/* zlib public API test fixture */\n' > "$L/usr/include/zlib.h"
  : > "$L/usr/lib/libz.so"
  if [[ "$arch" == arm64 ]]; then : > "$L/usr/lib/ld-linux-aarch64.so.1"; else : > "$L/usr/lib/ld-linux-x86-64.so.2"; fi
  cp "$T/$archive" "$L/sources/$archive"
  bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid $arch OpenSSL preflight rejected."
  JOBS=3 bash "$BUILDER" --check-only "$L" >/dev/null || fail "JOBS override rejected for $arch."
  [[ ! -e "$L/tools/.glitchcore-extra-openssl-complete" ]] || fail "Check-only wrote the OpenSSL marker."
done

BAD="$T/bad-checksum"
cp -a "$T/amd64" "$BAD"
printf tamper >> "$BAD/sources/$archive"
if bash "$BUILDER" --check-only "$BAD" >/dev/null 2>&1; then fail "Modified OpenSSL source archive was accepted."; fi

MISSING="$T/missing-zlib"
cp -a "$T/amd64" "$MISSING"
rm "$MISSING/tools/.glitchcore-ch8-zlib-complete"
if bash "$BUILDER" --check-only "$MISSING" >/dev/null 2>&1; then fail "Missing zlib checkpoint was accepted."; fi

UNSAFE="$T/unsafe-root"
cp -a "$T/amd64" "$UNSAFE"
rm -rf "$UNSAFE/usr/lib"
ln -s /tmp "$UNSAFE/usr/lib"
if bash "$BUILDER" --check-only "$UNSAFE" >/dev/null 2>&1; then fail "Symlinked /usr/lib was accepted."; fi
if bash "$BUILDER" --check-only / >/dev/null 2>&1; then fail "Host root was accepted."; fi
echo "Native LFS OpenSSL 3.5.10 preflight tests (amd64 + arm64): OK"
