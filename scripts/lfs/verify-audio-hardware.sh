#!/usr/bin/env bash
set -Eeuo pipefail

fail(){ echo "ERROR: $*" >&2; exit 2; }
[[ $# -eq 0 ]] || fail "Usage: $0 (read-only; no arguments)"
[[ "$(uname -s)" == Linux ]] || fail "This diagnostic is for a Linux target."

PROC_ROOT="$(printenv GLITCH_AUDIO_PROC_ROOT || true)"
SYS_ROOT="$(printenv GLITCH_AUDIO_SYS_ROOT || true)"
DEV_ROOT="$(printenv GLITCH_AUDIO_DEV_ROOT || true)"
[[ -n "$PROC_ROOT" ]] || PROC_ROOT=/proc
[[ -n "$SYS_ROOT" ]] || SYS_ROOT=/sys
[[ -n "$DEV_ROOT" ]] || DEV_ROOT=/dev
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

MISSING_TOOLS=""
MISSING_COUNT=0
echo "GLITCH//CORE ALSA hardware report"
echo "Architecture: $(uname -m)"
echo "Kernel: $(uname -r)"
echo

show_file(){
  local title="$1" path="$2"
  echo "== $title =="
  if [[ -r "$path" ]]; then cat "$path"; else echo "Not available: $path"; fi
  echo
}
show_dir(){
  local title="$1" path="$2"
  echo "== $title =="
  if [[ -d "$path" ]]; then find "$path" -mindepth 1 -maxdepth 1 -printf '%f\n' | sort; else echo "Not available: $path"; fi
  echo
}
probe(){
  local title="$1"; shift
  local output="$tmp/probe.txt" rc
  echo "== $title =="
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "MISSING: $1"
    MISSING_TOOLS="$MISSING_TOOLS $1"
    MISSING_COUNT=$((MISSING_COUNT + 1))
    : > "$output"
    return 127
  fi
  rc=0
  "$@" >"$output" 2>&1 || rc=$?
  cat "$output"
  echo "exit code: $rc"
  echo
}

show_file "ALSA kernel cards (/proc/asound/cards)" "$PROC_ROOT/asound/cards"
show_file "ALSA kernel devices (/proc/asound/devices)" "$PROC_ROOT/asound/devices"
show_dir "Kernel sound class (/sys/class/sound)" "$SYS_ROOT/class/sound"
show_dir "Sound device nodes (/dev/snd)" "$DEV_ROOT/snd"

probe "ALSA playback devices (aplay -l)" aplay -l || true
cp "$tmp/probe.txt" "$tmp/aplay.txt"
probe "ALSA capture devices (arecord -l)" arecord -l || true
cp "$tmp/probe.txt" "$tmp/arecord.txt"
probe "ALSA mixer controls (amixer scontrols)" amixer scontrols || true
probe "ALSA control utility version (alsactl --version)" alsactl --version || true
probe "ALSA speaker-test utility version" speaker-test --version || true

echo "== Summary =="
has_playback=0
has_capture=0
grep -Eq '^card[[:space:]]+[0-9]+' "$tmp/aplay.txt" 2>/dev/null && has_playback=1 || true
grep -Eq '^card[[:space:]]+[0-9]+' "$tmp/arecord.txt" 2>/dev/null && has_capture=1 || true
if [[ $MISSING_COUNT -gt 0 ]]; then
  printf 'Missing ALSA utilities:%s\n' "$MISSING_TOOLS"
fi
echo "Playback device listed: $([[ $has_playback -eq 1 ]] && echo yes || echo no)"
echo "Capture device listed: $([[ $has_capture -eq 1 ]] && echo yes || echo no)"

hardware=0
if [[ -r "$PROC_ROOT/asound/cards" ]] && grep -Eq '^[[:space:]]*[0-9]+[[:space:]]+\\[' "$PROC_ROOT/asound/cards" >/dev/null; then hardware=1; fi
if [[ -d "$SYS_ROOT/class/sound" ]]; then
  sound_entry="$(find "$SYS_ROOT/class/sound" -mindepth 1 -maxdepth 1 -print -quit)"
  if [[ -n "$sound_entry" ]]; then hardware=1; fi
fi
if [[ -d "$DEV_ROOT/snd" ]]; then
  sound_node="$(find "$DEV_ROOT/snd" -mindepth 1 -maxdepth 1 -print -quit)"
  if [[ -n "$sound_node" ]]; then hardware=1; fi
fi
if [[ $has_playback -eq 1 || $has_capture -eq 1 ]]; then hardware=1; fi

echo
echo "No playback or recording is started by this script."
echo "This report only detects kernel-exposed devices and ALSA userspace tools."
if [[ $MISSING_COUNT -gt 0 ]]; then
  echo "RESULT: INCOMPLETE — install the missing ALSA utilities."
  exit 2
elif [[ $hardware -eq 0 ]]; then
  echo "RESULT: NO AUDIO DEVICE DETECTED — check the kernel driver, firmware and physical connections."
  exit 3
elif [[ $has_playback -eq 0 || $has_capture -eq 0 ]]; then
  echo "RESULT: PARTIAL — audio hardware is visible, but playback or capture is not listed."
  exit 4
else
  echo "RESULT: DEVICES DETECTED — perform a separate supervised playback/capture test."
fi
