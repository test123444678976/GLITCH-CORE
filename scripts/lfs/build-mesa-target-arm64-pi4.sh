#!/usr/bin/env bash
set -Eeuo pipefail

# Build Mesa natively inside a completed AArch64 LFS target rootfs.
# The selected Gallium drivers are Pi VC4/V3D plus software fallback.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOCK="$ROOT/config/graphics-sources.lock"
TARGET_INPUT="${1:-}"
SOURCES_INPUT="${2:-$ROOT/work-lfs-arm64/graphics-sources}"
BUILD_JOBS="${JOBS:-2}"
fail() { echo "ERROR: $*" >&2; exit 1; }

[[ "$(uname -s)" == Linux && "$(uname -m)" == aarch64 ]] || fail "Requires a native Linux AArch64 build host; cross-host Mesa builds are not supported by this script."
[[ "$(id -u)" -eq 0 ]] || fail "Run as root (only the target chroot is modified)."
[[ -n "$TARGET_INPUT" && "$TARGET_INPUT" == /* ]] || fail "Usage: $0 /absolute/path/to/ARM64-LFS-rootfs [verified-source-dir]"
[[ -d "$TARGET_INPUT" ]] || fail "Target rootfs does not exist."
TARGET="$(realpath -e "$TARGET_INPUT")"
[[ "$TARGET" != "/" ]] || fail "Refusing to build into the host root."
[[ -x "$TARGET/bin/bash" && -x "$TARGET/usr/bin/env" ]] || fail "Target is not a bootstrapped LFS rootfs."
for tool in gcc meson ninja python3 pkg-config ldconfig; do
  [[ -x "$TARGET/usr/bin/$tool" ]] || fail "Target tool is missing: /usr/bin/$tool"
done
[[ -f "$TARGET/usr/include/xf86drm.h" && -e "$TARGET/usr/lib/libdrm.so" ]] || fail "Target libdrm development files are missing."
[[ "$BUILD_JOBS" =~ ^[1-9][0-9]*$ ]] || fail "JOBS must be a positive integer."

bash "$ROOT/scripts/lfs/validate-graphics-sources.sh" "$LOCK"
entry="$(awk -F'|' '$1=="mesa"{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "Mesa source pin missing or duplicated."
IFS='|' read -r name version archive url checksum <<< "$entry"
SOURCES="$(realpath -e "$SOURCES_INPUT")"
[[ -f "$SOURCES/$archive" && ! -L "$SOURCES/$archive" ]] || fail "Verified Mesa archive missing: $SOURCES/$archive"
printf '%s  %s\n' "$checksum" "$SOURCES/$archive" | sha256sum --check --status || fail "Mesa source checksum mismatch."

target_triplet="$(chroot "$TARGET" /usr/bin/gcc -dumpmachine)"
[[ "$target_triplet" == aarch64* ]] || fail "Target compiler is not AArch64: $target_triplet"

install -d -m 0755 "$TARGET/sources"
install -m 0644 "$SOURCES/$archive" "$TARGET/sources/$archive"
chroot "$TARGET" /usr/bin/env -i HOME=/root TERM="${TERM:-dumb}" PATH=/usr/bin:/bin \
  MESA_VERSION="$version" MESA_ARCHIVE="$archive" MESA_JOBS="$BUILD_JOBS" MESA_SHA256="$checksum" \
  /bin/bash -euxc '
    cd /sources
    rm -rf "mesa-$MESA_VERSION" "mesa-build"
    tar -xf "$MESA_ARCHIVE"
    test -f "mesa-$MESA_VERSION/meson.build"
    meson setup "mesa-build" "mesa-$MESA_VERSION" \
      --prefix=/usr --buildtype=release \
      -Dplatforms=x11 \
      -Dgallium-drivers=vc4,v3d,kmsro,swrast \
      -Dvulkan-drivers= \
      -Dllvm=disabled \
      -Dglx=dri -Degl=enabled -Dgbm=enabled \
      -Dopengl=true -Dgles1=disabled -Dgles2=enabled \
      -Dshared-glapi=enabled
    meson compile -C mesa-build --jobs "$MESA_JOBS"
    meson install -C mesa-build
    /usr/bin/ldconfig
    test -e /usr/lib/libGL.so.1
    test -e /usr/lib/libEGL.so.1
    test -e /usr/lib/libgbm.so.1
    test -d /usr/lib/dri
    test -e /usr/lib/dri/vc4_dri.so
    test -e /usr/lib/dri/v3d_dri.so
    test -e /usr/lib/dri/kmsro_dri.so
    test -e /usr/lib/dri/swrast_dri.so
    install -d -m 0755 /usr/share/glitch-core
    printf "package=mesa\nversion=%s\nsource_sha256=%s\narchitecture=aarch64\ngallium=vc4,v3d,kmsro,swrast\ninstall_mode=native-LFS-chroot\n" \
      "$MESA_VERSION" "$MESA_SHA256" > /usr/share/glitch-core/mesa-build-info
    touch /var/lib/glitch-core-mesa-installed
  '

echo "Mesa $version built natively for AArch64 and installed inside: $TARGET"
echo "VC4/V3D driver files and software fallback were found."
echo "This does not prove that the physical Pi loads the drivers or accelerates rendering."
