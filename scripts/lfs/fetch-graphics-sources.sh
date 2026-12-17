#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOCK="${1:-$ROOT/config/graphics-sources.lock}"
DEST_INPUT="${2:-$ROOT/work-lfs/graphics-sources}"
PACKAGE_FILTER="${3:-}"
fail() { echo "ERROR: $*" >&2; exit 1; }

command -v curl >/dev/null 2>&1 || fail "curl is required."
command -v sha256sum >/dev/null 2>&1 || fail "sha256sum is required."
bash "$ROOT/scripts/lfs/validate-graphics-sources.sh" "$LOCK"
if [[ -n "$PACKAGE_FILTER" && ! "$PACKAGE_FILTER" =~ ^[a-z0-9][a-z0-9+_.-]*$ ]]; then
  fail "Invalid package filter: $PACKAGE_FILTER"
fi

mkdir -p "$DEST_INPUT"
DEST="$(realpath -e "$DEST_INPUT")"
[[ "$DEST" != "/" ]] || fail "Refusing to use the filesystem root as the download directory."
[[ -w "$DEST" ]] || fail "Download directory is not writable: $DEST"

tmpdir="$(mktemp -d "$DEST/.graphics-download.XXXXXX")"
cleanup() { rm -rf "$tmpdir"; }
trap cleanup EXIT
selected_count=0

while IFS= read -r raw || [[ -n "$raw" ]]; do
  line="${raw%%#*}"
  [[ -z "${line//[[:space:]]/}" ]] && continue
  IFS='|' read -r name version archive url checksum fallback_url <<< "$line"
  [[ -z "$PACKAGE_FILTER" || "$name" == "$PACKAGE_FILTER" ]] || continue
  selected_count=$((selected_count + 1))
  final="$DEST/$archive"

  if [[ -f "$final" && ! -L "$final" ]]; then
    if printf '%s  %s\n' "$checksum" "$final" | sha256sum --check --status; then
      echo "[ OK ] $name $version already downloaded and verified."
      continue
    fi
    echo "[WARN] Existing archive has the wrong checksum; replacing it: $archive"
  elif [[ -e "$final" || -L "$final" ]]; then
    fail "Refusing to replace a non-regular archive path: $final"
  fi

  echo "==> Downloading $name $version"
  partial="$tmpdir/$archive.part"
  if ! curl --fail --location --silent --show-error \
    --connect-timeout 20 --max-time 120 --retry 3 --retry-all-errors \
    --proto '=https' --proto-redir '=https' --tlsv1.2 \
    --output "$partial" "$url"; then
    rm -f "$partial"
    [[ -n "${fallback_url:-}" ]] || fail "Primary source download failed and no fallback is pinned for $archive"
    echo "[WARN] Primary source unavailable; trying the pinned mirror for $archive"
    curl --fail --location --silent --show-error \
      --connect-timeout 20 --max-time 120 --retry 3 --retry-all-errors \
      --proto '=https' --proto-redir '=https' --tlsv1.2 \
      --output "$partial" "$fallback_url" ||
      fail "Both primary and pinned mirror downloads failed for $archive"
  fi

  printf '%s  %s\n' "$checksum" "$partial" | sha256sum --check --status ||
    fail "SHA-256 verification failed for $archive (primary or fallback source)"

  mv -f "$partial" "$final"
  echo "[ OK ] $archive verified and stored."
done < "$LOCK"
(( selected_count > 0 )) || fail "No package matched the requested source filter: $PACKAGE_FILTER"

echo
echo "Verified graphics source archives are in: $DEST"
if [[ -n "$PACKAGE_FILTER" ]]; then
  echo "Package filter: $PACKAGE_FILTER"
else
  echo "All entries in the partial lock were selected."
fi
echo "No compilation was performed by this downloader."
