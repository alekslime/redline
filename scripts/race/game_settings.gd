class_name GameSettings
extends RefCounted
## Saved player settings (user://settings.cfg) and the helpers that apply them.
## Everything is static, so any script can read GameSettings.use_mph and so on.

const PATH := "user://settings.cfg"

## [action, label shown in the controls menu]
const ACTIONS := [
	["accelerate", "Accelerate"],
	["brake", "Brake / reverse"],
	["steer_left", "Steer left"],
	["steer_right", "Steer right"],
	["handbrake", "Handbrake"],
	["shift_up", "Shift up (manual)"],
	["shift_down", "Shift down (manual)"],
	["toggle_manual", "Auto / manual gearbox"],
	["toggle_tc", "Traction control"],
	["toggle_abs", "ABS"],
	["toggle_esp", "ESP"],
	["change_camera", "Change camera"],
	["look_back", "Look back (hold)"],
	["reset_car", "Flip car upright"],
	["reset_track", "Back to the track"],
	["next_song", "Next song"],
]

const DEFAULT_KEYS := {
	"accelerate": [KEY_W, KEY_UP],
	"brake": [KEY_S, KEY_DOWN],
	"steer_left": [KEY_A, KEY_LEFT],
	"steer_right": [KEY_D, KEY_RIGHT],
	"handbrake": [KEY_SPACE],
	"shift_up": [KEY_E],
	"shift_down": [KEY_Q],
	"toggle_manual": [KEY_M],
	"toggle_tc": [KEY_1],
	"toggle_abs": [KEY_2],
	"toggle_esp": [KEY_3],
	"change_camera": [KEY_C],
	"look_back": [KEY_B],
	"reset_car": [KEY_R],
	"reset_track": [KEY_T],
	"next_song": [KEY_N],
	# Player two, in split screen: the keys around the arrows
	"p2_accelerate": [KEY_UP],
	"p2_brake": [KEY_DOWN],
	"p2_steer_left": [KEY_LEFT],
	"p2_steer_right": [KEY_RIGHT],
	"p2_handbrake": [KEY_ENTER],
	"p2_shift_up": [KEY_PERIOD],
	"p2_shift_down": [KEY_COMMA],
	"p2_toggle_manual": [KEY_SEMICOLON],
	"p2_toggle_tc": [KEY_KP_1],
	"p2_toggle_abs": [KEY_KP_2],
	"p2_toggle_esp": [KEY_KP_3],
	"p2_change_camera": [KEY_SLASH],
	"p2_look_back": [KEY_APOSTROPHE],
	"p2_reset_car": [KEY_BRACKETRIGHT],
	"p2_reset_track": [KEY_BACKSLASH],
}

## The controls player two has.
const P2_ACTIONS := ["accelerate", "brake", "steer_left", "steer_right", "handbrake", "shift_up", "shift_down",
		"toggle_manual", "toggle_tc", "toggle_abs", "toggle_esp", "change_camera", "look_back", "reset_car", "reset_track"]

## Gamepad buttons and sticks of each control: [kind, number, direction]. Kind "axis" is a stick or trigger.
const PAD := {
	"accelerate": [["axis", JOY_AXIS_TRIGGER_RIGHT, 1.0]],
	"brake": [["axis", JOY_AXIS_TRIGGER_LEFT, 1.0]],
	"steer_left": [["axis", JOY_AXIS_LEFT_X, -1.0], ["button", JOY_BUTTON_DPAD_LEFT]],
	"steer_right": [["axis", JOY_AXIS_LEFT_X, 1.0], ["button", JOY_BUTTON_DPAD_RIGHT]],
	"handbrake": [["button", JOY_BUTTON_A]],
	"shift_up": [["button", JOY_BUTTON_RIGHT_SHOULDER]],
	"shift_down": [["button", JOY_BUTTON_LEFT_SHOULDER]],
	"toggle_manual": [["button", JOY_BUTTON_LEFT_STICK]],
	"toggle_tc": [["button", JOY_BUTTON_DPAD_UP]],
	"toggle_abs": [["button", JOY_BUTTON_DPAD_DOWN]],
	"change_camera": [["button", JOY_BUTTON_Y]],
	"look_back": [["button", JOY_BUTTON_RIGHT_STICK]],
	"reset_car": [["button", JOY_BUTTON_X]],
	"reset_track": [["button", JOY_BUTTON_BACK]],
}
const PAD_DEADZONE := 0.12         ## of sticks and triggers; the strength above it is spread over 0..1

const MSAA_NAMES := ["Off", "2x", "4x", "8x"]
## Every time of day in every weather, in the order of Atmosphere.LOOKS. Saved as a number: add new ones at the end.
const LOOK_NAMES := ["Midday", "Golden hour", "Overcast", "Night", "Rain", "Snow", "Golden hour, overcast", "Golden hour, rain",
		"Golden hour, snow", "Night, overcast", "Night, rain", "Night, snow"]
const TIME_NAMES := ["Midday", "Golden hour", "Night"]
const WEATHER_NAMES := ["Clear", "Overcast", "Rain", "Snow"]
const LOOK_OF := [[0, 2, 4, 5], [1, 6, 7, 8], [3, 9, 10, 11]]      ## LOOK_OF[time][weather] = the look
const QUALITY_NAMES := ["Low", "Medium", "High", "Ultra"]
## [name, colour]
const PAINTS := [
	["Carbon black", Color(0.01, 0.01, 0.012)],
	["Deep red", Color(0.6, 0.02, 0.04)],
	["Pearl white", Color(0.9, 0.9, 0.88)],
	["Silver", Color(0.6, 0.61, 0.63)],
	["Midnight blue", Color(0.04, 0.11, 0.32)],
	["Racing green", Color(0.02, 0.2, 0.11)],
	["Race livery", Color(0.02, 0.2, 0.5)],      # the model's own design; see LIVERY
]
const LIVERY := 6           ## index in PAINTS of the livery; only for cars that have one
enum Mode { RACE, TRIAL, CHAMPIONSHIP, SCHOOL }
static var mode := Mode.RACE         ## what the main menu started; not saved
static var _kept := {}               ## your own choices while a championship or time trial uses others; see lend()
static var player_name := "DRIVER"   ## what others see online
static var share_laps := false       ## whether your best laps go to the online leaderboard (leaderboard.gd)
static var last_address := ""        ## of the race joined last
static var players := 1             ## 2 = split screen; chosen on the main menu each time, not saved
## Saved as a number, so add new cars at the end
## The circuits, in the order of the race screen. Add new ones at the end: the choice is saved as a number.
const TRACKS: Array[String] = ["res://tracks/silverstone.tres", "res://tracks/suzuka.tres", "res://tracks/spa.tres",
		"res://tracks/monza.tres", "res://tracks/nurburgring.tres",
		"res://tracks/redline_park.tres"]
const CARS: Array[String] = ["res://cars/maserati_gt3.tres", "res://cars/opel_zafira.tres",
		"res://cars/dodge_challenger.tres", "res://cars/mercedes_s500.tres",
		"res://cars/porsche_911.tres", "res://cars/range_rover_evoque.tres",
		"res://cars/mercedes_c_dtm.tres", "res://cars/opel_astra_dtm.tres",
		"res://cars/golf_gti.tres", "res://cars/hyundai_tucson.tres",
		"res://cars/bmw_m3_gtr.tres", "res://cars/hoonicorn.tres", "res://cars/ford_raptor_r.tres",
		"res://cars/smart_fortwo.tres", "res://cars/renault_twingo.tres",
		"res://cars/lamborghini_aventador.tres", "res://cars/derby_car.tres", "res://cars/mazda_mx5.tres",
		"res://cars/daf_cf.tres", "res://cars/lct_3000.tres", "res://cars/scania_bus.tres",
		"res://cars/ferrari_f40.tres", "res://cars/ferrari_enzo.tres",
		"res://cars/dodge_demon.tres", "res://cars/mercedes_s65.tres", "res://cars/mercedes_amg_gt3.tres",
		"res://cars/dodge_charger_hellcat.tres", "res://cars/toyota_corolla_runx.tres", "res://cars/bugatti_veyron.tres",
		"res://cars/mitsubishi_evo9.tres", "res://cars/dodge_viper_patrol.tres", "res://cars/mazda_rx7_veilside.tres", "res://cars/xiaomi_su7_ultra.tres", "res://cars/bentley_blue_train.tres",
		"res://cars/pagani_zonda_c12.tres", "res://cars/ferrari_296_challenge.tres",
		"res://cars/lamborghini_countach.tres", "res://cars/porsche_930_turbo.tres", "res://cars/ligier_js2_r.tres",
		"res://cars/infiniti_q50_btcc.tres", "res://cars/chevrolet_corvette_1953.tres",
		"res://cars/nissan_350z_rachel.tres", "res://cars/lancia_delta_integrale.tres", "res://cars/bmw_m3_e30.tres",
		"res://cars/nissan_skyline_r34.tres"]
const BLUR_NAMES := ["Off", "Light", "Strong"]
const DAMAGE_NAMES := ["Off", "Looks only", "Full"]
const VIBRATION_NAMES := ["Off", "Light", "Normal", "Strong"]
const SPLIT_NAMES := ["Top and bottom", "Side by side"]
const VIBRATION_STRENGTH := [0.0, 0.55, 1.0, 1.5]     ## of each choice above, for rumble.gd
enum Damage { OFF, LOOKS, FULL }
const LAP_CHOICES: Array[int] = [0, 1, 3, 5, 10]           ## 0 = practice
const LAP_NAMES := ["Practice", "1 lap", "3 laps", "5 laps", "10 laps"]
const RIVAL_CHOICES: Array[int] = [0, 3, 6, 9]
const RIVAL_NAMES := ["Alone", "3 rivals", "6 rivals", "9 rivals"]
const ALONE := {"race_length": 0, "rivals": 0}             ## what a time trial lends itself
const SCHOOL := {"race_length": 0, "rivals": 0, "track": 5, "look": 0, "car": 8}     ## the driving school: Redline Park, clear, a small car
const LINE_NAMES := ["Off", "Corners only", "Always"]
const LEVEL_NAMES := ["Beginner", "Easy", "Normal", "Hard"]
const FIELD_NAMES := ["Same car", "My class", "All cars"]
const RESOLUTIONS: Array[int] = [0, 60, 70, 80, 90, 100]      ## per cent of the screen the 3D view is drawn at; 0 = Auto
const MSAA_MODES := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]

# Driving (aids default to OFF)
static var tc := false
static var abs_aid := false
static var esp := false
static var manual := false
static var use_mph := false
static var ghost := true        ## show the best lap as a see-through car
static var vibration := 2       ## how strongly gamepads shake, index into VIBRATION_NAMES (rumble.gd)
static var split_layout := 0    ## how the screen is shared in split screen, index into SPLIT_NAMES
# Player two's own choices in split screen
static var tc2 := false
static var abs2 := false
static var esp2 := false
static var manual2 := false
static var vibration2 := 2
static var camera2 := 0
static var damage := Damage.FULL   ## crashes dent the cars; FULL: and they drive worse (car_damage.gd)
static var qualifying := false  ## before a race with opponents: three laps alone decide your place on the grid
static var changing_weather := false   ## in a race the sky can cloud over and rain, or the rain stop (weather_change.gd)
## The gamepad of each player, set by setup_inputs(): -1 = every gamepad, -2 = none
static var pad_of: Array[int] = [-1, -2]
# Audio / video
static var master_volume := 0.8
## Each sound goes to one of these channels; its volume is a setting of its own. Bus name -> volume, 0 to 1.
const SOUND_BUSES := ["Music", "Engine", "Effects", "World", "Interface"]
static var bus_volumes := {"Music": 0.5, "Engine": 1.0, "Effects": 1.0, "World": 1.0, "Interface": 0.8}
static var fullscreen := false
static var vsync := true
static var msaa := 1
static var look := 0        ## time of day, index into LOOK_NAMES
static var motion_blur := 1     ## index into BLUR_NAMES
static var camera := 0          ## last camera used, see ChaseCamera.Mode
static var race_length := 2     ## index into LAP_CHOICES
static var rivals := 3          ## index into RIVAL_CHOICES
static var opponents := 0       ## which cars they drive, index into FIELD_NAMES
static var track := 0           ## index into TRACKS
static var reopen := ""         ## a menu to show once the game has loaded again (after changing the circuit)
static var field_cars: Array[int] = []      ## the cars opponents may drive, set by the career; empty = `opponents` decides
static var all_open := false             ## every championship at once, without a podium in the one before
static var racing_line := 0              ## a coloured line on the road, index into LINE_NAMES
static var first_start := false          ## no settings were saved on this computer yet
static var level := 2           ## how good they are, index into LEVEL_NAMES
static var car := 0             ## index into CARS
static var car2 := 4            ## player two's car in split screen
static var paints2: Array[int] = []    ## player two's colour of each car; filled from paints the first time
static var paints: Array[int] = [0, 3, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]      ## colour of each car, index into PAINTS
static var quality := 2     ## graphics quality, index into QUALITY_NAMES
static var resolution := 0          ## one of RESOLUTIONS
# action -> Array of physical keycodes
static var keys := {}


## The colours a car comes in: [name, colour].
static func colours(spec: CarSpec) -> Array:
	return PAINTS if spec.own_paints.is_empty() else spec.own_paints


## The painted design of a colour: "" = plain, "model" = the one in the model, a picture file, or another car file
## (cars/*.tres): a version of the car with a model of its own, which the car turns into (see Car.base_spec).
static func design(spec: CarSpec, index: int) -> String:
	if spec.own_paints.is_empty():
		return "model" if index == LIVERY and spec.has_livery else ""
	return spec.own_paints[index][2] if spec.own_paints[index].size() > 2 else ""


static var _installed := {}     # index into CARS -> its model is in the project


## Whether car `i` can be driven: a model whose licence keeps it out of the repository (the Scania bus) is only
## there when it was downloaded and built on this computer (see the README). Its number in CARS stays all the same.
static func installed(i: int) -> bool:
	if i < 0 or i >= CARS.size():
		return false
	if not _installed.has(i):
		_installed[i] = ResourceLoader.exists((load(CARS[i]) as CarSpec).model_path)
	return _installed[i]


## Car `i`, or when it is not installed here the first car of its class that is (`fallback` if none is).
static func stand_in(i: int, fallback := 0) -> int:
	i = clampi(i, 0, CARS.size() - 1)
	if installed(i):
		return i
	var wanted := (load(CARS[i]) as CarSpec).race_class
	for j in CARS.size():
		if installed(j) and (load(CARS[j]) as CarSpec).race_class == wanted:
			return j
	return fallback


## The numbers in CARS of the cars that are not installed here.
static func missing_cars() -> Array[int]:
	var out: Array[int] = []
	for i in CARS.size():
		if not installed(i):
			out.append(i)
	return out


## The numbers in CARS of the cars opponents may drive.
static func opponent_cars(yours: CarSpec) -> Array[int]:
	if not field_cars.is_empty():
		return field_cars
	var out: Array[int] = []
	for i in CARS.size():
		if not installed(i):
			continue
		var spec := load(CARS[i]) as CarSpec
		if opponents == 2 or (opponents == 1 and spec.race_class == yours.race_class) or (opponents == 0 and spec == yours):
			out.append(i)
	return out


## How many opponents the next race has. Practice is always alone.
## The name of a control for player `p` (0 = one, 1 = two): player two's are the same with "p2_" in front.
static func action(name: String, p := 0) -> String:
	return name if p == 0 else "p2_" + name


## Player two's colour: the one they chose for that car, or the next one if player one drives the same car in it.
static func paint_of_two() -> int:
	if paints2.size() != paints.size():
		paints2.assign(paints)
	var p := paints2[car2]
	if car2 == car and p == paints[car]:
		p = (p + 1) % colours(load(CARS[car2])).size()
	return p


## Which time of day and which weather a look is: [time, weather].
static func time_and_weather(index: int) -> Array[int]:
	for t in LOOK_OF.size():
		if index in LOOK_OF[t]:
			return [t, (LOOK_OF[t] as Array).find(index)]
	return [0, 0]


static func rival_count() -> int:
	return RIVAL_CHOICES[rivals] if LAP_CHOICES[race_length] > 0 else 0


## Uses other values for a while without saving them: setting -> value. give_back() ends it.
static func lend(values: Dictionary) -> void:
	var me: Script = load("res://scripts/race/game_settings.gd")
	for key: String in values:
		if not _kept.has(key):
			_kept[key] = me.get(key)
		me.set(key, values[key])


static func give_back() -> void:
	var me: Script = load("res://scripts/race/game_settings.gd")
	for key: String in _kept:
		me.set(key, _kept[key])
	_kept = {}


static func _mine(key: String, now: Variant) -> Variant:
	return _kept.get(key, now)


## The game was called "racing" in project.godot before, and Godot names the user folder after it. Its saves are
## copied once into the new folder; the old one is left as it was.
const OLD_NAME := "racing"
const KEPT_FOLDERS := ["best_laps", "photos"]
const KEPT_FILES := ["settings.cfg", "championship.cfg"]


static func _bring_old_saves() -> void:
	if FileAccess.file_exists(PATH):
		return
	var old := OS.get_user_data_dir().get_base_dir().path_join(OLD_NAME)
	if old == OS.get_user_data_dir() or not DirAccess.dir_exists_absolute(old):
		return
	for f: String in KEPT_FILES:
		if FileAccess.file_exists(old.path_join(f)):
			DirAccess.copy_absolute(old.path_join(f), "user://" + f)
	for folder: String in KEPT_FOLDERS:
		_copy_folder(old.path_join(folder), "user://" + folder)
	print("Saves copied from ", old)


static func _copy_folder(from: String, to: String) -> void:
	if not DirAccess.dir_exists_absolute(from):
		return
	DirAccess.make_dir_recursive_absolute(to)
	for f in DirAccess.get_files_at(from):
		DirAccess.copy_absolute(from.path_join(f), to.path_join(f))
	for d in DirAccess.get_directories_at(from):
		_copy_folder(from.path_join(d), to.path_join(d))


static func load_all() -> void:
	_bring_old_saves()
	first_start = first_start or not FileAccess.file_exists(PATH)
	var cfg := ConfigFile.new()
	cfg.load(PATH)    # a missing file just leaves the defaults
	tc = cfg.get_value("driving", "tc", false)
	abs_aid = cfg.get_value("driving", "abs", false)
	esp = cfg.get_value("driving", "esp", false)
	manual = cfg.get_value("driving", "manual", false)
	use_mph = cfg.get_value("driving", "mph", false)
	ghost = cfg.get_value("driving", "ghost", true)
	racing_line = clampi(int(cfg.get_value("driving", "line", 0)), 0, LINE_NAMES.size() - 1)
	var shake: Variant = cfg.get_value("driving", "vibration", 2)
	vibration = (2 if shake else 0) if shake is bool else clampi(int(shake), 0, VIBRATION_NAMES.size() - 1)   # was on / off
	damage = clampi(int(cfg.get_value("driving", "damage", Damage.FULL)), 0, DAMAGE_NAMES.size() - 1) as Damage
	qualifying = cfg.get_value("race", "qualifying", false)
	changing_weather = cfg.get_value("race", "changing_weather", false)
	all_open = cfg.get_value("race", "all_unlocked", false)
	master_volume = clampf(float(cfg.get_value("audio", "master", 0.8)), 0.0, 1.0)
	for bus: String in SOUND_BUSES:
		bus_volumes[bus] = clampf(float(cfg.get_value("audio", bus.to_lower(), bus_volumes[bus])), 0.0, 1.0)
	fullscreen = cfg.get_value("video", "fullscreen", false)
	vsync = cfg.get_value("video", "vsync", true)
	msaa = clampi(int(cfg.get_value("video", "msaa", 1)), 0, MSAA_MODES.size() - 1)
	look = clampi(int(cfg.get_value("video", "look", 0)), 0, LOOK_NAMES.size() - 1)
	motion_blur = clampi(int(cfg.get_value("video", "blur", 1)), 0, BLUR_NAMES.size() - 1)
	camera = int(cfg.get_value("car", "camera", 0))
	quality = clampi(int(cfg.get_value("video", "quality", 2)), 0, QUALITY_NAMES.size() - 1)
	resolution = int(cfg.get_value("video", "resolution", 0))
	if not resolution in RESOLUTIONS:
		resolution = 0
	if not cfg.has_section_key("video", "quality") and weak_graphics():
		# The first start on a graphics chip built into the processor: what runs smoothly there. Settings can change it.
		quality = 0
		msaa = 0
	race_length = clampi(int(cfg.get_value("race", "length", 2)), 0, LAP_CHOICES.size() - 1)
	rivals = clampi(int(cfg.get_value("race", "rivals", 3)), 0, RIVAL_CHOICES.size() - 1)
	opponents = clampi(int(cfg.get_value("race", "opponents", 0)), 0, FIELD_NAMES.size() - 1)
	track = clampi(int(cfg.get_value("race", "track", 0)), 0, TRACKS.size() - 1)
	# "level" is from before there was one below Easy
	level = clampi(int(cfg.get_value("race", "difficulty", int(cfg.get_value("race", "level", 1)) + 1)), 0, LEVEL_NAMES.size() - 1)
	car = stand_in(int(cfg.get_value("car", "model", 0)))
	car2 = stand_in(int(cfg.get_value("car", "model_p2", car2)), 4)
	paints.resize(CARS.size())    # cars added later start in their first colour
	paints[0] = clampi(int(cfg.get_value("car", "paint", 0)), 0, PAINTS.size() - 1)
	for i in range(1, CARS.size()):
		paints[i] = clampi(int(cfg.get_value("car", "paint_%d" % i, paints[i])), 0, colours(load(CARS[i])).size() - 1)
	paints2.assign(paints)
	for i in CARS.size():
		paints2[i] = clampi(int(cfg.get_value("car", "paint_p2_%d" % i, paints2[i])), 0, colours(load(CARS[i])).size() - 1)
	tc2 = cfg.get_value("player_two", "tc", false)
	abs2 = cfg.get_value("player_two", "abs", false)
	esp2 = cfg.get_value("player_two", "esp", false)
	manual2 = cfg.get_value("player_two", "manual", false)
	vibration2 = clampi(int(cfg.get_value("player_two", "vibration", 2)), 0, VIBRATION_NAMES.size() - 1)
	camera2 = int(cfg.get_value("player_two", "camera", 0))
	split_layout = clampi(int(cfg.get_value("player_two", "layout", 0)), 0, SPLIT_NAMES.size() - 1)
	player_name = str(cfg.get_value("online", "name", "DRIVER")).left(12)
	share_laps = cfg.get_value("online", "share_laps", false)
	last_address = str(cfg.get_value("online", "address", ""))
	keys = {}
	for action in DEFAULT_KEYS:
		var stored = cfg.get_value("controls", action, DEFAULT_KEYS[action])
		var list: Array = []
		if stored is Array:
			for k in stored:
				list.append(int(k))
		if list.is_empty():
			list = (DEFAULT_KEYS[action] as Array).duplicate()
		keys[action] = list


static func save_all() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("driving", "tc", tc)
	cfg.set_value("driving", "abs", abs_aid)
	cfg.set_value("driving", "esp", esp)
	cfg.set_value("driving", "manual", manual)
	cfg.set_value("driving", "mph", use_mph)
	cfg.set_value("driving", "ghost", ghost)
	cfg.set_value("driving", "line", racing_line)
	cfg.set_value("driving", "vibration", vibration)
	cfg.set_value("player_two", "tc", tc2)
	cfg.set_value("player_two", "abs", abs2)
	cfg.set_value("player_two", "esp", esp2)
	cfg.set_value("player_two", "manual", manual2)
	cfg.set_value("player_two", "vibration", vibration2)
	cfg.set_value("player_two", "camera", camera2)
	cfg.set_value("player_two", "layout", split_layout)
	for i in paints2.size():
		cfg.set_value("car", "paint_p2_%d" % i, paints2[i])
	cfg.set_value("driving", "damage", damage)
	cfg.set_value("race", "qualifying", qualifying)
	cfg.set_value("race", "changing_weather", changing_weather)
	cfg.set_value("race", "all_unlocked", all_open)
	cfg.set_value("audio", "master", master_volume)
	for bus: String in SOUND_BUSES:
		cfg.set_value("audio", bus.to_lower(), bus_volumes[bus])
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "vsync", vsync)
	cfg.set_value("video", "msaa", msaa)
	cfg.set_value("video", "look", _mine("look", look))
	cfg.set_value("video", "quality", quality)
	cfg.set_value("video", "blur", motion_blur)
	cfg.set_value("video", "resolution", resolution)
	cfg.set_value("car", "camera", camera)
	cfg.set_value("race", "length", _mine("race_length", race_length))
	cfg.set_value("race", "rivals", _mine("rivals", rivals))
	cfg.set_value("race", "difficulty", _mine("level", level))
	cfg.set_value("race", "opponents", _mine("opponents", opponents))
	cfg.set_value("race", "track", _mine("track", track))
	cfg.set_value("car", "model", _mine("car", car))
	cfg.set_value("car", "model_p2", car2)
	cfg.set_value("car", "paint", paints[0])       # its name from before there were more cars
	for i in range(1, CARS.size()):
		cfg.set_value("car", "paint_%d" % i, paints[i])
	cfg.set_value("online", "name", player_name)
	cfg.set_value("online", "address", last_address)
	cfg.set_value("online", "share_laps", share_laps)
	for action in keys:
		cfg.set_value("controls", action, keys[action])
	cfg.save(PATH)


## Creates every action with its saved (or default) keys and the gamepads. Safe to call again after a rebind,
## a change of players or a gamepad plugged in.
## Alone, player one has every key and every gamepad. In split screen player one loses the keys player two
## uses; with two gamepads each has one, with one gamepad it goes to player two (player one has the keys).
static func setup_inputs() -> void:
	if keys.is_empty():
		load_all()
	var pads := Input.get_connected_joypads()
	pad_of = [-1, -2]
	if players == 2:
		pad_of.assign([pads[0], pads[1]] if pads.size() >= 2 else ([-2, pads[0]] if pads.size() == 1 else [-2, -2]))
	var taken := {}
	if players == 2:
		for n in P2_ACTIONS:
			for k in keys.get(action(n, 1), []):
				taken[k] = true
	for name in keys:
		var p := 1 if (name as String).begins_with("p2_") else 0
		if InputMap.has_action(name):
			InputMap.action_erase_events(name)
		else:
			InputMap.add_action(name)
		for k in keys[name]:
			if p == 0 and taken.has(k):
				continue
			var e := InputEventKey.new()
			e.physical_keycode = k as Key
			InputMap.action_add_event(name, e)
		var plain: String = (name as String).trim_prefix("p2_")
		if pad_of[p] != -2 and PAD.has(plain):
			InputMap.action_set_deadzone(name, PAD_DEADZONE)
			for ev in _pad_events(plain, pad_of[p]):
				InputMap.action_add_event(name, ev)
	_menu_pad()


static func _pad_events(name: String, device: int) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	for p in PAD[name]:
		var e: InputEvent
		if p[0] == "axis":
			var m := InputEventJoypadMotion.new()
			m.axis = p[1]
			m.axis_value = p[2]
			e = m
		else:
			var b := InputEventJoypadButton.new()
			b.button_index = p[1]
			e = b
		e.device = device
		out.append(e)
	return out


## The menus answer to A (choose), B and Start (back, pause); Godot gives them only the d-pad and stick.
## A graphics chip built into the processor (most cheap laptops), not a graphics card of its own.
static func weak_graphics() -> bool:
	return RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU


static func _menu_pad() -> void:
	for pair in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B], ["ui_cancel", JOY_BUTTON_START]]:
		var e := InputEventJoypadButton.new()
		e.button_index = pair[1]
		e.device = -1
		if not InputMap.action_has_event(pair[0], e):
			InputMap.action_add_event(pair[0], e)


## Gives `action` a single new key. If another action already used that key,
## the two swap, so nothing is ever left without a key.
static func bind(action: String, keycode: int) -> void:
	var old: Array = (keys[action] as Array).duplicate()
	for other in keys:
		if other == action:
			continue
		var list: Array = keys[other]
		if list.has(keycode):
			list.erase(keycode)
			if list.is_empty():
				list.append_array(old)
	keys[action] = [keycode]


static func reset_keys() -> void:
	for action in DEFAULT_KEYS:
		keys[action] = (DEFAULT_KEYS[action] as Array).duplicate()


static func key_label(action: String) -> String:
	var names := PackedStringArray()
	for k in keys.get(action, []):
		var code := k as Key
		# Headless runs have no keyboard layout to ask, so they show the US key names.
		if DisplayServer.get_name() != "headless":
			code = DisplayServer.keyboard_get_keycode_from_physical(code)
		names.append(OS.get_keycode_string(code).to_upper())
	return " / ".join(names) if not names.is_empty() else "-"


static func apply_audio() -> void:
	AudioServer.set_bus_mute(0, master_volume <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.001)))
	for bus: String in SOUND_BUSES:
		var i := AudioServer.get_bus_index(bus)
		if i < 0:                               # made here, so no bus layout file is needed
			i = AudioServer.bus_count
			AudioServer.add_bus(i)
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, &"Master")
		var v: float = bus_volumes[bus]
		AudioServer.set_bus_mute(i, v <= 0.001)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))


static func apply_video(tree: SceneTree) -> void:
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	tree.root.msaa_3d = MSAA_MODES[msaa]
