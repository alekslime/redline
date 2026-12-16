class_name EngineSound
extends Node
## Sample-based engine sound built from your engine_capture recording.
## 12 seamless loops (idle, free-rev, on-throttle pulls, off-throttle decel) are blended by rpm,
## pitch-matched, and cross-faded between the on-throttle and off-throttle banks by the throttle.
## Put all engine_*.wav files in res://audio/ and set `car` (test_track.gd already does).

@export var car: Car
@export var audio_dir := "res://audio/"
## Car rpm that should sound like the top of the recording (the shift point of the pulls).
## Raise it if the engine sounds too high-pitched at speed, lower it if it sounds too low.
@export var rpm_at_top_pitch := 7000.0

@export_group("Sound")
@export_range(0.0, 1.0) var volume_idle := 0.4
@export_range(0.0, 1.0) var volume_full := 0.9
@export_range(0.0, 1.0) var off_throttle_level := 0.45   ## how loud it is when you lift off
@export var min_pitch := 0.5
@export var max_pitch := 2.0
@export var filter_closed_hz := 9000.0
@export var filter_open_hz := 20000.0

## [file name, base pitch of the loop in Hz, bank: 0 = both, 1 = on-throttle, 2 = off-throttle]
const LOOPS := [
	["idle", 10.2, 0],
	["free28", 28.63, 0],
	["free52", 52.49, 0],
	["on36", 35.91, 1],
	["on38", 38.21, 1],
	["on45", 45.01, 1],
	["on48", 47.87, 1],
	["on50", 50.31, 1],
	["off33", 33.21, 2],
	["off36", 35.63, 2],
	["off41", 41.27, 2],
	["off47", 47.34, 2],
]
const TOP_PITCH := 52.5   ## base pitch (Hz) that rpm_at_top_pitch maps to
const BUS_NAME := "EngineBus"

var _players: Array[AudioStreamPlayer] = []
var _on_list: Array[int] = []
var _off_list: Array[int] = []
var _lowpass: AudioEffectLowPassFilter
var _rpm_smooth := 1000.0
var _load := 0.0


func _ready() -> void:
	_setup_bus()
	for i in LOOPS.size():
		var p := AudioStreamPlayer.new()
		p.stream = _load_loop(audio_dir + "engine_%s.wav" % LOOPS[i][0])
		p.bus = BUS_NAME
		p.volume_db = -80.0
		add_child(p)
		_players.append(p)
		if p.stream:
			p.play()
		var bank: int = LOOPS[i][2]
		if bank == 0 or bank == 1:
			_on_list.append(i)
		if bank == 0 or bank == 2:
			_off_list.append(i)
	_on_list.sort_custom(func(a: int, b: int) -> bool: return float(LOOPS[a][1]) < float(LOOPS[b][1]))
	_off_list.sort_custom(func(a: int, b: int) -> bool: return float(LOOPS[a][1]) < float(LOOPS[b][1]))


func _process(delta: float) -> void:
	if car == null or _players.size() < LOOPS.size():
		return

	# Free-rev when nearly stopped so the throttle is audible before the car moves
	var r := car.rpm
	var slow := clampf(1.0 - car.speed_kmh() / 15.0, 0.0, 1.0)
	r = lerpf(r, maxf(r, lerpf(car.idle_rpm, 4500.0, car.throttle_in)), slow)
	_rpm_smooth = lerpf(_rpm_smooth, r, 1.0 - exp(-12.0 * delta))
	var target_load := car.throttle_in
	var rate := 14.0 if target_load > _load else 7.0
	_load = lerpf(_load, target_load, 1.0 - exp(-rate * delta))

	var rpm := _rpm_smooth
	var rpm_t := clampf((rpm - car.idle_rpm) / (car.redline_rpm - car.idle_rpm), 0.0, 1.0)
	var bt := clampf(rpm / rpm_at_top_pitch * TOP_PITCH, 3.0, 80.0)   # target base pitch

	var w := PackedFloat32Array()
	w.resize(LOOPS.size())
	w.fill(0.0)
	_add_weights(_on_list, bt, _load, w)
	_add_weights(_off_list, bt, 1.0 - _load, w)

	var amp := lerpf(volume_idle, volume_full, rpm_t) * lerpf(off_throttle_level, 1.0, _load)
	for i in LOOPS.size():
		var p := _players[i]
		p.pitch_scale = clampf(bt / float(LOOPS[i][1]), min_pitch, max_pitch)
		p.volume_db = linear_to_db(maxf(sqrt(w[i]) * amp, 0.0001))   # equal-power blend

	var open := clampf(_load * 0.6 + rpm_t * 0.4, 0.0, 1.0)
	_lowpass.cutoff_hz = lerpf(filter_closed_hz, filter_open_hz, open)


## Spreads `mult` of weight over the two loops (sorted by pitch) that surround target pitch `bt`.
func _add_weights(list: Array[int], bt: float, mult: float, w: PackedFloat32Array) -> void:
	if mult <= 0.0 or list.is_empty():
		return
	var first: int = list[0]
	var last: int = list[list.size() - 1]
	if bt <= float(LOOPS[first][1]):
		w[first] += mult
		return
	if bt >= float(LOOPS[last][1]):
		w[last] += mult
		return
	var lb := log(bt)
	for k in list.size() - 1:
		var a: int = list[k]
		var b: int = list[k + 1]
		var la := log(float(LOOPS[a][1]))
		var lc := log(float(LOOPS[b][1]))
		if lb >= la and lb <= lc:
			var t := (lb - la) / maxf(lc - la, 0.0001)
			w[a] += mult * (1.0 - t)
			w[b] += mult * t
			return


@warning_ignore("integer_division")
func _load_loop(path: String) -> AudioStream:
	var s := load(path) as AudioStreamWAV
	if s == null:
		push_error("EngineSound: could not load %s (is it in res://audio/ ?)" % path)
		return null
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	var bytes_per_frame := (2 if s.format == AudioStreamWAV.FORMAT_16_BITS else 1) * (2 if s.stereo else 1)
	s.loop_end = s.data.size() / bytes_per_frame
	return s


func _setup_bus() -> void:
	var idx := AudioServer.get_bus_index(BUS_NAME)
	if idx == -1:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, BUS_NAME)
		AudioServer.add_bus_effect(idx, AudioEffectLowPassFilter.new())
	_lowpass = AudioServer.get_bus_effect(idx, 0) as AudioEffectLowPassFilter
