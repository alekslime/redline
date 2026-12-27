#!/bin/bash
# Records one upright take (1080x1920, 50 frames a second, with sound) for the Instagram reels
# (tools/record_reel.gd) and makes an MP4 of it. Usage:
#   GODOT=/path/to/godot bash tools/record_reel.sh <name> <folder> kind=<kind> key=value ...
# The game draws at 1080x1920 in a smaller window (a screen is seldom that tall): a temporary override.cfg asks for
# it, and is deleted after. kind=prep and kind=scan record nothing and run without a window.
set -e
name=$1
out=$(mkdir -p "$2" && cd "$2" && pwd -W 2>/dev/null || pwd)
shift 2
project=$(cd "$(dirname "$0")/.." && pwd)
godot=${GODOT:-godot}
if [[ " $* " == *" kind=prep "* || " $* " == *" kind=scan "* ]]; then
	APPDATA=$(mktemp -d) XDG_DATA_HOME=$(mktemp -d) "$godot" --headless --path "$project" \
		-s res://tools/record_reel.gd -- "name=$name" "$@" 2>&1 | grep -vE "^(Godot|Vulkan|WARNING|     at)" | tee "$out/$name.log"
	exit 0
fi
frames="$out/${name}_frames"
rm -rf "$frames"
mkdir -p "$frames"
trap 'rm -f "$project/override.cfg"' EXIT
cat >"$project/override.cfg" <<EOF
[display]
window/size/mode=0
window/size/viewport_width=1080
window/size/viewport_height=1920
window/stretch/mode="viewport"
window/stretch/aspect="keep"
window/size/window_width_override=540
window/size/window_height_override=960
[editor]
movie_writer/mjpeg_quality=0.95
EOF
# A data folder of its own, so the saved settings of the game are neither used nor changed
APPDATA=$(mktemp -d) XDG_DATA_HOME=$(mktemp -d) "$godot" --path "$project" --write-movie "$frames/f.avi" \
	--fixed-fps 50 -s res://tools/record_reel.gd -- "$@" 2>&1 | grep -E "^MARK|SCRIPT ERROR|Done recording|IN THE WAY" | tee "$out/$name.marks"
rm -f "$project/override.cfg"
ffmpeg -v error -y -i "$frames/f.avi" -c:v libx264 -preset slow -crf 15 -pix_fmt yuv420p -c:a aac -b:a 320k \
	-shortest "$out/$name.mp4"
rm -rf "$frames"
echo "made $out/$name.mp4"
