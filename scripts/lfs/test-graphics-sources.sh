#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
VALIDATOR="$ROOT/scripts/lfs/validate-graphics-sources.sh"
FETCHER="$ROOT/scripts/lfs/fetch-graphics-sources.sh"
LOCK="$ROOT/config/graphics-sources.lock"
fail() { echo "ERROR: $*" >&2; exit 1; }

bash -n "$VALIDATOR"
bash -n "$FETCHER"
bash "$VALIDATOR" "$LOCK"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
valid='mesa|26.2.6|mesa-26.2.6.tar.xz|https://archive.mesa3d.org/mesa-26.2.6.tar.xz|b9436b3e1a8be76fbd4823dc884f90596ab7c6ac5e1867a305e66ffccfb31a92'
printf '%s\n' "$valid" > "$tmp/valid.lock"
bash "$VALIDATOR" "$tmp/valid.lock" >/dev/null

reject() {
  local label="$1" line="$2"
  printf '%s\n' "$line" > "$tmp/invalid.lock"
  if bash "$VALIDATOR" "$tmp/invalid.lock" >/dev/null 2>&1; then
    fail "Validator accepted invalid lock entry: $label"
  fi
}
reject "non-HTTPS URL" 'mesa|26.2.6|mesa-26.2.6.tar.xz|http://archive.mesa3d.org/mesa-26.2.6.tar.xz|b9436b3e1a8be76fbd4823dc884f90596ab7c6ac5e1867a305e66ffccfb31a92'
reject "unapproved host" 'mesa|26.2.6|mesa-26.2.6.tar.xz|https://example.invalid/mesa-26.2.6.tar.xz|b9436b3e1a8be76fbd4823dc884f90596ab7c6ac5e1867a305e66ffccfb31a92'
reject "invalid checksum" 'mesa|26.2.6|mesa-26.2.6.tar.xz|https://archive.mesa3d.org/mesa-26.2.6.tar.xz|not-a-sha256'
reject "URL/archive mismatch" 'mesa|26.2.6|mesa-26.2.6.tar.xz|https://archive.mesa3d.org/other.tar.xz|b9436b3e1a8be76fbd4823dc884f90596ab7c6ac5e1867a305e66ffccfb31a92'

cat "$tmp/valid.lock" "$tmp/valid.lock" > "$tmp/duplicate.lock"
if bash "$VALIDATOR" "$tmp/duplicate.lock" >/dev/null 2>&1; then
  fail "Validator accepted duplicate package/archive entries."
fi

grep -q 'sha256sum --check' "$FETCHER" || fail "Downloader does not verify SHA-256."
grep -q -- "--proto '=https'" "$FETCHER" || fail "Downloader does not restrict curl to HTTPS."
grep -q -- "--proto-redir '=https'" "$FETCHER" || fail "Downloader does not restrict redirects to HTTPS."
grep -q '! -L "$final"' "$FETCHER" || fail "Downloader does not reject symlinked archive destinations."
grep -q 'validate-graphics-sources.sh' "$FETCHER" || fail "Downloader does not validate its lockfile first."
grep -q 'PACKAGE_FILTER="${3:-}"' "$FETCHER" || fail "Downloader does not support per-package source selection."
grep -q -- '--retry-all-errors' "$FETCHER" || fail "Downloader does not retry transient network failures."
grep -q 'fallback_url' "$FETCHER" || fail "Downloader does not support a pinned fallback mirror."
for builder in "$ROOT/scripts/lfs/build-xorgproto.sh" "$ROOT/scripts/lfs/build-libdrm.sh"; do
  grep -Fq 'read -r name version archive url checksum fallback_url' "$builder" ||
    fail "Builder does not parse the optional fallback URL: $builder"
done
# A fallback mirror is still pinned by checksum and must use the allowlisted HTTPS host.
printf '%s\n' 'xtrans|1.6.0|xtrans-1.6.0.tar.xz|https://xorg.freedesktop.org/archive/individual/lib/xtrans-1.6.0.tar.xz|faafea166bf2451a173d9d593352940ec6404145c5d1da5c213423ce4d359e92|https://mirrors.nju.edu.cn/gentoo/distfiles/07/xtrans-1.6.0.tar.xz' > "$tmp/fallback.lock"
bash "$VALIDATOR" "$tmp/fallback.lock" >/dev/null
reject "unapproved fallback host" 'xtrans|1.6.0|xtrans-1.6.0.tar.xz|https://xorg.freedesktop.org/archive/individual/lib/xtrans-1.6.0.tar.xz|faafea166bf2451a173d9d593352940ec6404145c5d1da5c213423ce4d359e92|https://example.invalid/xtrans-1.6.0.tar.xz'
grep -q 'No package matched the requested source filter' "$FETCHER" || fail "Downloader does not fail when a source filter matches nothing."

# Exercise the symlink-destination guard without network access.
mkdir -p "$tmp/bin" "$tmp/dest"
cat > "$tmp/bin/curl" <<'CURL'
#!/usr/bin/env bash
echo called > "$CURL_MARKER"
exit 99
CURL
chmod +x "$tmp/bin/curl"
ln -s /dev/null "$tmp/dest/mesa-26.2.6.tar.xz"
export CURL_MARKER="$tmp/curl-was-called"
if PATH="$tmp/bin:$PATH" bash "$FETCHER" "$tmp/valid.lock" "$tmp/dest" >/dev/null 2>&1; then
  fail "Downloader accepted a symlinked archive destination."
fi
[[ ! -e "$CURL_MARKER" ]] || fail "Downloader invoked curl before rejecting the symlink."

# Exercise package filtering with a deterministic fake curl; no network is used.
mkdir -p "$tmp/fake-bin" "$tmp/filter-dest"
printf 'fixture archive bytes\n' > "$tmp/archive.fixture"
fixture_sha="$(sha256sum "$tmp/archive.fixture" | awk '{print $1}')"
printf 'xorgproto|2026.1|xorgproto-2026.1.tar.xz|https://xorg.freedesktop.org/archive/individual/proto/xorgproto-2026.1.tar.xz|%s\n' "$fixture_sha" > "$tmp/filter.lock"
cat > "$tmp/fake-bin/curl" <<'CURL'
#!/usr/bin/env bash
out=''
while (($#)); do
  if [[ "$1" == --output ]]; then out="$2"; shift 2; else shift; fi
done
[[ -n "$out" ]] || exit 91
cp "$CURL_FIXTURE" "$out"
CURL
chmod +x "$tmp/fake-bin/curl"
export CURL_FIXTURE="$tmp/archive.fixture"
PATH="$tmp/fake-bin:$PATH" bash "$FETCHER" "$tmp/filter.lock" "$tmp/filter-dest" xorgproto >/dev/null
cmp "$tmp/archive.fixture" "$tmp/filter-dest/xorgproto-2026.1.tar.xz" || fail "Filtered source fetch did not store the selected archive."
if PATH="$tmp/fake-bin:$PATH" bash "$FETCHER" "$tmp/filter.lock" "$tmp/filter-dest" libdrm >/dev/null 2>&1; then
  fail "Downloader accepted a package filter that matched no source."
fi


# Exercise the fallback path with a deterministic fake curl. The primary URL
# fails, the separately pinned HTTPS mirror supplies the identical bytes, and
# the downloader must still verify the original SHA-256 before storing them.
mkdir -p "$tmp/fallback-bin" "$tmp/fallback-dest"
printf 'xtrans fixture archive bytes\n' > "$tmp/xtrans.fixture"
fallback_sha="$(sha256sum "$tmp/xtrans.fixture" | awk '{print $1}')"
printf 'xtrans|1.6.0|xtrans-1.6.0.tar.xz|https://xorg.freedesktop.org/archive/individual/lib/xtrans-1.6.0.tar.xz|%s|https://mirrors.nju.edu.cn/gentoo/distfiles/07/xtrans-1.6.0.tar.xz\n' "$fallback_sha" > "$tmp/fallback-fetch.lock"
cat > "$tmp/fallback-bin/curl" <<'CURL'
#!/usr/bin/env bash
out=''
url=''
while (($#)); do
  case "$1" in
    --output) out="$2"; shift 2 ;;
    https://*) url="$1"; shift ;;
    *) shift ;;
  esac
done
[[ -n "$out" && -n "$url" ]] || exit 91
printf '%s\n' "$url" >> "$CURL_URL_LOG"
case "$url" in
  https://xorg.freedesktop.org/*) exit 7 ;;
  https://mirrors.nju.edu.cn/*) cp "$CURL_FIXTURE" "$out" ;;
  *) exit 92 ;;
esac
CURL
chmod +x "$tmp/fallback-bin/curl"
export CURL_FIXTURE="$tmp/xtrans.fixture"
export CURL_URL_LOG="$tmp/fallback-urls.log"
PATH="$tmp/fallback-bin:$PATH" bash "$FETCHER" "$tmp/fallback-fetch.lock" "$tmp/fallback-dest" xtrans >/dev/null
cmp "$tmp/xtrans.fixture" "$tmp/fallback-dest/xtrans-1.6.0.tar.xz" || fail "Fallback mirror did not store the checksum-pinned archive."
[[ "$(wc -l < "$CURL_URL_LOG")" -eq 2 ]] || fail "Downloader did not try both primary and fallback URLs."
grep -Fq 'https://xorg.freedesktop.org/' "$CURL_URL_LOG" || fail "Primary graphics source was not attempted."
grep -Fq 'https://mirrors.nju.edu.cn/' "$CURL_URL_LOG" || fail "Pinned fallback mirror was not attempted."

echo "Graphics source lock tests: OK"
echo "NOTE: tests use a fake downloader for filtering; they do not compile packages."
