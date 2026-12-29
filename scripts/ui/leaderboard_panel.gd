class_name LeaderboardPanel
extends Control
## The leaderboard: on the left whose laps, which circuit, road and class; on the right the ten best and your own place.

const KINDS_AT := ["all", "road", "classics", "heavy", "sports", "supercars", "race"]

var board: Leaderboard:
	set(value):
		board = value
		board.answered.connect(_on_answer)
		board.forgotten.connect(func(done: bool) -> void:
			_say("Your laps are deleted from the leaderboard" if done else "The leaderboard can't be reached: nothing was deleted"))

var _rows := VBoxContainer.new()
var _whose: OptionRow
var _track: OptionRow
var _road: OptionRow
var _kind: OptionRow
var _share: OptionRow
var _delete: OptionRow
var _name := VBoxContainer.new()
var _name_field: LineEdit
var _table := ResultTable.new()
var _line := Label.new()             # your place, or why there is nothing to see


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows.position = Vector2(MenuCard.MARGIN, 130.0)
	_rows.custom_minimum_size.x = 340.0
	_rows.add_theme_constant_override("separation", 0)
	add_child(_rows)
	_whose = _row("Laps of", ["Everybody", "This computer"], _refresh)
	_track = _row("Circuit", GameSettings.TRACKS.map(func(p: String) -> String: return (load(p) as TrackSpec).label), _refresh)
	_road = _row("Road", ["Dry", "Wet", "Snow"], _refresh)
	_kind = _row("Class", KINDS_AT.map(func(k: String) -> String: return "All cars" if k == "all" else k.capitalize()), _refresh)
	var gap := Control.new()
	gap.custom_minimum_size.y = 22.0
	_rows.add_child(gap)
	_share = _row("Share my laps", ["Off", "On"], _on_share)
	_delete = OptionRow.new("Delete my laps", [""])
	_delete.pressed.connect(func() -> void:
		_say("Deleting ...")
		board.forget_me())
	_rows.add_child(_delete)
	var gap2 := Control.new()
	gap2.custom_minimum_size.y = 16.0
	_rows.add_child(gap2)
	_name.add_theme_constant_override("separation", 6)
	_rows.add_child(_name)
	_name_field = OnlinePanel.add_field(_name, "Your name", GameSettings.player_name, Net.NAME_LENGTH, func(t: String) -> void:
		GameSettings.player_name = t
		GameSettings.save_all())
	_table.position = Vector2(500.0, 130.0)
	add_child(_table)
	_line.position = Vector2(500.0, 440.0)
	_line.size = Vector2(ResultTable.W_CARS, 80.0)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.add_theme_font_override("font", UiStyle.font(500))
	_line.add_theme_font_size_override("font_size", 14)
	_line.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	_line.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_line)


func _row(text: String, names: Array, changed: Callable) -> OptionRow:
	var r := OptionRow.new(text, names)
	r.changed.connect(func(_i: int) -> void: changed.call())
	_rows.add_child(r)
	return r


## Begins with the circuit, road and class of the next race.
func open() -> void:
	_track.index = GameSettings.track
	_road.index = Leaderboard.ROADS.find((load(Atmosphere.LOOKS[GameSettings.look]) as LookPreset).road())
	_kind.index = 0
	_name_field.text = GameSettings.player_name        # the online screen has it too
	_share.index = int(GameSettings.share_laps)
	var online := Leaderboard.there_is_one()
	_whose.index = 0 if online else 1
	for r: Control in [_whose, _share, _delete, _name]:
		r.visible = online
	board.send_waiting()
	_refresh()
	(_whose if online else _track).grab_focus()


func _on_share() -> void:
	GameSettings.share_laps = _share.index == 1
	GameSettings.save_all()
	_say("Your best laps in practice and time trials are sent from now on: your name, the car, the circuit and the time"
			if GameSettings.share_laps else "Nothing is sent any more. The laps already there stay until you delete them")


func _refresh() -> void:
	var track := load(GameSettings.TRACKS[_track.index]) as TrackSpec
	if _whose.index == 1:
		_show(Leaderboard.here(track, Leaderboard.ROADS[_road.index], KINDS_AT[_kind.index]))
		return
	_table.visible = false
	_say("Asking the leaderboard ...")
	board.ask(track, Leaderboard.ROADS[_road.index], KINDS_AT[_kind.index])


func _on_answer(got: Dictionary) -> void:
	if is_visible_in_tree() and _whose.index == 0:
		_show(got)


## What comes from a server is checked piece by piece: it could send anything.
func _show(got: Dictionary) -> void:
	var rows := []
	for r: Variant in got.get("rows", []):
		if r is Dictionary and rows.size() < 10:
			rows.append([str(r.get("name", "")).left(Net.NAME_LENGTH), _time(r), r.get("you") is bool and r.you, _car(r)])
	_table.visible = not rows.is_empty()
	if not rows.is_empty():
		_table.show_rows(rows, true)
	_line.position.y = 130.0 + (_table.size.y + 14.0 if _table.visible else 0.0)
	var you: Variant = got.get("you")
	if got.has("error"):
		_say(got.error)
	elif you is Dictionary:
		_say("Your place: %d   ·   %s   ·   %s" % [int(you.get("place", 0)), _time(you), _car(you)])
	elif rows.is_empty():
		_say("No laps here yet. Drive one in a time trial")
	else:
		_say("")


static func _time(r: Dictionary) -> String:
	return Circuit.format_time(float(r.get("ms", 0)) / 1000.0) if r.get("ms") is float or r.get("ms") is int else "-"


static func _car(r: Dictionary) -> String:
	var i := Championship._index_of(str(r.get("car", "")))
	return (load(GameSettings.CARS[i]) as CarSpec).label if i >= 0 else "-"


func _say(text: String) -> void:
	_line.text = text
	if not _table.visible:
		_line.position.y = 130.0
