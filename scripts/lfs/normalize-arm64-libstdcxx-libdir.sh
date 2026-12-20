#!/usr/bin/env bash
set -Eeuo pipefail

LFS="${1:?Usage: normalize-arm64-libstdcxx-libdir.sh LFS_ROOT}"
fail(){ echo "ERROR: $*" >&2; exit 1; }
[[ "$LFS" == /* && -d "$LFS" && ! -L "$LFS" ]] || fail "LFS root must be an absolute, real directory."
LFS="$(realpath -e "$LFS")"
[[ "$LFS" != / ]] || fail "Refusing host root."

LIB="$LFS/usr/lib"
LIB64="$LFS/usr/lib64"
SOURCES="$LFS/sources"
[[ -d "$LIB" && ! -L "$LIB" ]] || fail "LFS /usr/lib is missing or unsafe."
[[ -d "$SOURCES" && ! -L "$SOURCES" ]] || fail "LFS /sources is missing or unsafe."

# Never leave backups in a linker-scanned directory. In particular, ldconfig
# treats names beginning with lib*.so as library candidates even when they
# have a private suffix. Keep Chapter 5 copies and duplicate metadata outside
# /usr/lib so a later ldconfig invocation cannot select a bootstrap library.
BACKUP_DIR="$SOURCES/arm64-runtime-backups"
[[ ! -L "$BACKUP_DIR" ]] || fail "Refusing symlinked runtime backup directory."
install -d -m 0700 "$BACKUP_DIR"
[[ -d "$BACKUP_DIR" && ! -L "$BACKUP_DIR" ]] || fail "Runtime backup directory is unsafe."

preserve_file(){
  local source="$1" destination="$2"
  if [[ -e "$destination" || -L "$destination" ]]; then
    if [[ -L "$source" && -L "$destination" ]] && [[ "$(readlink "$source")" == "$(readlink "$destination")" ]]; then
      rm -- "$source"
      return 0
    fi
    if [[ -f "$source" && ! -L "$source" && -f "$destination" && ! -L "$destination" ]] && cmp -s -- "$source" "$destination"; then
      rm -- "$source"
      return 0
    fi
    fail "Runtime backup collision; refusing to overwrite $destination"
  fi
  mv -- "$source" "$destination"
}

# Migrate backups produced by older versions of this helper out of /usr/lib.
shopt -s nullglob dotglob
legacy_backups=("$LIB/"*.arm64-chapter5-runtime "$LIB/"*.arm64-lib64-duplicate)
for saved in "${legacy_backups[@]}"; do
  [[ -e "$saved" || -L "$saved" ]] || continue
  preserve_file "$saved" "$BACKUP_DIR/$(basename "$saved")"
done

if [[ -e "$LIB64" || -L "$LIB64" ]]; then
  [[ -d "$LIB64" && ! -L "$LIB64" ]] || fail "Unexpected non-directory /usr/lib64 path."
  entries=("$LIB64"/*)
  if (("${#entries[@]}" == 0)); then
    rmdir "$LIB64" || fail "Could not remove empty /usr/lib64 directory."
  else
    for entry in "${entries[@]}"; do
      name="$(basename "$entry")"
      case "$name" in
        libstdc++*|libsupc++*|libgcc_s*|libitm*) ;;
        *) fail "Refusing to move unexpected ARM64 /usr/lib64 entry: $name" ;;
      esac
      target="$LIB/$name"
      if [[ -e "$target" || -L "$target" ]]; then
        # The Chapter 6 runtime supersedes the Chapter 5 bootstrap runtime.
        if [[ "$name" == "libstdc++.so" || "$name" == "libsupc++.so" || "$name" == "libgcc_s.so" || "$name" == "libitm.so" ]] || [[ "$name" =~ ^(libstdc\+\+|libsupc\+\+|libgcc_s|libitm)\.so(\.[0-9]+)+$ ]]; then
          previous="$BACKUP_DIR/$name.arm64-chapter5-runtime"
          preserve_file "$target" "$previous"
          mv -- "$entry" "$target"
          echo "Promoted Chapter 6 POSIX runtime into /usr/lib/$name; prior file moved outside the library path."
          continue
        fi

        case "$name" in
          libstdc++.so.*-gdb.py)
            duplicate="$BACKUP_DIR/$name.arm64-lib64-duplicate"
            preserve_file "$entry" "$duplicate"
            echo "Preserved secondary GCC GDB helper outside /usr/lib: $(basename "$duplicate")."
            continue
            ;;
        esac

        if [[ ( "$name" == *.a || "$name" == *.modules.json || "$name" == *.so.* ) && -f "$entry" && ! -L "$entry" && -f "$target" && ! -L "$target" ]]; then
          duplicate="$BACKUP_DIR/$name.arm64-lib64-duplicate"
          preserve_file "$entry" "$duplicate"
          echo "Preserved secondary GCC runtime file outside /usr/lib: $(basename "$duplicate")."
          continue
        fi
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

# Normalize the canonical GDB helper, if present. Duplicate helpers are stored
# under /sources/arm64-runtime-backups and cannot be seen by ldconfig.
for helper in "$LIB/"*gdb.py; do
  [[ -f "$helper" && ! -L "$helper" ]] || continue
  sed -i 's#/usr/lib/../lib64#/usr/lib#g' "$helper"
done

# Select the actual Chapter 6 POSIX shared object, then reset both linker and
# SONAME links. The native C++17 execution probe in the Chapter 8 workflow is
# the final behavioral gate; this ELF check prevents a bootstrap SONAME link.
command -v readelf >/dev/null 2>&1 || fail "readelf is required to verify the final ARM64 Libstdc++ runtime."
runtime=""
for candidate in "$LIB"/libstdc++.so.6.*; do
  [[ -f "$candidate" && ! -L "$candidate" ]] || continue
  case "$candidate" in
    *-gdb.py) continue ;;
  esac
  symbols="$(readelf --dyn-syms --wide "$candidate" 2>/dev/null)" || continue
  versions="$(readelf --version-info "$candidate" 2>/dev/null)" || continue
  if [[ "$symbols" == *"_ZTINSt6thread6_StateE"* && "$versions" == *"GLIBCXX_3.4.22"* ]]; then
    runtime="$candidate"
    break
  fi
done

if [[ -z "$runtime" && -f "$LIB/libstdc++.so.6" && ! -L "$LIB/libstdc++.so.6" ]]; then
  symbols="$(readelf --dyn-syms --wide "$LIB/libstdc++.so.6" 2>/dev/null)" || symbols=""
  versions="$(readelf --version-info "$LIB/libstdc++.so.6" 2>/dev/null)" || versions=""
  if [[ "$symbols" == *"_ZTINSt6thread6_StateE"* && "$versions" == *"GLIBCXX_3.4.22"* ]]; then
    runtime="$LIB/libstdc++.so.6"
  fi
fi
[[ -n "$runtime" ]] || fail "No Chapter 6 Libstdc++ candidate exports the expected POSIX-thread symbol/version contract."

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

[[ -s "$LIB/libstdc++.so.6" ]] || fail "Target Libstdc++ shared library is missing after directory normalization."
[[ -s "$LIB/libgcc_s.so.1" ]] || fail "Target GCC shared runtime libgcc_s.so.1 is missing after directory normalization."
[[ ! -e "$LIB64" && ! -L "$LIB64" ]] || fail "Forbidden /usr/lib64 remains after normalization."
shopt -u nullglob dotglob

# Final invariant: no backup artefact may remain in the linker-scanned path.
shopt -s nullglob
leftovers=("$LIB/"*.arm64-chapter5-runtime "$LIB/"*.arm64-lib64-duplicate)
shopt -u nullglob
(("( ${#leftovers[@]} == 0 )) || fail "Runtime backup files remain under /usr/lib and could confuse ldconfig."
echo "Verified Chapter 6 POSIX Libstdc++ runtime: $(basename "$runtime")"
echo "Chapter 5/duplicate backups stored outside /usr/lib: $BACKUP_DIR"
echo "ARM64 C++, GCC and libitm runtime libraries normalized into /usr/lib."
