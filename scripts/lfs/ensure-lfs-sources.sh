#!/usr/bin/env bash
set -Eeuo pipefail

SOURCES="${1:?Usage: ensure-lfs-sources.sh SOURCES_DIR}"
MANIFEST="$SOURCES/md5sums"
URL_LIST="$SOURCES/wget-list.normalized"
fail(){ echo "ERROR: $*" >&2; exit 1; }

[[ -d "$SOURCES" && ! -L "$SOURCES" ]] || fail "Invalid LFS sources directory."
[[ -s "$MANIFEST" && ! -L "$MANIFEST" ]] || fail "Official LFS checksum manifest is missing."
[[ -s "$URL_LIST" && ! -L "$URL_LIST" ]] || fail "Normalized official LFS download list is missing."
command -v wget >/dev/null 2>&1 || fail "wget is required."
command -v md5sum >/dev/null 2>&1 || fail "md5sum is required."

recovered=0
while read -r expected archive remainder; do
  [[ -n "${expected:-}" && -n "${archive:-}" ]] || continue
  [[ "$expected" =~ ^[[:xdigit:]]{32}$ ]] || continue
  [[ "$archive" =~ ^[A-Za-z0-9._+-]+$ ]] || fail "Unsafe archive name in official manifest: $archive"

  if [[ -f "$SOURCES/$archive" && ! -L "$SOURCES/$archive" ]] &&
     (cd "$SOURCES" && printf '%s  %s\n' "$expected" "$archive" | md5sum --check --status -); then
    continue
  fi

  url="$(awk -v archive="$archive" '{
    n=split($0, part, "/")
    if (part[n] == archive) { print; exit }
  }' "$URL_LIST")"
  [[ -n "$url" ]] || fail "No official HTTPS download URL found for missing or invalid archive: $archive"
  [[ "$url" == https://* ]] || fail "Refusing non-HTTPS source URL for $archive: $url"

  candidates=("$url")
  case "$url" in
    https://mirrors.kernel.org/gnu/*)
      gnu_path="${url#https://mirrors.kernel.org/gnu/}"
      candidates+=("https://ftp.gnu.org/gnu/$gnu_path")
      ;;
    https://ftp.gnu.org/gnu/*)
      gnu_path="${url#https://ftp.gnu.org/gnu/}"
      candidates+=("https://mirrors.kernel.org/gnu/$gnu_path")
      ;;
  esac

  tmp=""
  for candidate in "${candidates[@]}"; do
    tmp="$(mktemp "$SOURCES/.$archive.XXXXXX")"
    echo "==> Recovering missing or invalid LFS source: $archive"
    if wget --https-only --tries=2 --timeout=30 --waitretry=2 --output-document="$tmp" "$candidate"; then
      if printf '%s  %s\n' "$expected" "$tmp" | md5sum --check --status -; then
        mv -f -- "$tmp" "$SOURCES/$archive"
        tmp=""
        echo "==> Recovered and checksum-verified $archive"
        recovered=$((recovered + 1))
        break
      fi
      echo "WARNING: checksum mismatch from $candidate" >&2
    else
      echo "WARNING: download failed from $candidate" >&2
    fi
    rm -f -- "$tmp"
    tmp=""
  done
  [[ -s "$SOURCES/$archive" ]] || fail "Could not recover a checksum-valid source archive: $archive"
  (cd "$SOURCES" && printf '%s  %s\n' "$expected" "$archive" | md5sum --check --status -) ||
    fail "Recovered archive failed its final official checksum: $archive"
done < "$MANIFEST"

echo "==> LFS source recovery complete; recovered $recovered archive(s)."
