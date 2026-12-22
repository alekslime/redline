class_name StandingsPanel
extends Control
## Your place and the order of the race, top left. Only there when you race against opponents.
## Set `rivals` (test_track.gd does). Drawing numbers are pixels of the 1672x941 design.

@export var rivals: Rivals
@export var player := 0                  ## whose place it shows (split screen has one panel per player)
@export var scale_factor := 648.0 / 941.0
@export var rows := 0                    ## how many cars are listed, those around you; 0 = all
@export var refresh := 0.4               ## seconds between new gaps, or the digits only flicker

const W := 290.0
const ROW := 29.0

var _gaps: Array[String] = []
var _timer := 0.0
var _shown: Array = []                   # the order that is drawn now; empty = draw it again
var _place := 0
var _flash := 0.0                        # right after you win or lose a place
var _med: Font
var _bold: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	offset_left = 40.0 * scale_factor
	offset_top = 36.0 * scale_factor
	_med = UiStyle.font(500, true)
	_bold = UiStyle.font(700, true)


func _process(delta: float) -> void:
	visible = rivals.active()
	if not visible:
		_place = 0
		return
	_timer -= delta
	_flash = maxf(_flash - delta * 1.2, 0.0)
	var now := rivals.place(player)
	if now != _place:
		_flash = 1.0 if _place > 0 else 0.0
		_place = now
		_timer = 0.0
	if _timer <= 0.0 or _gaps.size() != rivals.order.size():
		_timer = refresh
		_gaps.clear()
		for i in rivals.order.size():
			_gaps.append("" if i == 0 else "+%.1f" % rivals.seconds_between(rivals.order[0], rivals.order[i]))
		_shown = []
	if _flash > 0.0 or rivals.order != _shown:
		_shown = [] if _flash > 0.0 else rivals.order.duplicate()      # once more when the flash is over
		queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_factor)
	draw_colored_polygon(UiStyle.slanted(Rect2(0, 0, W, 72)), UiStyle.slab(0.68).lerp(UiStyle.RED, _flash))
	draw_colored_polygon(UiStyle.slanted(Rect2(0, 0, 22, 72)), UiStyle.RED)
	draw_string(_bold, Vector2(42, 57), str(_place), HORIZONTAL_ALIGNMENT_LEFT, -1, 58)
	var wide := _bold.get_string_size(str(_place), HORIZONTAL_ALIGNMENT_LEFT, -1, 58).x
	draw_string(_med, Vector2(52 + wide, 57), "/ %d" % rivals.order.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UiStyle.dim(0.7))
	var y := 78.0
	var n := rivals.order.size()
	var count := mini(rows, n) if rows > 0 else n
	var from := clampi(_place - 1 - count / 2, 0, n - count)
	for i in range(from, from + count):
		var r := rivals.order[i]
		draw_colored_polygon(UiStyle.slanted(Rect2(0, y, W, ROW - 2.0)), UiStyle.RED if r.player == player else UiStyle.slab(0.55))
		draw_string(_med, Vector2(16, y + 20), str(i + 1), HORIZONTAL_ALIGNMENT_RIGHT, 24, 18, UiStyle.dim(0.75))
		draw_string(_med, Vector2(56, y + 20), r.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
		draw_string(_med, Vector2(170, y + 20), _gaps[i] if i < _gaps.size() else "", HORIZONTAL_ALIGNMENT_RIGHT, W - 188.0, 18, UiStyle.dim(0.85))
		y += ROW
