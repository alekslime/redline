class_name GaragePanel
extends Control
## Car selection, in the grey studio: the name and numbers of the car top left, its paints as round swatches below,
## and a strip of all cars along the bottom. Dark letters, as the studio is light.

signal car_previewed(index: int)       ## index into GameSettings.CARS; not chosen yet
signal paint_previewed(index: int)
signal chosen                          ## a car or a colour was taken: this screen is done

const MOST_PAINTS := 8          ## a car has at most this many, its livery included

var _shown := 0                 # the car on the stage; chosen once Enter is pressed
var _paints: HBoxContainer
var _cars: HBoxContainer
var _facts: CarFacts
var _paint_name := Control.new()      # PAINT and the name of the chosen one, over the swatches


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paints = HBoxContainer.new()
	_paints.add_theme_constant_override("separation", 2)
	_paints.position = Vector2(MenuCard.MARGIN - 6.0, 238.0)
	add_child(_paints)
	_paint_name.position = Vector2(MenuCard.MARGIN, 214.0)
	_paint_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint_name.draw.connect(_draw_paint_name)
	add_child(_paint_name)
	for i in MOST_PAINTS:
		var c := MenuCard.new("", Vector2(30, 30))
		c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		c.paint = true
		c.dark = true
		c.focus_entered.connect(func() -> void: _paint_name.queue_redraw())
		c.focus_entered.connect(func() -> void: paint_previewed.emit(i))
		c.pressed.connect(_choose_paint.bind(i))
		_paints.add_child(c)
	var strip := ScrollContainer.new()                   # the cards are wider than the screen
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	strip.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	strip.follow_focus = true
	MenuCard.row(self, 92.0).add_child(strip)
	_cars = HBoxContainer.new()
	_cars.add_theme_constant_override("separation", 14)
	strip.add_child(_cars)
	for i in GameSettings.CARS.size():
		var c := MenuCard.new((load(GameSettings.CARS[i]) as CarSpec).label, Vector2(124, 92))
		c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		c.dark = true
		c.picture = picture_of(i)
		c.focus_entered.connect(_preview_car.bind(i))
		c.pressed.connect(_choose_car.bind(i))
		c.visible = GameSettings.installed(i)     # hidden, not left out: the cards stay in the order of CARS
		_cars.add_child(c)
	_facts = CarFacts.new()
	_facts.position = Vector2(MenuCard.MARGIN, 58.0)
	add_child(_facts)


## Begins with the car in use. Call it once this is on screen.
func open() -> void:
	_mark_car(GameSettings.car)
	(_cars.get_child(_shown) as Control).grab_focus()
	# Loading the big model takes seconds, so it starts before anybody asks for it
	for i in GameSettings.CARS.size():
		if GameSettings.installed(i):
			ResourceLoader.load_threaded_request((load(GameSettings.CARS[i]) as CarSpec).model_path)


func is_car_card(c: Control) -> bool:
	return c.get_parent() == _cars


## A car in the colour you chose for it.
static func picture_of(i: int) -> Texture2D:
	for path: String in [picture_path(i, GameSettings.paints[i]), picture_path(i)]:
		if ResourceLoader.exists(path):
			return load(path)
	return null


## The picture on a car's card, made by tools/make_pictures.gd.
static func picture_path(i: int, paint := -1) -> String:
	var car := GameSettings.CARS[i].get_file().get_basename()
	return "res://ui/cars/%s%s.webp" % [car, "" if paint < 0 else "_%d" % paint]


func _choose_paint(i: int) -> void:
	GameSettings.car = _shown
	GameSettings.paints[_shown] = i
	GameSettings.save_all()
	paint_previewed.emit(i)
	chosen.emit()


func _choose_car(i: int) -> void:
	GameSettings.car = i
	GameSettings.save_all()
	_mark_car(i)
	car_previewed.emit(i)
	chosen.emit()


## Waits a moment, so running along the names does not build every car on the way.
func _preview_car(i: int) -> void:
	await get_tree().create_timer(0.18).timeout
	if is_visible_in_tree() and i != _shown and (_cars.get_child(i) as Control).has_focus():
		_mark_car(i)
		car_previewed.emit(i)


## Shows which car the colours belong to, and where up and down lead.
func _mark_car(i: int) -> void:
	_shown = i
	var spec := load(GameSettings.CARS[i]) as CarSpec
	var colours := GameSettings.colours(spec)
	for n in _paints.get_child_count():
		var c := _paints.get_child(n) as MenuCard
		var livery := n == GameSettings.LIVERY and spec.own_paints.is_empty()
		c.visible = n < colours.size() and (not livery or spec.has_livery)
		if c.visible:
			c.caption = colours[n][0]
			c.swatch = colours[n][1]
			var path := picture_path(i, n)
			c.picture = load(path) if GameSettings.design(spec, n) != "" and ResourceLoader.exists(path) else null
	for n in _cars.get_child_count():
		var c := _cars.get_child(n) as MenuCard
		c.marked = n == i
		c.picture = picture_of(n)
		c.focus_neighbor_top = c.get_path_to(_paints.get_child(GameSettings.paints[i]))
	for p in _paints.get_children():
		(p as Control).focus_neighbor_bottom = p.get_path_to(_cars.get_child(i))
	_facts.count = "%d / %d" % [i + 1 - _missing_before(i), _installed()]
	_facts.show_car(spec)
	_paint_name.queue_redraw()


func _installed() -> int:
	return range(GameSettings.CARS.size()).filter(func(n: int) -> bool: return GameSettings.installed(n)).size()


func _missing_before(i: int) -> int:
	return range(i + 1).filter(func(n: int) -> bool: return not GameSettings.installed(n)).size()


## The paint with the focus, or the one the car has.
func _draw_paint_name() -> void:
	var spec := load(GameSettings.CARS[_shown]) as CarSpec
	var colours := GameSettings.colours(spec)
	var n: int = GameSettings.paints[_shown]
	for k in _paints.get_child_count():
		if (_paints.get_child(k) as Control).has_focus():
			n = k
	if n < colours.size():
		UiStyle.text(_paint_name, UiStyle.label_font(), Vector2(0, 8), "PAINT      %s" % (colours[n][0] as String).to_upper(), 8, Color(UiStyle.INK, 0.75))
