#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MANIFEST="${1:-$ROOT/config/lxqt-stack.txt}"
fail(){ echo "ERROR: $*" >&2; exit 1; }
[[ -s "$MANIFEST" ]] || fail "LXQt stack manifest is missing or empty."
declare -A seen=()
groups=0
packages=0
while IFS= read -r raw || [[ -n "$raw" ]]; do
  line="${raw%%#*}"
  line="${line#"${line%%[![:space:]]*}"}"
  line="${line%"${line##*[![:space:]]}"}"
  [[ -z "$line" ]] && continue
  if [[ "$line" =~ ^\[[a-z0-9-]+\]$ ]]; then ((groups+=1)); continue; fi
  [[ "$line" =~ ^[a-zA-Z0-9][a-zA-Z0-9+_.-]*$ ]] || fail "Invalid LXQt manifest entry: $raw"
  [[ -z "${seen[$line]+x}" ]] || fail "Duplicate LXQt package: $line"
  seen["$line"]=1
  ((packages+=1))
done < "$MANIFEST"
(( groups >= 5 )) || fail "Expected at least five LXQt package groups; found $groups"
(( packages >= 20 )) || fail "LXQt inventory unexpectedly small: $packages packages"
required=(qtbase liblxqt lxqt-session lxqt-globalkeys lxqt-panel lxqt-config pcmanfm-qt qterminal qtermwidget mesa xorg-server xorg-xinit dbus polkit networkmanager libinput xf86-input-libinput)
for package in "${required[@]}"; do
  [[ -n "${seen[$package]+x}" ]] || fail "Missing required LXQt target: $package"
done
echo "GLITCH//CORE Raspberry Pi 4B LXQt stack manifest: OK"
echo "Groups: $groups | Packages: $packages"
echo "NOTE: inventory validation does not build or install LXQt."
