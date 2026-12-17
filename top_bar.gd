class_name TopBar
extends Control
## Readout strip along the top left. Set `car` and `squeal` (test_track.gd does).
## Drawing numbers are pixels of the 1672x941 design, scaled to fit the game window.

@export var car: Car
@export var squeal: TireSqueal
@export var scale_factor := 648.0 / 941.0
@export var use_mph := false

var _plain: Font
var _italic: Font


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plain = _font("res://fonts/Saira.ttf", 400)
	_italic = _font("res://fonts/Saira-Italic.ttf", 600)


func _font(path: String, weight: int) -> Font:
	var f := FontVariation.new()
	f.base_font = load(path)
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return f


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if car == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * scale_factor)
	draw_string(_italic, Vector2(36, 57), ("%d mph" % roundi(car.speed_kmh() * 0.621371)) if use_mph else ("%d km/h" % roundi(car.speed_kmh())), HORIZONTAL_ALIGNMENT_LEFT, -1, 31)

	# [centre x, text]
	var cells := [
		[258, "gear %s" % car.gear_label()],
		[415, "%d rpm" % roundi(car.rpm)],
		[573, "MANUAL" if car.manual else "AUTO"],
		[722, "wheels %d/4" % car.contacts],
		[906, "%.2f g side" % (squeal.cornering_g if squeal else 0.0)],
	]
	for cell in cells:
		draw_string(_plain, Vector2(cell[0] - 100, 56), cell[1], HORIZONTAL_ALIGNMENT_CENTER, 200, 26)
	for x in [190, 329, 507, 637, 814]:
		draw_line(Vector2(x, 22), Vector2(x, 71), Color(1, 1, 1, 0.3), 1.5, true)
