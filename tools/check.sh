#!/usr/bin/env bash
# Checks before a commit: every script compiles, and driving is the same as in tools/physics_baseline.json.
# Run from the project folder, in Git Bash on Windows or a shell on Linux:
#   GODOT=/path/to/godot tools/check.sh
# The game's settings and saves are kept in a folder of their own while it runs, so yours are not touched.
set -u
GODOT="${GODOT:-godot}"
HOME_FOR_CHECK="$(mktemp -d)"
trap 'rm -rf "$HOME_FOR_CHECK"' EXIT
export APPDATA="$HOME_FOR_CHECK" XDG_DATA_HOME="$HOME_FOR_CHECK"

quiet() { grep -v -i -E "gltf|_parse_materials|^$|^Godot Engine"; }
# The verdict is read from what is printed, not from the exit code: Godot 4.7.2 can crash while it quits
# after loading the game, which says nothing about the check.
out="$("$GODOT" --headless --path . -s tools/check_scripts.gd 2>&1 | quiet)"
echo "$out"
failed=0
echo "$out" | grep -q "^SCRIPTS OK" || failed=1
out="$("$GODOT" --headless --fixed-fps 60 --path . -s tools/physics_check.gd "$@" 2>&1 | quiet)"
echo "$out"
echo "$out" | grep -q -E "^PHYSICS (OK|BASELINE SAVED)" || failed=1
[ $failed -eq 0 ] && echo "ALL CHECKS PASSED" || echo "CHECKS FAILED"
exit $failed
