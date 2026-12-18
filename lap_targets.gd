class_name LapTargets
extends RefCounted
## The medals of the time trial. Gold is the lap the computer drives at full skill with the same car, on the same
## circuit and in the same weather; silver and bronze leave some room. Measured with tools/measure_laps.gd.

const NAMES := ["Gold", "Silver", "Bronze"]
const ROOM := [1.002, 1.03, 1.08]              ## times the measured lap
## The only colours beside red, black and white in the game: a medal has to look like its metal.
const METALS := [Color(0.83, 0.66, 0.32), Color(0.72, 0.74, 0.77), Color(0.66, 0.43, 0.27)]

## TrackSpec.records -> car file -> LookPreset.road -> seconds
const TIMES := {
	"silverstone": {
		"maserati_gt3": {dry = 137.4, wet = 154.0, snow = 185.6},
	},
}


## [gold, silver, bronze] in seconds; empty if nobody has measured it.
static func times(track: TrackSpec, car_path: String, road: String) -> Array[float]:
	var out: Array[float] = []
	var best: float = TIMES.get(track.records, {}).get(car_path.get_file().get_basename(), {}).get(road, 0.0)
	if best > 0.0:
		for k: float in ROOM:
			out.append(best * k)
	return out


## Which medal a lap wins: 0 = gold, 1 = silver, 2 = bronze, -1 = none.
static func medal(lap: float, wanted: Array[float]) -> int:
	if lap > 0.0:
		for i in wanted.size():
			if lap <= wanted[i]:
				return i
	return -1
