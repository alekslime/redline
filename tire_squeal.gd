class_name TireSqueal
extends Node
## Tire squeal + skid scrub for the car. Loudness follows how far the tires are past their grip,
## measured from the wheels' own skid info and from the car's sideways slide.
## It only plays at high speed (see squeal_start_speed_kmh). Front and rear tires have separate voices.
## Needs res://audio/tire_squeal.wav and res://audio/tire_scrub.wav. Set `car` (test_track.gd does).

@export var car: Car
@export var squeal_path := "res://audio/tire_squeal.wav"
@export var scrub_path := "res://audio/tire_scrub.wav"

@export_group("Sound")
@export_range(0.0, 1.5) var squeal_volume := 0.7
@export_range(0.0, 1.5) var scrub_volume := 0.5
@export var squeal_start_speed_kmh := 90.0    ## below this speed there is no squeal at all
@export var squeal_full_speed_kmh := 150.0    ## at and above this speed the squeal is fully allowed
@export var front_pitch := 1.0                ## 1.0 = the original recording's pitch
@export var rear_pitch := 1.0
@export var speed_pitch_range := 0.0          ## optional: raises the note with speed (0 = off)

@export_group("Sensitivity")
@export_range(0.0, 1.0) var squeal_start := 0.5    ## tire slip where squeal begins to fade in (higher = later)
@export_range(0.0, 1.0) var squeal_full := 0.9
@export var lateral_slip_start := 0.18        ## sideways speed / forward speed where the car counts as sliding
@export var lateral_slip_range := 0.35
@export var brake_lockup := 0.75              ## squeal under very hard braking at high speed (0 = off)

const BUS_NAME := "Master"

var _front_player: AudioStreamPlayer
var _rear_player: AudioStreamPlayer
var _scrub_player: AudioStreamPlayer
var _front := 0.0
var _rear := 0.0


func _ready() -> void:
	var squeal := _load_loop(squeal_path)
	var scrub := _load_loop(scrub_path)
	_front_player = _make_player(squeal)
	_rear_player = _make_player(squeal)
	_scrub_player = _make_player(scrub)
	# Start the two squeal voices at different points so they don't sound like one doubled note
	if squeal:
		_rear_player.play(squeal.get_length() * 0.5)


func _process(delta: float) -> void:
	if car == null or _scrub_player == null:
		return

	var v := car.linear_velocity
	var fwd := -car.global_transform.basis.z
	var right := car.global_transform.basis.x
	var speed := v.length()
	var lat := absf(right.dot(v))
	var along := absf(fwd.dot(v))

	# --- Slip per axle ---
	var front_skid := 0.0
	var rear_skid := 0.0
	for child in car.get_children():
		var w := child as VehicleWheel3D
		if w == null or not w.is_in_contact():
			continue
		var s := 1.0 - clampf(w.get_skidinfo(), 0.0, 1.0)
		if w.use_as_steering:
			front_skid = maxf(front_skid, s)
		else:
			rear_skid = maxf(rear_skid, s)

	# The car sliding sideways is mostly the rear letting go
	var slide := clampf((lat / (along + 2.0) - lateral_slip_start) / lateral_slip_range, 0.0, 1.0)
	var rear_target := maxf(rear_skid, slide)
	var front_target := front_skid

	# Optional extra: lockup squeal under very hard braking
	if brake_lockup > 0.0 and Input.get_action_strength("brake") > 0.9 and fwd.dot(v) > 0.0:
		front_target = maxf(front_target, brake_lockup)

	var gate := smoothstep(squeal_start_speed_kmh / 3.6, squeal_full_speed_kmh / 3.6, speed)
	front_target *= gate
	rear_target *= gate

	# Quick to start squealing, slower to let go
	_front = lerpf(_front, front_target, 1.0 - exp(-(24.0 if front_target > _front else 7.0) * delta))
	_rear = lerpf(_rear, rear_target, 1.0 - exp(-(24.0 if rear_target > _rear else 7.0) * delta))

	var speed_t := clampf(speed / 60.0, 0.0, 1.0)
	var speed_pitch := 1.0 + speed_pitch_range * speed_t
	_set_voice(_front_player, _front, front_pitch * speed_pitch, squeal_volume)
	_set_voice(_rear_player, _rear, rear_pitch * speed_pitch, squeal_volume)

	# Scrub: gravelly texture under moderate and heavy slip
	var scrub := smoothstep(0.35, 0.85, maxf(_front, _rear))
	_scrub_player.volume_db = linear_to_db(maxf(scrub * scrub_volume, 0.0001))
	_scrub_player.pitch_scale = 1.0


func _set_voice(p: AudioStreamPlayer, slip: float, pitch: float, vol: float) -> void:
	var a := smoothstep(squeal_start, squeal_full, slip)
	p.volume_db = linear_to_db(maxf(a * a * vol, 0.0001))
	p.pitch_scale = maxf(pitch, 0.1)


func _make_player(stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = BUS_NAME
	p.volume_db = -80.0
	add_child(p)
	if stream:
		p.play()
	return p


@warning_ignore("integer_division")
func _load_loop(path: String) -> AudioStreamWAV:
	var s := load(path) as AudioStreamWAV
	if s == null:
		push_error("TireSqueal: could not load %s (is it in res://audio/ ?)" % path)
		return null
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	var bytes_per_frame := (2 if s.format == AudioStreamWAV.FORMAT_16_BITS else 1) * (2 if s.stereo else 1)
	s.loop_end = s.data.size() / bytes_per_frame
	return s
