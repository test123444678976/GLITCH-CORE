#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
HELPER="$ROOT/scripts/lfs/normalize-arm64-libstdcxx-libdir.sh"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$HELPER" || fail "ARM64 runtime normalizer has invalid Bash syntax."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
# The normalizer must inspect ELF symbol versions; this deterministic shim
# gives the fixtures the Chapter 6 POSIX runtime's required symbol contract.
mkdir -p "$tmp/bin"
cat > "$tmp/bin/readelf" <<'EOF'
#!/usr/bin/env bash
case "$1" in
  --dyn-syms) printf '%s\n' 'GLOBAL DEFAULT _ZTINSt6thread6_StateE' ;;
  --version-info) printf '%s\n' 'Name: GLIBCXX_3.4.22' ;;
  *) exit 2 ;;
esac
EOF
chmod 0755 "$tmp/bin/readelf"
export PATH="$tmp/bin:$PATH"
LFS="$tmp/lfs"
mkdir -p "$LFS/sources" "$LFS/usr/lib" "$LFS/usr/lib64"
printf 'canonical shared library fixture\n' > "$LFS/usr/lib/libstdc++.so.6.0.36"
printf 'secondary shared library fixture\n' > "$LFS/usr/lib64/libstdc++.so.6.0.36"
ln -s libstdc++.so.6.0.36 "$LFS/usr/lib64/libstdc++.so.6"
ln -s libstdc++.so.6 "$LFS/usr/lib64/libstdc++.so"
printf 'static library fixture\n' > "$LFS/usr/lib64/libstdc++.a"
printf 'path=/usr/lib/../lib64\n' > "$LFS/usr/lib64/libstdc++.so.6.0.36-gdb.py"
ln -s libgcc_s.so.1.1 "$LFS/usr/lib64/libgcc_s.so.1"
ln -s libgcc_s.so.1 "$LFS/usr/lib64/libgcc_s.so"
printf 'GCC runtime fixture\n' > "$LFS/usr/lib64/libgcc_s.so.1.1"
printf 'GCC transactional memory fixture\n' > "$LFS/usr/lib64/libitm.a"
printf 'static library fixture\n' > "$LFS/usr/lib/libstdc++.a"
printf 'canonical GCC module metadata\n' > "$LFS/usr/lib/libstdc++.modules.json"
printf 'secondary GCC module metadata\n' > "$LFS/usr/lib64/libstdc++.modules.json"
bash "$HELPER" "$LFS" >/dev/null || fail "Valid C++, GCC and libitm runtime layout was not normalized."
bash "$HELPER" "$LFS" >/dev/null || fail "Second normalization pass was not idempotent."
[[ "$(cat "$LFS/usr/lib/libstdc++.so.6.0.36")" == "secondary shared library fixture" ]] || fail "Chapter 6 POSIX Libstdc++ runtime was not promoted."
[[ "$(cat "$LFS/sources/arm64-runtime-backups/libstdc++.so.6.0.36.arm64-chapter5-runtime")" == "canonical shared library fixture" ]] || fail "Chapter 5 single-thread Libstdc++ runtime was not preserved as a backup."
[[ -L "$LFS/usr/lib/libstdc++.so.6" && "$(readlink "$LFS/usr/lib/libstdc++.so.6")" == libstdc++.so.6.0.36 ]] || fail "Libstdc++ soname symlink was not preserved."
[[ -L "$LFS/usr/lib/libstdc++.so" && "$(readlink "$LFS/usr/lib/libstdc++.so")" == libstdc++.so.6 ]] || fail "Libstdc++ linker symlink was not preserved."
[[ -L "$LFS/usr/lib/libgcc_s.so.1" && "$(readlink "$LFS/usr/lib/libgcc_s.so.1")" == libgcc_s.so.1.1 ]] || fail "GCC runtime soname symlink was not preserved."
[[ -L "$LFS/usr/lib/libgcc_s.so" && "$(readlink "$LFS/usr/lib/libgcc_s.so")" == libgcc_s.so.1 ]] || fail "GCC runtime linker symlink was not preserved."
[[ -s "$LFS/usr/lib/libgcc_s.so.1.1" ]] || fail "GCC runtime shared object was not moved."
[[ -s "$LFS/usr/lib/libitm.a" ]] || fail "GCC libitm static runtime was not moved."
[[ "$(cat "$LFS/usr/lib/libstdc++.a")" == "static library fixture" ]] || fail "Canonical static runtime was not preserved."
[[ "$(cat "$LFS/sources/arm64-runtime-backups/libstdc++.a.arm64-lib64-duplicate")" == "static library fixture" ]] || fail "Secondary static runtime archive was not preserved separately."
[[ "$(cat "$LFS/usr/lib/libstdc++.modules.json")" == "canonical GCC module metadata" ]] || fail "Canonical GCC module metadata was modified."
[[ "$(cat "$LFS/sources/arm64-runtime-backups/libstdc++.modules.json.arm64-lib64-duplicate")" == "secondary GCC module metadata" ]] || fail "Secondary GCC module metadata was not preserved separately."
grep -Fq 'path=/usr/lib' "$LFS/usr/lib/libstdc++.so.6.0.36-gdb.py" || fail "GDB helper path was not normalized."
! grep -Fq '/usr/lib/../lib64' "$LFS/usr/lib/libstdc++.so.6.0.36-gdb.py" || fail "GDB helper retains the lib64 path."
[[ ! -e "$LFS/usr/lib64" && ! -L "$LFS/usr/lib64" ]] || fail "Forbidden lib64 directory remains."
[[ -z "$(find "$LFS/usr/lib" -maxdepth 1 \( -name '*.arm64-chapter5-runtime' -o -name '*.arm64-lib64-duplicate' \) -print -quit)" ]] || fail "Runtime backup artifacts remain in the linker-scanned /usr/lib directory."
[[ -s "$LFS/sources/arm64-runtime-backups/libstdc++.so.6.0.36.arm64-chapter5-runtime" ]] || fail "Chapter 5 Libstdc++ backup was not kept outside /usr/lib."
[[ ! -e "$LFS/usr/lib/libstdc++.la" ]] || fail "Libtool archive was not removed."

# Regression: an earlier normalizer run can leave the SONAME link pointing
# directly at the archived Chapter 5 bootstrap runtime. The Chapter 6
# versioned ELF object is present in /usr/lib but no newer SONAME link exists.
STALE="$tmp/stale-soname-lfs"
mkdir -p "$STALE/sources" "$STALE/usr/lib" "$STALE/usr/lib64"
printf 'Chapter 5 single-thread bootstrap library\n' > "$STALE/sources/arm64-runtime-backups/libstdc++.so.6.0.36.arm64-chapter5-runtime"
ln -s libstdc++.so.6.0.36.arm64-chapter5-runtime "$STALE/usr/lib/libstdc++.so.6"
ln -s libstdc++.so.6 "$STALE/usr/lib/libstdc++.so"
printf 'Chapter 6 POSIX gthreads library\n' > "$STALE/usr/lib64/libstdc++.so.6.0.36"
printf 'GCC runtime fixture\n' > "$STALE/usr/lib/libgcc_s.so.1"
bash "$HELPER" "$STALE" >/dev/null || fail "Stale Chapter 5 Libstdc++ SONAME link was not repaired."
[[ -L "$STALE/usr/lib/libstdc++.so.6" && "$(readlink "$STALE/usr/lib/libstdc++.so.6")" == libstdc++.so.6.0.36 ]] || fail "SONAME still points to the archived Chapter 5 runtime."
[[ -s "$STALE/sources/arm64-runtime-backups/libstdc++.so.6.0.36.arm64-chapter5-runtime" ]] || fail "Stale Chapter 5 runtime was not preserved outside /usr/lib."
[[ "$(cat "$STALE/usr/lib/$(readlink "$STALE/usr/lib/libstdc++.so.6")")" == "Chapter 6 POSIX gthreads library" ]] || fail "SONAME does not resolve to the Chapter 6 runtime."

EMPTY="$tmp/empty-lfs"
mkdir -p "$EMPTY/sources" "$EMPTY/usr/lib" "$EMPTY/usr/lib64"
printf 'shared library fixture\n' > "$EMPTY/usr/lib/libstdc++.so.6"
printf 'GCC runtime fixture\n' > "$EMPTY/usr/lib/libgcc_s.so.1"
bash "$HELPER" "$EMPTY" >/dev/null || fail "An empty /usr/lib64 directory was not safely removed."
[[ ! -e "$EMPTY/usr/lib64" && ! -L "$EMPTY/usr/lib64" ]] || fail "Empty /usr/lib64 directory remains."

BAD="$tmp/bad-lfs"
mkdir -p "$BAD/sources" "$BAD/usr/lib" "$BAD/usr/lib64"
printf 'unexpected\n' > "$BAD/usr/lib64/README"
if bash "$HELPER" "$BAD" >/dev/null 2>&1; then fail "Unexpected /usr/lib64 content was silently accepted."; fi

COLLISION="$tmp/collision-lfs"
mkdir -p "$COLLISION/sources" "$COLLISION/usr/lib" "$COLLISION/usr/lib64"
printf 'different target static library\n' > "$COLLISION/usr/lib/libstdc++.a"
printf 'incoming static library\n' > "$COLLISION/usr/lib64/libstdc++.a"
printf 'shared library fixture\n' > "$COLLISION/usr/lib/libstdc++.so.6"
printf 'GCC runtime fixture\n' > "$COLLISION/usr/lib/libgcc_s.so.1"
bash "$HELPER" "$COLLISION" >/dev/null || fail "A secondary static archive was not preserved safely."
[[ "$(cat "$COLLISION/usr/lib/libstdc++.a")" == "different target static library" ]] || fail "Normalization modified the canonical target library."
[[ "$(cat "$COLLISION/sources/arm64-runtime-backups/libstdc++.a.arm64-lib64-duplicate")" == "incoming static library" ]] || fail "Non-identical secondary archive was not preserved."

COLLISION_SO="$tmp/collision-so-lfs"
mkdir -p "$COLLISION_SO/sources" "$COLLISION_SO/usr/lib" "$COLLISION_SO/usr/lib64"
printf 'canonical shared library\n' > "$COLLISION_SO/usr/lib/libstdc++.so.6"
printf 'GCC runtime fixture\n' > "$COLLISION_SO/usr/lib/libgcc_s.so.1"
printf 'different shared library\n' > "$COLLISION_SO/usr/lib64/libstdc++.so.6"
bash "$HELPER" "$COLLISION_SO" >/dev/null || fail "A secondary versioned GCC shared library was not preserved safely."
[[ "$(cat "$COLLISION_SO/usr/lib/libstdc++.so.6")" == "different shared library" ]] || fail "Chapter 6 shared-library runtime was not promoted."
[[ "$(cat "$COLLISION_SO/sources/arm64-runtime-backups/libstdc++.so.6.arm64-chapter5-runtime")" == "canonical shared library" ]] || fail "Chapter 5 shared-library runtime was not preserved as a backup."
COLLISION_GDB="$tmp/collision-gdb-lfs"
mkdir -p "$COLLISION_GDB/sources" "$COLLISION_GDB/usr/lib" "$COLLISION_GDB/usr/lib64"
printf '%s\n' 'canonical gdb helper path=/usr/lib' > "$COLLISION_GDB/usr/lib/libstdc++.so.6.0.36-gdb.py"
printf '%s\n' 'secondary gdb helper path=/usr/lib/../lib64' > "$COLLISION_GDB/usr/lib64/libstdc++.so.6.0.36-gdb.py"
printf 'shared library fixture\\n' > "$COLLISION_GDB/usr/lib64/libstdc++.so.6.0.36"
ln -s libstdc++.so.6.0.36 "$COLLISION_GDB/usr/lib64/libstdc++.so.6"
ln -s libstdc++.so.6 "$COLLISION_GDB/usr/lib64/libstdc++.so"
printf 'GCC runtime fixture\\n' > "$COLLISION_GDB/usr/lib64/libgcc_s.so.1.1"
ln -s libgcc_s.so.1.1 "$COLLISION_GDB/usr/lib64/libgcc_s.so.1"
ln -s libgcc_s.so.1 "$COLLISION_GDB/usr/lib64/libgcc_s.so"
bash "$HELPER" "$COLLISION_GDB" >/dev/null || fail "GDB helper collision was not preserved safely."
[[ "$(cat "$COLLISION_GDB/usr/lib/libstdc++.so.6.0.36-gdb.py")" == "canonical gdb helper path=/usr/lib" ]] || fail "Canonical GDB helper was replaced."
[[ "$(cat "$COLLISION_GDB/sources/arm64-runtime-backups/libstdc++.so.6.0.36-gdb.py.arm64-lib64-duplicate")" == "secondary gdb helper path=/usr/lib/../lib64" ]] || fail "Secondary GDB helper was not preserved separately."
echo "ARM64 C++, GCC and libitm runtime directory normalization regression tests: OK"
