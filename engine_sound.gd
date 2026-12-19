class_name EngineSound
extends Node
signal popped(strength: float, big: bool)   # exhaust_flames.gd listens to this
## Sample-based engine sound built from your engine_capture recording.
## Seamless loops (idle, free-rev, on-throttle pulls, off-throttle decel) are blended by rpm,
## pitch-matched, and cross-faded between the on-throttle and off-throttle banks by the throttle.
## Also: exhaust crackle (pops on lift-off, on every shift and during long decel) and a rev limiter at redline.
## Put all engine_*.wav and pop_*.wav files in res://audio/ and set `car` (test_track.gd already does).

@export var car: Car
var cam: Camera3D                ## the camera filming this car; null = the one of the view it is in
@export var audio_dir := "res://audio/"
## Pitch, loudness and muffling also depend on the car: see "Sound" in car_spec.gd.

@export_group("Sound")
@export_range(0.0, 1.0) var volume_idle := 0.4
@export_range(0.0, 1.0) var volume_full := 0.9
@export_range(0.0, 1.0) var off_throttle_level := 0.45   ## how loud it is when you lift off
@export var min_pitch := 0.5
@export var max_pitch := 2.0
@export var filter_closed_hz := 9000.0
@export var filter_open_hz := 20000.0

@export_group("Crackle")
@export var crackle_enabled := true
@export_range(0.0, 1.5) var crackle_volume := 0.8
@export var crackle_min_rpm := 3500.0          ## no crackle below this rpm
@export_range(0.0, 1.0) var decel_crackle := 0.5   ## how often it burbles while engine-braking at high rpm (0 = off)
@export_range(0.0, 1.0) var lift_crackle := 0.95    ## chance of a burst when you lift off above crackle_min_rpm
@export_range(0.0, 1.0) var upshift_crack := 0.9    ## chance of a crack as the ignition cuts for an upshift
@export_range(0.0, 1.0) var downshift_crackle := 0.85    ## chance of a burble after the blip of a downshift
@export var pop_pitch_spread := 0.12           ## real recordings sound wrong when pitched far; +- this much

@export_group("Gear shifts")
@export_range(0.0, 1.0) var clutch_dip := 0.35        ## engine loudness while the clutch is in (1 = no dip)
@export var race_shift := 0.1                         ## shift_time of a race gearbox; slower shifts sound more like a clutch
@export_range(0.0, 1.0) var race_shift_dip := 0.6     ## loudness during a race gearbox's cut: short and shallow
@export var clutch_wobble := 0.06                     ## pitch flutter as the clutch bites (0 = off)
@export var blip_rpm := 1200.0                        ## rev-match blip on downshifts (0 = off)
@export_range(0.0, 1.0) var clunk_volume := 0.5

@export_group("Inside the car")
## In the cockpit the exhaust is behind you and the body is between: duller, a little quieter, pops further away.
## The bonnet camera gets half of it; the cameras outside none.
@export_range(0.05, 1.0) var inside_open := 0.45      ## share of the muffling filter left open
@export_range(0.0, 1.0) var inside_volume := 0.8
@export_range(0.0, 1.0) var inside_pops := 0.5

@export_group("Rev limiter")
@export var limiter_enabled := true
@export var limiter_hz := 13.0                 ## cuts per second at the limiter
@export_range(0.0, 1.0) var limiter_cut_level := 0.3   ## loudness during each cut

## The recordings. A car picks one with "sound_set" in its car_spec.gd; the files begin with its name.
## [file name, base pitch of the loop in Hz, bank: 0 = both, 1 = on-throttle, 2 = off-throttle]
## Idle is listed at (idle rpm / top rpm) x TOP_PITCH so it plays as recorded at idle.
const SETS := {
	# Computed; the player hears all of it through sim_engine.gd, this one loop is for opponents
	"hoonicorn": [["far", 161.2, 1]],
	"engine": [
		["idle", 42.0, 0],
		["on145", 150.0, 1],
		["on190", 205.3, 1],
		["on230", 231.5, 1],
		["on255", 260.0, 1],
		["on275", 272.0, 1],
		["on292", 291.7, 1],
		["off150", 154.9, 2],
		["off195", 214.9, 2],
		["off235", 239.9, 2],
		["off258", 255.0, 2],
		["off280", 278.0, 2],
	],
	# Made by tools/make_engine_loops.py: recorded rpm / 6500 x TOP_PITCH, so sound_top_rpm 6500 plays them as they were
	"v8": [
		["idle", 47.6, 0],
		["on28", 129.0, 1],
		["on36", 178.6, 1],
		["on46", 220.9, 1],
		["on51", 236.4, 1],
		["on57", 260.4, 1],
		["on63", 286.7, 1],
		["off19", 85.8, 2],
		["off25", 113.1, 2],
		["off32", 143.3, 2],
		["off40", 180.3, 2],
		["off48", 219.7, 2],
		["off55", 244.2, 2],
		["off61", 271.4, 2],
	],
	# The same way, / 9000
	"flat6": [
		["idle", 35.6, 0],
		["on34", 121.9, 1],
		["on45", 154.4, 1],
		["on56", 193.3, 1],
		["on66", 225.2, 1],
		["on71", 232.8, 1],
		["on77", 253.7, 1],
		["on82", 267.5, 1],
		["off21", 69.8, 2],
		["off28", 91.1, 2],
		["off36", 117.3, 2],
		["off45", 147.0, 2],
		["off57", 182.7, 2],
		["off68", 219.5, 2],
		["off76", 242.3, 2],
	],
}
const TOP_PITCH := 293.0   ## base pitch (Hz) that the car's sound_top_rpm maps to
const BUS_NAME := "EngineBus"
const POP_COUNT := 16           ## pop_*.wav: real cracks cut from the flat six recording, quiet to loud
const BIG_POPS := 4             ## the last ones are the loud bangs
const POP_VOICES := 10

var _loops: Array = []       # the rows of SETS for this car
var _players: Array[AudioStreamPlayer] = []
var _on_list: Array[int] = []
var _off_list: Array[int] = []
var _lowpass: AudioEffectLowPassFilter
var _sim: SimEngine           # for cars with a computed engine, instead of the loops
var _rpm_smooth := 1000.0
var _load := 0.0

var _pops: Array[AudioStream] = []
var _pop_players: Array[AudioStreamPlayer] = []
var _pop_next := 0
var _prev_throttle := 0.0
var _prev_gear := 1
var _overrun_left := 0.0      # seconds of lift-off crackle remaining
var _overrun_len := 1.0
var _shift_burst := false     # true while the short upshift crackle plays (throttle stays down then)
var _pop_timer := 0.0
var _cluster_left := 0       # pops still to fire in the current quick group
var _bag: Array[int] = []    # small-pop order, reshuffled so none repeats back to back
var _last_pop := -1
var _lim_phase := 0.0
var _inside := 0.0           # 1 in the cockpit, eased so a camera change does not jump
var _lim_gain := 1.0
var _lim_was_cut := false

var _shift_gear := 1
var _shift_age := 10.0       # seconds since the last gear change
var _shift_up := true
var _clutch_time := 0.1      # these three are re-rolled on every shift
var _shift_amount := 1.0
var _wobble_hz := 11.0
var _clunks: Array[AudioStreamWAV] = []
var _clunk_player: AudioStreamPlayer


func _ready() -> void:
	_setup_bus()
	for i in 4:
		_clunks.append(_make_clunk())
	_clunk_player = AudioStreamPlayer.new()
	add_child(_clunk_player)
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
		add_child(pp)
		_pop_players.append(pp)


## Starts the loops of the car's engine. Called again when the player takes another car.
func _load_set() -> void:
	var rows: Array = SETS[car.spec.sound_set]
	if rows == _loops:
		return
	_loops = rows
	for p in _players:
		p.queue_free()
	_players.clear()
	_on_list.clear()
	_off_list.clear()
	if _sim:
		_sim.queue_free()
		_sim = null
	if EngineClips.ENGINES.has(car.spec.sound_set):
		_sim = SimEngine.new()
		add_child(_sim)
		_sim.setup(car, car.spec.sound_set)
		return
	for i in _loops.size():
		var p := AudioStreamPlayer.new()
		p.stream = load_loop(audio_dir + "%s_%s.wav" % [car.spec.sound_set, _loops[i][0]])
		p.bus = BUS_NAME
		p.volume_db = -80.0
		add_child(p)
		_players.append(p)
		if p.stream:
			p.play()
		var bank: int = _loops[i][2]
		if bank == 0 or bank == 1:
			_on_list.append(i)
		if bank == 0 or bank == 2:
			_off_list.append(i)
	_on_list.sort_custom(func(a: int, b: int) -> bool: return float(_loops[a][1]) < float(_loops[b][1]))
	_off_list.sort_custom(func(a: int, b: int) -> bool: return float(_loops[a][1]) < float(_loops[b][1]))


func _process(delta: float) -> void:
	if car == null or (_sim == null and _players.size() < _loops.size()):
		return

	# Free-rev when nearly stopped so the throttle is audible before the car moves
	var r := car.rpm
	var slow := clampf(1.0 - car.speed_kmh() / 15.0, 0.0, 1.0)
	r = lerpf(r, maxf(r, lerpf(car.idle_rpm, 4500.0, car.throttle_in)), slow)
	if _sim:
		_update_limiter(delta)
		_listen(delta)
		_sim.drive(delta, r, _lim_gain * lerpf(1.0, inside_volume, _inside) * car.spec.sound_volume)
		_update_crackle(delta, r, clampf((r - car.idle_rpm) / (car.redline_rpm - car.idle_rpm), 0.0, 1.0))
		return
	# --- Gear changes ---
	if car.gear != _shift_gear:
		_start_shift(car.gear > _shift_gear)
		_shift_gear = car.gear
	_shift_age += delta
	var clutch_in := _shift_age < _clutch_time
	var bite := _shift_age - _clutch_time     # time since the clutch came back
	var target_load := car.throttle_in
	var blipping := not _shift_up and _shift_age < _clutch_time + 0.06
	if blipping:
		r += blip_rpm * _shift_amount
		target_load = maxf(target_load, 0.8)
	elif clutch_in:
		target_load = 0.0
	# revs move slower while the clutch is in than when it is engaged
	_rpm_smooth = lerpf(_rpm_smooth, r, 1.0 - exp(-(lerpf(14.0, 7.0, _slowness()) if clutch_in and _shift_up else 14.0) * delta))
	var rate := 14.0 if target_load > _load else 7.0
	_load = lerpf(_load, target_load, 1.0 - exp(-rate * delta))

	var rpm := _rpm_smooth
	if bite > 0.0 and bite < 0.6:
		rpm *= 1.0 + clutch_wobble * _shift_amount * exp(-9.0 * bite) * sin(TAU * _wobble_hz * bite)
	var rpm_t := clampf((rpm - car.idle_rpm) / (car.redline_rpm - car.idle_rpm), 0.0, 1.0)
	_update_limiter(delta)
	var bt := clampf(rpm / car.spec.sound_top_rpm * TOP_PITCH, 20.0, 450.0)   # target base pitch
	bt *= 1.0 - 0.05 * (1.0 - _lim_gain)                               # slight pitch dip on each limiter cut

	var w := PackedFloat32Array()
	w.resize(_loops.size())
	w.fill(0.0)
	_add_weights(_on_list, bt, _load, w)
	_add_weights(_off_list, bt, 1.0 - _load, w)

	var amp := lerpf(volume_idle, volume_full, rpm_t) * lerpf(off_throttle_level, 1.0, _load) * _lim_gain * car.spec.sound_volume
	if clutch_in and not blipping:
		amp *= lerpf(race_shift_dip, clutch_dip, _slowness())
	for i in _loops.size():
		var p := _players[i]
		p.pitch_scale = clampf(bt / float(_loops[i][1]), min_pitch, max_pitch)
		p.volume_db = linear_to_db(maxf(sqrt(w[i]) * amp * lerpf(1.0, inside_volume, _inside), 0.0001))   # equal-power blend

	_listen(delta)
	var open := clampf(_load * 0.6 + rpm_t * 0.4, 0.0, 1.0)
	_lowpass.cutoff_hz = lerpf(filter_closed_hz, filter_open_hz, open) * car.spec.sound_open * lerpf(1.0, inside_open, _inside)

	_update_crackle(delta, rpm, rpm_t)


## Where the camera is: 1 in the cockpit.
func _listen(delta: float) -> void:
	var view := (cam if cam else get_viewport().get_camera_3d()) as ChaseCamera
	var inside := 0.0
	if view:
		inside = 1.0 if view.mode == ChaseCamera.Mode.COCKPIT else 0.5 if view.mode == ChaseCamera.Mode.BONNET else 0.0
	_inside = move_toward(_inside, inside, delta * 4.0)


## Every shift is a little different: clutch time, strength, flutter speed, clunk.
func _start_shift(up: bool) -> void:
	_shift_up = up
	_shift_age = 0.0
	# As long as the car's own shift takes: a race gearbox is a quick cut, a road car a slow clutch
	_clutch_time = car.shift_time * randf_range(0.8, 1.15)
	_shift_amount = randf_range(0.4, 1.4) * lerpf(0.5, 1.0, _slowness())
	if randf() < 0.1 * _slowness():
		_shift_amount = 2.2      # now and then a clumsy one, never in a race car
		_clutch_time += 0.07
	_wobble_hz = randf_range(8.0, 14.0)
	if car.speed_kmh() > 5.0:
		_clunk_player.stream = _clunks.pick_random()
		_clunk_player.volume_db = linear_to_db(clampf(clunk_volume * _shift_amount * randf_range(0.6, 1.0), 0.01, 1.5))
		_clunk_player.pitch_scale = randf_range(0.85, 1.15)
		_clunk_player.play()


## 0 for a race gearbox (0.1 s shifts), 1 for a slow road car (0.25 s and more).
func _slowness() -> float:
	return clampf((car.shift_time - race_shift) / 0.15, 0.0, 1.0)


## Short gearbox knock, generated here so no sound file is needed.
func _make_clunk() -> AudioStreamWAV:
	var rate := 22050
	var data := PackedByteArray()
	data.resize(int(rate * 0.09) * 2)
	var tone := randf_range(80.0, 140.0)
	var noise := 0.0
	for i in data.size() / 2:
		var t := float(i) / rate
		noise = lerpf(noise, randf_range(-1.0, 1.0), 0.35)
		var v := sin(TAU * tone * t) * exp(-45.0 * t) * 0.6 + noise * exp(-90.0 * t) * 0.7
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 24000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = data
	return s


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


## Exhaust crackle: a burst when you lift off at high rpm, a short one on each upshift,
## and occasional burbles while engine-braking.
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
			_shift_burst = false
		# Upshift: the ignition cuts for a moment, and the unburnt fuel goes off in the exhaust
		if _sim:
			if gear > _prev_gear and rpm > crackle_min_rpm:
				popped.emit(0.8, randf() < 0.5)      # the flame; the crack is in the recording of the gear change
		elif gear > _prev_gear and rpm > crackle_min_rpm and randf() < upshift_crack:
			_play_pop(lerpf(0.6, 1.0, rpm_t), randf() < 0.3 + 0.5 * rpm_t)
			_overrun_len = randf_range(0.08, 0.3)
			_cluster_left = randi_range(1, 3)
			_pop_timer = randf_range(0.02, 0.05)
			_overrun_left = maxf(_overrun_left, _overrun_len)
			_shift_burst = true
		# Downshift under braking: the blip, then a burble as the revs fall
		if _sim == null and gear < _prev_gear and gear > 0 and rpm > crackle_min_rpm - 500.0 and throttle < 0.3 and randf() < downshift_crackle:
			_overrun_len = randf_range(0.3, 0.7)
			_overrun_left = maxf(_overrun_left, _overrun_len)
			_pop_timer = randf_range(0.06, 0.12)       # after the blip
			_cluster_left = 0
			_shift_burst = true
		if throttle > 0.3 and not _shift_burst:
			_overrun_left = 0.0
		if _overrun_left <= 0.0:
			_shift_burst = false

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


## Spreads `mult` of weight over the two loops (sorted by pitch) that surround target pitch `bt`.
func _add_weights(list: Array[int], bt: float, mult: float, w: PackedFloat32Array) -> void:
	if mult <= 0.0 or list.is_empty():
		return
	var first: int = list[0]
	var last: int = list[list.size() - 1]
	if bt <= float(_loops[first][1]):
		w[first] += mult
		return
	if bt >= float(_loops[last][1]):
		w[last] += mult
		return
	var lb := log(bt)
	for k in list.size() - 1:
		var a: int = list[k]
		var b: int = list[k + 1]
		var la := log(float(_loops[a][1]))
		var lc := log(float(_loops[b][1]))
		if lb >= la and lb <= lc:
			var t := (lb - la) / maxf(lc - la, 0.0001)
			w[a] += mult * (1.0 - t)
			w[b] += mult * t
			return


static func load_loop(path: String) -> AudioStream:
	var s := load(path) as AudioStreamWAV
	if s == null:
		push_error("EngineSound: could not load %s (is it in res://audio/ ?)" % path)
		return null
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)   # works for compressed imports too
	return s


func _setup_bus() -> void:
	var idx := AudioServer.get_bus_index(BUS_NAME)
	if idx == -1:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, BUS_NAME)
		AudioServer.add_bus_effect(idx, AudioEffectLowPassFilter.new())
	_lowpass = AudioServer.get_bus_effect(idx, 0) as AudioEffectLowPassFilter
