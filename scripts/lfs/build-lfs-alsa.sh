#!/usr/bin/env bash
set -Eeuo pipefail

CHECK_ONLY=0
STAGE=all
while (($#)); do
  case "$1" in
    --check-only) CHECK_ONLY=1; shift ;;
    --lib-only) STAGE=lib; shift ;;
    --utils-only) STAGE=utils; shift ;;
    --) shift; break ;;
    -*) echo "Unknown option: $1" >&2; exit 2 ;;
    *) break ;;
  esac
done
[[ $# == 1 ]] || { echo "Usage: $0 [--check-only] [--lib-only|--utils-only] /absolute/path/to/LFS-rootfs" >&2; exit 2; }
TARGET_INPUT="$1"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOCK="$ROOT/config/lfs-extra-sources.lock"
JOBS="${JOBS:-2}"
LIB_MARKER=.glitchcore-extra-alsa-lib-complete
UTILS_MARKER=.glitchcore-extra-alsa-utils-complete
fail(){ echo "ERROR: $*" >&2; exit 1; }

[[ "$TARGET_INPUT" == /* && -d "$TARGET_INPUT" && ! -L "$TARGET_INPUT" ]] || fail "Target must be an existing, non-symlinked absolute directory."
TARGET="$(realpath -e -- "$TARGET_INPUT")"
[[ "$TARGET" != / ]] || fail "Refusing to use the host root filesystem."
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || fail "JOBS must be a positive integer."

read_pin(){
  local wanted="$1" expected_version="$2" expected_archive="$3" expected_sha="$4" entry
  entry="$(awk -F'|' -v wanted="$wanted" '$1==wanted{print; n++} END{if(n!=1)exit 1}' "$LOCK")" || fail "ALSA source pin missing or duplicated: $wanted"
  IFS='|' read -r name version archive url checksum extra <<< "$entry"
  [[ "$version" == "$expected_version" && "$archive" == "$expected_archive" && "$checksum" == "$expected_sha" && -z "${extra:-}" ]] || fail "Unexpected ALSA source pin: $wanted"
  printf '%s|%s|%s|%s|%s\n' "$name" "$version" "$archive" "$url" "$checksum"
}

LIB_PIN="$(read_pin alsa-lib 1.2.16.1 alsa-lib-1.2.16.1.tar.bz2 f740db7f488255944ffd4428416ee3390a96742856916433df468c281436480e)"
UTILS_PIN="$(read_pin alsa-utils 1.2.16 alsa-utils-1.2.16.tar.bz2 092399d5e8749a1d5e188e393157521cec4b75693b60ebb79bbce728cff2232c)"
IFS='|' read -r LIB_NAME LIB_VERSION LIB_ARCHIVE LIB_URL LIB_SHA <<< "$LIB_PIN"
IFS='|' read -r UTILS_NAME UTILS_VERSION UTILS_ARCHIVE UTILS_URL UTILS_SHA <<< "$UTILS_PIN"

for relative in sources tools usr/bin usr/lib usr/include dev proc sys run; do
  [[ -d "$TARGET/$relative" && ! -L "$TARGET/$relative" ]] || fail "Missing or unsafe LFS directory: $relative"
done
for marker in .glitchcore-chapter7-temporary-tools-complete .glitchcore-ch8-glibc-complete; do
  [[ -f "$TARGET/tools/$marker" && ! -L "$TARGET/tools/$marker" ]] || fail "Required final LFS base marker missing: $marker"
done
for bin in bash gcc make env; do
  [[ -x "$TARGET/usr/bin/$bin" ]] || fail "Required native LFS executable missing: /usr/bin/$bin"
done

verify_archive(){
  local archive="$1" checksum="$2" expected_member="$3" listing
  [[ -f "$TARGET/sources/$archive" && ! -L "$TARGET/sources/$archive" ]] || fail "Missing or unsafe ALSA source archive: $archive"
  printf '%s  %s\n' "$checksum" "$TARGET/sources/$archive" | sha256sum --check --status || fail "ALSA source SHA-256 mismatch: $archive"
  listing="$(mktemp)"
  tar -tjf "$TARGET/sources/$archive" > "$listing" || { rm -f "$listing"; fail "Cannot read ALSA source archive: $archive"; }
  grep -Fxq "$expected_member" "$listing" || { rm -f "$listing"; fail "Expected source member missing: $expected_member"; }
  rm -f "$listing"
}
if [[ "$STAGE" == lib || "$STAGE" == all ]]; then
  verify_archive "$LIB_ARCHIVE" "$LIB_SHA" "alsa-lib-$LIB_VERSION/configure"
fi
if [[ "$STAGE" == utils || "$STAGE" == all ]]; then
  verify_archive "$UTILS_ARCHIVE" "$UTILS_SHA" "alsa-utils-$UTILS_VERSION/configure"
fi

source "$ROOT/scripts/lfs/native-lfs-architecture.sh"
TARGET_ARCH="$(glitchcore_lfs_detect_arch "$TARGET")"
TARGET_TRIPLET="$(glitchcore_lfs_triplet "$TARGET_ARCH")"

if [[ "$STAGE" == utils ]]; then
  [[ -f "$TARGET/tools/$LIB_MARKER" && ! -L "$TARGET/tools/$LIB_MARKER" ]] || fail "ALSA Utilities requires the native ALSA Library completion marker."
  [[ -s "$TARGET/usr/include/alsa/asoundlib.h" && -e "$TARGET/usr/lib/libasound.so" ]] || fail "ALSA Library headers/shared library are missing."
fi
if [[ "$STAGE" == utils || "$STAGE" == all ]]; then
  [[ -x "$TARGET/usr/bin/pkgconf" ]] || fail "ALSA Utilities requires native Pkgconf."
  [[ -s "$TARGET/usr/include/ncursesw/curses.h" && -e "$TARGET/usr/lib/libncursesw.so" ]] || fail "ALSA Utilities requires final LFS ncursesw headers and library."
fi

if (( CHECK_ONLY )); then
  echo "LFS ALSA $STAGE preflight: OK (target=$TARGET_ARCH, pinned source archives verified)."
  exit 0
fi

glitchcore_lfs_require_native_runner "$TARGET_ARCH" || fail "Build runner does not match the native LFS target."
[[ "$(uname -s)" == Linux && "$(id -u)" -eq 0 ]] || fail "Native LFS ALSA build must run as root on Linux."
for cmd in mount umount mountpoint chroot realpath install; do command -v "$cmd" >/dev/null 2>&1 || fail "Missing host command: $cmd"; done
for relative in dev proc sys run; do
  mountpoint -q "$TARGET/$relative" && fail "Refusing to reuse an existing mount: $TARGET/$relative"
done

if [[ "$STAGE" == lib || "$STAGE" == all ]]; then
  if [[ -f "$TARGET/tools/$LIB_MARKER" ]]; then
    [[ -s "$TARGET/usr/include/alsa/asoundlib.h" && -e "$TARGET/usr/lib/libasound.so" && -e "$TARGET/usr/lib/libatopology.so" ]] || fail "ALSA Library marker exists but outputs are missing."
  fi
fi
if [[ "$STAGE" == utils || "$STAGE" == all ]]; then
  if [[ -f "$TARGET/tools/$UTILS_MARKER" ]]; then
    [[ -x "$TARGET/usr/bin/aplay" && -x "$TARGET/usr/bin/amixer" && -x "$TARGET/usr/bin/alsamixer" ]] || fail "ALSA Utilities marker exists but core tools are missing."
  fi
fi

MOUNT_DEV=0 MOUNT_PROC=0 MOUNT_SYS=0 MOUNT_RUN=0
cleanup_mounts(){
  local failed=0
  if (( MOUNT_RUN )); then umount "$TARGET/run" && MOUNT_RUN=0 || failed=1; fi
  if (( MOUNT_SYS )); then umount "$TARGET/sys" && MOUNT_SYS=0 || failed=1; fi
  if (( MOUNT_PROC )); then umount "$TARGET/proc" && MOUNT_PROC=0 || failed=1; fi
  if (( MOUNT_DEV )); then umount "$TARGET/dev" && MOUNT_DEV=0 || failed=1; fi
  return "$failed"
}
cleanup_on_exit(){
  local status=$?
  trap - EXIT
  set +e
  cleanup_mounts || status=1
  exit "$status"
}
trap cleanup_on_exit EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
mount --bind /dev "$TARGET/dev"; MOUNT_DEV=1
mount -t proc proc "$TARGET/proc"; MOUNT_PROC=1
mount -t sysfs sysfs "$TARGET/sys"; MOUNT_SYS=1
mount -t tmpfs tmpfs "$TARGET/run"; MOUNT_RUN=1

chroot "$TARGET" /usr/bin/env -i HOME=/root TERM=dumb PATH=/usr/bin:/usr/sbin LC_ALL=POSIX JOBS="$JOBS" STAGE="$STAGE" /bin/bash --login -s <<'CHROOT'
set -Eeuo pipefail
cd /sources

if [[ "$STAGE" == lib || "$STAGE" == all ]]; then
  if [[ ! -f /tools/.glitchcore-extra-alsa-lib-complete ]]; then
    [[ -s alsa-lib-1.2.16.1.tar.bz2 && ! -L alsa-lib-1.2.16.1.tar.bz2 ]] || { echo "Missing ALSA Library source." >&2; exit 1; }
    rm -rf alsa-lib-1.2.16.1
    tar -xf alsa-lib-1.2.16.1.tar.bz2
    cd alsa-lib-1.2.16.1
    ./configure --prefix=/usr --sysconfdir=/etc --libdir=/usr/lib
    make -j"$JOBS"
    make check
    make install
    cd /sources

    test -s /usr/include/alsa/asoundlib.h
    test -e /usr/lib/libasound.so
    test -e /usr/lib/libatopology.so
    test -s /usr/share/alsa/alsa.conf
    cat > /sources/.glitchcore-alsa-lib-smoke.c <<'EOF'
#include <alsa/asoundlib.h>
#include <stdio.h>
int main(void)
{
    const char *version = snd_asoundlib_version();
    if (version == NULL || version[0] == '\0') return 1;
    printf("ALSA Library %s\n", version);
    return snd_config_update() < 0 ? 2 : 0;
}
EOF
    /usr/bin/gcc /sources/.glitchcore-alsa-lib-smoke.c -lasound -o /sources/.glitchcore-alsa-lib-smoke
    /sources/.glitchcore-alsa-lib-smoke | grep -Fxq "ALSA Library 1.2.16.1"
    rm -f /sources/.glitchcore-alsa-lib-smoke.c /sources/.glitchcore-alsa-lib-smoke
    echo "GLITCH//CORE native ALSA Library 1.2.16.1: PASSED"
  else
    test -s /usr/include/alsa/asoundlib.h
    test -e /usr/lib/libasound.so
  fi
fi

if [[ "$STAGE" == utils || "$STAGE" == all ]]; then
  test -s /usr/include/alsa/asoundlib.h
  test -e /usr/lib/libasound.so
  test -s /usr/include/ncursesw/curses.h
  test -e /usr/lib/libncursesw.so
  test -x /usr/bin/pkgconf
  if [[ ! -f /tools/.glitchcore-extra-alsa-utils-complete ]]; then
    [[ -s alsa-utils-1.2.16.tar.bz2 && ! -L alsa-utils-1.2.16.tar.bz2 ]] || { echo "Missing ALSA Utilities source." >&2; exit 1; }
    rm -rf alsa-utils-1.2.16
    tar -xf alsa-utils-1.2.16.tar.bz2
    cd alsa-utils-1.2.16
    ./configure --prefix=/usr --sbindir=/usr/sbin --sysconfdir=/etc --localstatedir=/var \
      --disable-alsaconf --disable-bat --disable-xmlto --with-curses=ncursesw
    make -j"$JOBS"
    make check
    make install
    cd /sources

    install -d -m 0755 /var/lib/alsa
    # Verify the key non-interactive CLI entry points. Interactive tools such
    # as alsamixer are checked for installation only; CI has no sound device or TTY.
    for app in aplay arecord amixer alsamixer speaker-test aconnect amidi; do
      test -x "/usr/bin/$app" || { echo "Missing ALSA utility: /usr/bin/$app" >&2; exit 1; }
    done
    for app in aplay arecord amixer; do
      "/usr/bin/$app" --version >/dev/null
    done
    if [[ -x /usr/sbin/alsactl ]]; then
      /usr/sbin/alsactl --version >/dev/null
    elif [[ -x /usr/bin/alsactl ]]; then
      /usr/bin/alsactl --version >/dev/null
    else
      echo "Missing ALSA utility: alsactl" >&2
      exit 1
    fi
    echo "GLITCH//CORE native ALSA Utilities 1.2.16: CLI checks passed (no physical playback test)."
  else
    test -x /usr/bin/aplay
    test -x /usr/bin/amixer
    test -x /usr/bin/alsamixer
  fi
fi
CHROOT

cleanup_mounts || fail "Could not unmount all LFS virtual filesystems."
trap - EXIT INT TERM
install -d -m 0755 "$TARGET/usr/share/glitch-core/build-info"
if [[ "$STAGE" == lib || "$STAGE" == all ]]; then
  if [[ ! -f "$TARGET/tools/$LIB_MARKER" ]]; then
    {
      echo "GLITCH//CORE native ALSA Library 1.2.16.1"
      echo "Target: $TARGET_TRIPLET"
      echo "Architecture: $TARGET_ARCH"
      echo "Source SHA-256: $LIB_SHA"
      echo "Status: compiled natively, make check passed, libasound C consumer and ALSA configuration parse passed"
      echo "Hardware playback/capture: not tested in CI; requires the physical target."
    } > "$TARGET/usr/share/glitch-core/build-info/alsa-lib-1.2.16.1.txt"
    touch "$TARGET/tools/$LIB_MARKER"
  fi
fi
if [[ "$STAGE" == utils || "$STAGE" == all ]]; then
  if [[ ! -f "$TARGET/tools/$UTILS_MARKER" ]]; then
    {
      echo "GLITCH//CORE native ALSA Utilities 1.2.16"
      echo "Target: $TARGET_TRIPLET"
      echo "Architecture: $TARGET_ARCH"
      echo "Source SHA-256: $UTILS_SHA"
      echo "Status: compiled natively, make check passed, aplay/arecord/amixer/alsamixer/speaker-test/alsactl CLI checks passed"
      echo "Hardware playback/capture: not tested in CI; requires the physical target."
    } > "$TARGET/usr/share/glitch-core/build-info/alsa-utils-1.2.16.txt"
    touch "$TARGET/tools/$UTILS_MARKER"
  fi
fi
echo "GLITCH//CORE ALSA $STAGE: PASSED (target=$TARGET_ARCH)"
CHROOT
