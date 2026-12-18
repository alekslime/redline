class_name LapRecords
extends RefCounted
## The best lap of every car, kept on disk with the drive itself (ghost_car.gd replays it).
## Dry and wet are separate records, as the rain costs seconds.

const FOLDER := "user://best_laps/"
const VERSION := 1              ## raise when the layout of a frame changes; older files are then ignored


static func key(track: TrackSpec, car_path: String, wet: bool) -> String:
	return "%s_%s_%s" % [track.records, car_path.get_file().get_basename(), "wet" if wet else "dry"]


## {time: float, frames: PackedFloat32Array}, or empty if there is none.
static func read(record: String) -> Dictionary:
	var f := FileAccess.open(FOLDER + record + ".lap", FileAccess.READ)
	if f == null:
		return {}
	var d = f.get_var()
	if not d is Dictionary or d.get("version") != VERSION or not d.get("time") is float or not d.get("frames") is PackedFloat32Array:
		return {}
	return d


static func write(record: String, time: float, frames: PackedFloat32Array) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	# Written beside the old file first, so a crash halfway never costs the record
	var f := FileAccess.open(FOLDER + record + ".new", FileAccess.WRITE)
	if f == null:
		push_warning("LapRecords: could not save the best lap")
		return
	f.store_var({"version": VERSION, "time": time, "frames": frames})
	f.close()
	DirAccess.rename_absolute(FOLDER + record + ".new", FOLDER + record + ".lap")
