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
# A check passes when it prints its verdict and Godot exits with 0: a crash on the way out is a failure too.
failed=0
out="$("$GODOT" --headless --path . -s tools/check_scripts.gd 2>&1)"; code=$?
echo "$out" | quiet
{ [ $code -eq 0 ] && echo "$out" | grep -q "^SCRIPTS OK"; } || { failed=1; echo "(check_scripts exit code $code)"; }
out="$("$GODOT" --headless --fixed-fps 60 --path . -s tools/physics_check.gd "$@" 2>&1)"; code=$?
echo "$out" | quiet
{ [ $code -eq 0 ] && echo "$out" | grep -q -E "^PHYSICS (OK|BASELINE SAVED)"; } || { failed=1; echo "(physics_check exit code $code)"; }
[ $failed -eq 0 ] && echo "ALL CHECKS PASSED" || echo "CHECKS FAILED"
exit $failed
