class_name Trackside
extends Node3D
## Everything beside the road that the circuit models lack. Set `circuit` (test_track.gd does).
## Nothing here stops a car: the boards fall over, the rest stands behind the barriers.

@export var circuit: Circuit

var crowd: Crowd
var boards: BrakingBoards
var posts: MarshalPosts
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
	set_quality(GameSettings.quality)


func set_quality(level: int) -> void:
	_quality = level
	crowd.thin_out(_quality, _rain)


func set_rain(amount: float) -> void:
	_rain = clampf(amount, 0.0, 1.0)
	crowd.thin_out(_quality, _rain)
