class_name LapClock
extends Node
## Times the laps and sectors of one car on the circuit, and puts it back when it falls off or its driver asks.
## Every player has one (split screen gives two); the circuit only holds the gates they share.
## Made by Circuit.add_clock().

signal lap_completed(lap_number: int, lap_time: float, is_best: bool)
signal sector_completed(sector: int, time: float, best: float)     ## best = before this one; -1 = none yet

var car: Car
var circuit: Circuit
var start_slot := 0            ## grid position, 0 = pole
var lap := 1
var laps := 0                  ## length of the race; 0 = practice without end
var lap_time := 0.0            ## seconds on the current lap
var last_time := -1.0          ## -1 = none yet
var best_time := -1.0
var running := false
var lap_counts := true         ## false = this lap can't become the best one
var last_counted := false      ## the same for the lap that has just ended
## Each lap falls into three sectors of about the same length. Times of this lap (-1 = not yet, or a gate missed)
## and the best of each (only from laps that count; ghost_car.gd keeps them per car and weather on disk).
var sectors: Array[float] = [-1.0, -1.0, -1.0]
var best_sectors: Array[float] = [-1.0, -1.0, -1.0]

var _next_gate := 0
var _split := 0.0                      # lap time where the last sector ended
var _prev_pos := Vector3.ZERO


## Puts the car on its grid place. The first lap starts the clock as it crosses the line.
func spawn() -> void:
	circuit._stand(car, circuit.grid_slot(start_slot))
	_prev_pos = car.global_position


## The race starts again: car on the grid, clock at zero. The best time stays.
func restart() -> void:
	lap = 1
	lap_time = 0.0
	last_time = -1.0
	running = false
	lap_counts = true
	_next_gate = 0
	sectors = [-1.0, -1.0, -1.0]
	car.reset_state()
	spawn()


## The car was put somewhere else: that is no crossing of a gate.
func moved() -> void:
	_prev_pos = car.global_position


func _physics_process(delta: float) -> void:
	if car == null or not car.is_inside_tree():
		return
	if (car.just_pressed("reset_track") and not car.held) or car.global_position.y < circuit.lowest():
		circuit.place_car(car, circuit.nearest_index(car.global_position))
	var pos := car.global_position
	var before := lap_time
	if running:
		lap_time += delta
	# A gate counts when it is the next one, or the one after (so one missed gate doesn't spoil the lap).
	var g := circuit.gate_count()
	var splits := circuit.split_gates()
	var reach := 1 if not running else 2
	for k in reach:
		var target := (_next_gate + k) % g
		var t := circuit.crossing(target, _prev_pos, pos)
		if t < 0.0:
			continue
		if running and k == 1 and (_next_gate % g) in splits:
			_split = -1.0                  # the gate between two sectors was missed: neither gets a time
		if target == 0:
			if running:
				_finish_lap(before + t * delta)
			running = true
			lap_time = (1.0 - t) * delta
			_next_gate = 1
			sectors = [-1.0, -1.0, -1.0]
			_split = 0.0
		else:
			if running and target in splits:
				_end_sector(splits.find(target), before + t * delta)
			_next_gate += k + 1
		break
	_prev_pos = pos


func _end_sector(s: int, split: float) -> void:
	var time := split - _split if _split >= 0.0 else -1.0
	_split = split
	if time < 0.0:
		return
	sectors[s] = time
	var best := best_sectors[s]
	if lap_counts and (best < 0.0 or time < best):
		best_sectors[s] = time
	sector_completed.emit(s, time, best)


func _finish_lap(time: float) -> void:
	_end_sector(2, time)
	last_time = time
	last_counted = lap_counts
	var is_best := lap_counts and (best_time < 0.0 or time < best_time)
	if is_best:
		best_time = time
	lap_counts = true
	lap_completed.emit(lap, time, is_best)
	lap += 1
