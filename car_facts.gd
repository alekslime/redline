class_name CarFacts
extends Control
## The name of the car in the showroom, and bars that compare it with the others. The numbers are the ones the
## car really drives with (cars/*.tres).

const W := 300.0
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
	custom_minimum_size = Vector2(W, 190.0)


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
	draw_rect(Rect2(-18.0, -8.0, W + 36.0, 190.0), UiStyle.slab(0.62))
	draw_string(UiStyle.font(800, true), Vector2(0, 26), _spec.label.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
	var drive := "four-wheel drive" if _spec.four_wheel_drive else "front-wheel drive" if _spec.front_wheel_drive else "rear-wheel drive"
	draw_string(UiStyle.font(500), Vector2(1, 50), "%s car      %d kg      %s" % [_spec.race_class.capitalize(),
			roundi(_spec.car_mass), drive], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiStyle.dim(0.65))
	var y := 70.0
	for key: String in _bars:
		draw_string(UiStyle.font(600, true), Vector2(1, y + 13), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UiStyle.dim(0.75))
		var line := Rect2(86.0, y + 5.0, W - 86.0, 6.0)
		draw_rect(line, UiStyle.dim(0.14))
		draw_rect(Rect2(line.position, Vector2(line.size.x * _shown.get(key, 0.0), line.size.y)), UiStyle.RED_LIT)
		y += ROW
