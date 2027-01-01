extends SceneTree
## Ten computer drivers race, yours too, and it counts passes (clean: nobody had just gone off or crashed), hits between cars and time in a slipstream. Run it
## with and without, on a circuit with long straights (3 = Monza), in the same car (0) or a class (1):
##   godot --headless --fixed-fps 60 --path . -s tools/measure_slipstream.gd -- track=3 opponents=0 seconds=200 strength=0.6 seed=1
## duel=1: instead, for a few cars, two of the same kind on the longest straight, one gap=30 m behind the other: how far
## ahead (+) or behind (-) the second one is where they brake, with and without.
## Use a user folder of its own (APPDATA, XDG_DATA_HOME), as it writes settings.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AudioServer.lock()          # no mixing: run faster than real time, Godot 4.8's mixer now and then crashes
	var o := {"track": 3, "opponents": 0, "seconds": 200, "strength": Slipstream.strength, "seed": 1, "car": 0, "level": 3, "duel": 0, "gap": 30}
	for a in OS.get_cmdline_user_args():
		var pair := a.split("=")
		if pair.size() == 2:
			o[pair[0]] = float(pair[1]) if pair[0] == "strength" else int(pair[1])
	GameSettings.load_all()
	GameSettings.track = o.track
	GameSettings.car = o.car
	GameSettings.opponents = o.opponents
	GameSettings.level = o.level
	GameSettings.rivals = 3
	GameSettings.race_length = 4
	GameSettings.qualifying = false
	GameSettings.save_all()
	change_scene_to_file("res://game.tscn")
	while current_scene == null or current_scene.get("net") == null or current_scene.net.car == null:
		await process_frame
	var g := current_scene
	Slipstream.strength = o.strength
	if o.duel:
		await _duels(g, o)
		AudioServer.unlock()
		quit()
		return
	seed(o.seed)
	g.menu.start_game()                      # lines everybody up and starts the race
	while g.race.state != Race.State.LIGHTS or not g.rivals.active():
		await process_frame
	var me: Racer = g.rivals.you
	var driver := RacingDriver.new(g.car, g.circuit)       # not me.driver: rivals.gd would take the car for an opponent's
	driver.me = me
	driver.field = g.rivals.field
	driver.skill = 0.97
	driver.reset(me.beside)
	g.car.driver = driver
	# Hits: at the start (first 12 s), then into the back of a car, side by side, or with no car near (a wall, a kerb)
	var count := {"hits": 0, "hard": 0, "start": 0, "rear": 0, "side": 0, "alone": 0}
	for r: Racer in g.rivals.field:
		r.car.hit.connect(func(strength: float, _towards: Vector3) -> void:
			count.hits += 1
			if strength > 6.0:
				count.hard += 1
			if g.rivals.clock < 12.0:
				count.start += 1
				return
			var kind := "alone"
			for other: Racer in g.rivals.field:
				var off: Vector3 = r.car.to_local(other.car.global_position)
				if other != r and off.length() < 7.5:
					kind = "side" if absf(off.z) < 3.6 else "rear"
			count[kind] += 1)
	var passes := 0
	var clean := 0                   # of those, without trouble: neither car stuck, sliding off or hit hard shortly before
	var trouble := PackedFloat32Array()      # when each car last had some
	trouble.resize(g.rivals.field.size())
	trouble.fill(-99.0)
	var fast := 0
	var towed := 0.0
	var fastest := 0.0
	var stuck := 0.0
	var behind := {}                 # pair -> who led, once 6 m clear: side by side for a moment is no pass
	var said := 0
	while g.rivals.clock < o.seconds:
		await physics_frame
		if g.rivals.clock > said + 10:
			said += 10
			print("  at %d s, %d s after the start of Godot" % [said, Time.get_ticks_msec() / 1000])
		var f: Array[Racer] = g.rivals.field
		for i in f.size():
			if f[i].car.driver == null:
				continue
			if f[i].car.driver.lost > 0.3 or f[i].car.shaken > 0.4 or f[i].car.road_share < 0.3:
				trouble[i] = g.rivals.clock
			towed += f[i].car.tow / 60.0 / f.size()
			fastest = maxf(fastest, f[i].speed)
			stuck += 1.0 / 60.0 if f[i].car.driver.lost > 1.0 else 0.0
			for k in range(i + 1, f.size()):
				var d := f[i].metres - f[k].metres
				if absf(d) > 6.0:
					var pair := i * 100 + k
					if behind.has(pair) and behind[pair] != (d > 0.0) and g.rivals.clock > 15.0:
						passes += 1
						clean += 1 if g.rivals.clock - maxf(trouble[i], trouble[k]) > 6.0 else 0
						fast += 1 if minf(f[i].speed, f[k].speed) > 35.0 else 0
					behind[pair] = d > 0.0
	var order: Array[Racer] = g.rivals.order
	for r: Racer in g.rivals.field:
		if r.driver:
			count.guards = count.get("guards", 0) + r.driver.guards
			count.slips = count.get("slips", 0) + r.driver.slips
	print("HITS seed=%d %s" % [o.seed, count])
	print("SLIPSTREAM track=%d opponents=%d seed=%d strength=%.2f: %d passes (%d at speed, %d clean), %d hits, %d hard, %.0f s stuck, %.1f s in the tow per car, top %.0f km/h, leader %.0f m, first to last %.0f m" % [
			o.track, o.opponents, o.seed, o.strength, passes, fast, clean, count.hits, count.hard, stuck, towed, fastest * 3.6, order[0].metres, order[0].metres - order[-1].metres])
	AudioServer.unlock()
	quit()


func _duels(g: Node, o: Dictionary) -> void:
	var line: PackedVector3Array = g.circuit.line_points()
	var n := line.size()
	var from := 0
	var longest := 0
	for i in n:
		var k := 0
		while k < n and absf(g.circuit.bend(i + k if i + k < n else i + k - n)) < 0.0015:
			k += 1
		if k > longest:
			longest = k
			from = i
	print("DUEL straight of %d m" % (longest * Circuit.LINE_STEP))
	for i: int in [0, 8, 4, 11, 18]:
		var said := ""
		for strength: float in [0.0, o.strength]:
			Slipstream.strength = strength
			GameSettings.car = i
			g._show_car(i)
			g.rivals._made_for = []                  # a new one each time
			await g.rivals.line_up(1, 3)
			for f in 10:
				await physics_frame          # the cars have only just been added
			g.menu._close()
			paused = false
			var cars: Array[Car] = [g.rivals.field[0].car, g.car]
			var chaser: Racer = g.rivals.field[0]
			var front: Racer = g.rivals.you
			g.rivals.ready_to_start()
			g.rivals.let_go()
			g.rivals.clock = 5.0
			var speed := 0.62 * _top(cars[0])
			var at: Array[int] = []
			for k in 2:
				at.append(posmod(from + 4 + k * int(o.gap / Circuit.LINE_STEP), n))
				cars[k].reset_state()
				g.circuit.place_car(cars[k], at[k])
				cars[k].held = false
			for f in 20:                         # until both roll straight and calmly
				for k in 2:
					cars[k].linear_velocity = g.circuit.direction(at[k]) * speed + Vector3.UP * minf(cars[k].linear_velocity.y, 0.0)
					cars[k].angular_velocity = Vector3.ZERO
				await physics_frame
			for r in [chaser, front]:
				r.index = g.circuit.nearest_index(r.car.global_position)
				g.rivals._measure(r)
			var d := RacingDriver.new(g.car, g.circuit)
			d.me = front
			d.field = g.rivals.field
			g.car.driver = d
			for r: RacingDriver in [d, chaser.driver]:
				r.skill = 0.97
				r.nerve = 0.0
				r.reset(0.0)
				r._next_rush = 999.0
			var steps := 0
			var hits := [0]
			var on_hit := func(_s: float, _t: Vector3) -> void: hits[0] += 1
			g.car.hit.connect(on_hit)
			var most := 0.0
			while steps < 60 * 40 and front.index != posmod(from + longest - 30, n):
				await physics_frame
				steps += 1
				most = maxf(most, chaser.speed - front.speed)
			g.car.hit.disconnect(on_hit)
			said += "   %.2f: %+.0f m after %.0f s, %+.0f km/h at most, %d hits" % [strength, d.gap_to(chaser), steps / 60.0, most * 3.6, hits[0]]
			g.car.driver = null
		print("DUEL %s, %.0f km/h%s" % [g.car.spec.label, g.car.linear_velocity.length() * 3.6, said])


## About the top speed: where the drag eats all the power.
func _top(c: Car) -> float:
	return pow(CarFacts.horsepower(c.spec) * 735.0 * 0.85 / c.drag, 1.0 / 3.0)
