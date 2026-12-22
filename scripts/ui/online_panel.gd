class_name OnlinePanel
extends PanelContainer
## Playing online: your name and the host's address, or who is in the lobby, with a line of news below.

var _fields := VBoxContainer.new()
var _people := GridContainer.new()
var _status := Label.new()


func _init() -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = UiStyle.slab(0.9)
	s.set_content_margin_all(22.0)
	add_theme_stylebox_override("panel", s)
	position = Vector2(400.0, 178.0)
	custom_minimum_size = Vector2(560.0, 0.0)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 14)
	add_child(all)
	_fields.add_theme_constant_override("separation", 8)
	all.add_child(_fields)
	_add_field("Your name", GameSettings.player_name, Net.NAME_LENGTH, func(t: String) -> void: GameSettings.player_name = t)
	_add_field("Address of the host (only to join)", GameSettings.last_address, 60, func(t: String) -> void: GameSettings.last_address = t)
	_people.columns = 3
	all.add_child(_people)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 16)
	_status.add_theme_color_override("font_color", UiStyle.dim(0.6))
	all.add_child(_status)


## The fields to fill in, or the people who are connected.
func show_lobby(on: bool) -> void:
	_fields.visible = not on
	_people.visible = on


func say(text: String) -> void:
	_status.text = text


func list_people(net: Net) -> void:
	for c in _people.get_children():
		c.queue_free()
	for id in net.people:
		var who: Dictionary = net.people[id]
		for text: String in [who.name, (load(GameSettings.CARS[who.car]) as CarSpec).label, "Host" if id == 1 else ""]:
			var l := Label.new()
			l.text = text
			l.custom_minimum_size.x = 190.0 if text != "" else 0.0
			l.add_theme_color_override("font_color", UiStyle.WHITE if id == net.my_id() else UiStyle.dim(0.7))
			_people.add_child(l)


func _add_field(text: String, value: String, most: int, changed: Callable) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", UiStyle.dim(0.6))
	_fields.add_child(l)
	var e := LineEdit.new()
	e.text = value
	e.max_length = most
	e.custom_minimum_size.y = 40.0
	for state in ["normal", "focus"]:
		var b := StyleBoxFlat.new()
		b.bg_color = UiStyle.dim(0.06 if state == "normal" else 0.12)
		b.content_margin_left = 14.0
		b.content_margin_right = 14.0
		b.border_width_left = 0 if state == "normal" else 4
		b.border_color = UiStyle.RED_LIT
		e.add_theme_stylebox_override(state, b)
	e.text_changed.connect(changed)
	_fields.add_child(e)
