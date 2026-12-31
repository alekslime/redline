#!/usr/bin/env bash
# Puts the career, settings, best laps and photos from Windows where the game looks for them on Ubuntu.
# What is there already is kept beside it, in a folder ending in .before
set -e
from="$(cd "$(dirname "$0")" && pwd)/REDLINE"
to="${XDG_DATA_HOME:-$HOME/.local/share}/godot/app_userdata/REDLINE"
if [ -e "$to" ]; then mv "$to" "$to.before-$(date +%Y%m%d-%H%M%S)"; fi
mkdir -p "$(dirname "$to")"
cp -r "$from" "$to"
echo "Done: $to"
