#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET_INPUT="${1:-}"
fail() { echo "ERROR: $*" >&2; exit 1; }

[[ -n "$TARGET_INPUT" ]] || fail "Usage: $0 /absolute/path/to/completed-x86_64-LFS-rootfs"
[[ "$TARGET_INPUT" == /* ]] || fail "Target root must be an absolute path."
[[ -d "$TARGET_INPUT" ]] || fail "Target directory does not exist: $TARGET_INPUT"
[[ "$(id -u)" -eq 0 ]] || fail "Run as root so target files and systemd enablement retain correct ownership."

TARGET="$(realpath -e "$TARGET_INPUT")"
[[ "$TARGET" != "/" ]] || fail "Refusing to modify the host root filesystem."
[[ -d "$TARGET/etc" && -d "$TARGET/usr" ]] || fail "Target does not look like an installed LFS root filesystem."

for relative in etc etc/skel root; do
  [[ ! -L "$TARGET/$relative" ]] || fail "Refusing symlink in MATE configuration path: $relative"
done

# Check the complete runtime before making changes.
[[ -x "$TARGET/usr/bin/startx" ]] || fail "X.Org startx is missing."
[[ -x "$TARGET/usr/bin/mate-session" ]] || fail "MATE session executable is missing."
[[ -x "$TARGET/usr/bin/marco" ]] || fail "Marco window manager is missing."
[[ -x "$TARGET/usr/bin/caja" ]] || fail "Caja file manager is missing."
[[ -x "$TARGET/usr/bin/dbus-run-session" ]] || fail "D-Bus dbus-run-session is missing."
[[ -x "$TARGET/usr/bin/dbus-daemon" ]] || fail "D-Bus daemon executable is missing."
[[ -x "$TARGET/usr/bin/Xorg" || -x "$TARGET/usr/lib/Xorg" ]] || fail "X.Org server executable is missing."
[[ -e "$TARGET/usr/lib/systemd/system/dbus.service" || -e "$TARGET/lib/systemd/system/dbus.service" ]] || fail "D-Bus systemd service is missing."
command -v systemctl >/dev/null 2>&1 || fail "systemctl is required on the build host."

# Require the Xorg + Mesa userspace gate before configuring the session.
bash "$ROOT/scripts/lfs/check-graphics-target.sh" "$TARGET"

install -d -m 0755 "$TARGET/etc/skel" "$TARGET/root"
install_xinitrc_if_missing() {
  local destination="$1"
  if [[ -L "$destination" ]]; then
    fail "Refusing symlinked .xinitrc: $destination"
  elif [[ -e "$destination" ]]; then
    echo "Preserving existing user configuration: $destination"
  else
    install -m 0644 "$ROOT/config/xinitrc/mate.xinitrc" "$destination"
    echo "Installed MATE startx profile: $destination"
  fi
}
install_xinitrc_if_missing "$TARGET/etc/skel/.xinitrc"
install_xinitrc_if_missing "$TARGET/root/.xinitrc"

# Keep the first graphical milestone manual: no display manager and no
# default-target change. Enable only services already present in the target.
systemctl --root="$TARGET" enable dbus.service
network_manager_enabled=0
if [[ -e "$TARGET/usr/lib/systemd/system/NetworkManager.service" || -e "$TARGET/lib/systemd/system/NetworkManager.service" ]]; then
  systemctl --root="$TARGET" enable NetworkManager.service
  network_manager_enabled=1
fi

echo "GLITCH//CORE MATE startx configuration installed in: $TARGET"
echo "Log in on a local console and run: startx"
echo "D-Bus is enabled. NetworkManager enabled: $network_manager_enabled"
echo "LightDM was not installed or enabled; default.target was not changed."
