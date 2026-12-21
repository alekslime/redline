class_name UiSounds
extends Node
## The sounds of the menus and of the race's signals: moving, choosing, going back, a lap, a best lap, the flag and
## the start lights. Made by tools/make_sounds.py. One lives under the menu (menu_system.gd makes it); anything
## can call UiSounds.play("name").

## sound -> loudness
const LOUD := {"ui_move": 0.45, "ui_tick": 0.45, "ui_confirm": 0.55, "ui_back": 0.5, "ui_car": 0.5,
		"lap": 0.6, "best_lap": 0.75, "finish": 0.85, "light": 0.6, "go": 0.7}

static var _me: UiSounds

var _players: Array[AudioStreamPlayer] = []
var _streams := {}
var _next := 0
var _chose_at := -1000          # msec of the last confirm or back


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS       # the menus work while the game is paused
	_me = self
	for name: String in LOUD:
		_streams[name] = load("res://audio/fx/%s.wav" % name)
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = &"Interface"
		add_child(p)
		_players.append(p)


func _exit_tree() -> void:
	if _me == self:
		_me = null


## True for a moment after a confirm or back, while the next screen opens.
static func just_chose() -> bool:
	return _me != null and Time.get_ticks_msec() - _me._chose_at < 250


static func play(name: String, loudness := 1.0) -> void:
	if _me:
		_me._play(name, loudness)


func _play(name: String, loudness: float) -> void:
	if not _streams.has(name):
		push_warning("UiSounds: no sound called " + name)
		return
	if name == "ui_confirm" or name == "ui_back":
		_chose_at = Time.get_ticks_msec()
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[name]
	p.volume_db = linear_to_db(maxf(LOUD[name] * loudness, 0.0001))
	p.play()
