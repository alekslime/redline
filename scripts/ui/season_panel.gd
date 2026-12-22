class_name SeasonPanel
extends Control
## The championship beside its table: a card for every race, and the options before the season begins.

var _rounds: HBoxContainer
var _options := VBoxContainer.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rounds = MenuCard.row(self, 116.0)
	for r: Array in Championship.ROUNDS:
		var c := MenuCard.new("", Vector2(150, 116))
		c.focus_mode = Control.FOCUS_NONE          # only to look at
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var path := (load(GameSettings.TRACKS[r[0]]) as TrackSpec).cards % r[1]
		c.picture = load(path) if ResourceLoader.exists(path) else null
		_rounds.add_child(c)
	_options.add_theme_constant_override("separation", 6)
	_options.position = Vector2(430.0, 184.0)
	_options.custom_minimum_size.x = 540.0
	add_child(_options)
	for o: Array in [["Difficulty", GameSettings.LEVEL_NAMES, Championship.level, func(i: int) -> void: Championship.level = i],
			["Opponents drive", GameSettings.FIELD_NAMES, Championship.opponents, func(i: int) -> void: Championship.opponents = i],
			["Race length", GameSettings.LAP_NAMES.slice(1), Championship.length - 1, func(i: int) -> void: Championship.length = i + 1]]:
		var line := OptionRow.new(o[0], o[1], o[2])
		line.slab = true
		line.changed.connect(o[3])
		line.changed.connect(func(_i: int) -> void: Championship.save())
		_options.add_child(line)


func refresh() -> void:
	_options.visible = not Championship.running
	for n in _rounds.get_child_count():
		var c := _rounds.get_child(n) as MenuCard
		c.caption = "%d  %s" % [n + 1, (load(GameSettings.TRACKS[Championship.ROUNDS[n][0]]) as TrackSpec).label]
		if Championship.running and n < Championship.places.size():
			c.caption += "   P%d" % Championship.places[n]
		c.lit = not Championship.running or n == Championship.round
		c.marked = Championship.running and n == Championship.round
