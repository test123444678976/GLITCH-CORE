#!/usr/bin/env bash
set -Eeuo pipefail

SOURCE_DIR="\${1:-}"
fail(){ echo "ERROR: $*" >&2; exit 1; }

[[ "$SOURCE_DIR" == /* && -d "$SOURCE_DIR" && ! -L "$SOURCE_DIR" ]] || fail "dpkg source directory must be an absolute, non-symlinked directory."
SOURCE_DIR="$(realpath -e -- "$SOURCE_DIR")"
[[ "$(basename "$SOURCE_DIR")" == "dpkg-1.23.11" ]] || fail "Refusing to patch an unexpected dpkg source directory."

LOG_SOURCE="$SOURCE_DIR/lib/dpkg/log.c"
[[ -f "$LOG_SOURCE" && ! -L "$LOG_SOURCE" ]] || fail "Expected dpkg lib/dpkg/log.c is missing or unsafe."
grep -Fq 'free(log_file);' "$LOG_SOURCE" || fail "Pinned dpkg log.c no longer contains the expected free(log_file) call."

anchor_count="$(grep -Fxc '#include <dpkg/fdio.h>' "$LOG_SOURCE" || true)"
[[ "$anchor_count" == 1 ]] || fail "Expected exactly one dpkg/fdio.h include anchor in log.c."
stdlib_count="$(grep -Fxc '#include <stdlib.h>' "$LOG_SOURCE" || true)"
if [[ "$stdlib_count" == 0 ]]; then
  sed -i '/^#include <dpkg\/fdio\.h>$/a #include <stdlib.h>' "$LOG_SOURCE"
elif [[ "$stdlib_count" != 1 ]]; then
  fail "Unexpected duplicate stdlib.h includes in dpkg log.c."
fi
grep -Fqx '#include <stdlib.h>' "$LOG_SOURCE" || fail "GCC 16 compatibility include was not applied."
echo "dpkg 1.23.11 GCC 16 compatibility source fix: OK (explicit stdlib.h declaration for free())."
