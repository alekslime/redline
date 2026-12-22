class_name Hearing
extends Node
## How one player's car sounds from where its camera is. In the chase and on-board views you travel with the car: only
## the cockpit changes anything. The cinematic camera stands somewhere else, so the car gets quieter and duller with
## distance, moves from ear to ear, and its pitch falls as it goes past (the Doppler effect).
## The car's sounds play on two buses of its own, "Engine 1" and "Effects 1" (player two: 2), which lead to the ones
## with the volume sliders. Everything about distance happens there; only the pitch is up to each sound (`doppler`).

@export var full_within := 9.0             ## metres; nearer than this the car is as loud as in the chase view
@export var exhaust_side := 0.25           ## how much louder it is from behind than from the front
@export var dull_over := 85.0              ## metres over which the air takes most of the high notes away
@export_range(0.0, 1.0) var ear_to_ear := 0.7

const SOUND := 343.0                       ## m/s

var car: Car
var cam: Camera3D                ## the camera filming this car; null = the one of the view it is in

var inside := 0.0                ## 1 in the cockpit, a half on the bonnet; eased, so a camera change does not jump
var doppler := 1.0               ## multiply the pitch by this
var loudness := 1.0
var noise := 0.0                 ## how much wind and engine there is at the ear, 0 to 1: it drowns quiet things
var wind := 0.0                  ## the part of it that is wind

var _buses := PackedInt32Array()
var _cuts := -1


func _init(the_car: Car, film: Camera3D) -> void:
	car = the_car
	cam = film
	process_priority = -10       # before the sounds that ask
	for main: String in ["Engine", "Effects"]:
		var bus := bus_name(main)
		var i := AudioServer.get_bus_index(bus)
		if i < 0:
			i = AudioServer.bus_count
			AudioServer.add_bus(i)
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, main)
			AudioServer.add_bus_effect(i, AudioEffectLowPassFilter.new())
			AudioServer.add_bus_effect(i, AudioEffectPanner.new())
		_buses.append(i)
	_put_on_buses(false, 20000.0, 0.0)


func bus_name(main: String) -> StringName:
	return StringName("%s %d" % [main, car.player + 1])


func _process(delta: float) -> void:
	var view := (cam if cam else get_viewport().get_camera_3d()) as ChaseCamera
	var want := 0.0
	if view:
		want = 1.0 if view.mode == ChaseCamera.Mode.COCKPIT else 0.5 if view.mode == ChaseCamera.Mode.BONNET else 0.0
	inside = move_toward(inside, want, delta * 4.0)
	var filmed := view != null and view.mode == ChaseCamera.Mode.CINEMATIC
	if filmed:
		_from_afar(view, delta)
	elif _cuts >= 0:                     # back with the car
		_cuts = -1
		loudness = 1.0
		doppler = 1.0
		_put_on_buses(false, 20000.0, 0.0)
	var ear_speed := view.travel.length() if filmed else car.linear_velocity.length()
	wind = smoothstep(4.0, 20.0, ear_speed)
	var revs := clampf((car.rpm - car.idle_rpm) / maxf(car.redline_rpm - car.idle_rpm, 1.0), 0.0, 1.0)
	noise = maxf(wind, loudness * lerpf(0.35, 1.0, revs))


func _from_afar(view: ChaseCamera, delta: float) -> void:
	var ear := view.get_global_transform_interpolated()
	var to := car.get_global_transform_interpolated().origin + Vector3.UP * 0.5 - ear.origin
	var far := maxf(to.length(), 0.1)
	var way := to / far
	var going_away := (car.linear_velocity - view.travel).dot(way)
	var pitch := SOUND / (SOUND + clampf(going_away, -120.0, 120.0))
	var behind := (-car.global_basis.z).dot(way)              # 1 = it drives away from us, the exhaust towards us
	var loud := full_within / maxf(far, full_within) * (1.0 + exhaust_side * behind)
	var fresh := view.cuts != _cuts                            # another camera: nothing to glide from
	_cuts = view.cuts
	var k := 1.0 if fresh else 1.0 - exp(-14.0 * delta)
	doppler = lerpf(doppler, pitch, k)
	loudness = lerpf(loudness, loud, k)
	_put_on_buses(true, maxf(18000.0 * exp(-far / dull_over), 1200.0),
			way.dot(ear.basis.x.normalized()) * ear_to_ear * smoothstep(1.5, 8.0, far))


func _put_on_buses(filmed: bool, highest: float, pan: float) -> void:
	for i in _buses:
		AudioServer.set_bus_volume_db(i, linear_to_db(loudness))
		for e in 2:
			if AudioServer.is_bus_effect_enabled(i, e) != filmed:
				AudioServer.set_bus_effect_enabled(i, e, filmed)
		if filmed:
			(AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter).cutoff_hz = highest
			(AudioServer.get_bus_effect(i, 1) as AudioEffectPanner).pan = clampf(pan, -1.0, 1.0)
