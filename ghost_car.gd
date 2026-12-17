class_name GhostCar
extends Node3D
## Saves the best lap of this car in this weather. Set `car` and `circuit`, then call use_record() (test_track.gd does).

@export var car: Car
@export var circuit: Circuit

var _record := ""


func _ready() -> void:
	circuit.lap_completed.connect(_on_lap)


## Switches to the best lap of another car or other weather.
func use_record(record: String) -> void:
	if record == _record:
		return
	_record = record
	var saved := LapRecords.read(record)
	circuit.best_time = saved.get("time", -1.0)
	circuit.lap_counts = not circuit.running      # a lap that began in other weather is no record


func _on_lap(_number: int, time: float, is_best: bool) -> void:
	if is_best:
		LapRecords.write(_record, time, PackedFloat32Array())
