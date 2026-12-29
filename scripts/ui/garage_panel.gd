class_name GaragePanel
extends Control
## Car selection, in the grey studio: the name and numbers of the car top left, its paints as round swatches below,
## and a strip of cars along the bottom, under the names of the classes (Q and E, or the shoulder buttons, go from
## one to the next). In every class the cars stand in order of their names, so a make's cars stand together.
## A car's model is read beside the game, so the screen never stops while it loads. In split screen player two
## comes here too, for a car and colours of their own (open(1)).

signal car_previewed(index: int)       ## index into GameSettings.CARS; not chosen yet
signal paint_previewed(index: int)
signal chosen                          ## a car or a colour was taken: this screen is done

const MOST_PAINTS := 8          ## a car has at most this many, its livery included
## The classes, and their cars by file name. ALL has every car.
const CLASSES := [
	["ALL", []],
	["RACE", ["maserati_gt3", "mercedes_c_dtm", "opel_astra_dtm", "bmw_m3_gtr", "mercedes_amg_gt3", "ferrari_296_challenge",
			"ligier_js2_r", "infiniti_q50_btcc", "hoonicorn", "derby_car"]],
	["SUPERCARS", ["lamborghini_aventador", "ferrari_f40", "ferrari_enzo", "bugatti_veyron", "pagani_zonda_c12",
			"lamborghini_countach", "xiaomi_su7_ultra"]],
	["SPORTS", ["porsche_911", "dodge_challenger", "dodge_demon", "dodge_charger_hellcat", "dodge_viper_patrol",
			"mazda_rx7_veilside", "mitsubishi_evo9", "nissan_350z_rachel", "nissan_skyline_r34"]],
	["CLASSICS", ["bentley_blue_train", "chevrolet_corvette_1953", "porsche_930_turbo", "bmw_m3_e30", "lancia_delta_integrale",
			"golf_gti", "mazda_mx5"]],
	["ROAD", ["opel_zafira", "mercedes_s500", "mercedes_s65", "range_rover_evoque", "hyundai_tucson", "ford_raptor_r",
			"smart_fortwo", "renault_twingo", "toyota_corolla_runx"]],
	["HEAVY", ["daf_cf", "lct_3000", "scania_bus"]],
]

static var _class := 0          # the class on show; kept while the game runs

var player := 0                 ## whose car is chosen: 0 player one, 1 player two
var career := false             ## the car for the championship on show: only the cars of its class
var _shown := 0                 # the car whose name and paints are shown; chosen once Enter is pressed
var _stage := -1                # the car standing on the stage (its model can still be loading)
var _cards: Array[MenuCard] = []      # by index into CARS
var _tabs: HBoxContainer
var _loading := false
var _who := Control.new()       # PLAYER TWO over the car's name, when it is their turn
var _paints: HBoxContainer
var _cars: HBoxContainer
var _strip: ScrollContainer
var _by_name: Array[int] = []        # the cars in order of their names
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
		c.dark = false             # light letters in the dark studio
		c.focus_entered.connect(func() -> void: _paint_name.queue_redraw())
		c.focus_entered.connect(func() -> void:
			if _stage == _shown:           # not the colours of a car still on its way
				paint_previewed.emit(i))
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
	var names := []
	for i in GameSettings.CARS.size():
		var c := MenuCard.new((load(GameSettings.CARS[i]) as CarSpec).label, Vector2(124, 92))
		names.append(c.caption.to_lower())
		c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		c.dark = false             # light letters in the dark studio
		c.picture = picture_of(i)
		c.focus_entered.connect(_preview_car.bind(i))
		c.pressed.connect(_choose_car.bind(i))
		_cards.append(c)
	var order := range(GameSettings.CARS.size())
	order.sort_custom(func(a: int, b: int) -> bool: return names[a] < names[b])
	for i: int in order:
		_cars.add_child(_cards[i])
	_by_name.assign(order)
	_strip = strip
	_tabs = MenuCard.row(self, 22.0, 100.0)
	_tabs.add_theme_constant_override("separation", 26)
	for n in CLASSES.size():
		var b := Button.new()
		b.text = CLASSES[n][0]
		b.focus_mode = Control.FOCUS_NONE         # up and down still go between the paints and the cars
		b.add_theme_font_override("font", UiStyle.font(500, false, 2))
		b.add_theme_font_size_override("font_size", 12)
		for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			var e := StyleBoxEmpty.new()
			e.content_margin_bottom = 6.0
			b.add_theme_stylebox_override(state, e)
		b.add_theme_color_override("font_shadow_color", UiStyle.SHADOW)
		b.add_theme_constant_override("shadow_offset_y", 1)
		b.pressed.connect(func() -> void:
			UiSounds.play("ui_move")
			_show_class(n))
		_tabs.add_child(b)
	_tabs.draw.connect(_draw_tabs)
	_facts = CarFacts.new()
	_facts.position = Vector2(MenuCard.MARGIN, 58.0)
	add_child(_facts)
	_who.position = Vector2(MenuCard.MARGIN + 380.0, 58.0)     # beside CAR SELECTION, its class and count
	_who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_who.draw.connect(func() -> void:
		if player == 1:
			UiStyle.text(_who, UiStyle.label_font(), Vector2(0, 11), "PLAYER TWO", 9, UiStyle.YELLOW))
	add_child(_who)


## Begins with the car in use, in the class on show if it is one of them. Call it once this is on screen.
func open(for_player := 0, for_career := false) -> void:
	player = for_player
	career = for_career
	_who.queue_redraw()
	_stage = GameSettings.car                    # what stands there now
	_mark_car(_car_now())
	# In the career in the order they are won, yours from the start first
	var stand: Array[int] = Championship.cars_of(Championship.which) if career and Championship.which != Championship.OPEN else _by_name
	for k in stand.size():
		_cars.move_child(_cards[stand[k]], k)
	for n in _tabs.get_child_count():
		(_tabs.get_child(n) as Control).visible = not career or n == 0
	(_tabs.get_child(0) as Button).text = (Championship.season().name as String) if career and Championship.which != Championship.OPEN else "ALL"
	if career or not _class_has(_class, _shown):
		_class = 0
	_show_class(_class)
	_strip.ensure_control_visible.call_deferred(_cards[_shown])      # the strip has its new width only then
	if player == 1 or career:
		_bring(_shown)                           # player one's car stood there


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or event.is_echo():
		return
	var step := 0
	if event is InputEventKey:
		step = {KEY_Q: -1, KEY_E: 1}.get((event as InputEventKey).physical_keycode, 0)
	elif event is InputEventJoypadButton:
		step = {JOY_BUTTON_LEFT_SHOULDER: -1, JOY_BUTTON_RIGHT_SHOULDER: 1}.get((event as InputEventJoypadButton).button_index, 0)
	if step != 0 and not career:
		UiSounds.play("ui_move")
		_show_class(wrapi(_class + step, 0, CLASSES.size()))
		get_viewport().set_input_as_handled()


func _class_has(n: int, i: int) -> bool:
	if career and not i in Championship.cars_of(Championship.which):
		return false
	return GameSettings.installed(i) and (n == 0 or GameSettings.CARS[i].get_file().get_basename() in CLASSES[n][1])


## The cars of class n, as they stand along the strip.
func _class_cars(n: int) -> Array[int]:
	var out: Array[int] = []
	for c in _cars.get_children():
		var i := _cards.find(c)
		if _class_has(n, i):
			out.append(i)
	return out


## Shows only class n's cards; left and right go round them. The focus stays on the car if it is one of them.
func _show_class(n: int) -> void:
	_class = n
	var cars := _class_cars(n)
	for i in _cards.size():
		_cards[i].visible = i in cars
	for k in cars.size():
		var c := _cards[cars[k]]
		c.focus_neighbor_left = c.get_path_to(_cards[cars[k - 1]])
		c.focus_neighbor_right = c.get_path_to(_cards[cars[(k + 1) % cars.size()]])
	_tabs.queue_redraw()
	for k in _tabs.get_child_count():
		(_tabs.get_child(k) as Button).add_theme_color_override("font_color", UiStyle.WHITE if k == n else UiStyle.dim(0.5))
		(_tabs.get_child(k) as Button).add_theme_color_override("font_hover_color", UiStyle.WHITE)
	_cards[_shown if _shown in cars else cars[0]].grab_focus()
	_mark_car(_shown)


func _draw_tabs() -> void:
	var b := _tabs.get_child(_class) as Control
	_tabs.draw_rect(Rect2(b.position.x, b.position.y + b.size.y - 3.0, b.size.x, 2.0), UiStyle.YELLOW)


func is_car_card(c: Control) -> bool:
	return c.get_parent() == _cars


## Car i and, in the colour it has, its version with a model of its own.
func _specs_of(i: int) -> Array[CarSpec]:
	var spec := load(GameSettings.CARS[i]) as CarSpec
	var out: Array[CarSpec] = [spec]
	var d := GameSettings.design(spec, _paint_of(i))
	if d.ends_with(".tres"):
		out.append(load(d) as CarSpec)
	return out


## Puts car i on the stage. The first time, its model is loaded and taken apart on another thread (CarParts), while
## the screen goes on; false if another car was chosen meanwhile.
func _bring(i: int) -> bool:
	var todo: Array[CarSpec] = []
	for spec in _specs_of(i):
		if not CarParts.prepared(spec):
			todo.append(spec)
	if not todo.is_empty():
		_set_loading(true)
		var tasks := todo.map(func(spec: CarSpec) -> int: return CarParts.prepare_now(spec))
		while not tasks.all(func(t: int) -> bool: return CarParts.is_done(t)):
			await get_tree().process_frame
		CarParts.busy()                          # lets the finished tasks go
		if not is_visible_in_tree() or _shown != i:
			return false
	if _loading:
		_set_loading(false)
	_preview(i)
	_prepare_beside(i)
	return true


## The cars left and right of car i get ready too, one after the other, while it is looked at: most often one of them
## comes next. Not more: every car ready holds its textures in the graphics card's memory.
func _prepare_beside(i: int) -> void:
	var cars := _class_cars(_class)
	var k := cars.find(i)
	if k < 0 or cars.size() < 2:
		return
	for j: int in [cars[(k + 1) % cars.size()], cars[k - 1]]:
		await get_tree().create_timer(0.4).timeout        # the car on the stage first
		if not is_visible_in_tree() or _stage != i:
			return
		var spec := load(GameSettings.CARS[j]) as CarSpec
		if CarParts.prepared(spec):
			continue
		var task := CarParts.prepare_now(spec)
		while not CarParts.is_done(task):
			await get_tree().process_frame
		CarParts.busy()


func _set_loading(on: bool) -> void:
	_loading = on
	_mark_count()


## The car of the player choosing, and their colour of car i.
func _car_now() -> int:
	if career:
		return Championship.car
	return GameSettings.car2 if player == 1 else GameSettings.car


func _paint_of(i: int) -> int:
	return _paints_now()[i]


func _paints_now() -> Array[int]:
	if player == 1 and GameSettings.paints2.size() != GameSettings.paints.size():
		GameSettings.paints2.assign(GameSettings.paints)
	return GameSettings.paints2 if player == 1 else GameSettings.paints


## A car in the colour you chose for it (`paint` -1: player one's).
static func picture_of(i: int, paint := -1) -> Texture2D:
	for path: String in [picture_path(i, GameSettings.paints[i] if paint < 0 else paint), picture_path(i)]:
		if ResourceLoader.exists(path):
			return load(path)
	return null


## The picture on a car's card, made by tools/make_pictures.gd.
static func picture_path(i: int, paint := -1) -> String:
	var car := GameSettings.CARS[i].get_file().get_basename()
	return "res://ui/cars/%s%s.webp" % [car, "" if paint < 0 else "_%d" % paint]


func _choose_paint(i: int) -> void:
	if not Championship.owns(_shown) or (_stage != _shown and not await _bring(_shown)):
		return
	_take(_shown)
	_paints_now()[_shown] = i
	GameSettings.save_all()
	paint_previewed.emit(i)
	chosen.emit()


func _choose_car(i: int) -> void:
	_mark_car(i)
	if not await _bring(i) or not Championship.owns(i):          # a locked one can be looked at
		return
	_take(i)
	GameSettings.save_all()
	chosen.emit()


func _take(i: int) -> void:
	if career:
		Championship.car = i
		Championship.save()
	elif player == 1:
		GameSettings.car2 = i
	else:
		GameSettings.car = i


## How a car that is still locked is won.
static func _lock_text(i: int) -> String:
	if Championship.owns(i):
		return ""
	return "LOCKED: WIN IT IN THE %s CHAMPIONSHIP" % Championship.SEASONS[Championship.class_of(i)].name


## Puts car i on the stage in the chooser's colour.
func _preview(i: int) -> void:
	_stage = i
	car_previewed.emit(i)
	if player == 1:
		paint_previewed.emit(_paint_of(i))


## Waits a moment, so running along the names does not load every car on the way.
func _preview_car(i: int) -> void:
	await get_tree().create_timer(0.18).timeout
	if is_visible_in_tree() and i != _stage and _cards[i].has_focus():
		_mark_car(i)
		_bring(i)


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
	for n in _cards.size():
		var c := _cards[n]
		c.marked = n == i
		c.locked = not Championship.owns(n)
		c.picture = picture_of(n, _paint_of(n))
		c.focus_neighbor_top = c.get_path_to(_paints.get_child(_paint_of(i)))
	for p in _paints.get_children():
		(p as Control).focus_neighbor_bottom = p.get_path_to(_cards[i])
	_facts.show_car(spec)
	_mark_count()
	_paint_name.queue_redraw()


## "SPORTS   3 / 9", and LOADING while the model is on its way.
func _mark_count() -> void:
	var cars := _class_cars(_class)
	var k := cars.find(_shown)
	_facts.locked = _lock_text(_shown)
	_facts.count = "%s   %s / %d%s" % [Championship.season().name if career else CLASSES[_class][0], str(k + 1) if k >= 0 else "-", cars.size(),
			"      LOADING" if _loading else ""]
	_facts.queue_redraw()


## The paint with the focus, or the one the car has.
func _draw_paint_name() -> void:
	var spec := load(GameSettings.CARS[_shown]) as CarSpec
	var colours := GameSettings.colours(spec)
	var n: int = _paint_of(_shown)
	for k in _paints.get_child_count():
		if (_paints.get_child(k) as Control).has_focus():
			n = k
	if n < colours.size():
		UiStyle.text(_paint_name, UiStyle.label_font(), Vector2(0, 8), "PAINT      %s" % (colours[n][0] as String).to_upper(), 8, UiStyle.dim(0.75))
