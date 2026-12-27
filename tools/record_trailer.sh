#!/bin/bash
# Records one take of the trailer (tools/record_trailer.gd) at 1920x1080, 50 frames a second, with sound, and makes
# an MP4 of it for the editing. Usage: GODOT=/path/to/godot bash tools/record_trailer.sh <take> <folder>
# The movie maker records at the window's size, so a temporary override.cfg asks for 1920x1080; it is deleted after.
# SIZE=1600x900 records smaller and scales up to 1080p in the MP4: the studio close-ups at 1080p hang the movie maker
# on a 4 GB laptop card.
# The raw frames are big (about 3 MB each): they go in <folder>/<take>_frames and are deleted once the MP4 is made.
# AVI=1 records one MJPEG video at high quality instead of a picture a frame: much faster, for the social reels.
set -e
take=$1
out=$(mkdir -p "$2" && cd "$2" && pwd -W 2>/dev/null || pwd)
project=$(cd "$(dirname "$0")/.." && pwd)
godot=${GODOT:-godot}
frames="$out/${take}_frames"
rm -rf "$frames"
mkdir -p "$frames"
trap 'rm -f "$project/override.cfg"' EXIT
size=${SIZE:-1920x1080}
printf '[display]\nwindow/size/window_width_override=%s\nwindow/size/window_height_override=%s\n' "${size%x*}" "${size#*x}" >"$project/override.cfg"
movie="$frames/f.png"
if [ -n "$AVI" ]; then
	movie="$frames/f.avi"
	printf '[editor]\nmovie_writer/mjpeg_quality=0.95\n' >>"$project/override.cfg"
fi
# A data folder of its own, so the saved settings of the game are neither used nor changed
APPDATA=$(mktemp -d) XDG_DATA_HOME=$(mktemp -d) "$godot" --path "$project" --fullscreen --write-movie "$movie" \
	--fixed-fps 50 -s res://tools/record_trailer.gd -- "$take" 2>&1 | grep -E "^MARK|SCRIPT ERROR|Done recording" | tee "$out/$take.marks"
rm -f "$project/override.cfg"
if [ -n "$AVI" ]; then
	input=(-i "$frames/f.avi")
else
	input=(-framerate 50 -i "$frames/f%08d.png" -i "$frames/f.wav")
fi
ffmpeg -v error -y "${input[@]}" -vf "scale=1920:1080:flags=lanczos" -c:v libx264 -preset slow -crf 14 \
	-pix_fmt yuv420p -c:a aac -b:a 320k -shortest "$out/$take.mp4"
rm -rf "$frames"
echo "made $out/$take.mp4"
