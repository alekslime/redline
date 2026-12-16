class_name TireSqueal
extends Node
## Tire squeal + skid scrub for the car. Loudness follows how far the tires are past their grip,
## measured from the wheels' own skid info and from the car's sideways slide.
## Front and rear tires squeal separately: understeer is a lower note, oversteer a higher one.
## Needs res://audio/tire_squeal.wav and res://audio/tire_scrub.wav. Set `car` (test_track.gd does).

@export var car: Car
@export var squeal_path := "res://audio/tire_squeal.wav"
@export var scrub_path := "res://audio/tire_scrub.wav"

@export_group("Sound")
@export_range(0.0, 1.5) var squeal_volume := 0.7
@export_range(0.0, 1.5) var scrub_volume := 0.5
@export var min_speed := 3.0                  ## m/s; no squeal when almost stopped
@export var front_pitch := 0.88
@export var rear_pitch := 1.08
@export var speed_pitch_range := 0.25         ## how much faster driving raises the note

@export_group("Sensitivity")
@export_range(0.0, 1.0) var squeal_start := 0.25   ## slip where squeal begins to fade in (higher = later)
@export_range(0.0, 1.0) var squeal_full := 0.8
@export var lateral_slip_start := 0.10        ## sideways speed / forward speed where the car counts as sliding
@export var lateral_slip_range := 0.30
@export var launch_chirp := 0.35              ## squeal when launching hard in 1st gear (0 = off)
@export var brake_lockup := 0.4               ## squeal under very hard braking at speed (0 = off)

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

	# Optional extras: hard launch and brake lockup
	if launch_chirp > 0.0 and car.gear == 1 and car.throttle_in > 0.9 and speed < 9.0 and speed > 0.5:
		rear_target = maxf(rear_target, launch_chirp * (1.0 - speed / 9.0))
	if brake_lockup > 0.0 and Input.get_action_strength("brake") > 0.9 and along > 20.0 and fwd.dot(v) > 0.0:
		front_target = maxf(front_target, brake_lockup * clampf((along - 20.0) / 30.0, 0.0, 1.0))

	var gate := smoothstep(min_speed * 0.5, min_speed * 2.5, speed)
	front_target *= gate
	rear_target *= gate

	# Quick to start squealing, slower to let go
	_front = lerpf(_front, front_target, 1.0 - exp(-(24.0 if front_target > _front else 7.0) * delta))
	_rear = lerpf(_rear, rear_target, 1.0 - exp(-(24.0 if rear_target > _rear else 7.0) * delta))

	var speed_t := clampf(speed / 60.0, 0.0, 1.0)
	var speed_pitch := 1.0 + speed_pitch_range * (speed_t - 0.4)
	_set_voice(_front_player, _front, front_pitch * speed_pitch, squeal_volume)
	_set_voice(_rear_player, _rear, rear_pitch * speed_pitch, squeal_volume)

	# Scrub: gravelly texture under moderate and heavy slip
	var scrub := smoothstep(0.12, 0.6, maxf(_front, _rear))
	_scrub_player.volume_db = linear_to_db(maxf(scrub * scrub_volume, 0.0001))
	_scrub_player.pitch_scale = 0.9 + 0.3 * speed_t


func _set_voice(p: AudioStreamPlayer, slip: float, pitch: float, vol: float) -> void:
	var a := smoothstep(squeal_start, squeal_full, slip)
	p.volume_db = linear_to_db(maxf(a * a * vol, 0.0001))
	# A little extra pitch as slip builds gives it that rising-then-steady squeal character
	p.pitch_scale = maxf(pitch * (0.97 + 0.08 * slip), 0.1)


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
