# Changelog

## 2026-12-17, step 1: lighting and atmosphere
- Three looks: midday, golden hour and overcast. Switch them in Settings > Video; values are in `looks/*.tres`.
- New sky with soft clouds and a sun disc, filmic (AgX) tonemapping, light haze, softer shadows.
- Graphics quality setting (low, medium, high, ultra). For now it controls shadows.
- High costs about the same as before (20 to 21 ms a frame at 1080p, 2x MSAA, Quadro M3000M). Ultra is much heavier.

## 2026-12-17
- First real run in Godot 4.8. All 17 scripts parse.
- Fixed: the main menu opened with the camera at the world origin, half under the road. It now starts behind the car.
- Fixed: key names caused an engine error on every menu refresh in headless runs.
- Added `tools/capture.sh` for screenshots without opening a window.
- Added ROADMAP.md, this file, and model credits in the README.
- No physics numbers changed.
- Not done: Git LFS. `git-lfs` is not installed, and both models are already in the pushed history.
