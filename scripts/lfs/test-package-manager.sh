#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
VALIDATOR="$ROOT/scripts/lfs/validate-package-manager.sh"
MANIFEST="$ROOT/config/package-manager.txt"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "== Positive package-manager manifest test =="
bash "$VALIDATOR" "$MANIFEST"

echo
echo "== Negative package-manager manifest test =="
cp "$MANIFEST" "$TMP/broken-manifest.txt"
sed -i '/^apt$/d' "$TMP/broken-manifest.txt"
if bash "$VALIDATOR" "$TMP/broken-manifest.txt" >/dev/null 2>&1; then
  echo "ERROR: validator accepted a manifest without the apt target." >&2
  exit 1
fi
echo "Invalid manifest correctly rejected."

echo
echo "== Repository safety policy test =="
if grep -Eiq 'deb[[:space:]]+.*(debian.org|ubuntu.com)|archive.ubuntu.com|deb.debian.org' "$MANIFEST"; then
  echo "ERROR: foreign Debian/Ubuntu repository detected in native package plan." >&2
  exit 1
fi
echo "No Debian/Ubuntu repository configured as a GLITCH//CORE source."
echo

echo
echo "== Negative dependency-syntax test =="
cp "$MANIFEST" "$TMP/malformed-dependency.txt"
sed -i 's/^cmake #/cmake>=3.13 (/' "$TMP/malformed-dependency.txt"
if bash "$VALIDATOR" "$TMP/malformed-dependency.txt" >/dev/null 2>&1; then
  echo "ERROR: validator accepted an unsupported dependency constraint syntax." >&2
  exit 1
fi
echo "Malformed dependency syntax correctly rejected."


echo
echo "== Negative same-section duplicate test =="
cp "$MANIFEST" "$TMP/duplicate-dependency.txt"
sed -i '/^\[apt-required-libraries\]/a openssl' "$TMP/duplicate-dependency.txt"
if bash "$VALIDATOR" "$TMP/duplicate-dependency.txt" >/dev/null 2>&1; then
  echo "ERROR: validator accepted a duplicate within one dependency section." >&2
  exit 1
fi
echo "Duplicate within a section correctly rejected."

echo "Package-manager integration tests passed."
