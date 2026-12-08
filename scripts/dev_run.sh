#!/usr/bin/env sh
# Claude's test runs (D-048): like run.sh, but the game windows never take focus
# and never show over the director's work.
#   scripts/dev_run.sh --game=breakout --press=launch --screenshot=<dir>
# - Writes a temporary override.cfg (display/window/size/...) for this run
#   only and deletes it afterwards (override.cfg is git-ignored).
# - D-393: the windows start off the desktop and are then put on the monitor
#   that is NOT the main one (--dev-screen=other; PINGAMES_DEV_MONITOR=N picks
#   one, counted from 0), without taking focus. With one monitor, or with
#   PINGAMES_DEV_HIDDEN=1, they stay off the desktop (D-355). Screenshots read
#   the viewports, so they work either way.
# - Renders the TABLE at full base resolution (render_scale 1.0).
# - Silent by default (dummy audio driver, D-100); PINGAMES_DEV_SOUND=1 keeps sound.
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT_BIN:-/c/Users/Phoenixfox/Dev/Godot/Godot_v4.7.2-stable_win64_console.exe}"
OVERRIDE="$ROOT/override.cfg"
# D-859: the windows start on the monitor that is not the main one (its top
# left corner, in Windows' scaled pixels), so nothing flashes on the main one.
# Godot clamps a place off the desktop onto the main monitor's top left, so
# -32000 (D-355) is kept only where there is no other monitor.
START="-32000, -32000"
if [ "${PINGAMES_DEV_HIDDEN:-0}" != "1" ] && command -v powershell.exe >/dev/null 2>&1; then
	OTHER="$(powershell.exe -NoProfile -Command "Add-Type -AssemblyName System.Windows.Forms; \$s = [System.Windows.Forms.Screen]::AllScreens | Where-Object { -not \$_.Primary } | Select-Object -First 1; if (\$s) { '{0}, {1}' -f (\$s.WorkingArea.X + 20), (\$s.WorkingArea.Y + 40) }" 2>/dev/null | tr -d '\r')"
	[ -n "$OTHER" ] && START="$OTHER"
fi
printf '; written by scripts/dev_run.sh for one test run (D-759)
[display]

window/size/no_focus=true
window/size/initial_position_type=0
window/size/initial_position=Vector2i(%s)
' "$START" > "$OVERRIDE"
MON="${PINGAMES_DEV_MONITOR:-other}"
if [ "${PINGAMES_DEV_HIDDEN:-0}" = "1" ]; then
	OFF="--dev-offscreen"
else
	OFF="--dev-offscreen --dev-screen=$MON"
fi
trap 'rm -f "$OVERRIDE"' EXIT
"$GODOT" --headless --path "$ROOT" --import >/dev/null 2>&1 || true  # pick up new assets
AUDIO="--audio-driver Dummy"
[ "${PINGAMES_DEV_SOUND:-0}" = "1" ] && AUDIO=""
"$GODOT" --path "$ROOT" $AUDIO -- --display.windowed_monitor=1 --display.render_scale=1.0 $OFF "$@"
