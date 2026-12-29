class_name CarFacts
extends Control
## The name of the car in the showroom, and bars that compare it with the others. The numbers are the ones the
## car really drives with (cars/*.tres).

const W := 300.0
const ROW := 14.0

var _spec: CarSpec
var count := ""             ## "7 / 21", over the name
var locked := ""            ## how it is won, when it is not yours yet; over the name too
var dark := false           ## dark letters, for a light background
var _bars := {}              # name -> 0..1
var _shown := {}             # what is drawn now, on its way there
static var _ranges := {}     # name -> [worst, best] of all cars


func show_car(spec: CarSpec) -> void:
	_spec = spec
	if _ranges.is_empty():
		for path in GameSettings.CARS:
			var n := _numbers(load(path))
			for key: String in n:
				var r: Array = _ranges.get(key, [n[key], n[key]])
				_ranges[key] = [minf(r[0], n[key]), maxf(r[1], n[key])]
	var mine := _numbers(spec)
	for key: String in mine:
		# The slowest car still gets a short bar
		_bars[key] = 0.18 + 0.82 * inverse_lerp(_ranges[key][0], _ranges[key][1], mine[key])
	custom_minimum_size = Vector2(W, 150.0)


static func _numbers(s: CarSpec) -> Dictionary:
	return {"PACE": -s.lap_seconds, "POWER": horsepower(s) / s.car_mass, "CORNERS": s.corner_accel, "BRAKES": s.brake_accel}


static func horsepower(s: CarSpec) -> float:
	var best := 0.0
	for i in s.torque_rpm.size():
		best = maxf(best, s.peak_torque * s.torque_share[i] * s.torque_rpm[i] / 7024.0)
	return best


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	for key: String in _bars:
		_shown[key] = lerpf(_shown.get(key, 0.0), _bars[key], 1.0 - exp(-9.0 * delta))
	queue_redraw()


func _draw() -> void:
	if _spec == null:
		return
	var ink := UiStyle.INK if dark else UiStyle.WHITE
	var label := UiStyle.label_font()
	UiStyle.text(self, label, Vector2(0, 8), "CAR SELECTION      %s" % count, 8, Color(ink, 0.65))
	if locked != "":
		var x := UiStyle.text_width(label, "CAR SELECTION      %s" % count, 8) + 24.0
		UiStyle.text(self, label, Vector2(x, 8), locked, 8, UiStyle.YELLOW)
	var big := UiStyle.font(600, false, 1)
	var title := _spec.label.to_upper()
	var size_px := 40
	while size_px > 22 and UiStyle.text_width(big, title, size_px) > W + 260.0:
		size_px -= 1
	UiStyle.text(self, big, Vector2(0, 44), title, size_px, ink)
	var drive := "four-wheel drive" if _spec.four_wheel_drive else "front-wheel drive" if _spec.front_wheel_drive else "rear-wheel drive"
	var kind := "Heavy vehicle" if _spec.race_class == "heavy" else _spec.race_class.capitalize() + " car"
	UiStyle.text(self, label, Vector2(0, 60), ("%s   ·   %d kg   ·   %s" % [kind, roundi(_spec.car_mass), drive]).to_upper(), 8, Color(ink, 0.75))
	var y := 82.0
	for key: String in _bars:
		UiStyle.text(self, label, Vector2(0, y + 4.0), key, 7, Color(ink, 0.65))
		var line := Rect2(66.0, y, 190.0, 1.5)
		draw_rect(line, Color(ink, 0.15))
		draw_rect(Rect2(line.position, Vector2(line.size.x * _shown.get(key, 0.0), line.size.y)), ink)
		y += ROW
