class_name OnlinePanel
extends PanelContainer
## Playing online: your name and the host's address, or who is in the lobby, with a line of news below.

var _fields := VBoxContainer.new()
var _people := GridContainer.new()
var _status := Label.new()
var _name_field: LineEdit


func _init() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	position = Vector2(560.0, 150.0)
	custom_minimum_size = Vector2(360.0, 0.0)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 14)
	add_child(all)
	_fields.add_theme_constant_override("separation", 8)
	all.add_child(_fields)
	_name_field = add_field(_fields, "Your name", GameSettings.player_name, Net.NAME_LENGTH, func(t: String) -> void: GameSettings.player_name = t)
	add_field(_fields, "Address of the host (only to join)", GameSettings.last_address, 60, func(t: String) -> void: GameSettings.last_address = t)
	_people.columns = 4
	all.add_child(_people)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_override("font", UiStyle.font(400))
	_status.add_theme_font_size_override("font_size", 12)
	_status.add_theme_color_override("font_color", UiStyle.dim(0.8))
	_status.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
	_status.add_theme_constant_override("shadow_offset_y", 1)
	all.add_child(_status)


## The fields to fill in, or the people who are connected.
func show_lobby(on: bool) -> void:
	_name_field.text = GameSettings.player_name        # the leaderboard has it too
	_fields.visible = not on
	_people.visible = on


func say(text: String) -> void:
	_status.text = text


func list_people(net: Net) -> void:
	for c in _people.get_children():
		c.queue_free()
	var n := 0
	for id in net.people:
		n += 1
		var who: Dictionary = net.people[id]
		var me: bool = id == net.my_id()
		for text: String in [str(n), who.name, (load(GameSettings.CARS[who.car]) as CarSpec).label, "HOST" if id == 1 else "READY"]:
			var l := Label.new()
			l.text = text
			l.custom_minimum_size.x = [18.0, 110.0, 150.0, 50.0][_people.get_child_count() % 4]
			l.custom_minimum_size.y = 28.0
			l.add_theme_font_override("font", UiStyle.label_font() if text == "HOST" or text == "READY" else UiStyle.font(500 if me else 400))
			l.add_theme_font_size_override("font_size", 8 if text == "HOST" or text == "READY" else 14)
			l.add_theme_color_override("font_color", UiStyle.YELLOW if text == "HOST" else UiStyle.WHITE if me else UiStyle.dim(0.75))
			l.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
			l.add_theme_constant_override("shadow_offset_y", 1)
			_people.add_child(l)


static func add_field(to: Control, text: String, value: String, most: int, changed: Callable) -> LineEdit:
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_font_override("font", UiStyle.label_font())
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", UiStyle.dim(0.7))
	to.add_child(l)
	var e := LineEdit.new()
	e.text = value
	e.max_length = most
	e.custom_minimum_size.y = 32.0
	e.add_theme_font_override("font", UiStyle.font(500))
	e.add_theme_font_size_override("font_size", 17)
	e.add_theme_color_override("caret_color", UiStyle.YELLOW)
	for state in ["normal", "focus"]:
		var b := StyleBoxFlat.new()
		b.bg_color = Color(0, 0, 0, 0)
		b.content_margin_left = 0.0
		b.border_width_bottom = 2 if state == "focus" else 1
		b.border_color = UiStyle.YELLOW if state == "focus" else UiStyle.dim(0.35)
		e.add_theme_stylebox_override(state, b)
	e.text_changed.connect(changed)
	to.add_child(e)
	return e
