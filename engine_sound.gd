class_name EngineSound
extends Node
## Sample-based engine sound: 3 looped recordings blended by rpm, all pitch-matched,
## with a throttle-controlled low-pass filter (closed throttle = muffled, open = bright).
## Put engine_low.wav / engine_mid.wav / engine_high.wav in res://audio/ and set `car`.

@export var car: Car
@export_file("*.wav", "*.ogg") var low_path := "res://audio/engine_low.wav"
@export_file("*.wav", "*.ogg") var mid_path := "res://audio/engine_mid.wav"
@export_file("*.wav", "*.ogg") var high_path := "res://audio/engine_high.wav"

## Natural pitch (Hz) of each loop, measured from the files. Used to match their pitches.
@export var loop_pitches := Vector3(42.9, 64.8, 76.3)

@export_group("Sound")
@export_range(0.0, 1.0) var volume_idle := 0.35
@export_range(0.0, 1.0) var volume_full := 0.8
@export var pitch_idle := 0.8                 ## overall pitch at idle (1.0 = original recording)
@export var pitch_curve := 0.6                ## <1 compresses the pitch range; lower = less chipmunk at high rpm
@export var filter_closed_hz := 2200.0        ## cutoff when off the throttle
@export var filter_open_hz := 16000.0         ## cutoff at full throttle

const REF_PITCH := 60.0
const BUS_NAME := "EngineBus"

var _players: Array[AudioStreamPlayer] = []
var _lowpass: AudioEffectLowPassFilter
var _rpm_smooth := 1000.0
var _load := 0.0


func _ready() -> void:
	_setup_bus()
	for path in [low_path, mid_path, high_path]:
		var p := AudioStreamPlayer.new()
		p.stream = _load_loop(path)
		p.bus = BUS_NAME
		p.volume_db = -80.0
		add_child(p)
		_players.append(p)
		if p.stream:
			p.play()


func _process(delta: float) -> void:
	if car == null or _players.size() < 3:
		return

	# Free-rev when nearly stopped so throttle is audible before the car moves
	var r := car.rpm
	var slow := clampf(1.0 - car.speed_kmh() / 15.0, 0.0, 1.0)
	r = lerpf(r, maxf(r, lerpf(car.idle_rpm, 4000.0, car.throttle_in)), slow)
	_rpm_smooth = lerpf(_rpm_smooth, r, 1.0 - exp(-12.0 * delta))
	_load = lerpf(_load, car.throttle_in, 1.0 - exp(-8.0 * delta))

	var rpm := _rpm_smooth
	var rpm_t := clampf((rpm - car.idle_rpm) / 6500.0, 0.0, 1.0)

	# Overall pitch (relative to the reference loop), compressed so high revs don't squeak
	var g := pitch_idle * pow(maxf(rpm, 500.0) / 1000.0, pitch_curve)
	var out_hz := REF_PITCH * g
	var natural := [loop_pitches.x, loop_pitches.y, loop_pitches.z]

	# Crossfade weights by rpm
	var w_low := 1.0 - smoothstep(1500.0, 4000.0, rpm)
	var w_mid := smoothstep(1500.0, 3500.0, rpm) * (1.0 - smoothstep(4500.0, 6500.0, rpm))
	var w_high := smoothstep(4000.0, 6500.0, rpm)
	var weights := [w_low, w_mid, w_high]
	var total := maxf(w_low + w_mid + w_high, 0.001)

	var amp := lerpf(volume_idle, volume_full, rpm_t) * (0.55 + 0.45 * _load)
	for i in 3:
		var p := _players[i]
		p.pitch_scale = maxf(out_hz / float(natural[i]), 0.05)
		var w := sqrt(float(weights[i]) / total)      # equal-power crossfade
		p.volume_db = linear_to_db(maxf(w * amp, 0.0001))

	# Throttle opens the filter; higher revs also brighten it
	var open := clampf(_load * 0.8 + rpm_t * 0.4, 0.0, 1.0)
	_lowpass.cutoff_hz = lerpf(filter_closed_hz, filter_open_hz, open)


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
