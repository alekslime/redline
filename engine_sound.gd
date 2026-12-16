class_name EngineSound
extends AudioStreamPlayer
## Synthesized engine note, generated live from the car's rpm + throttle.
## No audio files needed. Add as a child of any node and set `car`.

@export var car: Car
@export var cylinders := 8                    ## 4 = buzzy, 6 = smooth, 8 = deep rumble, 12 = shriek
@export_range(0.0, 1.0) var volume_idle := 0.25
@export_range(0.0, 1.0) var volume_full := 0.6
@export var mix_rate := 22050.0

var _playback: AudioStreamGeneratorPlayback
var _phase := 0.0        # firing phase (0..1)
var _crank := 0.0        # crank phase, gives the engine a slight "lope"
var _lp := 0.0           # low-pass filter state
var _rpm_smooth := 1000.0
var _load := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = mix_rate
	gen.buffer_length = 0.1
	stream = gen
	play()
	_playback = get_stream_playback() as AudioStreamGeneratorPlayback


func _process(delta: float) -> void:
	if car == null or _playback == null:
		return

	# Free-rev when nearly stopped: throttle raises rpm even if the car isn't moving yet
	var r := car.rpm
	var slow := clampf(1.0 - car.speed_kmh() / 15.0, 0.0, 1.0)
	r = lerpf(r, maxf(r, lerpf(car.idle_rpm, 4000.0, car.throttle_in)), slow)

	_rpm_smooth = lerpf(_rpm_smooth, r, 1.0 - exp(-20.0 * delta))
	_load = lerpf(_load, car.throttle_in, 1.0 - exp(-10.0 * delta))

	var frames := _playback.get_frames_available()
	if frames <= 0:
		return

	var firing_hz := _rpm_smooth / 60.0 * (cylinders * 0.5)   # 4-stroke engine
	var step := firing_hz / mix_rate
	var crank_step := _rpm_smooth / 60.0 / mix_rate
	var rpm_t := clampf((_rpm_smooth - car.idle_rpm) / 6500.0, 0.0, 1.0)
	var amp := lerpf(volume_idle, volume_full, rpm_t) * (0.5 + 0.5 * _load)
	var bright := 0.18 + 0.5 * _load + 0.2 * rpm_t           # low-pass cutoff: open throttle = brighter
	var noise_amt := 0.05 + 0.15 * _load

	var buf := PackedVector2Array()
	buf.resize(frames)
	for i in frames:
		_phase += step
		if _phase >= 1.0:
			_phase -= 1.0
		_crank += crank_step
		if _crank >= 1.0:
			_crank -= 1.0

		var p := _phase * TAU
		var s := sin(p) + 0.6 * sin(2.0 * p) + 0.4 * sin(3.0 * p) + 0.25 * sin(4.0 * p) + 0.15 * sin(5.0 * p)
		s += pow(1.0 - _phase, 6.0) * 1.2                      # sharp exhaust pulse per firing
		s += _rng.randf_range(-1.0, 1.0) * noise_amt           # intake / mechanical noise
		s *= 1.0 + 0.12 * sin(_crank * TAU)                    # idle lope

		_lp += (s - _lp) * bright
		var out := clampf(_lp * amp * 0.5, -1.0, 1.0)
		buf[i] = Vector2(out, out)

	_playback.push_buffer(buf)
