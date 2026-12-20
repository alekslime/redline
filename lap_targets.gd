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
		"opel_zafira": {dry = 177.5, wet = 192.7, snow = 215.6},
		"dodge_challenger": {dry = 156.5, wet = 173.7, snow = 212.1},
		"mercedes_s500": {dry = 165.8, wet = 181.0, snow = 216.0},
		"porsche_911": {dry = 140.1, wet = 154.6, snow = 179.3},
		"range_rover_evoque": {dry = 168.9, wet = 184.4, snow = 208.7},
		"mercedes_c_dtm": {dry = 131.4, wet = 145.6, snow = 168.7},
		"opel_astra_dtm": {dry = 133.0, wet = 147.5, snow = 171.2},
		"golf_gti": {dry = 169.9, wet = 185.5, snow = 207.6},
		"hyundai_tucson": {dry = 174.5, wet = 190.1, snow = 213.2},
		"bmw_m3_gtr": {dry = 139.3, wet = 154.1, snow = 178.1},
		"hoonicorn": {dry = 137.6, wet = 154.5, snow = 179.3},
		"ford_raptor_r": {dry = 164.4, wet = 182.2, snow = 208.6},
		"smart_fortwo": {dry = 176.3, wet = 192.2, snow = 216.5},
		"renault_twingo": {dry = 173.0, wet = 189.2, snow = 212.5},
		"lamborghini_aventador": {dry = 137.3, wet = 152.3, snow = 175.2},
		"derby_car": {dry = 161.7, wet = 179.3, snow = 207.9},
		"mazda_mx5": {dry = 166.4, wet = 181.6, snow = 203.9},
		"daf_cf": {dry = 187.7, wet = 205.5, snow = 231.8},
		"lct_3000": {dry = 192.5, wet = 208.8, snow = 232.4},
		"scania_bus": {dry = 198.4, wet = 216.8, snow = 244.5},
	},
	"suzuka": {
		"maserati_gt3": {dry = 137.5, wet = 154.8, snow = 186.3},
		"opel_zafira": {dry = 180.9, wet = 195.3, snow = 219.0},
		"dodge_challenger": {dry = 158.8, wet = 180.0, snow = 210.6},
		"mercedes_s500": {dry = 166.8, wet = 185.6, snow = 214.3},
		"porsche_911": {dry = 140.5, wet = 158.4, snow = 185.6},
		"range_rover_evoque": {dry = 170.6, wet = 187.8, snow = 212.7},
		"mercedes_c_dtm": {dry = 131.6, wet = 146.5, snow = 172.6},
		"opel_astra_dtm": {dry = 133.4, wet = 148.6, snow = 175.2},
		"golf_gti": {dry = 171.6, wet = 187.0, snow = 212.1},
		"hyundai_tucson": {dry = 176.0, wet = 192.6, snow = 218.1},
		"bmw_m3_gtr": {dry = 139.5, wet = 157.0, snow = 182.4},
		"hoonicorn": {dry = 138.7, wet = 157.3, snow = 186.0},
		"ford_raptor_r": {dry = 165.8, wet = 185.8, snow = 214.7},
		"smart_fortwo": {dry = 177.3, wet = 196.7, snow = 224.0},
		"renault_twingo": {dry = 174.8, wet = 190.8, snow = 218.0},
		"lamborghini_aventador": {dry = 137.8, wet = 156.9, snow = 180.4},
		"derby_car": {dry = 162.5, wet = 184.2, snow = 214.2},
		"mazda_mx5": {dry = 168.2, wet = 183.1, snow = 209.2},
		"daf_cf": {dry = 189.5, wet = 208.3, snow = 240.5},
		"lct_3000": {dry = 194.7, wet = 211.5, snow = 240.5},
		"scania_bus": {dry = 201.5, wet = 223.7, snow = 254.7},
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
