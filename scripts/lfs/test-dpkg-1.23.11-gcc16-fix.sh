#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "\${BASH_SOURCE[0]}")/../.." && pwd)"
FIX="$ROOT/scripts/lfs/fix-dpkg-1.23.11-gcc16.sh"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$FIX" || fail "dpkg GCC 16 compatibility helper has invalid Bash syntax."
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

GOOD="$T/dpkg-1.23.11"
mkdir -p "$GOOD/lib/dpkg"
cat > "$GOOD/lib/dpkg/log.c" <<'EOF'
#include <dpkg/fdio.h>

void log_set_file(void)
{
    free(log_file);
}
EOF
bash "$FIX" "$GOOD" >/dev/null || fail "Valid dpkg source fixture was not patched."
[[ "$(grep -Fxc '#include <stdlib.h>' "$GOOD/lib/dpkg/log.c")" == 1 ]] || fail "stdlib.h was not added exactly once."
grep -Fq 'free(log_file);' "$GOOD/lib/dpkg/log.c" || fail "Compatibility patch modified the expected free() call."
bash "$FIX" "$GOOD" >/dev/null || fail "Compatibility patch is not idempotent."
[[ "$(grep -Fxc '#include <stdlib.h>' "$GOOD/lib/dpkg/log.c")" == 1 ]] || fail "Idempotent patch duplicated stdlib.h."

MISSING="$T/missing-anchor"
mkdir -p "$MISSING/lib/dpkg"
cat > "$MISSING/lib/dpkg/log.c" <<'EOF'
#include <stdio.h>
void log_set_file(void) { free(log_file); }
EOF
if bash "$FIX" "$MISSING" >/dev/null 2>&1; then fail "Patch accepted a source file without the exact include anchor."; fi

UNSAFE="$T/unsafe"
mkdir -p "$UNSAFE/lib/dpkg"
printf '%s\n' '#include <dpkg/fdio.h>' 'void f(void) { free(log_file); }' > "$T/real-log.c"
ln -s "$T/real-log.c" "$UNSAFE/lib/dpkg/log.c"
if bash "$FIX" "$UNSAFE" >/dev/null 2>&1; then fail "Patch followed a symlinked log.c file."; fi

if bash "$FIX" / >/dev/null 2>&1; then fail "Patch accepted the host root filesystem."; fi
echo "dpkg 1.23.11 GCC 16 source-fix regression tests: OK"
