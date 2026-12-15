#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
HELPER="$ROOT/scripts/lfs/normalize-arm64-libstdcxx-libdir.sh"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$HELPER" || fail "ARM64 Libstdc++ normalizer has invalid Bash syntax."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
LFS="$tmp/lfs"
mkdir -p "$LFS/usr/lib" "$LFS/usr/lib64"
printf 'shared library fixture\n' > "$LFS/usr/lib64/libstdc++.so.6.0.36"
ln -s libstdc++.so.6.0.36 "$LFS/usr/lib64/libstdc++.so.6"
ln -s libstdc++.so.6 "$LFS/usr/lib64/libstdc++.so"
printf 'static library fixture\n' > "$LFS/usr/lib64/libstdc++.a"
printf 'path=/usr/lib/../lib64\n' > "$LFS/usr/lib64/libstdc++.so.6.0.36-gdb.py"
printf 'libdir=/usr/lib/../lib64\n' > "$LFS/usr/lib64/libstdc++.la"
bash "$HELPER" "$LFS" >/dev/null || fail "Valid libstdc++ layout was not normalized."
[[ -s "$LFS/usr/lib/libstdc++.so.6.0.36" ]] || fail "Shared library was not moved."
[[ -L "$LFS/usr/lib/libstdc++.so.6" && "$(readlink "$LFS/usr/lib/libstdc++.so.6")" == libstdc++.so.6.0.36 ]] || fail "Shared-library symlink was not preserved."
[[ -L "$LFS/usr/lib/libstdc++.so" && "$(readlink "$LFS/usr/lib/libstdc++.so")" == libstdc++.so.6 ]] || fail "Linker symlink was not preserved."
grep -Fq 'path=/usr/lib' "$LFS/usr/lib/libstdc++.so.6.0.36-gdb.py" || fail "GDB helper path was not normalized."
! grep -Fq '/usr/lib/../lib64' "$LFS/usr/lib/libstdc++.so.6.0.36-gdb.py" || fail "GDB helper retains the lib64 path."
[[ ! -e "$LFS/usr/lib64" && ! -L "$LFS/usr/lib64" ]] || fail "Forbidden lib64 directory remains."
[[ ! -e "$LFS/usr/lib/libstdc++.la" ]] || fail "Libtool archive was not removed."

EMPTY="$tmp/empty-lfs"
mkdir -p "$EMPTY/usr/lib" "$EMPTY/usr/lib64"
printf 'shared library fixture\\n' > "$EMPTY/usr/lib/libstdc++.so.6"
bash "$HELPER" "$EMPTY" >/dev/null || fail "An empty /usr/lib64 directory was not safely removed."
[[ ! -e "$EMPTY/usr/lib64" && ! -L "$EMPTY/usr/lib64" ]] || fail "Empty /usr/lib64 directory remains."

BAD="$tmp/bad-lfs"
mkdir -p "$BAD/usr/lib" "$BAD/usr/lib64"
printf 'unexpected\n' > "$BAD/usr/lib64/README"
if bash "$HELPER" "$BAD" >/dev/null 2>&1; then
  fail "Unexpected /usr/lib64 content was silently accepted."
fi
echo "ARM64 Libstdc++ directory normalization regression tests: OK"
