class_name CarSounds
extends Node
## Everything a car sounds like beside its engine and tyre squeal: tyres on each kind of ground, wind, kerbs, spray,
## gear whine, turbo, shifts, the handbrake, air brakes, the springs, and scraping along a wall.
## The sounds are made by tools/make_sounds.py; the loops here are turned up and pitched with speed, revs and boost.
## One for each player's car (test_track.gd adds it beside the engine).

@export var car: Car
var cam: Camera3D                ## the camera filming this car; null = the one of the view it is in

const DIR := "res://audio/fx/"
const BUS := &"Effects"
const KERB_SPEED := 100.0 / 3.6     ## the speed kerb.wav was made at

## loop -> loudness at full strength
const LOOPS := {"road": 0.5, "wind": 0.55, "kerb": 0.75, "wet": 0.45, "grass": 0.55, "gravel": 0.6, "snow": 0.5,
		"whine": 0.16, "turbo": 0.22, "scrape": 0.8}
## How each loop sounds from the cockpit, beside the cameras outside: the wind and spray are muffled, the
## gearbox and turbo are right there.
const INSIDE := {"road": 0.85, "wind": 0.45, "kerb": 1.0, "wet": 0.5, "grass": 0.9, "gravel": 0.9, "snow": 0.9,
		"whine": 2.2, "turbo": 1.4, "scrape": 1.0}

var _players := {}
var _level := {}                # eased loudness of each loop, 0 to 1
var _shots: Array[AudioStreamPlayer] = []
var _next := 0
var _boost := 0.0
var _gear := 1
var _armed := false             # the throttle was wide open, so lifting blows off
var _hand := 0.0
var _braked := 0.0              # seconds the brake has been held, for the air brakes
var _vy := 0.0
var _thump_wait := 0.0
var _inside := 0.0


func _ready() -> void:
	for name: String in LOOPS:
		var s := load(DIR + name + (".ogg" if name in ["scrape", "gravel", "snow"] else ".wav")) as AudioStream
		if s is AudioStreamWAV:
			var w := s as AudioStreamWAV
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_end = w.data.size() / 2
		elif s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.bus = BUS
		p.volume_db = -80.0
		add_child(p)
		p.play(randf() * s.get_length())        # different places, so two cars are not one doubled sound
		_players[name] = p
		_level[name] = 0.0
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		add_child(p)
		_shots.append(p)
	if car:
		car.contact_monitor = true            # to hear the body rubbing along a wall
		car.max_contacts_reported = 4
		_gear = car.gear


func _process(delta: float) -> void:
	if car == null or not car.is_inside_tree():
		return
	_listen(delta)
	var v := car.linear_velocity
	var speed := v.length()
	var want := {}
	for name: String in LOOPS:
		want[name] = 0.0

	# The ground under each wheel
	var on := {"road": 0.0, "kerb": 0.0, "grass": 0.0, "gravel": 0.0}
	for w in car.wheels():
		if not w.is_in_contact():
			continue
		var kind := car.ground_under(w)
		var key := "grass" if kind == "grass" else "gravel" if kind == "sand" else "kerb" if car.is_on_kerb(w) else "road"
		on[key] += 0.25
	var hard: float = on.road + on.kerb
	var moving := clampf(speed / 40.0, 0.0, 1.0)
	want.road = hard * pow(moving, 1.3) * (1.0 - 0.6 * car.snow)
	want.wet = hard * car.wetness * (1.0 - car.snow) * clampf(speed / 30.0, 0.0, 1.0)
	want.snow = (hard + on.grass) * car.snow * clampf(speed / 20.0, 0.0, 1.0)
	want.kerb = clampf(on.kerb * 2.0, 0.0, 1.0) * clampf(speed / 8.0, 0.0, 1.0)
	want.grass = clampf(on.grass * 1.5, 0.0, 1.0) * clampf(speed / 12.0, 0.0, 1.0) * (1.0 - 0.5 * car.snow)
	want.gravel = clampf(on.gravel * 1.5, 0.0, 1.0) * clampf(speed / 8.0, 0.0, 1.0)
	want.wind = pow(clampf(speed / 75.0, 0.0, 1.0), 2.0)
	_pitch("road", 0.6 + 0.8 * clampf(speed / 55.0, 0.0, 1.0))
	_pitch("wet", 0.8 + 0.4 * clampf(speed / 55.0, 0.0, 1.0))
	_pitch("snow", 0.8 + 0.4 * clampf(speed / 40.0, 0.0, 1.0))
	_pitch("kerb", clampf(speed / KERB_SPEED, 0.25, 3.0))
	_pitch("grass", 0.7 + 0.6 * clampf(speed / 40.0, 0.0, 1.0))
	_pitch("gravel", 0.75 + 0.5 * clampf(speed / 40.0, 0.0, 1.0))
	_pitch("wind", 0.85 + 0.35 * clampf(speed / 80.0, 0.0, 1.0))

	# The gearbox and the turbo follow the engine
	var rpm_t := clampf((car.rpm - car.idle_rpm) / maxf(car.redline_rpm - car.idle_rpm, 1.0), 0.0, 1.0)
	if car.spec.race_class == "race":
		want.whine = pow(rpm_t, 1.2) * (0.45 + 0.55 * car.throttle_in) * clampf(speed / 5.0, 0.0, 1.0)
		_pitch("whine", clampf(car.rpm / 7000.0, 0.3, 1.6))
	if car.spec.turbo > 0.0:
		var target := car.throttle_in * smoothstep(0.2, 0.7, rpm_t)
		_boost = move_toward(_boost, target, delta * (1.4 if target > _boost else 3.0))
		want.turbo = car.spec.turbo * pow(_boost, 1.5)
		_pitch("turbo", 0.45 + 0.8 * _boost)
		if car.throttle_in > 0.7:
			_armed = true
		elif car.throttle_in < 0.2 and _armed:
			_armed = false
			if _boost > 0.45:
				_shot("blowoff_%d" % (1 if car.spec.turbo >= 0.9 else 0), car.spec.turbo * _boost * 0.9, randf_range(0.92, 1.08))
				_boost *= 0.3

	# Rubbing along a wall or another car
	var rub := 0.0                                 # how fast the body slides along what it touches
	for body in car.get_colliding_bodies():
		if body.has_meta(&"feel"):                 # ground has a feel; walls and cars do not
			continue
		var other := body as RigidBody3D
		rub = maxf(rub, (v - (other.linear_velocity if other else Vector3.ZERO)).length())
	if rub > 1.5:
		want.scrape = clampf(rub / 15.0, 0.25, 1.0)
		_pitch("scrape", 0.8 + 0.4 * clampf(rub / 40.0, 0.0, 1.0))

	for name: String in LOOPS:
		var rate := 12.0 if name == "scrape" or name == "kerb" else 5.0
		_level[name] = move_toward(_level[name], want[name], delta * rate)
		var loud: float = _level[name] * LOOPS[name] * lerpf(1.0, INSIDE[name], _inside)
		(_players[name] as AudioStreamPlayer).volume_db = linear_to_db(maxf(loud, 0.0001))

	_one_shots(delta, speed)
	_hand = car.hand_in


func _one_shots(delta: float, speed: float) -> void:
	# A gear change clunks; louder from the cockpit
	if car.gear != _gear:
		if car.gear != 0 and _gear != 0:
			_shot("shift_%d" % (randi() % 3), lerpf(0.25, 0.6, _inside), randf_range(0.9, 1.1))
		_gear = car.gear
	if car.hand_in > 0.5 and _hand <= 0.5:
		_shot("handbrake", lerpf(0.3, 0.7, _inside))
	# Air brakes hiss when they let go after a real stop
	if car.spec.air_brakes:
		if car.brake_in > 0.4:
			_braked += delta
		elif _braked > 0.6:
			_shot("airbrake", 0.55, randf_range(0.95, 1.05))
			_braked = 0.0
		else:
			_braked = 0.0
	# The springs hit their stops when the car lands or takes a big bump
	var vy := car.linear_velocity.y
	_thump_wait = maxf(_thump_wait - delta, 0.0)
	var jump := vy - _vy
	if jump > 2.2 and _thump_wait <= 0.0 and speed > 3.0:
		_shot("thump_%d" % (randi() % 2), clampf((jump - 2.2) / 4.0 + 0.3, 0.3, 1.0))
		_thump_wait = 0.25
	_vy = vy


func _pitch(name: String, p: float) -> void:
	(_players[name] as AudioStreamPlayer).pitch_scale = p


func _shot(name: String, loud: float, pitch := 1.0) -> void:
	var p := _shots[_next]
	_next = (_next + 1) % _shots.size()
	p.stream = load(DIR + name + ".wav")
	p.volume_db = linear_to_db(maxf(loud, 0.0001))
	p.pitch_scale = pitch
	p.play()


## Where the camera is: 1 in the cockpit, a half on the bonnet (as EngineSound does).
func _listen(delta: float) -> void:
	var view := (cam if cam else get_viewport().get_camera_3d()) as ChaseCamera
	var inside := 0.0
	if view:
		inside = 1.0 if view.mode == ChaseCamera.Mode.COCKPIT else 0.5 if view.mode == ChaseCamera.Mode.BONNET else 0.0
	_inside = move_toward(_inside, inside, delta * 4.0)
