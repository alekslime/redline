class_name WorldSounds
extends Node3D
## The sound of the place: the crowd in the grandstands (where people really sit, see Crowd.places), their cheer at
## the start and the flag, birds by day, crickets at night and thunder in the rain. Recordings made by
## tools/make_sounds.py. test_track.gd makes one for a circuit and tells it the weather.

@export var crowd_volume := 0.9
@export var cheer_volume := 0.9
@export var nature_volume := 0.22
@export var thunder_volume := 0.8
@export var spot_radius := 130.0            ## metres; people closer together than this share one sound
@export var most_spots := 10

var crowd: Crowd

var _spots: Array[AudioStreamPlayer3D] = []
var _cheers: Array[AudioStreamPlayer3D] = []
var _birds := AudioStreamPlayer.new()
var _crickets := AudioStreamPlayer.new()
var _thunder := AudioStreamPlayer.new()
var _thunder_in := 0.0                     # seconds to the next thunder; 0 = no thunder in this weather
var _rain := 0.0
var _crowd_share := 1.0


func _ready() -> void:
	var loop := _loop("res://audio/fx/crowd.ogg")
	var cheer := load("res://audio/fx/cheer.ogg") as AudioStream
	for spot in _gather():
		var p := _spot_player(Vector3(spot.x, spot.y, spot.z), spot.w, loop)
		p.play(randf() * loop.get_length())
		_spots.append(p)
		var c := _spot_player(Vector3(spot.x, spot.y, spot.z), spot.w, cheer)
		_cheers.append(c)
	for p: AudioStreamPlayer in [_birds, _crickets, _thunder]:
		p.bus = &"World"
		p.volume_db = -80.0
		add_child(p)
	_birds.stream = _loop("res://audio/fx/birds.ogg")
	_crickets.stream = _loop("res://audio/fx/crickets.ogg")
	_birds.play()
	_crickets.play()


## People closer than spot_radius are heard from one place, as loud as there are many of them.
func _gather() -> Array[Vector4]:
	var places: Array[Vector4] = crowd.places.duplicate() if crowd else []
	places.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.w > b.w)
	var spots: Array[Vector4] = []
	for p in places:
		var joined := false
		for i in spots.size():
			if Vector3(p.x, p.y, p.z).distance_to(Vector3(spots[i].x, spots[i].y, spots[i].z)) < spot_radius:
				spots[i].w += p.w
				joined = true
				break
		if not joined and spots.size() < most_spots:
			spots.append(p)
	return spots


func _spot_player(at: Vector3, people: float, stream: AudioStream) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = &"World"
	p.position = at + Vector3.UP * 4.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.unit_size = clampf(people / 60.0, 8.0, 40.0)          # a big stand carries further
	p.max_distance = 500.0
	p.pitch_scale = randf_range(0.96, 1.04)                 # so two stands are not one doubled recording
	p.panning_strength = 0.6
	add_child(p)
	return p


## The look's weather: rain thins the crowd and brings thunder; night swaps the birds for crickets; snow quiets both.
func set_weather(look: LookPreset) -> void:
	var night := look.floodlights > 0.0          # the lamps are on only at night
	_rain = look.rain
	_crowd_share = lerpf(1.0, 0.6, look.rain)
	for p in _spots:
		p.volume_db = linear_to_db(crowd_volume * _crowd_share)
	var quiet := 1.0 - maxf(look.rain * 0.8, look.snow * 0.9)
	_birds.volume_db = linear_to_db(maxf(nature_volume * quiet * (0.0 if night else 1.0), 0.0001))
	_crickets.volume_db = linear_to_db(maxf(nature_volume * quiet * (1.0 if night else 0.0), 0.0001))
	_thunder_in = randf_range(8.0, 25.0) if look.rain > 0.5 else 0.0


## The grandstands roar: at the green light and when a player takes the flag.
func cheer() -> void:
	for p in _cheers:
		p.volume_db = linear_to_db(cheer_volume * _crowd_share)
		p.pitch_scale = randf_range(0.95, 1.05)
		p.play(randf() * 0.4)


func _process(delta: float) -> void:
	if _thunder_in <= 0.0:
		return
	_thunder_in -= delta
	if _thunder_in <= 0.0:
		_thunder.stream = load("res://audio/fx/thunder_%d.ogg" % (randi() % 3))
		_thunder.volume_db = linear_to_db(thunder_volume * randf_range(0.5, 1.0) * _rain)
		_thunder.pitch_scale = randf_range(0.9, 1.05)
		_thunder.play()
		_thunder_in = randf_range(25.0, 70.0)


func _loop(path: String) -> AudioStreamOggVorbis:
	var s := load(path) as AudioStreamOggVorbis
	s.loop = true
	return s
