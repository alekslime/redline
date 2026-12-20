class_name Trackside
extends Node3D
## Everything beside the road that the circuit models lack. Set `circuit` (test_track.gd does).
## Nothing here stops a car: the boards fall over, the rest stands behind the barriers.

@export var circuit: Circuit

var crowd: Crowd
var boards: BrakingBoards
var posts: MarshalPosts
var grass: GrassBlades
var _quality := 2
var _rain := 0.0


func _ready() -> void:
	crowd = Crowd.new()
	crowd.circuit = circuit
	add_child(crowd)
	boards = BrakingBoards.new()
	boards.circuit = circuit
	add_child(boards)
	posts = MarshalPosts.new()
	posts.circuit = circuit
	add_child(posts)
	grass = GrassBlades.new()
	grass.circuit = circuit
	add_child(grass)
	set_quality(GameSettings.quality)


func set_quality(level: int) -> void:
	_quality = level
	crowd.thin_out(_quality, _rain)
	grass.set_quality(level)


## `amount` of falling rain, and how wet the ground is.
func set_weather(amount: float, wetness: float, snow: float) -> void:
	grass.set_snow(snow)
	grass.set_wetness(wetness)
	_rain = clampf(amount, 0.0, 1.0)
	crowd.thin_out(_quality, _rain)
