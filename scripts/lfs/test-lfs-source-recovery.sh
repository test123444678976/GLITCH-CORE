#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
HELPER="$ROOT/scripts/lfs/ensure-lfs-sources.sh"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$HELPER" || fail "LFS source recovery helper has invalid Bash syntax."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/sources" "$tmp/bin"

printf 'verified fixture archive\n' > "$tmp/sources/fixture-1.0.tar.gz"
printf 'recovery payload\n' > "$tmp/recovery-payload"
checksum="$(md5sum "$tmp/sources/fixture-1.0.tar.gz" | awk '{print $1}')"
recovery_checksum="$(md5sum "$tmp/recovery-payload" | awk '{print $1}')"
printf '%s  fixture-1.0.tar.gz\n%s  recovered-1.0.tar.gz\n' \
  "$checksum" "$recovery_checksum" > "$tmp/sources/md5sums"
printf 'https://example.invalid/recovered-1.0.tar.gz\n' > "$tmp/sources/wget-list.normalized"

cat > "$tmp/bin/wget" <<'WGET'
#!/usr/bin/env bash
set -Eeuo pipefail
output=""
for arg in "$@"; do
  case "$arg" in
    --output-document=*) output="${arg#--output-document=}" ;;
  esac
done
[[ -n "$output" && -s "${RECOVERY_FIXTURE:-}" ]] || exit 2
cp -- "$RECOVERY_FIXTURE" "$output"
WGET
chmod +x "$tmp/bin/wget"

PATH="$tmp/bin:$PATH" RECOVERY_FIXTURE="$tmp/recovery-payload" \
  bash "$HELPER" "$tmp/sources" >/dev/null ||
  fail "A missing archive was not recovered from its official URL."
cmp -s "$tmp/recovery-payload" "$tmp/sources/recovered-1.0.tar.gz" ||
  fail "Recovered archive does not match the fixture payload."
[[ -s "$tmp/sources/fixture-1.0.tar.gz" ]] ||
  fail "The recovery helper removed an existing valid archive."

# A checksum mismatch must fail and must not replace the target with bad bytes.
printf 'wrong payload\n' > "$tmp/wrong-payload"
bad_checksum="$(md5sum "$tmp/wrong-payload" | awk '{print $1}')"
printf '%s  bad-1.0.tar.gz\n' "$recovery_checksum" >> "$tmp/sources/md5sums"
printf 'https://example.invalid/bad-1.0.tar.gz\n' >> "$tmp/sources/wget-list.normalized"
if PATH="$tmp/bin:$PATH" RECOVERY_FIXTURE="$tmp/wrong-payload" \
  bash "$HELPER" "$tmp/sources" >/dev/null 2>&1; then
  fail "A checksum-invalid source archive was accepted."
fi
[[ ! -e "$tmp/sources/bad-1.0.tar.gz" ]] ||
  fail "Checksum-invalid archive was installed."
echo "LFS source recovery regression tests: OK"
