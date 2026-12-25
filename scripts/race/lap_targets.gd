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
		"maserati_gt3": {dry = 139.2, wet = 159.5, snow = 188.5},
		"opel_zafira": {dry = 177.6, wet = 196.0, snow = 214.7},
		"dodge_challenger": {dry = 160.6, wet = 183.9, snow = 207.0},
		"mercedes_s500": {dry = 166.5, wet = 187.2, snow = 207.7},
		"porsche_911": {dry = 143.8, wet = 165.0, snow = 185.8},
		"range_rover_evoque": {dry = 168.9, wet = 188.9, snow = 207.6},
		"mercedes_c_dtm": {dry = 133.8, wet = 153.4, snow = 174.2},
		"opel_astra_dtm": {dry = 134.7, wet = 154.0, snow = 174.7},
		"golf_gti": {dry = 170.0, wet = 188.8, snow = 207.6},
		"hyundai_tucson": {dry = 174.6, wet = 194.0, snow = 213.1},
		"bmw_m3_gtr": {dry = 141.7, wet = 162.5, snow = 183.6},
		"hoonicorn": {dry = 140.7, wet = 164.0, snow = 185.4},
		"ford_raptor_r": {dry = 164.5, wet = 187.0, snow = 208.1},
		"smart_fortwo": {dry = 176.3, wet = 195.9, snow = 216.7},
		"renault_twingo": {dry = 173.1, wet = 192.4, snow = 212.8},
		"lamborghini_aventador": {dry = 140.4, wet = 162.1, snow = 181.0},
		"derby_car": {dry = 161.8, wet = 184.2, snow = 207.8},
		"mazda_mx5": {dry = 166.4, wet = 185.1, snow = 204.0},
		"daf_cf": {dry = 187.8, wet = 208.9, snow = 232.2},
		"lct_3000": {dry = 192.6, wet = 211.8, snow = 232.6},
		"scania_bus": {dry = 198.5, wet = 220.1, snow = 244.2},
		"ferrari_f40": {dry = 144.6, wet = 167.1, snow = 190.4},
		"ferrari_enzo": {dry = 140.3, wet = 163.3, snow = 186.6},
	},
	"suzuka": {
		"maserati_gt3": {dry = 139.4, wet = 160.2, snow = 189.4},
		"opel_zafira": {dry = 181.3, wet = 198.1, snow = 219.5},
		"dodge_challenger": {dry = 161.3, wet = 185.5, snow = 213.8},
		"mercedes_s500": {dry = 167.7, wet = 188.2, snow = 215.2},
		"porsche_911": {dry = 143.9, wet = 165.6, snow = 190.0},
		"range_rover_evoque": {dry = 171.0, wet = 190.2, snow = 212.2},
		"mercedes_c_dtm": {dry = 134.1, wet = 153.8, snow = 175.3},
		"opel_astra_dtm": {dry = 135.0, wet = 154.7, snow = 176.2},
		"golf_gti": {dry = 171.8, wet = 189.9, snow = 212.7},
		"hyundai_tucson": {dry = 176.5, wet = 195.5, snow = 218.9},
		"bmw_m3_gtr": {dry = 142.1, wet = 163.1, snow = 185.3},
		"hoonicorn": {dry = 141.7, wet = 165.0, snow = 188.0},
		"ford_raptor_r": {dry = 166.1, wet = 189.1, snow = 216.1},
		"smart_fortwo": {dry = 177.7, wet = 197.5, snow = 224.9},
		"renault_twingo": {dry = 174.9, wet = 193.6, snow = 218.2},
		"lamborghini_aventador": {dry = 140.8, wet = 162.5, snow = 185.3},
		"derby_car": {dry = 162.7, wet = 186.6, snow = 215.8},
		"mazda_mx5": {dry = 168.6, wet = 185.7, snow = 210.2},
		"daf_cf": {dry = 190.3, wet = 211.2, snow = 238.9},
		"lct_3000": {dry = 194.9, wet = 213.2, snow = 240.6},
		"scania_bus": {dry = 202.0, wet = 222.9, snow = 254.6},
		"ferrari_f40": {dry = 145.0, wet = 167.9, snow = 192.1},
		"ferrari_enzo": {dry = 140.8, wet = 164.1, snow = 188.2},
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
