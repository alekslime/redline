#!/bin/bash
# Screenshots of the game without opening a window on the desktop.
# Runs a private, headless GNOME compositor and starts the game inside it, on the real GPU.
# Usage: tools/capture.sh <output folder> [shot,shot,...]     (shot names are in capture.gd)
# GODOT=/path/to/godot overrides the engine binary, CAP_MSAA=0..3 the anti-aliasing (Off/2x/4x/8x),
# CAP_LOOK=0..4 the conditions (midday/golden hour/overcast/night/rain), CAP_QUALITY=0..3 low to ultra,
# CAP_RES=60..100 the resolution in per cent, CAP_TRACK=0 Silverstone, 1 Suzuka, 2 Spa,
# CAP_SCRIPT=/path/to/script.gd runs another script in place of capture.gd.
# A run that takes longer than CAP_TIMEOUT seconds (60) is stopped and tried again, up to 3 times.
set -e
out=$(mkdir -p "$1" && realpath "$1")
project=$(realpath "$(dirname "$0")/..")
godot=${GODOT:-/home/alekslime/Documents/Godot_v4.8-stable_linux.x86_64}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# Own config and data folders, so neither the desktop's nor the game's saved settings are touched.
mkdir -p "$tmp/config" "$tmp/data" "$tmp/cache"
export XDG_CONFIG_HOME=$tmp/config XDG_DATA_HOME=$tmp/data XDG_CACHE_HOME=$tmp/cache GSETTINGS_BACKEND=memory GVFS_DISABLE_FUSE=1
# VSync off, so the printed frame times are not rounded up to the monitor rate.
mkdir -p "$tmp/data/godot/app_userdata/racing"
printf '[video]\nvsync=false\nmsaa=%s\nlook=%s\nquality=%s\nresolution=%s\n[race]\ntrack=%s\n' "${CAP_MSAA:-1}" "${CAP_LOOK:-0}" "${CAP_QUALITY:-2}" "${CAP_RES:-100}" "${CAP_TRACK:-0}" >"$tmp/data/godot/app_userdata/racing/settings.cfg"
args="out=$out"
[ -n "$2" ] && args="$args shots=$2"
# The game itself never re-imports changed shaders or pictures; only the editor does
"$godot" --headless --path "$project" --import >/dev/null 2>&1 || true
export CAP_SCRIPT=${CAP_SCRIPT:-res://tools/capture.gd}
export CAP_GODOT=$godot CAP_PROJECT=$project CAP_ARGS=$args CAP_TMP=$tmp
for try in 1 2 3; do
# The NVIDIA driver and the headless compositor sometimes wait for each other for ever. Without explicit sync
# they do not, but frame times read 3 to 8 ms too high, so only the second try goes without.
[ $try -gt 1 ] && export __NV_DISABLE_EXPLICIT_SYNC=1
code=0
dbus-run-session -- bash -c '
	gnome-shell --headless --no-x11 --wayland-display=redline-capture --virtual-monitor 1920x1080 >"$CAP_TMP/shell.log" 2>&1 &
	shell=$!
	for i in $(seq 60); do [ -S "$XDG_RUNTIME_DIR/redline-capture" ] && break; sleep 0.25; done
	[ -S "$XDG_RUNTIME_DIR/redline-capture" ] || { cat "$CAP_TMP/shell.log"; exit 1; }
	WAYLAND_DISPLAY=redline-capture timeout ${CAP_TIMEOUT:-60} "$CAP_GODOT" --path "$CAP_PROJECT" --display-driver wayland \
		--audio-driver Dummy --resolution 1920x1080 --script "$CAP_SCRIPT" -- $CAP_ARGS
	code=$?
	kill $shell
	wait $shell 2>/dev/null
	exit $code
' || code=$?
[ $code -ne 124 ] && break     # 124 = timed out
echo "capture: run $try stalled"
done
exit $code
