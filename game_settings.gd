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
}

const MSAA_NAMES := ["Off", "2x", "4x", "8x"]
const LOOK_NAMES := ["Midday", "Golden hour", "Overcast", "Night", "Rain"]    # same order as Atmosphere.LOOKS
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
## Saved as a number, so add new cars at the end
## The circuits, in the order of the race screen. Add new ones at the end: the choice is saved as a number.
const TRACKS: Array[String] = ["res://tracks/silverstone.tres", "res://tracks/suzuka.tres"]
const CARS: Array[String] = ["res://cars/maserati_gt3.tres", "res://cars/opel_zafira.tres",
		"res://cars/dodge_challenger.tres", "res://cars/mercedes_s500.tres",
		"res://cars/porsche_911.tres", "res://cars/range_rover_evoque.tres",
		"res://cars/mercedes_c_dtm.tres", "res://cars/opel_astra_dtm.tres",
		"res://cars/golf_gti.tres", "res://cars/hyundai_tucson.tres"]
const BLUR_NAMES := ["Off", "Light", "Strong"]
const LAP_CHOICES: Array[int] = [0, 1, 3, 5, 10]           ## 0 = practice
const LAP_NAMES := ["Practice", "1 lap", "3 laps", "5 laps", "10 laps"]
const RIVAL_CHOICES: Array[int] = [0, 3, 6, 9]
const RIVAL_NAMES := ["Alone", "3 rivals", "6 rivals", "9 rivals"]
const LEVEL_NAMES := ["Easy", "Normal", "Hard"]
const FIELD_NAMES := ["Same car", "My class", "All cars"]
const RESOLUTIONS: Array[int] = [60, 70, 80, 90, 100]      ## per cent of the screen the 3D view is drawn at
const MSAA_MODES := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]

# Driving (aids default to OFF)
static var tc := false
static var abs_aid := false
static var esp := false
static var manual := false
static var use_mph := false
static var ghost := true        ## show the best lap as a see-through car
# Audio / video
static var master_volume := 0.8
static var fullscreen := false
static var vsync := true
static var msaa := 1
static var look := 0        ## time of day, index into LOOK_NAMES
static var motion_blur := 2     ## index into BLUR_NAMES
static var camera := 0          ## last camera used, see ChaseCamera.Mode
static var race_length := 2     ## index into LAP_CHOICES
static var rivals := 3          ## index into RIVAL_CHOICES
static var opponents := 0       ## which cars they drive, index into FIELD_NAMES
static var track := 0           ## index into TRACKS
static var reopen := ""         ## a menu to show once the game has loaded again (after changing the circuit)
static var level := 1           ## how good they are, index into LEVEL_NAMES
static var car := 0             ## index into CARS
static var paints: Array[int] = [0, 3, 1, 0, 0, 0, 0, 0, 0, 0]      ## colour of each car, index into PAINTS
static var quality := 2     ## graphics quality, index into QUALITY_NAMES
static var resolution := 100        ## one of RESOLUTIONS
# action -> Array of physical keycodes
static var keys := {}


## The colours a car comes in: [name, colour].
static func colours(spec: CarSpec) -> Array:
	return PAINTS if spec.own_paints.is_empty() else spec.own_paints


## The painted design of a colour: "" = plain, "model" = the one in the model, or a picture file.
static func design(spec: CarSpec, index: int) -> String:
	if spec.own_paints.is_empty():
		return "model" if index == LIVERY and spec.has_livery else ""
	return spec.own_paints[index][2] if spec.own_paints[index].size() > 2 else ""


## The numbers in CARS of the cars opponents may drive.
static func opponent_cars(yours: CarSpec) -> Array[int]:
	var out: Array[int] = []
	for i in CARS.size():
		var spec := load(CARS[i]) as CarSpec
		if opponents == 2 or (opponents == 1 and spec.race_class == yours.race_class) or (opponents == 0 and spec == yours):
			out.append(i)
	return out


## How many opponents the next race has. Practice is always alone.
## The name of a control for player `p` (0 = one, 1 = two): player two's are the same with "p2_" in front.
static func action(name: String, p := 0) -> String:
	return name if p == 0 else "p2_" + name


static func rival_count() -> int:
	return RIVAL_CHOICES[rivals] if LAP_CHOICES[race_length] > 0 else 0


static func load_all() -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)    # a missing file just leaves the defaults
	tc = cfg.get_value("driving", "tc", false)
	abs_aid = cfg.get_value("driving", "abs", false)
	esp = cfg.get_value("driving", "esp", false)
	manual = cfg.get_value("driving", "manual", false)
	use_mph = cfg.get_value("driving", "mph", false)
	ghost = cfg.get_value("driving", "ghost", true)
	master_volume = clampf(float(cfg.get_value("audio", "master", 0.8)), 0.0, 1.0)
	fullscreen = cfg.get_value("video", "fullscreen", false)
	vsync = cfg.get_value("video", "vsync", true)
	msaa = clampi(int(cfg.get_value("video", "msaa", 1)), 0, MSAA_MODES.size() - 1)
	look = clampi(int(cfg.get_value("video", "look", 0)), 0, LOOK_NAMES.size() - 1)
	motion_blur = clampi(int(cfg.get_value("video", "blur", 2)), 0, BLUR_NAMES.size() - 1)
	camera = int(cfg.get_value("car", "camera", 0))
	quality = clampi(int(cfg.get_value("video", "quality", 2)), 0, QUALITY_NAMES.size() - 1)
	resolution = int(cfg.get_value("video", "resolution", 100))
	if not resolution in RESOLUTIONS:
		resolution = 100
	race_length = clampi(int(cfg.get_value("race", "length", 2)), 0, LAP_CHOICES.size() - 1)
	rivals = clampi(int(cfg.get_value("race", "rivals", 3)), 0, RIVAL_CHOICES.size() - 1)
	opponents = clampi(int(cfg.get_value("race", "opponents", 0)), 0, FIELD_NAMES.size() - 1)
	track = clampi(int(cfg.get_value("race", "track", 0)), 0, TRACKS.size() - 1)
	level = clampi(int(cfg.get_value("race", "level", 1)), 0, LEVEL_NAMES.size() - 1)
	car = clampi(int(cfg.get_value("car", "model", 0)), 0, CARS.size() - 1)
	paints[0] = clampi(int(cfg.get_value("car", "paint", 0)), 0, PAINTS.size() - 1)
	for i in range(1, CARS.size()):
		paints[i] = clampi(int(cfg.get_value("car", "paint_%d" % i, paints[i])), 0, PAINTS.size() - 1)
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
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "vsync", vsync)
	cfg.set_value("video", "msaa", msaa)
	cfg.set_value("video", "look", look)
	cfg.set_value("video", "quality", quality)
	cfg.set_value("video", "blur", motion_blur)
	cfg.set_value("video", "resolution", resolution)
	cfg.set_value("car", "camera", camera)
	cfg.set_value("race", "length", race_length)
	cfg.set_value("race", "rivals", rivals)
	cfg.set_value("race", "level", level)
	cfg.set_value("race", "opponents", opponents)
	cfg.set_value("race", "track", track)
	cfg.set_value("car", "model", car)
	cfg.set_value("car", "paint", paints[0])       # its name from before there were more cars
	for i in range(1, CARS.size()):
		cfg.set_value("car", "paint_%d" % i, paints[i])
	for action in keys:
		cfg.set_value("controls", action, keys[action])
	cfg.save(PATH)


## Creates every action with its saved (or default) keys. Safe to call again after a rebind.
static func setup_inputs() -> void:
	if keys.is_empty():
		load_all()
	for action in keys:
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action)
		for k in keys[action]:
			var e := InputEventKey.new()
			e.physical_keycode = k as Key
			InputMap.action_add_event(action, e)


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


static func apply_video(tree: SceneTree) -> void:
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	tree.root.msaa_3d = MSAA_MODES[msaa]
