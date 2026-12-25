class_name StandingsPanel
extends Control
## Your place, top left, large, and the gaps to the cars just ahead and just behind with their names.
## Only there when you race against opponents. Set `rivals` (game.gd does). Drawing numbers are pixels of the
## 1672x941 design.

@export var rivals: Rivals
@export var player := 0                  ## whose place it shows (split screen has one panel per player)
@export var scale_factor := 648.0 / 941.0
@export var rows := 0                    ## kept for older callers; the panel always shows the car ahead and behind
@export var refresh := 0.4               ## seconds between new gaps, or the digits only flicker

var _ahead := ""                         # "+0.84"
var _behind := ""
var _ahead_name := ""
var _behind_name := ""
var _timer := 0.0
var _place := 0
var _flash := 0.0                        # right after you win or lose a place
var _big: Font
var _med: Font
var _label: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	offset_left = 40.0 * scale_factor
	offset_top = 30.0 * scale_factor
	_big = UiStyle.font(600)
	_med = UiStyle.font(400)
	_label = UiStyle.label_font()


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
	if _timer <= 0.0 and _place >= 1 and _place <= rivals.order.size():
		_timer = refresh
		var i := _place - 1
		var me := rivals.order[i]
		_ahead = ""
		_behind = ""
		if i > 0:
			_ahead = "+%.2f" % rivals.seconds_between(rivals.order[i - 1], me)
			_ahead_name = rivals.order[i - 1].name.to_upper()
		if i < rivals.order.size() - 1:
			_behind = "-%.2f" % rivals.seconds_between(me, rivals.order[i + 1])
			_behind_name = rivals.order[i + 1].name.to_upper()
	queue_redraw()


func _draw() -> void:
	if _place == 0:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_factor)
	var place := str(_place)
	var colour := UiStyle.WHITE.lerp(UiStyle.YELLOW, _flash)
	UiStyle.text(self, _big, Vector2(0, 74), place, 82, colour)
	var w := UiStyle.text_width(_big, place, 82)
	UiStyle.text(self, _med, Vector2(w + 4, 30), "/%d" % rivals.order.size(), 28, UiStyle.dim(0.8))
	var x := w + 70.0
	var rows_drawn := [[_ahead, _ahead_name, -1.0], [_behind, _behind_name, 1.0]]
	var y := 30.0
	for r: Array in rows_drawn:
		if r[0] != "":
			var tip := Vector2(x + 5.0, y - 8.0 + 5.0 * r[2])          # up for the car ahead, down for the one behind
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-5.0, -8.0 * r[2]), tip + Vector2(5.0, -8.0 * r[2])]), UiStyle.dim(0.7))
			UiStyle.text(self, _med, Vector2(x + 22, y), r[0], 23)
			UiStyle.text(self, _label, Vector2(x + 30 + UiStyle.text_width(_med, r[0], 23), y - 1), r[1], 13, UiStyle.dim(0.75))
		y += 41.0
