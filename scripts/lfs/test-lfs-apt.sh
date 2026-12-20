#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILDER="$ROOT/scripts/lfs/build-lfs-apt.sh"
LOCK="$ROOT/config/package-manager-sources.lock"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$BUILDER" || fail "Native LFS APT builder has invalid Bash syntax."
grep -Fq 'http_method_deps="$(/usr/bin/ldd /usr/lib/apt/methods/http)"' "$BUILDER" || fail "APT HTTPS validation must capture complete ldd output without a pipefail/SIGPIPE-prone grep pipeline."
grep -Fq 'libssl.so' "$BUILDER" || fail "APT HTTP method must verify its OpenSSL TLS dependency."
entry="$(awk -F'|' '$1=="apt"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "APT source pin missing or duplicated."
IFS='|' read -r name version archive url checksum extra <<< "$entry"
[[ "$version" == 3.0.4 && "$archive" == apt_3.0.4.tar.xz && -z "${extra:-}" ]] || fail "Unexpected APT source pin."
[[ "$checksum" == e853aec49afbe520ebcd4dbcbc98e1c55262c6bf1c119cf43e6aec69752443c6 ]] || fail "Unexpected APT SHA-256."
command -v curl >/dev/null || fail "curl is required for pinned APT/triehash source verification."
command -v git >/dev/null || fail "git is required to verify the pinned upstream triehash Git blob."
command -v perl >/dev/null || fail "Perl is required to syntax-check the upstream triehash generator."

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
if [[ -n "${APT_SOURCE_ARCHIVE:-}" ]]; then
  [[ -f "$APT_SOURCE_ARCHIVE" && ! -L "$APT_SOURCE_ARCHIVE" ]] || fail "APT_SOURCE_ARCHIVE is not a regular file."
  cp -- "$APT_SOURCE_ARCHIVE" "$T/$archive"
else
  curl --fail --location --retry 3 --retry-all-errors --connect-timeout 20 --max-time 240 --silent --show-error "$url" --output "$T/$archive"
fi
printf '%s  %s\n' "$checksum" "$T/$archive" | sha256sum --check --status || fail "APT source archive does not match pinned SHA-256."
tar -tJf "$T/$archive" > "$T/apt-list.txt" || fail "APT source archive is corrupt."
grep -Fxq "apt-$version/CMakeLists.txt" "$T/apt-list.txt" || fail "APT CMakeLists.txt is missing."

curl --fail --location --retry 3 --retry-all-errors --connect-timeout 20 --max-time 120 --silent --show-error \
  "https://raw.githubusercontent.com/julian-klode/triehash/e0bd5e08395bcd5ae105ad279d8d3ba67e8b738b/triehash.pl" \
  --output "$T/triehash.pl"
[[ "$(git hash-object "$T/triehash.pl")" == b08bc6ec30006be3cfccd759e73df33743e4a09f ]] || fail "Upstream triehash does not match pinned Git blob."
perl -c "$T/triehash.pl" >/dev/null 2>&1 || fail "Pinned upstream triehash source has invalid Perl syntax."

for arch in amd64 arm64; do
  L="$T/$arch"
  mkdir -p "$L"/{sources,tools,usr/bin,usr/lib,usr/include,usr/share/dpkg,dev,proc,sys,run}
  for marker in \
    .glitchcore-chapter7-temporary-tools-complete \
    .glitchcore-ch8-glibc-complete \
    .glitchcore-ch8-zlib-complete \
    .glitchcore-ch8-bzip2-complete \
    .glitchcore-ch8-xz-complete \
    .glitchcore-ch8-pkgconf-complete \
    .glitchcore-extra-xxhash-complete \
    .glitchcore-extra-cmake-complete \
    .glitchcore-extra-berkeleydb-complete \
    .glitchcore-extra-openssl-complete \
    .glitchcore-extra-lz4-complete \
    .glitchcore-ch8-dpkg-complete; do
    touch "$L/tools/$marker"
  done
  for bin in bash gcc make env perl cmake ninja pkgconf dpkg dpkg-deb dpkg-query; do
    printf '#!/bin/sh\nexit 0\n' > "$L/usr/bin/$bin"
    chmod 0755 "$L/usr/bin/$bin"
  done
  for header in db.h openssl/ssl.h lz4.h xxhash.h zlib.h bzlib.h lzma.h; do
    mkdir -p "$L/usr/include/$(dirname "$header")"
    printf '/* LFS preflight fixture */\n' > "$L/usr/include/$header"
  done
  for library in libdb-5.3.so libcrypto.so libssl.so liblz4.so libxxhash.so libz.so libbz2.so liblzma.so; do
    : > "$L/usr/lib/$library"
  done
  : > "$L/usr/share/dpkg/tupletable"
  if [[ "$arch" == arm64 ]]; then : > "$L/usr/lib/ld-linux-aarch64.so.1"; else : > "$L/usr/lib/ld-linux-x86-64.so.2"; fi
  cp "$T/$archive" "$L/sources/$archive"
  APT_SOURCE_ARCHIVE="$T/$archive" TRIEHASH_SOURCE_FILE="$T/triehash.pl" bash "$BUILDER" --check-only "$L" >/dev/null || fail "Valid $arch APT preflight rejected."
  [[ ! -e "$L/usr/bin/triehash" ]] || fail "APT check-only installed triehash into target."
  [[ ! -e "$L/tools/.glitchcore-ch8-apt-cli-complete" ]] || fail "APT check-only wrote the completion marker."
done

BAD="$T/bad-checksum"
cp -a "$T/amd64" "$BAD"
printf tamper >> "$BAD/sources/$archive"
if APT_SOURCE_ARCHIVE="$T/$archive" TRIEHASH_SOURCE_FILE="$T/triehash.pl" bash "$BUILDER" --check-only "$BAD" >/dev/null 2>&1; then fail "Modified target APT archive was accepted."; fi

MISSING="$T/missing-lz4"
cp -a "$T/amd64" "$MISSING"
rm "$MISSING/tools/.glitchcore-extra-lz4-complete"
if APT_SOURCE_ARCHIVE="$T/$archive" TRIEHASH_SOURCE_FILE="$T/triehash.pl" bash "$BUILDER" --check-only "$MISSING" >/dev/null 2>&1; then fail "Missing target LZ4 marker was accepted."; fi

UNSAFE="$T/unsafe-root"
cp -a "$T/amd64" "$UNSAFE"
rm -rf "$UNSAFE/usr/lib"
ln -s /tmp "$UNSAFE/usr/lib"
if APT_SOURCE_ARCHIVE="$T/$archive" TRIEHASH_SOURCE_FILE="$T/triehash.pl" bash "$BUILDER" --check-only "$UNSAFE" >/dev/null 2>&1; then fail "Symlinked target /usr/lib was accepted."; fi

if APT_SOURCE_ARCHIVE="$T/$archive" TRIEHASH_SOURCE_FILE="$T/triehash.pl" bash "$BUILDER" --check-only / >/dev/null 2>&1; then fail "Host root was accepted."; fi
echo "Native LFS APT 3.0.4 preflight tests (amd64 + arm64): OK"
