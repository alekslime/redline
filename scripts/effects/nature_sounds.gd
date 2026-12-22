class_name NatureSounds
extends Node3D
## Birds by day and crickets at night. They sit in places of their own beside the road, near whoever listens: you hear
## them come and go, each sings for a while from another part of the recording and then rests, so nothing repeats. An
## engine or the wind of driving drowns them, and they take a moment to be heard again. world_sounds.gd makes this.

@export var volume := 0.5
@export var singers := 5
@export var heard_within := 110.0          ## metres
@export var hush_rate := 3.0               ## how fast noise covers them, per second
@export var return_rate := 0.3             ## and how fast they come back

var circuit: Circuit
var ears: Array[Hearing] = []              ## the players'; the noisiest one counts

var _players: Array[AudioStreamPlayer3D] = []
var _left := PackedFloat32Array()          # seconds each still sings; below 0 = it rests
var _birds: AudioStream = load("res://audio/fx/birds.ogg")
var _crickets: AudioStream = load("res://audio/fx/crickets.ogg")
var _night := false
var _share := 1.0                          # what the weather leaves of them
var _calm := 0.0                           # 1 = quiet enough to hear them


func _ready() -> void:
	for s: AudioStreamOggVorbis in [_birds, _crickets]:
		s.loop = true                      # a song may run over the end of the recording
	for i in singers:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"World"
		p.unit_size = 14.0
		p.max_distance = heard_within
		p.volume_db = -80.0
		add_child(p)
		_players.append(p)
		_left.append(-randf_range(0.0, 3.0))


func set_weather(night: bool, share: float) -> void:
	if night != _night:
		for i in singers:
			_players[i].stop()
			_left[i] = -randf_range(0.0, 3.0)
	_night = night
	_share = share


func _process(delta: float) -> void:
	var noise := 0.0
	for e in ears:
		if is_instance_valid(e):
			noise = maxf(noise, e.noise)
	var want := clampf(1.0 - noise * 1.15, 0.0, 1.0)
	_calm = move_toward(_calm, want, delta * (hush_rate if want < _calm else return_rate))
	var view := get_viewport().get_camera_3d()
	if view == null or _calm * _share < 0.01:
		for p in _players:
			if p.playing:
				p.stop()
		return
	var ear := view.global_position
	for i in singers:
		var p := _players[i]
		_left[i] -= delta
		if p.playing and (_left[i] <= 0.0 or p.position.distance_to(ear) > heard_within):
			p.stop()
			_left[i] = -randf_range(0.5, 3.0) if _night else -randf_range(1.0, 8.0)
			p.set_meta(&"rest", -_left[i])
		elif not p.playing:
			var rest: float = p.get_meta(&"rest", 1.0) - delta
			p.set_meta(&"rest", rest)
			if rest <= 0.0:
				_sing(i, ear)
		if p.playing:
			var age: float = p.get_meta(&"long") - _left[i]
			var fade := clampf(minf(age, _left[i]) / 0.8, 0.0, 1.0)
			p.volume_db = linear_to_db(maxf(volume * _share * _calm * fade, 0.0001))


## Somewhere beside the road, not far off: birds in the trees, crickets in the grass.
func _sing(i: int, ear: Vector3) -> void:
	var p := _players[i]
	var line := circuit.line_points()
	var at := posmod(circuit.nearest_index(ear) + randi_range(-10, 10), line.size())
	var room := circuit.room(at)
	var side := 1.0 if i % 2 == 0 else -1.0
	var out := (room.y if side > 0.0 else room.x) + randf_range(8.0, 30.0)
	p.position = line[at] + circuit.direction(at).cross(Vector3.UP) * side * out + Vector3.UP * (0.3 if _night else randf_range(3.0, 9.0))
	if p.position.distance_to(ear) > heard_within:
		p.set_meta(&"rest", 1.0)
		return
	p.stream = _crickets if _night else _birds
	p.pitch_scale = randf_range(0.92, 1.09)
	p.volume_db = -80.0
	_left[i] = randf_range(9.0, 20.0) if _night else randf_range(4.0, 11.0)
	p.set_meta(&"long", _left[i])
	p.play(randf() * p.stream.get_length())
