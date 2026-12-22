class_name SimEngine
extends Node
## Plays an engine made by tools/make_engine_sounds.js as it was made: no filter and no change of loudness.
## The loops next to the engine's speed run in step with each other, so going from one to the next can't be heard.
## A gear change is one recording, from the throttle closing until the clutch has bitten.

@export_range(0.0, 1.5) var volume := 0.55
@export var loop_fade := 0.03         ## seconds between the loops and a gear change
@export var settle := 18.0            ## how fast the sound follows the throttle

var car: Car
var engine := ""
var _loops: Array = []
var _shifts: Array = []
var _clips := {}                      # their recordings, kept: loading one takes longer than a frame
var _players: Array[AudioStreamPlayer] = []
var _bus := &"Engine"
var _heard := PackedByteArray()      # which loops can be heard now
var _banks := [[], [], []]            # numbers in _loops: idle, with throttle, without; slow to fast
var _shift: AudioStreamPlayer
var _rpm := 1000.0
var _load := 0.0
var _gear := 1
var _in_shift := 0.0                  # 1 while a gear change is heard
var _left := 0.0                      # seconds of it
var _long := 1.0
var _from := 1.0                      # its pitch at the start and at the end
var _clip: Array = []


func setup(the_car: Car, which: String, bus: StringName) -> void:
	car = the_car
	engine = which
	_bus = bus
	_loops = EngineClips.ENGINES[engine].loops
	_shifts = EngineClips.ENGINES[engine].shifts
	for i in _loops.size():
		var p := _player(EngineSound.load_loop("res://audio/%s.wav" % _loops[i][0]))
		_players.append(p)
		_banks[_loops[i][2]].append(i)
	for bank in [1, 2]:
		_banks[bank].push_front(_banks[0][0])
	for s: Array in _shifts:
		_clips[s[0]] = load("res://audio/%s.wav" % s[0])
	_shift = _player(null)
	_heard.resize(_loops.size())
	_gear = car.gear
	_start_loops()


func _player(stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = _bus
	p.stream = stream
	p.volume_db = -80.0
	add_child(p)
	return p


## All at once, so they are at the same place of the crankshaft.
func _start_loops() -> void:
	for p in _players:
		p.play()


## `rpm` is where the engine should be heard, `quiet` what else turns it down (the limiter, the cockpit),
## `doppler` what its movement does to the pitch.
func drive(delta: float, rpm: float, quiet: float, doppler := 1.0) -> void:
	_load = lerpf(_load, car.throttle_in, 1.0 - exp(-settle * delta))
	if car.gear != _gear:
		if car.gear > 0 and _gear > 0 and car.speed_kmh() > 5.0:
			_start_shift(_gear, car.gear, _rpm)
		_gear = car.gear
	if _left > 0.0:
		_left -= delta * doppler
		_rpm = rpm
		# Its speeds were not exactly these: it starts where the engine was and ends where the engine is now
		_shift.pitch_scale = clampf(lerpf(rpm / float(_clip[4]), _from, clampf(_left / _long, 0.0, 1.0)), 0.5, 2.0) * doppler
	else:
		_rpm = lerpf(_rpm, rpm, 1.0 - exp(-16.0 * delta))
	_in_shift = move_toward(_in_shift, 1.0 if _left > loop_fade else 0.0, delta / loop_fade)
	_shift.volume_db = linear_to_db(maxf(sin(_in_shift * PI * 0.5) * volume * quiet, 0.0001))

	var loud := cos(_in_shift * PI * 0.5) * volume * quiet
	var w := PackedFloat32Array()
	w.resize(_loops.size())
	_weigh(_banks[1], _load, w)
	_weigh(_banks[2], 1.0 - _load, w)
	for i in _loops.size():
		_players[i].pitch_scale = clampf(_rpm / float(_loops[i][1]), 0.1, 8.0) * doppler      # all of them, or they fall out of step
		var heard := 1 if w[i] * loud > 0.0001 else 0
		if heard or _heard[i]:                        # most of them are silent and stay so
			_players[i].volume_db = linear_to_db(maxf(w[i] * loud, 0.0001))
		_heard[i] = heard


func _start_shift(from: int, to: int, rpm: float) -> void:
	var best := INF
	_clip = []
	for s: Array in _shifts:
		var off := absf(log(rpm / float(s[3]))) + 10.0 * absi(int(s[1]) - from)
		if signi(int(s[2]) - int(s[1])) == signi(to - from) and off < best:
			best = off
			_clip = s
	if _clip.is_empty():
		return
	_shift.stream = _clips[_clip[0]]
	_from = clampf(rpm / float(_clip[3]), 0.5, 2.0)
	_shift.pitch_scale = _from
	_long = _shift.stream.get_length() / _from
	_left = _long
	_shift.play()
	_start_loops()                    # nobody hears them now: a good moment to put them in step again


func _weigh(bank: Array, share: float, w: PackedFloat32Array) -> void:
	for k in bank.size() - 1:
		var low := float(_loops[bank[k]][1])
		var high := float(_loops[bank[k + 1]][1])
		if _rpm < high or k == bank.size() - 2:
			var t := clampf((_rpm - low) / (high - low), 0.0, 1.0)
			w[bank[k]] += share * (1.0 - t)
			w[bank[k + 1]] += share * t
			return
