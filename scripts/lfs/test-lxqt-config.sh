#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
INSTALLER="$ROOT/scripts/lfs/install-lxqt-config.sh"
PROFILE="$ROOT/config/xinitrc/lxqt.xinitrc"
fail() { echo "ERROR: $*" >&2; exit 1; }

[[ "$(id -u)" -eq 0 ]] || fail "Run this test with sudo."
bash -n "$INSTALLER"
[[ -s "$PROFILE" ]] || fail "LXQt xinitrc profile is missing."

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
  mkdir -p "$target/etc" "$target/usr/bin" "$target/usr/lib/systemd/system"
  for binary in startx startlxqt lxqt-session dbus-run-session dbus-daemon Xorg; do
    printf '#!/bin/sh\nexit 0\n' > "$target/usr/bin/$binary"
    chmod 0755 "$target/usr/bin/$binary"
  done
  : > "$target/usr/lib/systemd/system/dbus.service"
  : > "$target/usr/lib/systemd/system/NetworkManager.service"
}

target="$tmp/target"
make_target "$target"
PATH="$mockbin:$PATH" bash "$INSTALLER" "$target"
cmp -s "$PROFILE" "$target/etc/skel/.xinitrc" || fail "Skeleton LXQt profile differs from the checked-in profile."
cmp -s "$PROFILE" "$target/root/.xinitrc" || fail "Root LXQt profile differs from the checked-in profile."
grep -Fq -- "--root=$target enable dbus.service" "$SYSTEMCTL_LOG" || fail "D-Bus was not enabled in the target."
grep -Fq -- "--root=$target enable NetworkManager.service" "$SYSTEMCTL_LOG" || fail "Installed NetworkManager service was not enabled."
if grep -Fq "set-default" "$SYSTEMCTL_LOG"; then
  fail "Installer must not change the default systemd target."
fi

# Existing user configuration must never be overwritten by a rerun.
printf 'custom-user-session\n' > "$target/root/.xinitrc"
printf 'custom-skeleton-session\n' > "$target/etc/skel/.xinitrc"
PATH="$mockbin:$PATH" bash "$INSTALLER" "$target"
grep -Fxq 'custom-user-session' "$target/root/.xinitrc" || fail "Existing root .xinitrc was overwritten."
grep -Fxq 'custom-skeleton-session' "$target/etc/skel/.xinitrc" || fail "Existing skeleton .xinitrc was overwritten."

# Missing runtime dependencies must fail before any configuration is written.
bad="$tmp/bad-target"
make_target "$bad"
rm -f "$bad/usr/bin/startlxqt"
if PATH="$mockbin:$PATH" bash "$INSTALLER" "$bad" >/dev/null 2>&1; then
  fail "Installer accepted a target without startlxqt."
fi
[[ ! -e "$bad/etc/skel/.xinitrc" && ! -e "$bad/root/.xinitrc" ]] || fail "Installer wrote configuration before dependency preflight passed."

# Symlinked target paths and the host root must be rejected.
linked="$tmp/linked-target"
mkdir -p "$linked/etc" "$linked/usr"
ln -s "$tmp" "$linked/etc/skel"
if PATH="$mockbin:$PATH" bash "$INSTALLER" "$linked" >/dev/null 2>&1; then
  fail "Installer accepted a symlinked /etc/skel."
fi
if PATH="$mockbin:$PATH" bash "$INSTALLER" / >/dev/null 2>&1; then
  fail "Installer accepted the host root filesystem."
fi

echo "GLITCH//CORE LXQt startx configuration tests: OK"
