class_name CarFacts
extends Control
## The name of the car in the showroom, and bars that compare it with the others. The numbers are the ones the
## car really drives with (cars/*.tres).

const W := 380.0
const ROW := 27.0

var _spec: CarSpec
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
	custom_minimum_size = Vector2(W, 250.0)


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
	# A red edge and no box: the stage behind is dark enough to read on
	draw_rect(Rect2(0.0, 2.0, 4.0, 62.0), UiStyle.RED_LIT)
	var big := UiStyle.font(800, true)
	var title := _spec.label.to_upper()
	var size_px := 42
	while size_px > 24 and big.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > W + 60.0:
		size_px -= 1
	draw_string(big, Vector2(18, 34), title, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px)
	var drive := "four-wheel drive" if _spec.four_wheel_drive else "front-wheel drive" if _spec.front_wheel_drive else "rear-wheel drive"
	draw_string(UiStyle.font(500), Vector2(19, 62), "%s      %d kg      %s" % ["Heavy vehicle" if _spec.race_class == "heavy" else _spec.race_class.capitalize() + " car",
			roundi(_spec.car_mass), drive], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiStyle.dim(0.65))
	var y := 82.0
	for key: String in _bars:
		draw_string(UiStyle.font(600, true), Vector2(1, y + 15), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiStyle.dim(0.8))
		var line := Rect2(100.0, y + 6.0, W - 100.0, 6.0)
		draw_rect(line, UiStyle.dim(0.14))
		draw_rect(Rect2(line.position, Vector2(line.size.x * _shown.get(key, 0.0), line.size.y)), UiStyle.RED_LIT)
		y += ROW
