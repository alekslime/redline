class_name SeasonPanel
extends Control
## One championship beside its table: a card for every race, and the options and the cars to win before it begins.

var _rounds: HBoxContainer
var _options := VBoxContainer.new()
var _level: OptionRow
var _field: OptionRow
var _length: OptionRow
var _wall := CarWall.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rounds = MenuCard.row(self, 104.0)
	_options.add_theme_constant_override("separation", 0)
	_options.position = Vector2(MenuCard.MARGIN, 262.0)
	_options.custom_minimum_size.x = 340.0
	add_child(_options)
	_level = _row("Difficulty", GameSettings.LEVEL_NAMES, func(i: int) -> void: Championship.level = i)
	_field = _row("Opponents drive", GameSettings.FIELD_NAMES, func(i: int) -> void: Championship.opponents = i)
	_length = _row("Race length", GameSettings.LAP_NAMES.slice(1), func(i: int) -> void: Championship.length = i + 1)
	add_child(_wall)


func _row(text: String, names: Array, apply: Callable) -> OptionRow:
	var line := OptionRow.new(text, names)
	line.changed.connect(apply)
	line.changed.connect(func(_i: int) -> void: Championship.save())
	_options.add_child(line)
	return line


func refresh() -> void:
	var season := Championship.season()
	_options.visible = not Championship.running
	_level.index = Championship.level
	_field.index = Championship.opponents
	_field.visible = Championship.which == Championship.OPEN
	_length.index = Championship.length - 1
	for c in _rounds.get_children():
		_rounds.remove_child(c)
		c.queue_free()
	for n: int in season.rounds.size():
		var r: Array = season.rounds[n]
		var track := load(GameSettings.TRACKS[r[0]]) as TrackSpec
		var c := MenuCard.new("%d  %s" % [n + 1, track.label], Vector2(150, 104))
		c.focus_mode = Control.FOCUS_NONE          # only to look at
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var path := track.cards % r[1]
		c.picture = load(path) if ResourceLoader.exists(path) else null
		if Championship.running and n < Championship.places.size():
			c.caption += "   P%d" % Championship.places[n]
		c.lit = not Championship.running or n == Championship.round
		c.marked = Championship.running and n == Championship.round
		_rounds.add_child(c)
	# Before it begins every car it wins; while it runs only the next one, beside the table
	var next := Championship.next_prize()
	_wall.visible = Championship.which != Championship.OPEN and (not Championship.running or next >= 0) \
			and not (Championship.running and Championship.is_over())
	if not Championship.running:
		_wall.position = Vector2(460.0, 150.0)
		_wall.show_cars("CARS   %d / %d" % [Championship.owned_of(Championship.which), Championship.cars_of(Championship.which).size()],
				Championship.cars_of(Championship.which))
	elif next >= 0:
		_wall.position = Vector2(900.0, 150.0)
		_wall.show_cars("PODIUM WINS", [next] as Array[int], 1)
