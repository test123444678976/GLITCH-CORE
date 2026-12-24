#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
INSTALLER="$ROOT/scripts/lfs/install-mate-startx-config.sh"
PROFILE="$ROOT/config/xinitrc/mate.xinitrc"
fail() { echo "ERROR: $*" >&2; exit 1; }

[[ "$(id -u)" -eq 0 ]] || fail "Run this test with sudo."
bash -n "$INSTALLER"
[[ -s "$PROFILE" ]] || fail "MATE xinitrc profile is missing."

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mockbin="$tmp/mockbin"
mkdir -p "$mockbin"
cat > "$mockbin/systemctl" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$SYSTEMCTL_LOG"
MOCK
chmod 0755 "$mockbin/systemctl"
export SYSTEMCTL_LOG="$tmp/systemctl.log"
: > "$SYSTEMCTL_LOG"

make_target() {
  local target="$1"
  mkdir -p "$target/etc/X11" "$target/usr/bin" "$target/usr/lib/xorg/modules"     "$target/usr/lib/dri" "$target/usr/lib/systemd/system"
  for binary in startx mate-session marco caja dbus-run-session dbus-daemon Xorg; do
    printf '#!/bin/sh\nexit 0\n' > "$target/usr/bin/$binary"
    chmod 0755 "$target/usr/bin/$binary"
  done
  touch "$target/usr/lib/libGL.so.1" "$target/usr/lib/libEGL.so.1"     "$target/usr/lib/libgbm.so.1" "$target/usr/lib/dri/swrast_dri.so"     "$target/usr/lib/systemd/system/dbus.service"     "$target/usr/lib/systemd/system/NetworkManager.service"
}

target="$tmp/target"
make_target "$target"
PATH="$mockbin:$PATH" bash "$INSTALLER" "$target" >/dev/null
cmp -s "$PROFILE" "$target/etc/skel/.xinitrc" || fail "Skeleton MATE profile differs from checked-in profile."
cmp -s "$PROFILE" "$target/root/.xinitrc" || fail "Root MATE profile differs from checked-in profile."
grep -Fq -- "--root=$target enable dbus.service" "$SYSTEMCTL_LOG" || fail "D-Bus was not enabled in the target."
grep -Fq -- "--root=$target enable NetworkManager.service" "$SYSTEMCTL_LOG" || fail "Installed NetworkManager was not enabled."
if grep -Fq "lightdm" "$SYSTEMCTL_LOG" || grep -Fq "set-default" "$SYSTEMCTL_LOG"; then
  fail "First MATE milestone must not enable a display manager or change the default target."
fi

# Preserve existing per-user configuration on repeat runs.
printf 'custom-session\n' > "$target/root/.xinitrc"
PATH="$mockbin:$PATH" bash "$INSTALLER" "$target" >/dev/null
grep -Fxq 'custom-session' "$target/root/.xinitrc" || fail "Existing root .xinitrc was overwritten."

# Missing MATE runtime must fail before writing configuration or enabling services.
bad="$tmp/bad-target"
make_target "$bad"
rm -f "$bad/usr/bin/mate-session"
: > "$SYSTEMCTL_LOG"
if PATH="$mockbin:$PATH" bash "$INSTALLER" "$bad" >/dev/null 2>&1; then
  fail "Installer accepted a target without mate-session."
fi
[[ ! -e "$bad/etc/skel/.xinitrc" && ! -e "$bad/root/.xinitrc" ]] || fail "Installer wrote before runtime preflight passed."
[[ ! -s "$SYSTEMCTL_LOG" ]] || fail "Installer enabled services after failed preflight."

# Reject a symlinked destination and the host root.
linked="$tmp/linked-target"
mkdir -p "$linked/etc" "$linked/usr"
ln -s "$tmp" "$linked/etc/skel"
if PATH="$mockbin:$PATH" bash "$INSTALLER" "$linked" >/dev/null 2>&1; then
  fail "Installer accepted symlinked /etc/skel."
fi
if PATH="$mockbin:$PATH" bash "$INSTALLER" / >/dev/null 2>&1; then
  fail "Installer accepted the host root filesystem."
fi

echo "GLITCH//CORE MATE startx configuration tests: OK"
