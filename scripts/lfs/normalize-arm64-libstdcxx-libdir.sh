#!/usr/bin/env bash
set -Eeuo pipefail

LFS="${1:?Usage: normalize-arm64-libstdcxx-libdir.sh LFS_ROOT}"
fail(){ echo "ERROR: $*" >&2; exit 1; }
[[ "$LFS" == /* && -d "$LFS" && ! -L "$LFS" ]] || fail "LFS root must be an absolute, real directory."
LFS="$(realpath -e "$LFS")"
[[ "$LFS" != / ]] || fail "Refusing host root."
LIB="$LFS/usr/lib"
LIB64="$LFS/usr/lib64"
[[ -d "$LIB" && ! -L "$LIB" ]] || fail "LFS /usr/lib is missing or unsafe."

if [[ -e "$LIB64" || -L "$LIB64" ]]; then
  [[ -d "$LIB64" && ! -L "$LIB64" ]] || fail "Unexpected non-directory /usr/lib64 path."
  shopt -s nullglob dotglob
  entries=("$LIB64"/*)
  shopt -u nullglob dotglob
  if (("${#entries[@]}" == 0)); then
    rmdir "$LIB64" || fail "Could not remove empty /usr/lib64 directory."
  else
    for entry in "${entries[@]}"; do
      name="$(basename "$entry")"
      # GCC Pass 2 on AArch64 may place these known runtime families in
      # /usr/lib64. Relocate only the explicitly allowed GCC runtimes.
      case "$name" in
        libstdc++*|libsupc++*|libgcc_s*|libitm*) ;;
        *) fail "Refusing to move unexpected ARM64 /usr/lib64 entry: $name" ;;
      esac
      target="$LIB/$name"
      if [[ -e "$target" || -L "$target" ]]; then
        # Keep the canonical /usr/lib copy. Preserve a second GCC runtime
        # file under a non-linker filename; never overwrite either copy.
        if [[ ( "$name" == *.a || "$name" == *.modules.json || "$name" == *.so.* ) && -f "$entry" && ! -L "$entry" && -f "$target" && ! -L "$target" ]]; then
          duplicate="$target.arm64-lib64-duplicate"
          [[ ! -e "$duplicate" && ! -L "$duplicate" ]] || fail "Preserved duplicate path already exists: $duplicate"
          mv -- "$entry" "$duplicate"
          echo "Preserved secondary GCC runtime file as $(basename "$duplicate")."
          continue
        fi
        # Accept a duplicate only when its contents or symlink target match.
        if [[ -f "$entry" && ! -L "$entry" && -f "$target" && ! -L "$target" ]] && cmp -s -- "$entry" "$target"; then
          rm -- "$entry"
          continue
        fi
        if [[ -L "$entry" && -L "$target" ]] && [[ "$(readlink "$entry")" == "$(readlink "$target")" ]]; then
          rm -- "$entry"
          continue
        fi
        fail "Refusing to overwrite non-identical existing /usr/lib/$name."
      fi
      mv -- "$entry" "$target"
    done
    rmdir "$LIB64" || fail "Could not remove normalized /usr/lib64 directory."
  fi
fi

shopt -s nullglob
for helper in "$LIB/"*gdb.py; do
  [[ -f "$helper" && ! -L "$helper" ]] || continue
  sed -i 's#/usr/lib/../lib64#/usr/lib#g' "$helper"
done
shopt -u nullglob
rm -f -- "$LIB/libstdc++.la" "$LIB/libstdc++exp.la" "$LIB/libstdc++fs.la" "$LIB/libsupc++.la"
[[ -s "$LIB/libstdc++.so.6" ]] || fail "Target Libstdc++ shared library is missing after directory normalization."
[[ -s "$LIB/libgcc_s.so.1" ]] || fail "Target GCC shared runtime libgcc_s.so.1 is missing after directory normalization."
[[ ! -e "$LIB64" && ! -L "$LIB64" ]] || fail "Forbidden /usr/lib64 remains after normalization."
echo "ARM64 C++, GCC and libitm runtime libraries normalized into /usr/lib."
