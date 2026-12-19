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
        # Chapter 5's bootstrap Libstdc++ can be configured with the
        # single-thread model. GCC Pass 2 in Chapter 6 rebuilds it with
        # POSIX gthreads. Its /usr/lib64 shared-runtime files are therefore
        # authoritative and must replace any same-named Chapter 5 files in
        # /usr/lib before final Glibc tests or target applications link.
        if [[ "$name" == "libstdc++.so" || "$name" == "libsupc++.so" || "$name" == "libgcc_s.so" || "$name" == "libitm.so" ]] || [[ "$name" =~ ^(libstdc\+\+|libsupc\+\+|libgcc_s|libitm)\.so(\.[0-9]+)+$ ]]; then
          previous="$target.arm64-chapter5-runtime"
          [[ ! -e "$previous" && ! -L "$previous" ]] || fail "Previous Chapter 5 runtime backup already exists: $previous"
          mv -- "$target" "$previous"
          mv -- "$entry" "$target"
          echo "Promoted Chapter 6 POSIX runtime into /usr/lib/$name; preserved prior file as $(basename "$previous")."
          continue
        fi
        # GCC's generated GDB Python helper has a .so.<version>-gdb.py
        # suffix but is not an ELF shared library. Keep the existing /usr/lib
        # helper and preserve a second copy rather than promoting it as runtime.
        case "$name" in
          libstdc++.so.*-gdb.py)
            duplicate="$target.arm64-lib64-duplicate"
            [[ ! -e "$duplicate" && ! -L "$duplicate" ]] || fail "Preserved GDB helper path already exists: $duplicate"
            mv -- "$entry" "$duplicate"
            echo "Preserved secondary GCC GDB helper as $(basename "$duplicate")."
            continue
            ;;
        esac
        # Static archives and module metadata are not selected by the runtime
        # linker. Preserve the secondary copy under a non-linker filename.
        if [[ ( "$name" == *.a || "$name" == *.modules.json || "$name" == *.so.* ) && -f "$entry" && ! -L "$entry" && -f "$target" && ! -L "$target" ]]; then
          duplicate="$target.arm64-lib64-duplicate"
          [[ ! -e "$duplicate" && ! -L "$duplicate" ]] || fail "Preserved duplicate path already exists: $duplicate"
          mv -- "$entry" "$duplicate"
          echo "Preserved secondary GCC runtime file as $(basename "$duplicate")."
          continue
        fi
        # Accept non-authoritative duplicates only when their contents or
        # symlink targets match.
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

# A previous normalization can leave the SONAME link pointing at the
# preserved Chapter 5 bootstrap runtime. Locate the real Chapter 6 shared
# object by the POSIX-thread RTTI symbol that the target Glibc smoke test
# needs, then repair the SONAME and linker links explicitly.
command -v readelf >/dev/null 2>&1 || fail "readelf is required to verify the final ARM64 Libstdc++ runtime."
runtime=""
for candidate in "$LIB"/libstdc++.so.6.*; do
  [[ -f "$candidate" && ! -L "$candidate" ]] || continue
  case "$candidate" in
    *.arm64-chapter5-runtime|*.arm64-lib64-duplicate|*-gdb.py) continue ;;
  esac
  symbols="$(readelf --dyn-syms --wide "$candidate" 2>/dev/null)" || continue
  versions="$(readelf --version-info "$candidate" 2>/dev/null)" || continue
  if [[ "$symbols" == *"_ZTINSt6thread6_StateE"* && "$versions" == *"GLIBCXX_3.4.22"* ]]; then
    runtime="$candidate"
    break
  fi
done

# Some valid toolchains install the SONAME file itself instead of a
# versioned file plus symlink. Accept it only if the required symbol and
# symbol version are genuinely exported by that ELF object.
if [[ -z "$runtime" && -f "$LIB/libstdc++.so.6" && ! -L "$LIB/libstdc++.so.6" ]]; then
  symbols="$(readelf --dyn-syms --wide "$LIB/libstdc++.so.6" 2>/dev/null)" || symbols=""
  versions="$(readelf --version-info "$LIB/libstdc++.so.6" 2>/dev/null)" || versions=""
  if [[ "$symbols" == *"_ZTINSt6thread6_StateE"* && "$versions" == *"GLIBCXX_3.4.22"* ]]; then
    runtime="$LIB/libstdc++.so.6"
  fi
fi
[[ -n "$runtime" ]] || fail "No Chapter 6 Libstdc++ runtime exports _ZTINSt6thread6_StateE@GLIBCXX_3.4.22; refusing to leave the Chapter 5 bootstrap library active."

if [[ "$runtime" != "$LIB/libstdc++.so.6" ]]; then
  [[ ! -e "$LIB/libstdc++.so.6" || -L "$LIB/libstdc++.so.6" ]] || fail "Refusing to replace a regular /usr/lib/libstdc++.so.6 file."
  ln -sfn -- "$(basename "$runtime")" "$LIB/libstdc++.so.6"
fi
if [[ -L "$LIB/libstdc++.so" || ! -e "$LIB/libstdc++.so" ]]; then
  ln -sfn -- libstdc++.so.6 "$LIB/libstdc++.so"
else
  fail "Refusing to replace a non-symlink /usr/lib/libstdc++.so linker path."
fi
resolved_runtime="$(readlink -e "$LIB/libstdc++.so.6")"
[[ "$resolved_runtime" == "$runtime" ]] || fail "Libstdc++ SONAME link does not resolve to the verified Chapter 6 runtime."
echo "Verified Chapter 6 POSIX Libstdc++ runtime: $(basename "$runtime")"

rm -f -- "$LIB/libstdc++.la" "$LIB/libstdc++exp.la" "$LIB/libstdc++fs.la" "$LIB/libsupc++.la"
[[ -s "$LIB/libstdc++.so.6" ]] || fail "Target Libstdc++ shared library is missing after directory normalization."
[[ -s "$LIB/libgcc_s.so.1" ]] || fail "Target GCC shared runtime libgcc_s.so.1 is missing after directory normalization."
[[ ! -e "$LIB64" && ! -L "$LIB64" ]] || fail "Forbidden /usr/lib64 remains after normalization."
echo "ARM64 C++, GCC and libitm runtime libraries normalized into /usr/lib."
