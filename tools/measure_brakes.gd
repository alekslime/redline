extends SceneTree
## How hard each car really stops when the computer brakes fully, in the dry and in the rain, against what the
## computer plans with (brake_accel, or driver_brake when set; see racing_driver.gd). When a car stops shorter
## than the plan in either, it prints the driver_brake that fits, and with "write" puts it into the car's file
## (or takes driver_brake out when the car keeps up with brake_accel). Measured on Silverstone's longest
## straight, from 80 to 30 km/h, with the slope taken out.
##   godot --headless --fixed-fps 60 --path . -s tools/measure_brakes.gd [-- cars=0,2,4] [-- write]
## Use a user folder of its own (APPDATA, XDG_DATA_HOME). Then check the computer still keeps to the road
## (off_road.gd) and measure the laps again (measure_laps.gd).

const LOOKS := {"dry": 0, "wet": 4}
const FROM := 80.0 / 3.6          ## m/s where the measured stop starts
const TO := 30.0 / 3.6
const ENTRY := 92.0 / 3.6         ## the speed the car is put on the straight with
const MARGIN := 0.97              ## the plan stays this far below what the car really does


## Steers like the computer, but its pedals are the tool's.
class Braker extends RacingDriver:
	var braking := false

	func drive(delta: float) -> void:
		super.drive(delta)
		throttle = 0.0 if braking else 0.35
		brake = 1.0 if braking else 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var write := "write" in args
	var which: Array[int] = []
	for a in args:
		if a.begins_with("cars="):
			for s in a.trim_prefix("cars=").split(","):
				which.append(int(s))
	if which.is_empty():
		for i in GameSettings.CARS.size():
			which.append(i)
	GameSettings.load_all()
	GameSettings.track = 0
	GameSettings.race_length = 0
	GameSettings.rivals = 0
	GameSettings.save_all()
	change_scene_to_file("res://game.tscn")
	while current_scene == null or current_scene.get("net") == null or current_scene.net.car == null:
		await process_frame
	var g := current_scene
	var start := _longest_straight(g.circuit)
	print("BRAKES measured from point %d of the line" % start)
	for i in which:
		if not GameSettings.installed(i):
			continue
		var spec: CarSpec = load(GameSettings.CARS[i])
		var real := {}
		var grip := {}
		for road: String in LOOKS:
			GameSettings.car = i
			g._show_car(i)
			g._show_look(LOOKS[road])
			g.menu.start_game()
			g._to_grid()
			g.race.start(0)
			for s in 30:
				await physics_frame
			real[road] = await _stop(g, start)
			grip[road] = Circuit.grip_on(Circuit.FEEL["asph"], g.car.wetness, g.car.snow) \
					* lerpf(1.0, RacingDriver.WET_BRAKING, g.car.wetness)
		# What the plan may use: below what the car does in both, with a margin
		var fits: float = minf(real.dry / grip.dry, real.wet / grip.wet) * MARGIN
		var wanted := floorf(fits * 10.0) / 10.0 if fits < spec.brake_accel else 0.0    # down, never past the margin
		print("  %-24s brake_accel %.1f  driver_brake %.1f  real %.2f dry, %.2f wet (m/s²)  ->  %s" % [
				spec.resource_path.get_file().get_basename(), spec.brake_accel, spec.driver_brake, real.dry, real.wet,
				"driver_brake %.1f" % wanted if wanted > 0.0 else "brake_accel is fine"])
		if write and not is_equal_approx(wanted, spec.driver_brake):
			_write(spec.resource_path, wanted)
	print("BRAKES DONE")
	quit()


## The first point of the longest run of the racing line that hardly bends.
func _longest_straight(c: Circuit) -> int:
	var n := c.line_points().size()
	var best := 0
	var best_len := 0
	var run := 0
	for k in 2 * n:
		var i := k % n
		if absf(c.bend(i)) < 0.002:
			run += 1
			if run > best_len:
				best_len = run
				best = posmod(i - run + 1, n)
		else:
			run = 0
	return best


## Puts the car on the straight at ENTRY, lets it settle, brakes fully and returns the deceleration from FROM to TO
## in m/s², without the part gravity added or took away on a slope.
func _stop(g: Node, start: int) -> float:
	var c: Car = g.car
	var circuit: Circuit = g.circuit
	var line := circuit.line_points()
	var dir := circuit.direction(start)
	c.reset_state()
	circuit._stand(c, Transform3D(Basis.looking_at(dir), line[start] + Vector3.UP * 0.4))
	c.reset_physics_interpolation()
	c.held = false
	var d := Braker.new(c, circuit)
	d.nerve = 0.0
	c.driver = d
	c.linear_velocity = dir * ENTRY
	for s in 60:                        # a second to settle on its springs, at speed
		await physics_frame
		if c.linear_velocity.length() < FROM + 1.0:
			c.linear_velocity = c.linear_velocity.normalized() * ENTRY
	d.braking = true
	var t0 := -1.0
	var y0 := 0.0
	var p0 := Vector3.ZERO
	var t := 0.0
	while true:
		await physics_frame
		t += 1.0 / 60.0
		var v := c.linear_velocity.length()
		if t0 < 0.0 and v <= FROM:
			t0 = t
			y0 = c.global_position.y
			p0 = c.global_position
		if v <= TO or t > 20.0:
			break
	c.driver = null
	if t0 < 0.0:
		return 0.0
	var a := (FROM - TO) / maxf(t - t0, 0.01)
	var run := maxf(Vector2(c.global_position.x - p0.x, c.global_position.z - p0.z).length(), 1.0)
	return a - 9.8 * (c.global_position.y - y0) / run    # downhill, gravity made it stop more slowly: add that back


func _write(path: String, value: float) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	var text := f.get_as_text()
	f.close()
	var lines := text.split("\n")
	var out: PackedStringArray = []
	var done := false
	for line in lines:
		if line.begins_with("driver_brake = "):
			if value > 0.0:
				out.append("driver_brake = %s" % value)
			done = true
			continue
		out.append(line)
		if line.begins_with("brake_accel = ") and value > 0.0 and not "driver_brake = " in text:
			out.append("driver_brake = %s" % value)
			done = true
	if not done and value > 0.0:
		# No brake_accel line: the car uses the default. [resource] is the last section, so the end is in it
		while out.size() > 0 and out[out.size() - 1].strip_edges() == "":
			out.remove_at(out.size() - 1)
		out.append("driver_brake = %s" % value)
		out.append("")
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()
