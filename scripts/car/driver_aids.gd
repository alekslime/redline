class_name DriverAids
extends Control
## TC / ABS / ESP as three small words above the map. Set `car` (game.gd does).
## Dim = off, white = on, yellow = stepping in right now. Keys 1, 2, 3 switch them.
## Drawing numbers are pixels of the 1672x941 design, scaled like the other HUD parts.

@export var car: Car
@export var scale_factor := 648.0 / 941.0

const BOX := Vector2(52.0, 20.0)
const GAP := 6.0

var _font: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	var m := Vector2(46.0, 50.0 + 160.0 + 18.0) * scale_factor    # sits just above the minimap
	offset_left = m.x
	offset_right = m.x + (BOX.x * 3.0 + GAP * 2.0) * scale_factor
	offset_bottom = -m.y
	offset_top = -m.y - BOX.y * scale_factor
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = UiStyle.label_font()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if car == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_factor)
	var items := [["TC", car.tc_on, car.tc_active], ["ABS", car.abs_on, car.abs_active], ["ESP", car.esp_on, car.esp_active]]
	for i in 3:
		var on: bool = items[i][1]
		var colour := UiStyle.YELLOW if items[i][2] else UiStyle.WHITE if on else UiStyle.dim(0.35)
		UiStyle.text(self, _font, Vector2(i * (BOX.x + GAP), 16), items[i][0], 13, colour)
