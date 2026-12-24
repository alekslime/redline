class_name ReplayDriver
extends RemoteDriver
## Drives a car in a replay. The pedals and wheel come from the recording as for an online player's car (engine,
## lights, smoke and wheels behave by themselves), but the car is not pulled towards where it was: it is put
## exactly there, between the two recorded moments around the replay's clock. Nothing arrives late here.

var replay: Replay
var slot := -1                    ## which car of the recording


func _now() -> float:
	return replay.clock if replay else 0.0


func drive(delta: float) -> void:
	super.drive(delta)
	if replay == null or slot < 0 or _car.held or _car.freeze:
		return
	# Physics moves the car on by its speed for one step after this, so it is put where it was one step ago
	var t := replay.clock - delta
	var pair := replay.around(slot, t)
	var a: PackedFloat32Array = pair[0]
	var b: PackedFloat32Array = pair[1]
	if a.is_empty():
		return
	if b.is_empty():
		b = a
	var f := clampf((t - a[0]) / maxf(b[0] - a[0], 0.0001), 0.0, 1.0)
	var at := Vector3(a[1], a[2], a[3]).lerp(Vector3(b[1], b[2], b[3]), f)
	var qa := Quaternion(a[4], a[5], a[6], a[7]).normalized()
	var qb := Quaternion(b[4], b[5], b[6], b[7]).normalized()
	_car.global_transform = Transform3D(Basis(qa.slerp(qb, f)), at)
	_car.linear_velocity = Vector3(a[8], a[9], a[10]).lerp(Vector3(b[8], b[9], b[10]), f)
	_car.angular_velocity = Vector3(a[11], a[12], a[13]).lerp(Vector3(b[11], b[12], b[13]), f)
