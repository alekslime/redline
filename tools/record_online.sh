#!/bin/bash
# The online parts of the trailer (tools/record_trailer.gd), with real copies of the game joining over this computer.
# Usage: GODOT=/path/to/godot bash tools/record_online.sh prep|lobby <folder>
#   prep   hosts a race without a window, in real time, with five copies joining; saves it for the "online" takes
#   lobby  records the "lobby" take (record_trailer.sh) while seven copies join it
# The copies have no window and a data folder each; they quit when the host leaves. Nothing asks the router to
# open a port: everybody is on this computer (127.0.0.1).
set -e
mode=$1
project=$(cd "$(dirname "$0")/.." && pwd)
godot=${GODOT:-godot}

join() {
	for i in $(seq 1 "$1"); do
		APPDATA=$(mktemp -d) XDG_DATA_HOME=$(mktemp -d) "$godot" --headless --path "$project" \
			-s res://tools/record_trailer.gd -- "join_$i" >/dev/null 2>&1 &
	done
}

if [ "$mode" = prep ]; then
	(sleep 12 && join 5) &
	APPDATA=$(mktemp -d) XDG_DATA_HOME=$(mktemp -d) "$godot" --headless --path "$project" \
		-s res://tools/record_trailer.gd -- onlineprep 2>&1 | grep -E "race called|lights out|saved|SCRIPT ERROR" | head -12
else
	(sleep 25 && join 7) &
	bash "$project/tools/record_trailer.sh" lobby "$2"
fi
wait
