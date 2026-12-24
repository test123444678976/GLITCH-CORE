#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET_INPUT="${1:-}"

fail() { echo "ERROR: $*" >&2; exit 1; }
[[ -n "$TARGET_INPUT" ]] || fail "Usage: $0 /absolute/path/to/completed-arm64-LFS-rootfs"
[[ "$TARGET_INPUT" == /* ]] || fail "Target root must be an absolute path."
[[ -d "$TARGET_INPUT" ]] || fail "Target directory does not exist: $TARGET_INPUT"
[[ "$(id -u)" -eq 0 ]] || fail "Run as root so target files and systemd enablement retain correct ownership."

TARGET="$(realpath -e "$TARGET_INPUT")"
[[ "$TARGET" != "/" ]] || fail "Refusing to modify the host root filesystem."
[[ -d "$TARGET/etc" && -d "$TARGET/usr" ]] || fail "Target does not look like an installed LFS root filesystem."

# Refuse symlinked destination components so configuration cannot escape the target.
for relative in etc etc/skel root; do
  [[ ! -L "$TARGET/$relative" ]] || fail "Refusing symlink in LXQt configuration path: $relative"
done

# Complete all runtime checks before writing any file or enabling any service.
[[ -x "$TARGET/usr/bin/startx" ]] || fail "X.Org startx is missing."
[[ -x "$TARGET/usr/bin/startlxqt" ]] || fail "LXQt startlxqt launcher is missing."
[[ -x "$TARGET/usr/bin/lxqt-session" ]] || fail "LXQt session executable is missing."
[[ -x "$TARGET/usr/bin/dbus-run-session" ]] || fail "D-Bus dbus-run-session is missing."
[[ -x "$TARGET/usr/bin/dbus-daemon" ]] || fail "D-Bus daemon executable is missing."
[[ -x "$TARGET/usr/bin/Xorg" || -x "$TARGET/usr/lib/Xorg" ]] || fail "X.Org server executable is missing."
[[ -e "$TARGET/usr/lib/systemd/system/dbus.service" || -e "$TARGET/lib/systemd/system/dbus.service" ]] || fail "D-Bus systemd service is missing."
command -v systemctl >/dev/null 2>&1 || fail "systemctl is required on the build host."

install -d -m 0755 "$TARGET/etc/skel" "$TARGET/root"

install_xinitrc_if_missing() {
  local destination="$1"
  if [[ -L "$destination" ]]; then
    fail "Refusing symlinked .xinitrc: $destination"
  elif [[ -e "$destination" ]]; then
    echo "Preserving existing user configuration: $destination"
  else
    install -m 0644 "$ROOT/config/xinitrc/lxqt.xinitrc" "$destination"
    echo "Installed LXQt startx profile: $destination"
  fi
}

install_xinitrc_if_missing "$TARGET/etc/skel/.xinitrc"
install_xinitrc_if_missing "$TARGET/root/.xinitrc"

# Enable only services already installed in the target. Keep the default target
# unchanged: the first LXQt milestone is a manual startx session, not a DM.
systemctl --root="$TARGET" enable dbus.service
network_manager_enabled=0
if [[ -e "$TARGET/usr/lib/systemd/system/NetworkManager.service" || -e "$TARGET/lib/systemd/system/NetworkManager.service" ]]; then
  systemctl --root="$TARGET" enable NetworkManager.service
  network_manager_enabled=1
fi

echo "GLITCH//CORE LXQt startx configuration installed in: $TARGET"
echo "Log in on a local console and run: startx"
echo "D-Bus is enabled. NetworkManager enabled: $network_manager_enabled"
echo "No display manager was installed or enabled; default.target was not changed."
