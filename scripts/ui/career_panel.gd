class_name CareerPanel
extends Control
## The career: a card for every championship along the bottom, and above them what the one in focus is about, how it
## stands and the cars it wins.

signal chosen(index: int)           ## index into Championship.SEASONS; it is open

var _cards: HBoxContainer
var _about := Control.new()
var _wall := CarWall.new()
var _shown := 0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_about.position = Vector2(MenuCard.MARGIN, 150.0)
	_about.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_about.draw.connect(_draw_about)
	add_child(_about)
	_wall.position = Vector2(460.0, 150.0)
	add_child(_wall)
	_cards = MenuCard.row(self, 96.0)
	for n in Championship.SEASONS.size():
		var c := MenuCard.new(Championship.SEASONS[n].name, Vector2(120, 96))
		c.focus_entered.connect(_show.bind(n))
		c.pressed.connect(func() -> void:
			if Championship.is_open(n):
				chosen.emit(n))
		_cards.add_child(c)


func open() -> void:
	for n in _cards.get_child_count():
		var c := _cards.get_child(n) as MenuCard
		var cars := Championship.cars_of(n)
		c.picture = GaragePanel.picture_of(GameSettings.car if n == Championship.OPEN else cars.filter(Championship.owns).back())
		c.locked = not Championship.is_open(n)
		c.focus_neighbor_left = c.get_path_to(_cards.get_child(n - 1))
		c.focus_neighbor_right = c.get_path_to(_cards.get_child((n + 1) % _cards.get_child_count()))
	(_cards.get_child(Championship.which) as Control).grab_focus()
	_show(Championship.which)


func _show(n: int) -> void:
	_shown = n
	var cars: Array[int] = Championship.cars_of(n)
	_wall.visible = n != Championship.OPEN
	if _wall.visible:
		_wall.show_cars("CARS   %d / %d" % [Championship.owned_of(n), cars.size()], cars)
	_about.queue_redraw()


func _draw_about() -> void:
	var s: Dictionary = Championship.SEASONS[_shown]
	UiStyle.text(_about, UiStyle.font(600, false, 1), Vector2(0, 24), s.name, 30, UiStyle.WHITE)
	UiStyle.text(_about, UiStyle.font(400), Vector2(0, 48), s.about, 13, UiStyle.dim(0.85))
	var y := 84.0
	for line: Array in _lines(s):
		UiStyle.text(_about, UiStyle.label_font(), Vector2(0, y), line[0], 8, UiStyle.dim(0.65))
		UiStyle.text(_about, UiStyle.font(500), Vector2(0, y + 18.0), line[1], 15, line[2])
		y += 44.0


func _lines(s: Dictionary) -> Array:
	var out := []
	if not Championship.is_open(_shown):
		out.append(["LOCKED", "Finish %s in the top three" % (Championship.SEASONS[s.after].name as String).capitalize(), UiStyle.YELLOW])
	elif Championship.is_running(_shown):
		out.append(["UNDER WAY", "Race %d of %d is next" % [Championship.round_of(_shown) + 1, s.rounds.size()], UiStyle.YELLOW])
	else:
		out.append(["RACES", str(s.rounds.size()), UiStyle.WHITE])
	var best := int(Championship.trophies.get(s.id, 0))
	out.append(["BEST RESULT", "Champion" if best == 1 else MenuSystem.nth(best).to_lower() if best > 0 else "-",
			LapTargets.METALS[best - 1] if best > 0 and best <= 3 else UiStyle.WHITE])
	if _shown != Championship.OPEN:
		out.append(["PRIZES", "Podium: the next car.  Title: all of them", UiStyle.WHITE])
	return out
