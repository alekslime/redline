class_name ReplayDriver
extends RemoteDriver
## Drives a car in a replay: like an online player's car, but its states come from replay.gd and its clock is
## the replay's, so nothing arrives late.

var replay: Replay


func _now() -> float:
	return replay.clock if replay else 0.0
