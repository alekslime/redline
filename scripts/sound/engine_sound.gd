class_name EngineSound
extends Node
signal popped(strength: float, big: bool)   # exhaust_flames.gd listens to this
## The engine of a player's car. sim_engine.gd plays the engine itself; here are the things around it: the rev
## limiter, how much is heard inside the car, and the exhaust's crackle on lift-off, during long deceleration and
## at the limiter. The cracks are real ones (pop_*.wav).

@export var car: Car
var cam: Camera3D                ## the camera filming this car; null = the one of the view it is in
@export var audio_dir := "res://audio/"
## Pitch, loudness and muffling also depend on the car: see "Sound" in car_spec.gd.

@export_group("Crackle")
@export var crackle_enabled := true
@export_range(0.0, 1.5) var crackle_volume := 0.8
@export var crackle_min_rpm := 3500.0          ## no crackle below this rpm
@export_range(0.0, 1.0) var decel_crackle := 0.5   ## how often it burbles while engine-braking at high rpm (0 = off)
@export_range(0.0, 1.0) var lift_crackle := 0.95    ## chance of a burst when you lift off above crackle_min_rpm
@export var pop_pitch_spread := 0.12           ## real recordings sound wrong when pitched far; +- this much

@export_group("Inside the car")
## In the cockpit the body is between you and the exhaust. The bonnet camera gets half of it; the cameras outside none.
@export_range(0.0, 1.0) var inside_volume := 0.8
@export_range(0.0, 1.0) var inside_pops := 0.5

@export_group("Rev limiter")
@export var limiter_enabled := true
@export var limiter_hz := 13.0                 ## cuts per second at the limiter
@export_range(0.0, 1.0) var limiter_cut_level := 0.3   ## loudness during each cut

const FAR := 0.55              ## *_far.wav, the loop of an opponent, was made at this share of the redline
const POP_COUNT := 16           ## pop_*.wav: real cracks cut from the flat six recording, quiet to loud
const BIG_POPS := 4             ## the last ones are the loud bangs
const POP_VOICES := 10

var _sim: SimEngine
var _pops: Array[AudioStream] = []
var _pop_players: Array[AudioStreamPlayer] = []
var _pop_next := 0
var _prev_throttle := 0.0
var _prev_gear := 1
var _overrun_left := 0.0      # seconds of lift-off crackle remaining
var _overrun_len := 1.0
var _pop_timer := 0.0
var _cluster_left := 0       # pops still to fire in the current quick group
var _bag: Array[int] = []    # small-pop order, reshuffled so none repeats back to back
var _last_pop := -1
var _lim_phase := 0.0
var _inside := 0.0           # 1 in the cockpit, eased so a camera change does not jump
var _lim_gain := 1.0
var _lim_was_cut := false


func _ready() -> void:
	if car == null:
		return
	_load_set()
	car.rebuilt.connect(_load_set)
	for i in POP_COUNT:
		var ps := load(audio_dir + "pop_%d.wav" % i) as AudioStream
		if ps:
			_pops.append(ps)
		else:
			push_warning("EngineSound: pop_%d.wav not found in %s (crackle disabled for it)" % [i, audio_dir])
	for i in POP_VOICES:
		var pp := AudioStreamPlayer.new()
		pp.bus = &"Engine"
		add_child(pp)
		_pop_players.append(pp)


## Called again when the player takes another car.
func _load_set() -> void:
	if _sim:
		if _sim.engine == car.spec.sound_set:
			return
		_sim.queue_free()
	_sim = SimEngine.new()
	add_child(_sim)
	_sim.setup(car, car.spec.sound_set)


func _process(delta: float) -> void:
	if car == null or _sim == null:
		return

	# Free-rev when nearly stopped so the throttle is audible before the car moves
	var r := car.rpm
	var slow := clampf(1.0 - car.speed_kmh() / 15.0, 0.0, 1.0)
	r = lerpf(r, maxf(r, lerpf(car.idle_rpm, 4500.0, car.throttle_in)), slow)
	_update_limiter(delta)
	_listen(delta)
	_sim.drive(delta, r, _lim_gain * lerpf(1.0, inside_volume, _inside) * car.spec.sound_volume)
	_update_crackle(delta, r, clampf((r - car.idle_rpm) / (car.redline_rpm - car.idle_rpm), 0.0, 1.0))


## Where the camera is: 1 in the cockpit.
func _listen(delta: float) -> void:
	var view := (cam if cam else get_viewport().get_camera_3d()) as ChaseCamera
	var inside := 0.0
	if view:
		inside = 1.0 if view.mode == ChaseCamera.Mode.COCKPIT else 0.5 if view.mode == ChaseCamera.Mode.BONNET else 0.0
	_inside = move_toward(_inside, inside, delta * 4.0)


## Rev limiter: at redline with the throttle down, the engine cuts on and off, with a pop on each cut.
func _update_limiter(delta: float) -> void:
	var at_limit := limiter_enabled and car.throttle_in > 0.3 and car.rpm >= car.redline_rpm - 80.0
	var cut := false
	if at_limit:
		_lim_phase += delta * limiter_hz
		cut = fposmod(_lim_phase, 1.0) < 0.4
	else:
		_lim_phase = 0.0
	if cut and not _lim_was_cut and car.spec.crackle:
		_play_pop(0.9, true)
	_lim_was_cut = cut
	_lim_gain = lerpf(_lim_gain, limiter_cut_level if cut else 1.0, 1.0 - exp(-70.0 * delta))


## Exhaust crackle: a burst when you lift off at high rpm and occasional burbles while engine-braking.
## The cracks of a gear change are in its recording.
func _update_crackle(delta: float, rpm: float, rpm_t: float) -> void:
	var throttle := car.throttle_in
	var gear := car.gear
	if crackle_enabled and car.spec.crackle and not _pops.is_empty():
		if _prev_throttle > 0.4 and throttle < 0.1 and rpm > crackle_min_rpm:
			# every lift-off differs: length, delay before the first pop, sometimes nothing
			_overrun_len = lerpf(0.4, 1.8, rpm_t) * randf_range(0.5, 1.4)
			_overrun_left = _overrun_len if randf() < lift_crackle else 0.0
			_pop_timer = randf_range(0.0, 0.25)
			_cluster_left = 0
		if gear > _prev_gear and rpm > crackle_min_rpm:
			popped.emit(0.8, randf() < 0.5)      # the unburnt fuel of a shift: only the flame, the sound is there already
		if throttle > 0.3:
			_overrun_left = 0.0

		_pop_timer -= delta
		if _overrun_left > 0.0:
			_overrun_left -= delta
			if _pop_timer <= 0.0:
				var fade := clampf(_overrun_left / _overrun_len, 0.0, 1.0)
				var strength := (0.35 + 0.65 * rpm_t) * (0.4 + 0.6 * fade)
				# mostly quiet pops, now and then a loud one
				_play_pop(strength * lerpf(0.25, 1.0, pow(randf(), 2.0)), randf() < 0.12 * rpm_t)
				_next_pop_in_cluster()
		elif throttle < 0.05 and rpm > crackle_min_rpm + 1500.0 and car.speed_kmh() > 30.0 and decel_crackle > 0.0:
			if _pop_timer <= 0.0:
				_play_pop((0.3 + 0.3 * rpm_t) * randf_range(0.4, 1.0), false)
				_next_pop_in_cluster()
				if _cluster_left == 0:
					_pop_timer = randf_range(0.3, 1.8) / decel_crackle
	_prev_throttle = throttle
	_prev_gear = gear


## Pops come in irregular groups: a few close together, then a gap.
func _next_pop_in_cluster() -> void:
	if _cluster_left > 0:
		_cluster_left -= 1
	else:
		_cluster_left = randi_range(0, 4)
	_pop_timer = randf_range(0.018, 0.06) if _cluster_left > 0 else randf_range(0.1, 0.4)


func _small_pop_index() -> int:
	if _bag.is_empty():
		for i in maxi(_pops.size() - BIG_POPS, 1):
			_bag.append(i)
		_bag.shuffle()
		if _bag.size() > 1 and _bag.back() == _last_pop:
			_bag.reverse()
	_last_pop = _bag.pop_back()
	return _last_pop


func _play_pop(strength: float, big: bool) -> void:
	if _pops.is_empty():
		return
	popped.emit(strength, big)
	var p := _pop_players[_pop_next]
	_pop_next = (_pop_next + 1) % _pop_players.size()
	var idx := randi_range(_pops.size() - BIG_POPS, _pops.size() - 1) if big and _pops.size() > BIG_POPS else _small_pop_index()
	p.stream = _pops[idx]
	p.pitch_scale = randf_range(1.0 - pop_pitch_spread, 1.0 + pop_pitch_spread)
	p.volume_db = linear_to_db(clampf(strength * crackle_volume * lerpf(1.0, inside_pops, _inside), 0.01, 2.0))
	p.play()


static func load_loop(path: String) -> AudioStream:
	var s := load(path) as AudioStreamWAV
	if s == null:
		push_error("EngineSound: could not load %s (is it in res://audio/ ?)" % path)
		return null
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)   # works for compressed imports too
	return s
