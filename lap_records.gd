class_name LapRecords
extends RefCounted
## The best lap of every car, kept on disk with the drive itself (ghost_car.gd replays it).
## Dry, wet and snow (LookPreset.road) are separate records, as the weather costs seconds. The best time of each sector sits in a small file
## beside it, as it can improve on a lap that is no record.

const FOLDER := "user://best_laps/"
const VERSION := 1              ## raise when the layout of a frame changes; older files are then ignored


static func key(track: TrackSpec, car_path: String, road: String) -> String:
	return "%s_%s_%s" % [track.records, car_path.get_file().get_basename(), road]


## {time: float, frames: PackedFloat32Array}, or empty if there is none.
static func read(record: String) -> Dictionary:
	var f := FileAccess.open(FOLDER + record + ".lap", FileAccess.READ)
	if f == null:
		return {}
	var d = f.get_var()
	if not d is Dictionary or d.get("version") != VERSION or not d.get("time") is float or not d.get("frames") is PackedFloat32Array:
		return {}
	return d


## The best of each of the three sectors; -1 where there is none.
static func read_sectors(record: String) -> Array[float]:
	var out: Array[float] = [-1.0, -1.0, -1.0]
	var f := FileAccess.open(FOLDER + record + ".sectors", FileAccess.READ)
	if f:
		var v = f.get_var()
		if v is PackedFloat32Array and v.size() == 3:
			for i in 3:
				out[i] = v[i]
	return out


static func write_sectors(record: String, sectors: Array[float]) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var f := FileAccess.open(FOLDER + record + ".sectors", FileAccess.WRITE)
	if f:
		f.store_var(PackedFloat32Array(sectors))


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
