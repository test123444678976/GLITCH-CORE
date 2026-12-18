#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MANIFEST="${1:-$ROOT/config/package-manager.txt}"

fail() { echo "ERROR: $*" >&2; exit 1; }
[[ -s "$MANIFEST" ]] || fail "Package-manager manifest is missing or empty."

declare -A seen=() seen_in_section=()
section=global
groups=0
entries=0
while IFS= read -r raw || [[ -n "$raw" ]]; do
  line="${raw%%#*}"
  # Trim whitespace without xargs: policy notes may contain apostrophes.
  line="${line#"${line%%[![:space:]]*}"}"
  line="${line%"${line##*[![:space:]]}"}"
  [[ -z "$line" ]] && continue

  if [[ "$line" =~ ^\[[a-z0-9-]+\]$ ]]; then
    section="${line#\[}"
    section="${section%\]}"
    ((groups += 1))
    continue
  fi

  if [[ "$line" == -* ]]; then
    continue
  fi

  if [[ "$line" =~ ^[a-zA-Z0-9][a-zA-Z0-9+_.-]*$ ]]; then
    :
  elif [[ "$line" == *=* ]]; then
    key="${line%%=*}"
    value="${line#*=}"
    [[ "$key" =~ ^[a-zA-Z0-9-]+$ && -n "$value" ]] || fail "Invalid key/value manifest entry: $raw"
  else
    fail "Invalid package-manager manifest entry: $raw"
  fi

  section_key="$section:$line"
  [[ -z "${seen_in_section[$section_key]+x}" ]] || fail "Duplicate entry within [$section]: $line"
  seen_in_section["$section_key"]=1
  seen["$line"]=1
  ((entries += 1))
done < "$MANIFEST"

(( groups >= 5 )) || fail "Expected package format, dependencies, tools, metadata and policy sections."
for required in dpkg apt libmd zlib xz-utils bzip2 cmake ninja perl pkgconf triehash dpkg-architecture berkeley-db openssl xz-liblzma lz4 xxhash libseccomp libsystemd libudev zstd ca-certificates; do
  [[ -n "${seen[$required]+x}" ]] || fail "Missing required package-manager target: $required"
done
for required in Packages Release InRelease Release.gpg; do
  [[ -n "${seen[$required]+x}" ]] || fail "Missing repository metadata target: $required"
done
for required in 'architecture=amd64' 'component=core' 'suite=stable' 'origin=GLITCH//CORE' 'openpgp-verifier=sqv>=1.3.0 OR gpgv' 'https-transport=openssl'; do
  [[ -n "${seen[$required]+x}" ]] || fail "Missing repository policy: $required"
done

grep -Fq 'without using Debian' "$MANIFEST" ||
  fail "Manifest must explicitly preserve the independent LFS base."
grep -Fq 'Do NOT copy Debian/Ubuntu binaries' "$MANIFEST" ||
  fail "Manifest is missing the no-foreign-binaries guard."

echo "GLITCH//CORE package-manager plan: OK"
echo "Sections: $groups | Entries: $entries"
echo "APT/dpkg are specified as native LFS source builds; they are NOT installed yet."
