class_name Rumble
extends Node
## Gamepad vibration for one player's car, so you feel what the car does:
## - the engine: a hum that grows with revs and throttle, a stutter on the limiter, a rough beat once it is damaged
## - gear changes: a short kick
## - the road: a fine grain at speed, kerb stripes as pulses at the pace you cross them, gravel and grass as rough noise
## - the tyres: a flutter while they slide, spin or lock, ABS as quick pulses
## - landings after a jump, crashes (strongest of all, by how hard the hit was) and scraping along a wall
## The weak motor carries the fine, quick things, the strong motor the heavy ones. Only on the gamepad that player
## drives with (GameSettings.pad_of), only while the player drives (not a computer driver, not paused), as strong as
## GameSettings.vibration says. Set `car` (game.gd does).

@export_group("Crashes and landings")
@export var crash_full := 10.0                        ## m/s lost at once that shakes as hard as it can
@export var crash_fade := 1.6                         ## how fast a crash dies away, per second (lower = longer)
@export var land_full := 7.0                          ## m/s downward on landing that thumps as hard as it can
@export_range(0.0, 1.0) var scrape := 0.55            ## weak motor while scraping along a wall or another car

@export_group("Road")
@export_range(0.0, 1.0) var grain := 0.07             ## weak motor at speed on smooth asphalt
@export_range(0.0, 1.0) var kerb := 0.8               ## both motors on the kerb stripes at speed
@export var kerb_stripe := 0.9                        ## metres from one stripe to the next
@export_range(0.0, 1.0) var rough := 0.55             ## gravel, grass and snow at speed

@export_group("Engine and tyres")
@export_range(0.0, 1.0) var idle_hum := 0.05          ## weak motor at idle: only just there
@export_range(0.0, 1.0) var engine_hum := 0.4         ## weak motor at the redline
@export_range(0.0, 1.0) var limiter := 0.45           ## stutter on the rev limiter
@export_range(0.0, 1.0) var shift_kick := 0.5         ## strong motor for a moment on a gear change
@export_range(0.0, 1.0) var slide := 0.6              ## weak motor with the tyres fully sliding or spinning
@export_range(0.0, 1.0) var abs_pulse := 0.5          ## ABS working
@export_range(0.0, 1.0) var wrecked := 0.3            ## strong motor beat with the engine wrecked (car_damage.gd)

var car: Car

var _crash := 0.0           # strong motor from the last crash, dying away
var _crash_buzz := 0.0      # weak motor of it, gone sooner
var _thump := 0.0           # landing
var _kick := 0.0            # gear change
var _scraping := 0.0        # seconds left of the wall scrape
var _gear := 1
var _fall := 0.0            # downward speed while in the air
var _stripes := 0.0         # metres along the kerb, for its pulses
var _beat := 0.0            # engine turns, for the beat of a damaged engine
var _was_on := false
var _player := 0            # kept, as the car can be gone before this when the circuit changes


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS          # so it can stop when the game pauses
	car.hit.connect(_on_hit)


func _exit_tree() -> void:
	_stop()


func _on_hit(strength: float, _towards: Vector3) -> void:
	var hard := clampf(strength / crash_full, 0.0, 1.0)
	_crash = maxf(_crash, sqrt(hard))                  # small knocks are felt too, big ones hit the stop
	_crash_buzz = maxf(_crash_buzz, hard)
	_scraping = 0.25


func _process(delta: float) -> void:
	var level: float = GameSettings.VIBRATION_STRENGTH[GameSettings.vibration2 if car.player == 1 else GameSettings.vibration]
	_player = car.player
	if level <= 0.0 or get_tree().paused or car.driver != null or not car.is_inside_tree():
		_stop()
		return
	_crash = move_toward(_crash, 0.0, delta * crash_fade)
	_crash_buzz = move_toward(_crash_buzz, 0.0, delta * crash_fade * 2.5)
	_thump = move_toward(_thump, 0.0, delta * 5.0)
	_kick = move_toward(_kick, 0.0, delta * 9.0)
	_scraping = maxf(_scraping - delta, 0.0)
	var now := Time.get_ticks_msec() / 1000.0
	var speed := car.linear_velocity.length()
	var fast := clampf(speed / 30.0, 0.0, 1.0)
	var weak := 0.0
	var strong := 0.0

	# --- Engine ---
	var revs := clampf((car.rpm - car.idle_rpm) / maxf(car.redline_rpm - car.idle_rpm, 1.0), 0.0, 1.0)
	# A faint hum at idle that builds toward the redline, most of all under throttle
	var hum := lerpf(idle_hum, engine_hum, pow(revs, 1.6)) * (0.75 + 0.25 * car.throttle_in)
	weak = _add(weak, hum * (0.9 + 0.1 * sin(Time.get_ticks_msec() * 0.001 * car.rpm / 60.0 * TAU)))
	strong = _add(strong, engine_hum * 0.35 * pow(revs, 3.0) * car.throttle_in)     # a deep shake near the top
	if car.throttle_in > 0.5 and car.rpm > car.redline_rpm * 0.98:
		weak = _add(weak, limiter * (0.5 + 0.5 * signf(sin(now * TAU * 14.0))))
	if car.damage and car.damage.engine > 0.3:
		_beat += delta * car.rpm / 60.0 * 0.5
		var miss := 1.0 if fmod(_beat, 3.0) < 0.35 else 0.0       # a cylinder that misfires every few turns
		strong = _add(strong, wrecked * clampf((car.damage.engine - 0.3) / 0.7, 0.0, 1.0) * miss)
	if car.gear != _gear:
		if car.gear > 0 and _gear > 0:
			_kick = 1.0
		_gear = car.gear
	strong = _add(strong, shift_kick * _kick * (0.5 + 0.5 * car.throttle_in))

	# --- Road ---
	var on_kerb := 0
	var off_road := 0
	var sliding := 0.0
	for w: VehicleWheel3D in car.wheels():
		if not w.is_in_contact():
			continue
		if car.is_on_kerb(w):
			on_kerb += 1
		elif not car.is_on_road(w):
			off_road += 1
		sliding = maxf(sliding, 1.0 - w.get_skidinfo())
	if car.contacts > 0:
		weak = _add(weak, grain * fast * (0.7 + 0.3 * randf()))
	if on_kerb > 0:
		_stripes += speed * delta
		var stripe := 1.0 if fmod(_stripes, kerb_stripe) < kerb_stripe * 0.5 else 0.25
		var k := kerb * clampf(speed / 15.0, 0.0, 1.0) * stripe * (0.6 + 0.2 * on_kerb)
		weak = _add(weak, k)
		strong = _add(strong, k * 0.6)
	if off_road > 0:
		var r := rough * clampf(speed / 18.0, 0.15, 1.0) * (0.5 + 0.5 * randf()) * (0.6 + 0.1 * off_road)
		weak = _add(weak, r)
		strong = _add(strong, r * 0.7)

	# --- Tyres ---
	if speed > 3.0 and sliding > 0.2:
		weak = _add(weak, slide * clampf((sliding - 0.2) / 0.6, 0.0, 1.0) * (0.75 + 0.25 * sin(now * TAU * 9.0)))
	if car.spinning:
		weak = _add(weak, slide * 0.7 * (0.6 + 0.4 * randf()))
	if car.abs_active:
		weak = _add(weak, abs_pulse * (1.0 if fmod(now * 12.0, 1.0) < 0.5 else 0.1))
		strong = _add(strong, abs_pulse * 0.3)

	# --- In the air and landing ---
	if car.contacts == 0:
		_fall = maxf(_fall, -car.linear_velocity.y)
	elif _fall > 0.0:
		_thump = maxf(_thump, clampf(_fall / land_full, 0.0, 1.0))
		_fall = 0.0
	strong = _add(strong, _thump)
	weak = _add(weak, _thump * 0.5)

	# --- Crashes ---
	strong = _add(strong, _crash)
	weak = _add(weak, _crash_buzz)
	if _scraping > 0.0 and speed > 2.0:
		weak = _add(weak, scrape * clampf(speed / 15.0, 0.3, 1.0) * (0.6 + 0.4 * randf()))
	if car.tumbling > 0.0 and car.contacts == 0:
		strong = _add(strong, 0.15)

	weak = clampf(weak * level, 0.0, 1.0)
	strong = clampf(strong * level, 0.0, 1.0)
	if weak < 0.02 and strong < 0.02:
		_stop()
		return
	for pad in _pads():
		Input.start_joy_vibration(pad, weak, strong, 0.1)
	_was_on = true


## Two things shaking at once: more than either, never past full.
func _add(a: float, b: float) -> float:
	b = clampf(b, 0.0, 1.0)
	return 1.0 - (1.0 - a) * (1.0 - b)


func _stop() -> void:
	if not _was_on:
		return
	_was_on = false
	for pad in _pads():
		Input.stop_joy_vibration(pad)


func _pads() -> Array[int]:
	var mine: int = GameSettings.pad_of[_player] if _player < GameSettings.pad_of.size() else -2
	var out: Array[int] = []
	if mine == -1:
		out.assign(Input.get_connected_joypads())
	elif mine >= 0:
		out.append(mine)
	return out
