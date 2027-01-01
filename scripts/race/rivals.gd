class_name Rivals
extends Node3D
## The computer opponents and the order of the race. They drive the same car as you in other colours, cars of
## your class, or any car (GameSettings.opponents).
## game.gd calls line_up() before a race and leave() after it.

signal joined(car: Car)                  ## a new car was built (crashes.gd listens to it)

@export var car: Car                     ## yours (player one's)
var players: Array[Car] = []             ## every car a person drives here: yours, and player two's in split screen
var cameras: Array[Camera3D] = []        ## the players' cameras (game.gd sets them)
@export var circuit: Circuit
@export var race: Race
var limits: TrackLimits                  ## penalties of the people driving, added at the finish (game.gd sets it)

@export_group("Levels (beginner, easy, normal, hard)")
@export var skills: Array[float] = [0.66, 0.8, 0.9, 0.99]
@export var pace_to_skill := 2.1         ## measured: 10 % less skill makes a lap 5 % longer
@export var spread := 0.03               ## how much slower the last opponent is than the first
@export var mix := 3.0                   ## any other race: the same, so that faster drivers start behind slower ones too
@export var form := 4.0                  ## championship: places a driver can be better or worse on the day
@export var nerves: Array[float] = [0.2, 0.45, 0.75, 0.9]     ## how often they risk something

@export_group("Sound")
@export var pop_min_rpm := 4500.0        ## opponents crackle on lift-off and upshifts above this
@export var pop_volume_db := -2.0

@export_group("Online contact")
@export var contact_spring := 90.0       ## 1/s²: how hard two online cars that overlap are pushed apart, per metre
@export var contact_damping := 5.0       ## 1/s: how quickly the speed towards each other is taken away while they touch

@export_group("Getting back on the road")
@export var lost_after := 7.0            ## seconds an opponent may be stuck before it is put back
@export var clear_road := 18.0           ## only where no other car is nearer than this

## Made-up drivers, front of the grid first
const NAMES := ["MORETTI", "LINDQVIST", "OKAFOR", "HALE", "NOVAK", "DUARTE", "TANAKA", "VOGEL", "REYES"]
## What each is like: how much more (or less) they risk than the level asks for, how often they defend their place,
## and how calm they stay with a car on their bumper
const STYLES := {"MORETTI": [0.2, 0.9, 0.6], "LINDQVIST": [-0.1, 0.6, 0.95], "OKAFOR": [0.05, 0.7, 0.8], "HALE": [-0.25, 0.3, 0.9],
		"NOVAK": [0.15, 0.8, 0.35], "DUARTE": [0.2, 0.5, 0.4], "TANAKA": [0.0, 0.6, 0.7], "VOGEL": [-0.15, 0.9, 0.5], "REYES": [0.1, 0.4, 0.3]}
const COLORS := [Color(0.6, 0.02, 0.04), Color(0.9, 0.9, 0.88), Color(0.04, 0.11, 0.32), Color(0.75, 0.42, 0.03), Color(0.02, 0.2, 0.11),
		Color(0.6, 0.61, 0.63), Color(0.03, 0.3, 0.42), Color(0.2, 0.2, 0.21), Color(0.32, 0.03, 0.12)]

var field: Array[Racer] = []             ## everyone, you included; empty when you drive alone
var order: Array[Racer] = []             ## the same, first place first
var you: Racer                           ## player one
var clock := 0.0                         ## since the lights went out

var _cars: Array[Car] = []               # kept between races, as building one takes a moment
var _made_for := []                      # your car, the choice of opponents and their number, when _cars were built
var _specs: Array[CarSpec] = []          # what they drive in a mixed race
var _models := {}                        # keeps the loaded models in memory
var _started := false                     # the lights went out
var _online := {}                         # peer id -> the car of another online player
var _wetness := 0.0
var _snow := 0.0
var _lamps := false
var _release := PackedFloat32Array()     # reaction time of every opponent
var _pops: Array[AudioStream] = []      # the same real cracks as your own car
var _near: Array[Node3D] = []            # smoke and dust, lent to the opponents closest to you


func active() -> bool:
	return not field.is_empty()


## Builds the opponents and puts them on the grid ahead of you. Takes a moment the first time.
## `you_at` is your place on the grid after qualifying (0 = pole); -1 puts you behind everybody.
func line_up(count: int, level: int, you_at := -1) -> void:
	leave()
	if players.is_empty():
		players = [car]
	var same := GameSettings.opponents == 0
	var wanted := [car.base_spec, GameSettings.opponents, 0 if same else count, GameSettings.field_cars.duplicate()]
	if _made_for != wanted:
		for c in _cars:
			c.free()
		_cars.clear()
		_made_for = wanted
		_specs = await _choose_cars(count)
	while _cars.size() < count:
		var spec := car.base_spec if same else _specs[_cars.size()]
		await _prepare(spec)
		var c := Car.new()
		c.light = true
		c.spec = spec
		var own := spec.own_paints          # front of the grid first, like COLORS
		var pick := (_cars.size() + 1) % maxi(own.size(), 1)
		c.paint_color = COLORS[_cars.size()] if own.is_empty() else own[pick][1]
		c.design = "" if own.is_empty() else GameSettings.design(spec, pick)
		_cars.append(c)
		add_child(c)                     # builds it
		c.set_meta(&"sound", _add_sound(c))
		joined.emit(c)
		remove_child(c)
		await get_tree().process_frame
	_release.resize(count)
	for i in count:
		var c := _cars[i]
		add_child(c)
		c.reset_state()
		circuit._stand(c, circuit.grid_slot(i if you_at < 0 or i < you_at else i + 1))
		c.reset_physics_interpolation()
		c.held = true
		c.wetness = _wetness
		c.snow = _snow
		c.set_headlights(_lamps)
		(c.get_meta(&"sound") as AudioStreamPlayer3D).play()
		var r := Racer.new()
		r.car = c
		r.name = NAMES[i]
		r.driver = c.driver if c.driver else RacingDriver.new(c, circuit)
		c.driver = r.driver
		# Everybody has good and bad days, or the first driver would win every race, and nobody had a reason to pass
		var luck := form if GameSettings.mode == GameSettings.Mode.CHAMPIONSHIP else mix
		var rank := clampf(i + randf_range(-luck, luck), 0.0, count - 1)
		r.driver.skill = minf((skills[level] - spread * rank / maxf(count - 1, 1)) * _hold_back(c.spec), 1.0)
		var style: Array = STYLES[NAMES[i]]
		r.driver.nerve = clampf(nerves[level] + style[0] + randf_range(-0.05, 0.05), 0.0, 1.0)
		r.driver.guard = style[1]
		r.driver.calm = style[2]
		r.driver.me = r
		r.driver.field = field
		_release[i] = randf_range(0.08, 0.35)
		field.append(r)
	for p in players.size():             # behind the opponents, player one first
		var r := Racer.new()
		r.car = players[p]
		r.player = p
		r.name = "YOU" if players.size() == 1 else "PLAYER %d" % (p + 1)
		field.append(r)
		circuit.clocks[p].start_slot = you_at if you_at >= 0 and p == 0 else count + p
	you = field[count]
	clock = 0.0
	_started = false


## Joins the pieces of this kind of car on another thread, so the frames go on meanwhile.
func _prepare(spec: CarSpec) -> void:
	var task := CarParts.prepare_now(spec, true)
	while not CarParts.is_done(task):
		await get_tree().process_frame


## Online cars don't collide: two computers never agree on who hit whom, and a car pulled to where another computer
## says it is would hit like a wall. Instead each computer pushes only its own car out of the others, softly, as
## if the bodies were rubber. Both see the same overlap, so both cars move apart. A car is a capsule: a line
## along its length, as thick as its width.
func _soft_contact(delta: float) -> void:
	if not is_instance_valid(car) or car.held:
		return
	var mine := _capsule(car)
	for other: Car in _online.values():
		if not is_instance_valid(other) or not other.is_inside_tree():
			continue
		var theirs := _capsule(other)
		if mine[0].distance_to(theirs[0]) > (mine[1] - mine[0]).length() + (theirs[1] - theirs[0]).length() + 6.0:
			continue
		var near := Geometry3D.get_closest_points_between_segments(mine[0], mine[1], theirs[0], theirs[1])
		var away: Vector3 = near[0] - near[1]
		away.y = 0.0
		var depth: float = mine[2] + theirs[2] - away.length()
		if depth <= 0.0:
			continue
		var n := away.normalized() if away.length() > 0.01 else (car.global_position - other.global_position).slide(Vector3.UP).normalized()
		var closing := minf((car.linear_velocity - other.linear_velocity).dot(n), 0.0)
		# Each computer does half the work, its own car's half
		car.linear_velocity += n * (contact_spring * minf(depth, 1.0) * delta - closing * (1.0 - exp(-contact_damping * delta)) * 0.5)


## The middle line of a car, flat, and half its width: [front end, back end, radius].
func _capsule(c: Car) -> Array:
	var half := c.spec.half_size()
	var along := -c.global_basis.z.slide(Vector3.UP).normalized() * maxf(half.y - half.x, 0.0)
	var mid := c.global_position
	mid.y = 0.0
	return [mid + along, mid - along, half.x]


## Online: the cars of the other players and yours on the grid, in the order of `net.grid`.
## There are no computer opponents then.
func line_up_online(net: Net) -> void:
	leave()
	_release.resize(net.grid.size())
	_release.fill(0.0)
	net.drivers = {}
	for i in net.grid.size():
		var id: int = net.grid[i]
		if not net.people.has(id):
			continue                          # left while this was loading
		var who: Dictionary = net.people[id]
		var r := Racer.new()
		r.name = who.name
		if id == net.my_id():
			r.car = car
			r.player = 0
			you = r
			circuit.clocks[0].start_slot = i
			field.append(r)
			continue
		var c := Car.new()
		c.light = true
		var shown := GameSettings.stand_in(who.car)         # a car this computer does not have looks like one of its class
		c.spec = load(GameSettings.CARS[shown])
		await _prepare(c.spec)
		var paint := mini(who.paint, GameSettings.colours(c.spec).size() - 1)
		c.paint_color = GameSettings.colours(c.spec)[paint][1]
		c.design = GameSettings.design(c.spec, paint)
		add_child(c)
		c.collision_layer = 0                 # no contact online: two computers never agree on who hit whom
		for other in [car] + _online.values():
			c.add_collision_exception_with(other)
		c.reset_state()
		circuit._stand(c, circuit.grid_slot(i))
		c.held = true
		c.wetness = _wetness
		c.snow = _snow
		c.set_headlights(_lamps)
		c.set_meta(&"sound", _add_sound(c))
		(c.get_meta(&"sound") as AudioStreamPlayer3D).play()
		r.car = c
		r.remote = true
		r.driver = RemoteDriver.new(c, circuit)
		c.driver = r.driver
		_online[id] = c
		net.drivers[id] = r.driver
		field.append(r)
		await get_tree().process_frame
	clock = 0.0
	_started = false


## Somebody left an online race: their car goes.
func drop(id: int) -> void:
	var c: Car = _online.get(id)
	if c == null:
		return
	for r in field:
		if r.car == c and r.finish_time >= 0.0:
			return                            # has finished: stays in the results
	_online.erase(id)
	for list in [field, order]:
		for r: Racer in list.duplicate():
			if r.car == c:
				list.erase(r)
	for e in _near:
		if e.get("car") == c:
			e.set("car", null)
	c.queue_free()


## Free practice has no lights; the cars of the others may move at once.
func let_go() -> void:
	_started = true


func told_finish(id: int, time: float) -> void:
	for r in field:
		if r.remote and r.car == _online.get(id):
			r.finish_time = time
	_sort()


## Which cars take part: every model once before any comes twice, the fastest at the front of the grid.
func _choose_cars(count: int) -> Array[CarSpec]:
	var out: Array[CarSpec] = []
	if GameSettings.opponents == 0:
		return out
	var pool := GameSettings.opponent_cars(car.base_spec).duplicate()
	if GameSettings.mode == GameSettings.Mode.CHAMPIONSHIP:
		seed(Championship.dice)          # the same drivers in the same cars, race after race
	pool.shuffle()
	randomize()
	for i in count:
		out.append(load(GameSettings.CARS[pool[i % pool.size()]]))
	out.sort_custom(func(a: CarSpec, b: CarSpec) -> bool: return a.lap_seconds < b.lap_seconds)
	# Big models load side by side, so the screen does not freeze for all of them in a row
	_models.clear()
	for s in out:
		if not _models.has(s.model_path) and ResourceLoader.load_threaded_request(s.model_path) == OK:
			_models[s.model_path] = null
	for path in _models:
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		_models[path] = ResourceLoader.load_threaded_get(path)
	return out


## The opponents' qualifying, in the order of the grid: [name, lap, car] each. A lap is the computer's measured
## lap with that car here (lap_targets.gd), slower by its driver's skill (pace_to_skill), with a little luck. The
## laps are sorted and handed out front to back, as the grid puts the faster drivers in front anyway.
func predicted_laps(road: String) -> Array:
	var laps: Array[float] = []
	var who: Array = []
	for r in field:
		if r.driver == null or r.remote:
			continue
		var times := LapTargets.times(circuit.spec, r.car.base_spec.resource_path, road)
		var base: float = times[0] if not times.is_empty() else r.car.spec.lap_seconds
		laps.append(base * pow(maxf(r.driver.skill, 0.3), -1.0 / pace_to_skill) * randf_range(0.996, 1.008))
		who.append([r.name, r.car.spec.label])
	laps.sort()
	var out: Array = []
	for i in who.size():
		out.append([who[i][0], laps[i], who[i][1]])
	return out


## In your own class a faster car is driven with more care, so it is a race whichever car you take.
## Against all cars everybody drives as fast as the car can.
func _hold_back(spec: CarSpec) -> float:
	if GameSettings.opponents != 1:
		return 1.0
	return pow(spec.lap_seconds / car.spec.lap_seconds, pace_to_skill)


## Call when every car stands on its place, yours too.
func ready_to_start() -> void:
	for r in field:
		r.index = circuit.nearest_index(r.car.global_position)
		r.lap = -1
		_measure(r)
		if r.driver:
			r.driver.reset(r.beside)
	_sort()


## Takes the opponents off the track.
func leave() -> void:
	for e in _near:
		e.set("car", null)               # or the smoke keeps following a car that is gone
	for c in _cars:
		if c.is_inside_tree():
			remove_child(c)
	for c: Car in _online.values():
		c.queue_free()
	_online = {}
	for r in field:
		if is_instance_valid(r.car):
			r.car.tow = 0.0
	field.clear()
	order.clear()
	you = null
	for p in circuit.clocks.size():
		circuit.clocks[p].start_slot = p


func set_weather(wetness: float, snow: float, lamps: bool) -> void:
	_wetness = wetness
	_snow = snow
	_lamps = lamps
	for n in _near:
		n.set("wet", _no_smoke(n))
	for c in _cars + _online.values():
		c.wetness = wetness
		c.snow = snow
		c.set_headlights(lamps)


## Wet tyres do not smoke and wet ground has no dust; snow has dust, but no smoke either.
func _no_smoke(effect: Node) -> bool:
	return _wetness > 0.5 or (effect is TireSmoke and _snow > 0.5)


## Your place (or that of player `p`), 1 = first.
func place(p := 0) -> int:
	return order.find(racer_of(p)) + 1


## The racer of player `p` (0 = one, 1 = two), or null.
func racer_of(p: int) -> Racer:
	for r in field:
		if r.player == p:
			return r
	return null


## The opponents within 150 m of you, the closest first, at most `most`.
func nearest(most: int) -> Array[Car]:
	var near: Array[Car] = []
	var here := car.global_position
	for r in field:
		if not r.is_you() and r.car.global_position.distance_squared_to(here) < 150.0 * 150.0:
			near.append(r.car)
	near.sort_custom(func(a: Car, b: Car) -> bool:
		return a.global_position.distance_squared_to(here) < b.global_position.distance_squared_to(here))
	return near.slice(0, most)


## Seconds between two cars, from the distance and the speed of the one behind.
func seconds_between(ahead: Racer, behind: Racer) -> float:
	if ahead.finish_time >= 0.0 and behind.finish_time >= 0.0:
		return behind.finish_time - ahead.finish_time
	return maxf(ahead.metres - behind.metres, 0.0) / maxf(behind.speed, 20.0)


func _physics_process(delta: float) -> void:
	if field.is_empty():
		return
	if not _online.is_empty():
		_soft_contact(delta)
	_started = _started or race.state == Race.State.RUNNING
	if _started:
		clock += delta
	for i in field.size():
		var r := field[i]
		if r.driver:
			r.car.held = not _started or clock < _release[i]
		_track(r)
		if r.driver:
			if not r.remote and (r.driver.lost > lost_after or r.car.global_position.y < circuit.lowest()):
				_put_back(r)
			_play_engine(r)
			r.car.visible = not _blocks_view(r.car)
	Slipstream.update(field, delta)
	_sort()
	_lend_effects()


## A car that drives into the camera would fill the whole screen.
func _blocks_view(c: Car) -> bool:
	for cam in cameras:
		if cam and cam.is_inside_tree() and cam.current:
			var p := c.to_local(cam.global_position)
			if absf(p.x) < 1.5 and absf(p.z) < 3.4 and p.y > -0.5 and p.y < 2.4:
				return true
	return false


## Follows a car along the lap and counts its laps.
func _track(r: Racer) -> void:
	var n := circuit.line_points().size()
	var was := r.index
	r.index = circuit.follow(was, r.car.global_position)
	if was > n * 0.75 and r.index < n * 0.25:
		r.lap += 1
		if r.finish_time < 0.0 and not r.remote and race.laps > 0 and r.lap >= race.laps:
			r.finish_time = clock + (limits.penalty_of(r.car) if limits and r.is_you() else 0.0)
	elif was < n * 0.25 and r.index > n * 0.75:
		r.lap -= 1
	_measure(r)


func _measure(r: Racer) -> void:
	var from := circuit.line_points()[r.index]
	var way := circuit.direction(r.index)
	var off := r.car.global_position - from
	r.beside = off.dot(way.cross(Vector3.UP))
	r.speed = r.car.linear_velocity.dot(way)
	r.metres = (r.lap * circuit.line_points().size() + r.index) * Circuit.LINE_STEP + off.dot(way)


func _sort() -> void:
	order = field.duplicate()
	order.sort_custom(func(a: Racer, b: Racer) -> bool:
		if a.finish_time >= 0.0 and b.finish_time >= 0.0:
			return a.finish_time < b.finish_time
		if a.finish_time >= 0.0 or b.finish_time >= 0.0:
			return a.finish_time >= 0.0
		return a.metres > b.metres)


func _put_back(r: Racer) -> void:
	for other in field:
		if other != r and other.car.global_position.distance_to(circuit.line_points()[r.index]) < clear_road:
			return
	r.car.reset_state()
	circuit.place_car(r.car, r.index)
	r.car.reset_physics_interpolation()
	r.car.linear_velocity = circuit.direction(r.index) * 12.0
	r.driver.reset(0.0)


## Two opponents nearest to you get real smoke and dust; further away nobody would see it.
func _lend_effects() -> void:
	if _near.is_empty():
		for i in 2:
			for e in [TireSmoke.new(), GroundDust.new()]:
				e.set("wet", _no_smoke(e))
				add_child(e)
				_near.append(e)
	var close: Array[Car] = []
	for r in field:
		if not r.is_you() and r.car.global_position.distance_squared_to(car.global_position) < 120.0 * 120.0:
			close.append(r.car)
	close.sort_custom(func(a: Car, b: Car) -> bool:
		return a.global_position.distance_squared_to(car.global_position) < b.global_position.distance_squared_to(car.global_position))
	for i in 2:
		var c: Car = close[i] if i < close.size() else null
		for k in 2:
			var e := _near[i * 2 + k]
			e.set("car", c)
			if c == null:
				for p in e.get_children():
					(p as CPUParticles3D).emitting = false


## One loop per opponent is enough: your own engine covers the rest.
func _add_sound(c: Car) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = &"Engine"
	p.stream = EngineSound.load_loop("res://audio/%s_far.wav" % c.spec.sound_set)
	p.unit_size = 7.0
	p.max_distance = 160.0
	p.volume_db = -6.0
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	c.add_child(p)
	if c.spec.crackle:
		var pop := AudioStreamPlayer3D.new()
		pop.bus = &"Engine"
		pop.unit_size = 9.0
		pop.max_distance = 140.0
		c.add_child(pop)
		c.set_meta(&"pop", pop)
	return p


func _play_engine(r: Racer) -> void:
	_crackle(r)
	var p := r.car.get_meta(&"sound") as AudioStreamPlayer3D
	var pitch := r.car.rpm / (r.car.spec.redline_rpm * EngineSound.FAR)
	p.pitch_scale = clampf(lerpf(p.pitch_scale, pitch, 0.25), 0.2, 2.0)
	var loud := linear_to_db(r.car.spec.sound_volume) if GameSettings.opponents > 0 else 0.0      # a saloon next to a race car
	p.set_meta(&"throttle", r.car.throttle_in)
	p.set_meta(&"gear", r.car.gear)
	p.volume_db = lerpf(p.volume_db, loud + (-5.0 if r.car.throttle_in > 0.2 else -12.0), 0.1)


## A crack when an opponent lifts off or shifts up at high revs, so a car ahead sounds as alive as yours.
func _crackle(r: Racer) -> void:
	if not r.car.has_meta(&"pop"):          # quiet cars have none (and get_meta with a null default still complains)
		return
	var pop := r.car.get_meta(&"pop") as AudioStreamPlayer3D
	var p := r.car.get_meta(&"sound") as AudioStreamPlayer3D
	if not p.has_meta(&"gear"):
		return
	var lifted := float(p.get_meta(&"throttle")) > 0.4 and r.car.throttle_in < 0.1
	var shifted := r.car.gear > int(p.get_meta(&"gear"))
	if (lifted or shifted) and r.car.rpm > pop_min_rpm and randf() < 0.8:
		if _pops.is_empty():
			for i in EngineSound.POP_COUNT:
				_pops.append(load("res://audio/pop_%d.wav" % i))
		pop.stream = _pops.pick_random()
		pop.pitch_scale = randf_range(0.9, 1.1)
		pop.volume_db = pop_volume_db + randf_range(-4.0, 0.0)
		pop.play()
