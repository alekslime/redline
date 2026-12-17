class_name TireSqueal
extends Node
## Tire squeal + skid scrub for the car. It follows cornering load (sideways g) at high speed, so the
## squeal builds while you hold a fast turn and fades when you straighten out, like real life.
## Wheel skid info and sideways sliding also add to it.
## Cornering squeal only plays at high speed (see squeal_start_speed_kmh); drifts squeal from lower down. Front and rear tires have separate voices.
## Needs res://audio/tire_squeal.wav and res://audio/tire_scrub.wav. Set `car` (test_track.gd does).

@export var car: Car
@export var squeal_path := "res://audio/tire_squeal.wav"
@export var scrub_path := "res://audio/tire_scrub.wav"

@export_group("Sound")
@export_range(0.0, 1.5) var squeal_volume := 0.3
@export_range(0.0, 1.5) var scrub_volume := 0.15
@export var squeal_start_speed_kmh := 150.0    ## below this speed there is no cornering squeal (drifts squeal anyway)
@export var squeal_full_speed_kmh := 170.0    ## at and above this speed the squeal is fully allowed
@export var drift_min_speed_kmh := 120.0       ## sideways sliding squeals from this speed (matches the smoke)
@export var front_pitch := 1.0                ## 1.0 = the original recording's pitch
@export var rear_pitch := 1.0
@export var speed_pitch_range := 0.0          ## optional: raises the note with speed (0 = off)

@export_group("Sensitivity")
@export var corner_g_start := 3.8             ## sideways g where squeal begins (raise = needs harder cornering)
@export var corner_g_full := 4.5              ## sideways g where squeal is at full strength
@export var build_up_rate := 4.0              ## higher = squeal starts faster (lower = needs a longer sustained turn)
@export var fade_out_rate := 3.0              ## higher = squeal stops faster after you straighten out
@export_range(0.0, 1.0) var squeal_start := 0.15   ## final shaping of the squeal volume curve
@export_range(0.0, 1.0) var squeal_full := 0.7
@export var lateral_slip_start := 0.18        ## sideways speed / forward speed where the car counts as sliding
@export var lateral_slip_range := 0.35
@export var brake_lockup := 0.0           ## squeal under very hard braking at high speed (0 = off)

const BUS_NAME := "Master"

var _front_player: AudioStreamPlayer
var _rear_player: AudioStreamPlayer
var _scrub_player: AudioStreamPlayer
var _front := 0.0
var _rear := 0.0
var cornering_g := 0.0        ## sideways g right now (shown on the test track HUD for tuning)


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
	# Cornering load: sideways acceleration = forward speed x yaw rate
	var yaw := car.angular_velocity.dot(car.global_transform.basis.y)
	var lat_g := absf(yaw * along) / 9.81
	cornering_g = lat_g
	var corner := clampf((lat_g - corner_g_start) / maxf(corner_g_full - corner_g_start, 0.01), 0.0, 1.0)

	var rear_target := maxf(maxf(rear_skid, slide), corner * 0.85)
	var front_target := maxf(front_skid, corner)

	# Optional extra: lockup squeal under very hard braking
	if brake_lockup > 0.0 and Input.get_action_strength("brake") > 0.9 and fwd.dot(v) > 0.0:
		front_target = maxf(front_target, brake_lockup)

	var gate := smoothstep(squeal_start_speed_kmh / 3.6, squeal_full_speed_kmh / 3.6, speed)
	front_target *= gate
	rear_target *= gate
	# A drift squeals even at low speed
	var drift_gate := smoothstep(drift_min_speed_kmh / 3.6, (drift_min_speed_kmh + 15.0) / 3.6, speed)
	rear_target = maxf(rear_target, slide * drift_gate)

	# Only dry asphalt makes a tyre sing
	var sing := car.road_share * (1.0 - 0.75 * car.wetness)
	front_target *= sing
	rear_target *= sing

	# Needs a sustained turn to build up, and lingers a moment after you straighten out
	_front = lerpf(_front, front_target, 1.0 - exp(-(build_up_rate if front_target > _front else fade_out_rate) * delta))
	_rear = lerpf(_rear, rear_target, 1.0 - exp(-(build_up_rate if rear_target > _rear else fade_out_rate) * delta))

	var speed_t := clampf(speed / 60.0, 0.0, 1.0)
	var speed_pitch := 1.0 + speed_pitch_range * speed_t
	_set_voice(_front_player, _front, front_pitch * speed_pitch, squeal_volume)
	_set_voice(_rear_player, _rear, rear_pitch * speed_pitch, squeal_volume)

	# Scrub: gravelly texture under moderate and heavy slip
	var scrub := smoothstep(0.3, 0.8, maxf(_front, _rear))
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
