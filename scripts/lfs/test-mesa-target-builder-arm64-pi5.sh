#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILDER="$ROOT/scripts/lfs/build-mesa-target-arm64-pi5.sh"
fail() { echo "ERROR: $*" >&2; exit 1; }

bash -n "$BUILDER"
grep -Fq 'gallium-drivers=vc4,v3d,kmsro,swrast' "$BUILDER" || fail "Pi 5 VC4/V3D drivers and software fallback are not selected."
grep -Fq 'target_triplet="$(chroot "$TARGET" /usr/bin/gcc -dumpmachine)"' "$BUILDER" || fail "Builder does not verify the native AArch64 target compiler."
grep -Fq '"$MESA_VERSION" "$MESA_SHA256"' "$BUILDER" || fail "Mesa provenance does not record the verified source checksum."
grep -Fq 'uname -m' "$BUILDER" || fail "Builder does not enforce a native AArch64 build host."

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/root/etc" "$tmp/root/usr/bin" "$tmp/root/bin" "$tmp/sources"
printf '#!/bin/sh\nexit 0\n' > "$tmp/root/bin/bash"
printf '#!/bin/sh\nexit 0\n' > "$tmp/root/usr/bin/env"
chmod +x "$tmp/root/bin/bash" "$tmp/root/usr/bin/env"

# A partial rootfs must be rejected before sources are copied or files changed.
if "$BUILDER" "$tmp/root" "$tmp/sources" >/dev/null 2>&1; then
  fail "Mesa builder accepted a target without the complete native AArch64 build prerequisites."
fi
[[ ! -e "$tmp/root/sources" ]] || fail "Preflight failure modified the target rootfs."
if "$BUILDER" "/" "$tmp/sources" >/dev/null 2>&1; then
  fail "Mesa builder accepted the host root."
fi
if (cd "$tmp" && "$BUILDER" root sources >/dev/null 2>&1); then
  fail "Mesa builder accepted a relative target path."
fi

echo "ARM64 Raspberry Pi 5 Mesa builder safety/preflight tests: OK"
echo "NOTE: tests do not compile Mesa or verify VC4/V3D acceleration on hardware."
