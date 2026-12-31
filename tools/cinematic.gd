extends SceneTree
## Takes cinematic pictures of the real game: computer drivers race the cars and a camera follows, pans or waits
## at the trackside, the way a photographer would. Not used by the game itself. Needs a window (no --headless).
##
##   godot --path . --resolution 1920x1080 -s tools/cinematic.gd -- track=0 out=<folder> [shots=name,name]
##
## It runs the shots of one circuit (track=0 Silverstone, 1 Suzuka, 2 Spa), and the garage shots with track=0. Your
## settings are put back afterwards. scale=200 draws the 3D view at twice the size in each direction and shrinks it
## back, for sharper pictures (slower, more memory on the graphics card). file=<shots.json> adds shots of your own,
## written like the ones below (off, aim: [x, y, z]; pair_paint: [r, g, b]); with no shots= it takes all of the file's
## shots on that circuit.

## Each shot:
##   car, paint      numbers in GameSettings.CARS and in the car's colours
##   look            number in Atmosphere.LOOKS (0 midday, 1 golden hour, 2 overcast, 3 night, 4 rain, 5 snow,
##                   6 golden overcast, 7 golden rain, 8 golden snow, 9 night overcast, 10 night rain, 11 night snow)
##   at, drive       starts at this point of the racing line and is driven for this many seconds
##   race            with opponents from a standing start instead; `drive` counts from the green light
##   cam             "follow": rides along at `off` (metres, right / up / back of the car, level with the road)
##                   "pan":    stands where the car will be in `lead` seconds, plus `off`, turns with it, and takes
##                             the picture when the car is `before` metres short of it (default 4)
##                   "side":   a photographer with a long lens, standing `ahead` metres further along the racing
##                             line, `off.x` metres to its right (negative = left) and `off.y` up; set up `lead`
##                             seconds before the end, it turns with the car and takes the picture when the car is
##                             `before` metres short of it, measured along the way it drives
##                   "grid":   like follow, with drive = 0: the moment the cars are let go
##                   "garage": in the garage, at `off` from the car
##   aim             the point looked at, in the car's own metres (default its middle)
##   fov             lens, degrees of height; small = long lens, which squeezes the background
##   focus           depth of field: blur behind this many metres (0 = none); blur: how much (default 0.08);
##                   near: also blur what is closer than this many metres
##   roll            tilts the picture, degrees
##   pair, pair_paint  with race: one opponent only, this car in this colour (a number, or a Color of our own),
##                   starting just ahead of yours
const SHOTS := {
	# ---------------------------------------------------------------- Silverstone
	"silverstone_golden_m3": {track = 0, car = 10, paint = 2, look = 1, at = 120, drive = 11.0, cam = "follow",
			off = Vector3(-3.2, 0.55, -4.4), aim = Vector3(0, 0.5, -0.3), fov = 30.0, roll = -4.0},
	"silverstone_golden_pan_porsche": {track = 0, car = 4, paint = 7, look = 1, at = 110, drive = 9.0, cam = "pan",
			lead = 1.5, off = Vector3(-12.0, 0.9, 0.0), fov = 15.0, before = 5.0},
	"silverstone_gt3_low_front": {track = 0, car = 0, paint = 6, look = 0, at = 230, drive = 9.0, cam = "follow",
			off = Vector3(2.4, 0.45, -5.6), aim = Vector3(0, 0.45, 0.4), fov = 34.0, roll = 3.0},
	"silverstone_kerb_aventador": {track = 0, car = 15, paint = 4, look = 2, at = 330, drive = 10.0, cam = "follow",
			off = Vector3(1.1, 0.28, -4.6), aim = Vector3(0, 0.45, 0.2), fov = 42.0, roll = -5.0},
	"silverstone_livery_close_astra": {track = 0, car = 7, paint = 0, look = 2, at = 230, drive = 8.0, cam = "follow",
			off = Vector3(1.7, 0.55, 2.0), aim = Vector3(0, 0.55, -0.6), fov = 62.0, roll = -8.0},
	"silverstone_rain_dtm": {track = 0, car = 6, paint = 0, look = 4, at = 330, drive = 11.0, cam = "follow",
			off = Vector3(-2.8, 0.9, 5.4), aim = Vector3(0, 0.5, -0.5), fov = 38.0},
	"silverstone_night_hoonicorn": {track = 0, car = 11, paint = 0, look = 3, at = 120, drive = 11.0, cam = "follow",
			off = Vector3(3.0, 0.6, -4.8), aim = Vector3(0, 0.5, 0.0), fov = 36.0, roll = 3.0},
	"silverstone_snow_raptor": {track = 0, car = 12, paint = 7, look = 5, at = 720, drive = 8.0, cam = "pan",
			lead = 1.5, off = Vector3(-12.0, 0.9, 0.0), fov = 20.0, before = 6.0},
	"silverstone_golden_overcast_mx5": {track = 0, car = 17, paint = 0, look = 6, at = 680, drive = 9.0, cam = "follow",
			off = Vector3(-6.5, 0.7, 0.4), aim = Vector3(0, 0.45, 0), fov = 30.0},
	"silverstone_bus": {track = 0, car = 20, paint = 0, look = 0, at = 330, drive = 12.0, cam = "follow",
			off = Vector3(4.2, 0.6, -10.5), aim = Vector3(0, 1.4, -1.0), fov = 46.0, roll = 3.0},
	"silverstone_golden_rain_derby": {track = 0, car = 16, paint = 0, look = 7, at = 940, drive = 9.0, cam = "follow",
			off = Vector3(2.8, 0.6, -4.6), aim = Vector3(0, 0.5, 0), fov = 34.0},
	"silverstone_night_rain_challenger": {track = 0, car = 2, paint = 6, look = 10, at = 940, drive = 9.0, cam = "follow",
			off = Vector3(-3.0, 0.8, 5.0), aim = Vector3(0, 0.5, -0.5), fov = 36.0, roll = -3.0},
	"silverstone_above_c63": {track = 0, car = 6, paint = 3, look = 0, at = 330, drive = 10.0, cam = "follow",
			off = Vector3(-9.0, 14.0, 5.0), aim = Vector3(0, 0, -3.0), fov = 32.0},
	"silverstone_side_pan_golf": {track = 0, car = 8, paint = 7, look = 0, at = 230, drive = 7.0, cam = "pan",
			lead = 1.5, off = Vector3(-18.0, 0.8, 0.0), fov = 11.0, before = 2.0},
	"silverstone_start": {track = 0, car = 10, paint = 2, look = 1, race = true, drive = 6.5, cam = "follow",
			off = Vector3(-4.0, 1.0, 6.0), aim = Vector3(0, 0.3, -6.0), fov = 40.0},
	"silverstone_night_grid": {track = 0, car = 11, paint = 0, look = 3, race = true, drive = 0.0, cam = "grid",
			off = Vector3(1.9, 0.55, 6.0), aim = Vector3(0, 0.6, -25.0), fov = 30.0},
	"silverstone_overcast_twingo": {track = 0, car = 14, paint = 7, look = 2, at = 1060, drive = 6.0, cam = "follow",
			off = Vector3(2.6, 0.5, -4.0), aim = Vector3(0, 0.4, 0), fov = 36.0, roll = 4.0},
	# ---------------------------------------------------------------- the garage (with track=0)
	"garage_aventador": {track = 0, car = 15, paint = 7, look = 3, cam = "garage",
			off = Vector3(-2.6, 0.35, -3.6), aim = Vector3(0.2, 0.55, 0.3), fov = 40.0},
	"garage_derby": {track = 0, car = 16, paint = 3, look = 3, cam = "garage",
			off = Vector3(2.4, 0.4, -3.8), aim = Vector3(0, 0.6, 0.2), fov = 38.0},
	# ---------------------------------------------------------------- Suzuka
	"suzuka_esses_porsche": {track = 1, car = 4, paint = 0, look = 1, at = 120, drive = 9.0, cam = "follow",
			off = Vector3(-3.0, 0.55, -4.6), aim = Vector3(0, 0.5, 0), fov = 32.0, roll = -3.0},
	"suzuka_hairpin_aventador": {track = 1, car = 15, paint = 7, look = 0, at = 440, drive = 13.0, cam = "follow",
			off = Vector3(-2.7, 0.4, -4.4), aim = Vector3(0, 0.45, 0.2), fov = 36.0, roll = -4.0},
	"suzuka_130r_m3": {track = 1, car = 10, paint = 1, look = 0, at = 850, drive = 10.0, cam = "follow",
			off = Vector3(2.6, 0.5, -5.0), aim = Vector3(0, 0.45, 0.3), fov = 32.0, roll = 3.0},
	"suzuka_chicane_dtm": {track = 1, car = 6, paint = 0, look = 6, at = 960, drive = 10.0, cam = "pan",
			lead = 0.8, off = Vector3(2.0, 0.3, 0.0), fov = 26.0},
	"suzuka_rain_astra": {track = 1, car = 7, paint = 0, look = 4, at = 640, drive = 10.0, cam = "follow",
			off = Vector3(-2.8, 0.7, 5.0), aim = Vector3(0, 0.5, -0.5), fov = 38.0},
	"suzuka_night_maserati": {track = 1, car = 0, paint = 6, look = 3, at = 1080, drive = 9.0, cam = "follow",
			off = Vector3(-3.2, 0.6, -4.8), aim = Vector3(0, 0.5, 0), fov = 34.0, roll = -3.0},
	"suzuka_golden_snow_tucson": {track = 1, car = 9, paint = 7, look = 8, at = 120, drive = 9.0, cam = "pan",
			lead = 1.1, off = Vector3(-16.0, 1.0, 0.0), fov = 18.0},
	"suzuka_daf_golden": {track = 1, car = 18, paint = 6, look = 1, at = 850, drive = 12.0, cam = "follow",
			off = Vector3(3.4, 0.7, -7.0), aim = Vector3(0, 1.2, 0.5), fov = 34.0, roll = 2.0},
	"suzuka_overcast_lct": {track = 1, car = 19, paint = 6, look = 2, at = 640, drive = 12.0, cam = "follow",
			off = Vector3(-3.6, 0.7, -7.0), aim = Vector3(0, 1.1, 0.0), fov = 40.0, roll = -3.0},
	"suzuka_night_snow_raptor": {track = 1, car = 12, paint = 1, look = 11, at = 640, drive = 10.0, cam = "follow",
			off = Vector3(3.0, 1.0, -5.0), aim = Vector3(0, 0.6, 0), fov = 38.0},
	"suzuka_battle": {track = 1, car = 4, paint = 0, look = 6, race = true, drive = 11.0, cam = "follow",
			off = Vector3(-3.6, 1.1, 6.5), aim = Vector3(0, 0.3, -8.0), fov = 36.0},
	"suzuka_night_overcast_s500": {track = 1, car = 3, paint = 0, look = 9, at = 1080, drive = 9.0, cam = "follow",
			off = Vector3(3.2, 0.7, -5.0), aim = Vector3(0, 0.5, 0), fov = 34.0},
	"suzuka_golden_rain_evoque": {track = 1, car = 5, paint = 2, look = 7, at = 960, drive = 8.0, cam = "follow",
			off = Vector3(-3.0, 0.7, 5.0), aim = Vector3(0, 0.6, -0.5), fov = 36.0},
	"suzuka_smart": {track = 1, car = 13, paint = 6, look = 0, at = 440, drive = 13.0, cam = "follow",
			off = Vector3(2.2, 0.4, -3.4), aim = Vector3(0, 0.45, 0), fov = 38.0, roll = 5.0},
	# ---------------------------------------------------------------- Spa
	"spa_eau_rouge_f40": {track = 2, car = 21, paint = 0, look = 1, at = 120, drive = 4.6, cam = "follow",
			off = Vector3(-1.2, 0.9, 7.5), aim = Vector3(0, 1.6, -25.0), fov = 32.0},
	"spa_raidillon_pan_veyron": {track = 2, car = 28, paint = 0, look = 2, at = 120, drive = 6.5, cam = "pan",
			lead = 1.2, off = Vector3(-14.0, 1.0, 0.0), fov = 18.0},
	"spa_rain_amg": {track = 2, car = 25, paint = 0, look = 4, at = 230, drive = 6.0, cam = "follow",
			off = Vector3(-2.8, 0.8, 5.4), aim = Vector3(0, 0.5, -0.5), fov = 38.0},
	# ---------------------------------------------------------------- close and low, for the Instagram posts (c2_)
	"c2_silverstone_golden_f40": {track = 0, car = 21, paint = 0, look = 1, at = 120, drive = 11.0,
			cam = "follow", off = Vector3(2.6, 0.5, -4.0), aim = Vector3(0, 0.4, 0), fov = 36.0, roll = 4.0},
	"c2_silverstone_golden_enzo": {track = 0, car = 22, paint = 0, look = 1, at = 230, drive = 9.0,
			cam = "follow", off = Vector3(-3.0, 0.55, -4.6), aim = Vector3(0, 0.5, 0), fov = 32.0, roll = -3.0},
	"c2_silverstone_overcast_evo": {track = 0, car = 29, paint = 0, look = 2, at = 330, drive = 10.0,
			cam = "follow", off = Vector3(1.1, 0.28, -4.6), aim = Vector3(0, 0.45, 0.2), fov = 42.0, roll = -5.0},
	"c2_silverstone_golden_rx7": {track = 0, car = 31, paint = 0, look = 1, at = 680, drive = 9.0,
			cam = "follow", off = Vector3(1.7, 0.55, 2.0), aim = Vector3(0, 0.55, -0.6), fov = 62.0, roll = -8.0},
	"c2_silverstone_golden_overcast_s65": {track = 0, car = 24, paint = 0, look = 6, at = 784, drive = 8.0,
			cam = "follow", off = Vector3(2.6, 0.5, -4.0), aim = Vector3(0, 0.4, 0), fov = 36.0, roll = 4.0},
	"c2_silverstone_golden_amg": {track = 0, car = 25, paint = 0, look = 1, at = 1060, drive = 6.0,
			cam = "follow", off = Vector3(-3.0, 0.55, -4.6), aim = Vector3(0, 0.5, 0), fov = 32.0, roll = -3.0},
	"c2_silverstone_pan_viper": {track = 0, car = 30, paint = 0, look = 1, at = 110, drive = 9.0,
			cam = "pan", lead = 1.3, off = Vector3(-14.0, 0.9, 0.0), fov = 16.0, before = 5.0},
	"c2_silverstone_rain_mx5": {track = 0, car = 17, paint = 0, look = 4, at = 330, drive = 11.0,
			cam = "follow", off = Vector3(-2.8, 0.9, 5.4), aim = Vector3(0, 0.5, -0.5), fov = 38.0},
	"c2_silverstone_golden_zafira": {track = 0, car = 1, paint = 0, look = 1, at = 1060, drive = 6.0,
			cam = "follow", off = Vector3(2.6, 0.5, -4.0), aim = Vector3(0, 0.4, 0), fov = 36.0, roll = 4.0},
	"c2_silverstone_overcast_corolla": {track = 0, car = 27, paint = 0, look = 2, at = 230, drive = 9.0,
			cam = "follow", off = Vector3(1.1, 0.28, -4.6), aim = Vector3(0, 0.45, 0.2), fov = 42.0, roll = -5.0},
	"c2_silverstone_livery_m3": {track = 0, car = 10, paint = 2, look = 1, at = 120, drive = 11.0,
			cam = "follow", off = Vector3(1.7, 0.55, 2.0), aim = Vector3(0, 0.55, -0.6), fov = 62.0, roll = -8.0},
	"c2_silverstone_night_veyron": {track = 0, car = 28, paint = 0, look = 3, at = 940, drive = 9.0,
			cam = "follow", off = Vector3(-3.0, 0.55, -4.6), aim = Vector3(0, 0.5, 0), fov = 32.0, roll = -3.0},
	"c2_suzuka_golden_f40": {track = 1, car = 21, paint = 0, look = 1, at = 120, drive = 9.0,
			cam = "follow", off = Vector3(1.1, 0.28, -4.6), aim = Vector3(0, 0.45, 0.2), fov = 42.0, roll = -5.0},
	"c2_suzuka_golden_rx7": {track = 1, car = 31, paint = 0, look = 1, at = 850, drive = 10.0,
			cam = "follow", off = Vector3(2.6, 0.5, -4.0), aim = Vector3(0, 0.4, 0), fov = 36.0, roll = 4.0},
	"c2_suzuka_overcast_evo": {track = 1, car = 29, paint = 0, look = 6, at = 440, drive = 13.0,
			cam = "follow", off = Vector3(-3.0, 0.55, -4.6), aim = Vector3(0, 0.5, 0), fov = 32.0, roll = -3.0},
	"c2_suzuka_golden_amg": {track = 1, car = 25, paint = 0, look = 1, at = 960, drive = 10.0,
			cam = "follow", off = Vector3(1.7, 0.55, 2.0), aim = Vector3(0, 0.55, -0.6), fov = 62.0, roll = -8.0},
	"c2_suzuka_pan_enzo": {track = 1, car = 22, paint = 0, look = 1, at = 120, drive = 9.0,
			cam = "pan", lead = 1.3, off = Vector3(-14.0, 0.9, 0.0), fov = 16.0, before = 5.0},
	"c2_suzuka_rain_hellcat": {track = 1, car = 26, paint = 1, look = 4, at = 640, drive = 10.0,
			cam = "follow", off = Vector3(-2.8, 0.9, 5.4), aim = Vector3(0, 0.5, -0.5), fov = 38.0},
	"c2_suzuka_golden_golf": {track = 1, car = 8, paint = 7, look = 1, at = 850, drive = 10.0,
			cam = "follow", off = Vector3(-3.0, 0.55, -4.6), aim = Vector3(0, 0.5, 0), fov = 32.0, roll = -3.0},
	"c2_suzuka_overcast_twingo": {track = 1, car = 14, paint = 0, look = 2, at = 440, drive = 13.0,
			cam = "follow", off = Vector3(2.6, 0.5, -4.0), aim = Vector3(0, 0.4, 0), fov = 36.0, roll = 4.0},
	"c2_suzuka_night_demon": {track = 1, car = 23, paint = 0, look = 3, at = 1080, drive = 9.0,
			cam = "follow", off = Vector3(2.6, 0.5, -4.0), aim = Vector3(0, 0.4, 0), fov = 36.0, roll = 4.0},
	"c2_suzuka_golden_corolla": {track = 1, car = 27, paint = 0, look = 1, at = 960, drive = 8.0,
			cam = "follow", off = Vector3(1.1, 0.28, -4.6), aim = Vector3(0, 0.45, 0.2), fov = 42.0, roll = -5.0},
	"c2_suzuka_livery_astra": {track = 1, car = 7, paint = 0, look = 6, at = 120, drive = 9.0,
			cam = "follow", off = Vector3(1.7, 0.55, 2.0), aim = Vector3(0, 0.55, -0.6), fov = 62.0, roll = -8.0},
	"c2_suzuka_golden_veyron": {track = 1, car = 28, paint = 0, look = 1, at = 640, drive = 10.0,
			cam = "follow", off = Vector3(-3.0, 0.55, -4.6), aim = Vector3(0, 0.5, 0), fov = 32.0, roll = -3.0},
	"c2_spa_golden_twingo": {track = 2, car = 14, paint = 0, look = 1, at = 60, drive = 7.0,
			cam = "follow", off = Vector3(2.6, 0.5, -4.0), aim = Vector3(0, 0.4, 0), fov = 36.0, roll = 4.0},
	"c2_spa_golden_zafira": {track = 2, car = 1, paint = 0, look = 1, at = 170, drive = 6.0,
			cam = "follow", off = Vector3(-3.0, 0.55, -4.6), aim = Vector3(0, 0.5, 0), fov = 32.0, roll = -3.0},
	"c2_spa_overcast_f40": {track = 2, car = 21, paint = 0, look = 2, at = 230, drive = 6.0,
			cam = "follow", off = Vector3(1.1, 0.28, -4.6), aim = Vector3(0, 0.45, 0.2), fov = 42.0, roll = -5.0},
	"c2_spa_golden_enzo": {track = 2, car = 22, paint = 0, look = 1, at = 120, drive = 6.0,
			cam = "follow", off = Vector3(1.7, 0.55, 2.0), aim = Vector3(0, 0.55, -0.6), fov = 62.0, roll = -8.0},
	"c2_spa_golden_porsche": {track = 2, car = 4, paint = 7, look = 1, at = 170, drive = 6.0,
			cam = "follow", off = Vector3(2.6, 0.5, -4.0), aim = Vector3(0, 0.4, 0), fov = 36.0, roll = 4.0},
	"c2_spa_pan_aventador": {track = 2, car = 15, paint = 7, look = 6, at = 120, drive = 6.5,
			cam = "pan", lead = 1.3, off = Vector3(-14.0, 0.9, 0.0), fov = 16.0, before = 5.0},
	"c2_spa_rain_evo": {track = 2, car = 29, paint = 0, look = 4, at = 230, drive = 6.0,
			cam = "follow", off = Vector3(-2.8, 0.9, 5.4), aim = Vector3(0, 0.5, -0.5), fov = 38.0},
	"c2_spa_golden_m3": {track = 2, car = 10, paint = 2, look = 1, at = 300, drive = 7.0,
			cam = "follow", off = Vector3(-3.0, 0.55, -4.6), aim = Vector3(0, 0.5, 0), fov = 32.0, roll = -3.0},
	"c2_spa_overcast_rx7": {track = 2, car = 31, paint = 0, look = 2, at = 60, drive = 7.0,
			cam = "follow", off = Vector3(1.1, 0.28, -4.6), aim = Vector3(0, 0.45, 0.2), fov = 42.0, roll = -5.0},
	"c2_spa_golden_mx5": {track = 2, car = 17, paint = 0, look = 1, at = 230, drive = 6.0,
			cam = "follow", off = Vector3(2.6, 0.5, -4.0), aim = Vector3(0, 0.4, 0), fov = 36.0, roll = 4.0},
	"c2_spa_snow_raptor": {track = 2, car = 12, paint = 7, look = 5, at = 120, drive = 6.0,
			cam = "follow", off = Vector3(-2.8, 0.9, 5.4), aim = Vector3(0, 0.5, -0.5), fov = 38.0},
	"c2_spa_golden_veyron": {track = 2, car = 28, paint = 0, look = 1, at = 300, drive = 7.0,
			cam = "follow", off = Vector3(1.7, 0.55, 2.0), aim = Vector3(0, 0.55, -0.6), fov = 62.0, roll = -8.0},
	# ---------------------------------------------------------------- long lens (tele_): small fov, from far away
	# Silverstone
	"tele_silverstone_golden_headon_porsche": {track = 0, car = 4, paint = 7, look = 1, at = 784, drive = 6.0,
			cam = "side", lead = 4.0, ahead = 190.0, off = Vector3(2.5, 1.4, 0), aim = Vector3(0, 0.55, 0),
			fov = 4.0, before = 55.0, focus = 62.0, blur = 0.12},
	"tele_silverstone_night_rain_hellcat": {track = 0, car = 26, paint = 1, look = 10, at = 940, drive = 5.0,
			cam = "follow", off = Vector3(-2.2, 1.2, 24.0), aim = Vector3(0, 0.6, 0), fov = 7.0, focus = 28.0},
	"tele_silverstone_side_pan_demon": {track = 0, car = 23, paint = 0, look = 2, at = 330, drive = 6.0,
			cam = "side", lead = 2.5, ahead = 70.0, off = Vector3(-10.0, 1.6, 0), aim = Vector3(0, 0.5, 0),
			fov = 12.0, before = 0.0},
	"tele_silverstone_race_pack": {track = 0, car = 10, paint = 2, look = 1, race = true, drive = 6.0,
			cam = "follow", off = Vector3(0.8, 2.4, 36.0), aim = Vector3(0, 0.8, -30.0), fov = 5.0, focus = 70.0},
	"tele_detail_wing_amg": {track = 0, car = 25, paint = 3, look = 7, at = 784, drive = 5.0, cam = "follow",
			off = Vector3(-2.6, 1.5, 6.5), aim = Vector3(0, 1.1, 2.0), fov = 12.0, focus = 9.0, blur = 0.14},
	"tele_detail_taillight_challenger": {track = 0, car = 2, paint = 6, look = 10, at = 940, drive = 5.0,
			cam = "follow", off = Vector3(-2.0, 0.75, 7.0), aim = Vector3(-0.6, 0.8, 2.3), fov = 10.0, focus = 9.0},
	# Suzuka
	"tele_suzuka_night_headon_rx7": {track = 1, car = 31, paint = 0, look = 3, at = 760, drive = 7.0,
			cam = "side", lead = 4.0, ahead = 200.0, off = Vector3(-2.0, 1.3, 0), aim = Vector3(0, 0.5, 0),
			fov = 4.0, before = 50.0, focus = 58.0, blur = 0.12},
	"tele_suzuka_130r_follow_s65": {track = 1, car = 24, paint = 0, look = 1, at = 830, drive = 5.0,
			cam = "follow", off = Vector3(3.0, 1.0, 24.0), aim = Vector3(0, 0.5, -1.0), fov = 7.0, roll = 2.0, focus = 28.0},
	"tele_suzuka_race_start": {track = 1, car = 25, paint = 0, look = 6, race = true, drive = 5.0,
			cam = "follow", off = Vector3(0.6, 2.2, 32.0), aim = Vector3(0, 0.8, -25.0), fov = 5.0, focus = 60.0},
	"tele_suzuka_race_headon": {track = 1, car = 4, paint = 0, look = 1, race = true, drive = 9.0,
			cam = "side", lead = 4.0, ahead = 160.0, off = Vector3(-4.0, 2.5, 0), aim = Vector3(0, 0.6, 0),
			fov = 6.0, before = 70.0},
	"tele_suzuka_rain_side_evo": {track = 1, car = 29, paint = 0, look = 4, at = 640, drive = 6.0,
			cam = "side", lead = 2.5, ahead = 70.0, off = Vector3(-10.0, 1.6, 0), aim = Vector3(0, 0.5, 0),
			fov = 12.0, before = 0.0},
	"tele_detail_light_enzo": {track = 1, car = 22, paint = 0, look = 3, at = 760, drive = 5.0, cam = "follow",
			off = Vector3(2.8, 0.55, -5.5), aim = Vector3(0.65, 0.6, -2.0), fov = 12.0, focus = 7.0, blur = 0.14},
	"tele_detail_grille_veyron": {track = 1, car = 28, paint = 0, look = 1, at = 760, drive = 5.0, cam = "follow",
			off = Vector3(1.4, 0.5, -7.0), aim = Vector3(0, 0.5, -2.1), fov = 10.0, focus = 7.0},
	# Spa
	"tele_spa_raidillon_headon_f40": {track = 2, car = 21, paint = 0, look = 1, at = 40, drive = 6.0,
			cam = "side", lead = 3.0, ahead = 95.0, off = Vector3(2.5, 1.6, 0), aim = Vector3(0, 0.55, 0),
			fov = 5.0, before = 35.0, focus = 42.0, blur = 0.12},
	"tele_spa_kemmel_follow_enzo": {track = 2, car = 22, paint = 0, look = 2, at = 230, drive = 5.0,
			cam = "follow", off = Vector3(-2.5, 1.2, 28.0), aim = Vector3(0, 0.6, 0), fov = 6.0, roll = -2.0, focus = 32.0},
	"tele_spa_rain_headon_amg": {track = 2, car = 25, paint = 6, look = 4, at = 200, drive = 7.0,
			cam = "side", lead = 4.0, ahead = 170.0, off = Vector3(-3.0, 1.6, 0), aim = Vector3(0, 0.55, 0),
			fov = 3.5, before = 70.0, focus = 78.0},
	"tele_spa_snow_side_viper": {track = 2, car = 30, paint = 0, look = 5, at = 230, drive = 6.0,
			cam = "side", lead = 2.5, ahead = 65.0, off = Vector3(-9.0, 1.8, 0), aim = Vector3(0, 0.5, 0),
			fov = 12.0, before = 0.0},
	"tele_spa_race_la_source": {track = 2, car = 10, paint = 1, look = 1, race = true, drive = 7.0,
			cam = "side", lead = 4.0, ahead = 130.0, off = Vector3(8.0, 3.0, 0), aim = Vector3(0, 0.6, 0),
			fov = 6.0, before = 60.0},
	"tele_detail_wheel_f40": {track = 2, car = 21, paint = 0, look = 1, at = 230, drive = 5.0, cam = "follow",
			off = Vector3(-4.6, 0.35, -0.3), aim = Vector3(-0.9, 0.35, -1.3), fov = 14.0, focus = 5.0, blur = 0.14},
	# ---------------------------------------------------------------- long lens again, other cars (c3_)
	"c3_silverstone_golden_headon_enzo": {track = 0, car = 22, paint = 0, look = 1, at = 784, drive = 6.0,
			cam = "side", lead = 4.0, ahead = 190.0, off = Vector3(2.5, 1.4, 0), aim = Vector3(0, 0.55, 0),
			fov = 4.0, before = 55.0, focus = 62.0, blur = 0.12},
	"c3_silverstone_night_rain_aventador": {track = 0, car = 15, paint = 7, look = 10, at = 940, drive = 5.0,
			cam = "follow", off = Vector3(-2.2, 1.2, 24.0), aim = Vector3(0, 0.6, 0), fov = 7.0, focus = 28.0},
	"c3_silverstone_side_pan_challenger": {track = 0, car = 2, paint = 6, look = 2, at = 330, drive = 6.0,
			cam = "side", lead = 2.5, ahead = 70.0, off = Vector3(-10.0, 1.6, 0), aim = Vector3(0, 0.5, 0),
			fov = 12.0, before = 0.0},
	"c3_silverstone_race_pack_amg": {track = 0, car = 25, paint = 0, look = 1, race = true, drive = 6.0,
			cam = "follow", off = Vector3(0.8, 2.4, 36.0), aim = Vector3(0, 0.8, -30.0), fov = 5.0, focus = 70.0},
	"c3_suzuka_night_headon_demon": {track = 1, car = 23, paint = 0, look = 3, at = 760, drive = 7.0,
			cam = "side", lead = 4.0, ahead = 200.0, off = Vector3(-2.0, 1.3, 0), aim = Vector3(0, 0.5, 0),
			fov = 4.0, before = 50.0, focus = 58.0, blur = 0.12},
	"c3_suzuka_130r_follow_hellcat": {track = 1, car = 26, paint = 1, look = 1, at = 830, drive = 5.0,
			cam = "follow", off = Vector3(3.0, 1.0, 24.0), aim = Vector3(0, 0.5, -1.0), fov = 7.0, roll = 2.0, focus = 28.0},
	"c3_suzuka_rain_side_mx5": {track = 1, car = 17, paint = 0, look = 4, at = 640, drive = 6.0,
			cam = "side", lead = 2.5, ahead = 70.0, off = Vector3(-10.0, 1.6, 0), aim = Vector3(0, 0.5, 0),
			fov = 12.0, before = 0.0},
	"c3_suzuka_race_headon_m3": {track = 1, car = 10, paint = 2, look = 1, race = true, drive = 9.0,
			cam = "side", lead = 4.0, ahead = 160.0, off = Vector3(-4.0, 2.5, 0), aim = Vector3(0, 0.6, 0),
			fov = 6.0, before = 70.0},
	"c3_spa_raidillon_headon_rx7": {track = 2, car = 31, paint = 0, look = 1, at = 40, drive = 6.0,
			cam = "side", lead = 3.0, ahead = 95.0, off = Vector3(2.5, 1.6, 0), aim = Vector3(0, 0.55, 0),
			fov = 5.0, before = 35.0, focus = 42.0, blur = 0.12},
	"c3_spa_kemmel_follow_veyron": {track = 2, car = 28, paint = 0, look = 2, at = 230, drive = 5.0,
			cam = "follow", off = Vector3(-2.5, 1.2, 28.0), aim = Vector3(0, 0.6, 0), fov = 6.0, roll = -2.0, focus = 32.0},
	"c3_spa_rain_headon_astra": {track = 2, car = 7, paint = 0, look = 4, at = 200, drive = 7.0,
			cam = "side", lead = 4.0, ahead = 170.0, off = Vector3(-3.0, 1.6, 0), aim = Vector3(0, 0.55, 0),
			fov = 3.5, before = 70.0, focus = 78.0},
	"c3_spa_snow_side_twingo": {track = 2, car = 14, paint = 0, look = 5, at = 230, drive = 6.0,
			cam = "side", lead = 2.5, ahead = 65.0, off = Vector3(-9.0, 1.8, 0), aim = Vector3(0, 0.5, 0),
			fov = 12.0, before = 0.0},
	"c3_spa_raidillon_headon_twingo": {track = 2, car = 14, paint = 0, look = 1, at = 40, drive = 8.0,
			cam = "side", lead = 4.5, ahead = 80.0, off = Vector3(2.5, 1.6, 0), aim = Vector3(0, 0.55, 0),
			fov = 5.0, before = 35.0, focus = 42.0, blur = 0.12},
	# ---------------------------------------------------------------- free shots (art_)
	# The grid from in front, down a long lens: every car stacked up behind the first
	"art_silverstone_grid_stack": {track = 0, car = 10, paint = 2, look = 1, race = true, drive = 0.0, cam = "grid",
			off = Vector3(-3.6, 3.2, -110.0), aim = Vector3(-3.6, 0.6, -40.0), fov = 4.0},
	"art_silverstone_grid_stack_b": {track = 0, car = 10, paint = 2, look = 1, race = true, drive = 0.0, cam = "grid",
			off = Vector3(3.6, 3.2, -110.0), aim = Vector3(3.6, 0.6, -40.0), fov = 4.0},
	# Straight down from high up, a long lens: the car as a drawing on the road
	"art_suzuka_top_hoonicorn": {track = 1, car = 11, paint = 0, look = 6, at = 440, drive = 12.0, cam = "follow",
			off = Vector3(0, 45.0, 0.4), aim = Vector3(0, 0, -0.4), fov = 6.0},
	"art_spa_top_snow_f40": {track = 2, car = 21, paint = 0, look = 5, at = 120, drive = 4.0, cam = "follow",
			off = Vector3(0, 40.0, 0.4), aim = Vector3(0, 0, -0.4), fov = 7.0},
	# On the road, low and far: the tarmac in front melts away
	"art_silverstone_low_veyron": {track = 0, car = 28, paint = 0, look = 1, at = 784, drive = 6.0, cam = "side",
			lead = 4.0, ahead = 190.0, off = Vector3(0.8, 0.22, 0), aim = Vector3(0, 0.5, 0), fov = 3.5, before = 60.0,
			near = 40.0, focus = 70.0, blur = 0.12},
	# The pack in the spray at Spa, from far behind
	"art_spa_rain_pack": {track = 2, car = 25, paint = 6, look = 4, race = true, drive = 8.0, cam = "follow",
			off = Vector3(0.5, 2.6, 40.0), aim = Vector3(0, 0.6, -40.0), fov = 4.0},
	# High and wide over the Esses with the field strung out
	"art_suzuka_esses_crane": {track = 1, car = 4, paint = 0, look = 1, race = true, drive = 14.0, cam = "follow",
			off = Vector3(-28.0, 22.0, 14.0), aim = Vector3(0, 0, -25.0), fov = 14.0},
	# Red lights through the spray at night
	"art_silverstone_night_rain_enzo": {track = 0, car = 22, paint = 0, look = 10, at = 940, drive = 5.0,
			cam = "follow", off = Vector3(6.0, 0.8, -18.0), aim = Vector3(0, 0.6, 0), fov = 8.0, focus = 22.0},
	# Headlights in falling snow at night
	"art_suzuka_night_snow_raptor": {track = 1, car = 12, paint = 1, look = 11, at = 760, drive = 7.0, cam = "side",
			lead = 4.0, ahead = 180.0, off = Vector3(2.0, 1.3, 0), aim = Vector3(0, 0.8, 0), fov = 4.0, before = 55.0},
	# A truck where it should not be: the DAF up Raidillon
	"art_spa_raidillon_daf": {track = 2, car = 18, paint = 6, look = 1, at = 40, drive = 7.0, cam = "side",
			lead = 3.0, ahead = 95.0, off = Vector3(2.5, 1.6, 0), aim = Vector3(0, 1.4, 0), fov = 7.0, before = 40.0},
	# Low rear three-quarter, tilted, wet golden light
	"art_suzuka_golden_rain_aventador": {track = 1, car = 15, paint = 7, look = 7, at = 760, drive = 5.0,
			cam = "follow", off = Vector3(-3.5, 0.35, -16.0), aim = Vector3(0, 0.5, 0), fov = 9.0, roll = -6.0, focus = 20.0},
	# A slow pan at night: the lights of the circuit smear behind the car
	"art_silverstone_night_pan_rx7": {track = 0, car = 31, paint = 0, look = 3, at = 330, drive = 6.0, cam = "side",
			lead = 2.5, ahead = 70.0, off = Vector3(-10.0, 1.6, 0), aim = Vector3(0, 0.5, 0), fov = 12.0, before = 0.0},
	# The garage, a long lens from across the room
	"art_garage_f40_long": {track = 0, car = 21, paint = 0, look = 3, cam = "garage",
			off = Vector3(-5.5, 0.45, -6.5), aim = Vector3(0, 0.55, 0), fov = 14.0},
	"art_garage_veyron_side": {track = 0, car = 28, paint = 0, look = 3, cam = "garage",
			off = Vector3(-8.0, 0.6, 0.0), aim = Vector3(0, 0.55, 0), fov = 12.0},
	# Where the game began: a blue Twingo and a grey Zafira, the cars of friends, racing each other at Spa
	"pair_spa_twingo_zafira_grid": {track = 2, car = 14, paint = 0, pair = 1, pair_paint = Color(0.2, 0.21, 0.22),
			look = 1, race = true,
			drive = 0.0, cam = "grid", off = Vector3(2.0, 1.1, -34.0), aim = Vector3(0, 0.6, -4.0), fov = 12.0},
	"pair_spa_twingo_zafira_follow": {track = 2, car = 14, paint = 0, pair = 1, pair_paint = Color(0.2, 0.21, 0.22),
			look = 1, race = true,
			drive = 8.0, cam = "follow", off = Vector3(0.6, 2.0, 30.0), aim = Vector3(0, 0.6, -15.0), fov = 7.0,
			focus = 34.0},
	"pair_spa_twingo_zafira_headon": {track = 2, car = 14, paint = 0, pair = 1, pair_paint = Color(0.2, 0.21, 0.22),
			look = 1, race = true,
			drive = 10.0, cam = "side", lead = 4.0, ahead = 150.0, off = Vector3(-3.0, 1.6, 0), aim = Vector3(0, 0.6, 0),
			fov = 6.0, before = 55.0},
}

var _out := "user://cinematic"
var _shots: Dictionary = SHOTS.duplicate()
var _want: PackedStringArray = []
var _track := 0
var _scale := 100
var _game: Node
var _cam: Camera3D
var _kept_settings := ""            # the settings file as it was, put back at the end
var _settings_path := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			_out = a.trim_prefix("out=")
		elif a.begins_with("shots="):
			_want = a.trim_prefix("shots=").split(",")
		elif a.begins_with("track="):
			_track = int(a.trim_prefix("track="))
		elif a.begins_with("scale="):
			_scale = int(a.trim_prefix("scale="))
		elif a.begins_with("file="):
			_from_file(a.trim_prefix("file="))
	if _want.is_empty():
		for name: String in _shots:
			if _shots[name].track == _track:
				_want.append(name)
	_run.call_deferred()


## Shots from a JSON file, in place of the built-in ones (unless shots= names some of those too).
func _from_file(path: String) -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("cinematic: cannot read " + path)
		return
	_shots = {}
	for name: String in data:
		var s: Dictionary = data[name]
		for k in ["track", "car", "paint", "look", "pair"]:
			if s.has(k) and s[k] is float:
				s[k] = int(s[k])
		for k in ["off", "aim"]:
			if s.has(k):
				s[k] = Vector3(s[k][0], s[k][1], s[k][2])
		if s.get("pair_paint") is float:
			s.pair_paint = int(s.pair_paint)
		elif s.get("pair_paint") is Array:
			s.pair_paint = Color(s.pair_paint[0], s.pair_paint[1], s.pair_paint[2])
		_shots[name] = s


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	# The game reads its settings when the circuit loads: lend it ours, and put yours back afterwards
	GameSettings.load_all()
	_settings_path = "user://settings.cfg"
	if FileAccess.file_exists(_settings_path):
		_kept_settings = FileAccess.get_file_as_string(_settings_path)
	GameSettings.track = _track
	GameSettings.damage = GameSettings.Damage.OFF     # a car put down at full speed would look like a crash to it: dents at the back
	GameSettings.race_length = 2
	GameSettings.motion_blur = 2
	GameSettings.quality = 3
	GameSettings.msaa = 2
	GameSettings.resolution = 100
	GameSettings.vsync = false
	GameSettings.save_all()
	change_scene_to_file("res://game.tscn")
	while current_scene == null or current_scene.get("net") == null or current_scene.net.car == null:
		await process_frame
	_game = current_scene
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_game.atmosphere.set_resolution(_scale)
	await _frames(30)
	_cam = Camera3D.new()
	_cam.far = 4000.0
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_game.add_child(_cam)
	for name in _want:
		if _shots.has(name) and not GameSettings.installed(_shots[name].car):
			print("not installed, skipped: ", name)
			continue
		if _shots.has(name):
			await _take(name, _shots[name])
		else:
			push_error("cinematic: no shot called " + name)
	_put_settings_back()
	quit()


func _take(name: String, s: Dictionary) -> void:
	var started := Time.get_ticks_msec()
	_game.set_process(true)
	_show_hud(true)
	_game.cam.make_current()
	_game.car.driver = null
	if _game.rivals:
		_game.rivals.leave()
	GameSettings.car = s.car
	GameSettings.paints[s.car] = s.get("paint", 0)
	GameSettings.look = s.look
	_game._show_car(s.car)
	_game._show_paint(s.get("paint", 0))
	_game._show_look(s.look)
	var car: Car = _game.car
	if s.cam == "garage":
		_game.menu.show_garage()
		await _frames(120)
		await _shoot(name, s, car)
		_game.menu.start_game()
		await _frames(10)
		return
	if s.get("race", false):
		GameSettings.rivals = 1 if s.has("pair") else 3
		GameSettings.opponents = 1
		GameSettings.level = 3
		if s.has("pair"):
			_choose_pair(car, s.pair)
		_game._on_start()
		car.driver = RacingDriver.new(car, _game.circuit)
		while not car.held:                 # the opponents are being put on the grid
			await physics_frame
		if s.has("pair"):                   # wait until every car is on the grid, then send the extra ones home
			while _game.rivals.field.size() < GameSettings.rival_count() + 1:
				await physics_frame
			_keep_pair(s.pair, s.get("pair_paint", 0))
		if s.cam == "grid":                 # all of them on the grid, settled, before they are let go
			while _game.rivals.field.size() < 2:
				await physics_frame
			for i in 40:
				await physics_frame
			await _shoot(name, s, car)
			while car.held:
				await physics_frame
			print("%s: %.0f s" % [name, (Time.get_ticks_msec() - started) / 1000.0])
			return
		while car.held:
			await physics_frame
	else:
		GameSettings.rivals = 0            # the first start from the menu would otherwise line up a field
		_game.menu.start_game()
		await _frames(5)
		_game.race.stop()
		_game.circuit.place_car(car, s.at)
		await _frames(20)
		car.linear_velocity = -car.global_basis.z * 30.0
		car.was_moved()                    # moved on purpose: no hit to feel
		car.driver = RacingDriver.new(car, _game.circuit)
	# Drive, and in the last seconds let the camera ride along so the blur knows how it moves
	var left: float = s.get("drive", 0.0)
	var t := 0.0
	var pan_at := Vector3.INF
	while t < left:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		if s.cam in ["pan", "side"] and pan_at == Vector3.INF and t >= left - s.lead:
			pan_at = _pan_point(car, s) if s.cam == "pan" else _side_point(car, s)
		if t >= left - 0.6:
			_place(s, car, pan_at)
	await _shoot(name, s, car, pan_at)
	print("%s: %.0f s" % [name, (Time.get_ticks_msec() - started) / 1000.0])


## The game always lines up at least three opponents and picks their cars itself. Hand it our choice instead:
## the same car in every seat, so it builds that one and skips its own pick.
func _choose_pair(car: Car, other: int) -> void:
	var rv = _game.rivals
	for c: Car in rv._cars:
		c.free()
	rv._cars.clear()
	var spec: CarSpec = load(GameSettings.CARS[other])
	var count := GameSettings.rival_count()
	var specs: Array[CarSpec] = []
	for i in count:
		specs.append(spec)
	rv._specs = specs
	rv._made_for = [car.base_spec, GameSettings.opponents, count]


## Keeps only the opponent starting just ahead of you, in the colour asked for. The others leave the race the way an
## online car that drops out does: out of the field, off the circuit. (Hidden ones would be put back on the road.)
func _keep_pair(other: int, paint: Variant) -> void:
	var rv = _game.rivals
	var cars: Array = rv._cars
	for i in cars.size() - 1:
		var c: Car = cars[i]
		(c.get_meta(&"sound") as AudioStreamPlayer3D).stop()
		for list: Array in [rv.field, rv.order]:
			for r in list.duplicate():
				if r.car == c:
					list.erase(r)
		if c.get_parent():
			c.get_parent().remove_child(c)
	var spec: CarSpec = load(GameSettings.CARS[other])
	var kept: Car = cars[cars.size() - 1]
	kept.set_paint(paint if paint is Color else spec.own_paints[paint][1], "")


## Where the trackside camera stands: where the car will be, out to the side.
func _pan_point(car: Car, s: Dictionary) -> Vector3:
	var v := car.linear_velocity
	var ahead := car.global_position + v * float(s.lead)
	var fwd := Vector3(v.x, 0, v.z).normalized()
	var right := fwd.cross(Vector3.UP)
	var off: Vector3 = s.off
	return ahead + right * off.x + fwd * -off.z + Vector3.UP * off.y


## Where the photographer with the long lens stands: further along the racing line, out to one side.
func _side_point(car: Car, s: Dictionary) -> Vector3:
	var off: Vector3 = s.off
	return _game.circuit.beside_road(car.global_position, s.ahead, off.x) + Vector3.UP * off.y


func _shoot(name: String, s: Dictionary, car: Car, pan_at := Vector3.INF) -> void:
	_show_hud(false)
	_game.set_process(false)       # the blur keeps the filmed car sharp: tell it which, ourselves
	# The game goes on while a picture is drawn. A trackside camera waits until the car is `before` metres
	# short of it; a riding camera needs only a few frames, so the blur knows how it moves.
	var frames := 0
	while true:
		await process_frame
		_place(s, car, pan_at)
		var other := _nearest_other(car)
		_game.atmosphere.follow_car(car, null, [other] as Array[Car] if other else [] as Array[Car])
		frames += 1
		if s.cam == "pan":
			var fwd := car.linear_velocity.normalized()
			if (pan_at - car.global_position).dot(fwd) <= s.get("before", 4.0) and frames >= 3:
				break
			if frames > 600:
				break
		elif s.cam == "side":
			var ahead := (pan_at - car.global_position).dot(car.linear_velocity.normalized())
			if (ahead <= s.get("before", 30.0) and frames >= 3) or frames > 900:
				break
		elif frames >= 6:
			break
	await RenderingServer.frame_post_draw
	var path := _out.path_join(name + ".png")
	_game.get_viewport().get_texture().get_image().save_png(path)
	print("saved %s  at point %d, %.0f km/h, %d cars" % [path, _game.circuit.nearest_index(car.global_position) if _game.circuit else -1, car.speed_kmh(), car.get_tree().get_nodes_in_group(&"cars").size()])
	_game.set_process(true)


func _nearest_other(car: Car) -> Car:
	var best: Car = null
	for c in car.get_tree().get_nodes_in_group(&"cars"):
		if c != car and c.visible and (best == null or c.global_position.distance_to(car.global_position) < best.global_position.distance_to(car.global_position)):
			best = c
	return best


## Puts the camera where the shot wants it. The car's heading is used without its lean, as a camera car would.
func _place(s: Dictionary, car: Car, pan_at: Vector3) -> void:
	var xf := car.get_global_transform_interpolated()
	var fwd := -xf.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var level := Basis.looking_at(fwd, Vector3.UP)          # -z forward, level with the ground
	var on_road := Transform3D(level, xf.origin)
	var aim: Vector3 = xf * (s.get("aim", Vector3(0, 0.5, 0)) as Vector3)
	var pos: Vector3
	if s.cam in ["pan", "side"]:
		pos = pan_at if pan_at != Vector3.INF else _pan_point(car, s)
	else:
		var off: Vector3 = s.off
		pos = on_road * Vector3(off.x, off.y, off.z)
	if _game.circuit and s.cam != "garage":
		pos.y = maxf(pos.y, _game.circuit.ground_y(pos, pos.y - 30.0) + 0.18)
	_cam.fov = s.get("fov", 40.0)
	_cam.look_at_from_position(pos, aim)
	_cam.rotate_object_local(Vector3.BACK, deg_to_rad(s.get("roll", 0.0)))
	var focus: float = s.get("focus", 0.0)
	var near: float = s.get("near", 0.0)
	if focus > 0.0 or near > 0.0:
		var at := CameraAttributesPractical.new()
		at.dof_blur_far_enabled = focus > 0.0
		at.dof_blur_far_distance = focus
		at.dof_blur_far_transition = focus
		at.dof_blur_near_enabled = near > 0.0
		at.dof_blur_near_distance = near
		at.dof_blur_near_transition = near * 0.5
		at.dof_blur_amount = s.get("blur", 0.08)
		_cam.attributes = at
	else:
		_cam.attributes = null
	_cam.make_current()


var _hidden: Array[CanvasLayer] = []


## Takes the race screen (and the menus) out of the picture, and puts back what was there.
func _show_hud(on: bool) -> void:
	if on:
		for layer in _hidden:
			if is_instance_valid(layer):
				layer.visible = true
		_hidden.clear()
		return
	for layer in _game.find_children("*", "CanvasLayer", true, false):
		if (layer as CanvasLayer).visible:
			(layer as CanvasLayer).visible = false
			_hidden.append(layer)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _put_settings_back() -> void:
	if _kept_settings.is_empty():
		return
	var f := FileAccess.open(_settings_path, FileAccess.WRITE)
	f.store_string(_kept_settings)
