#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SCRIPT="$ROOT/scripts/lfs/verify-audio-hardware.sh"
fail(){ echo "ERROR: $*" >&2; exit 1; }

bash -n "$SCRIPT" || fail "Audio hardware diagnostic has invalid shell syntax."
if bash "$SCRIPT" unexpected-argument >/dev/null 2>&1; then fail "Diagnostic accepted an unsupported argument."; fi

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/proc/asound" "$T/sys/class/sound" "$T/dev/snd"
printf ' 0 [HDMI           ]: vc4-hdmi - vc4-hdmi\n' > "$T/proc/asound/cards"
printf ' 0: [ 0]   : control\n 16: [ 0- 0]: digital audio playback\n' > "$T/proc/asound/devices"
touch "$T/sys/class/sound/card0" "$T/dev/snd/controlC0"
cat > "$T/bin/aplay" <<'EOF'
#!/usr/bin/env bash
if [[ "${GLITCH_AUDIO_NO_DEVICE_FIXTURE:-0}" == "1" ]]; then echo "no soundcards found"; exit 1; fi
if [[ "$1" == "-l" ]]; then echo "card 0: HDMI [HDMI], device 0: HDMI 1"; else echo "aplay version fixture"; fi
EOF
cat > "$T/bin/arecord" <<'EOF'
#!/usr/bin/env bash
if [[ "${GLITCH_AUDIO_NO_DEVICE_FIXTURE:-0}" == "1" ]]; then echo "no soundcards found"; exit 1; fi
if [[ "$1" == "-l" ]]; then echo "card 0: HDMI [HDMI], device 0: HDMI 1"; else echo "arecord version fixture"; fi
EOF
cat > "$T/bin/amixer" <<'EOF'
#!/usr/bin/env bash
echo "Simple mixer control 'Master',0"
EOF
cat > "$T/bin/alsactl" <<'EOF'
#!/usr/bin/env bash
echo "alsactl version fixture"
EOF
cat > "$T/bin/speaker-test" <<'EOF'
#!/usr/bin/env bash
echo "speaker-test version fixture"
EOF
chmod +x "$T/bin/"*

PATH="$T/bin:$PATH" GLITCH_AUDIO_PROC_ROOT="$T/proc" GLITCH_AUDIO_SYS_ROOT="$T/sys" GLITCH_AUDIO_DEV_ROOT="$T/dev" bash "$SCRIPT" > "$T/report.txt" || fail "Fixture audio report did not complete successfully."
grep -Fq 'Playback device listed: yes' "$T/report.txt" || fail "Playback device was not detected."
grep -Fq 'Capture device listed: yes' "$T/report.txt" || fail "Capture device was not detected."
grep -Fq 'RESULT: DEVICES DETECTED' "$T/report.txt" || fail "Expected success summary was not printed."
grep -Fq 'No playback or recording is started' "$T/report.txt" || fail "Diagnostic must remain read-only."

mkdir -p "$T/empty/proc" "$T/empty/sys" "$T/empty/dev"
set +e
GLITCH_AUDIO_NO_DEVICE_FIXTURE=1 PATH="$T/bin:$PATH" GLITCH_AUDIO_PROC_ROOT="$T/empty/proc" GLITCH_AUDIO_SYS_ROOT="$T/empty/sys" GLITCH_AUDIO_DEV_ROOT="$T/empty/dev" bash "$SCRIPT" > "$T/no-device.txt"
rc=$?
set -e
[[ "$rc" -eq 3 ]] || fail "No-device fixture returned $rc instead of 3."
grep -Fq 'RESULT: NO AUDIO DEVICE DETECTED' "$T/no-device.txt" || fail "Missing no-device summary."
echo "GLITCH//CORE ALSA hardware diagnostic tests: OK"
