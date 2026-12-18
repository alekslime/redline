class_name Race
extends Node
## Runs one race: start lights, counting the laps, the finish. test_track.gd creates it and calls start().
## With 0 laps there are no lights and no end: free practice.

signal light_on(count: int)                  ## one more red light, 1 to 5
signal lights_out                            ## go
signal announced(words: String)
signal finished(lap_times: Array[float], total: float)

enum State { OFF, LIGHTS, RUNNING, DONE }

@export var car: Car
var clock: LapClock              ## the player's

@export_group("Start lights")
@export var first_wait := 1.2                ## seconds on the grid before the first light
@export var light_gap := 0.9                 ## seconds between two lights
@export var hold_min := 0.6                  ## all five are on for a random time, so nobody can count it out
@export var hold_max := 2.0

@export_group("Finish")
@export var finish_wait := 2.6               ## seconds you keep driving before the results come up

const LIGHTS := 5

var laps := 0
var state := State.OFF

var _lit := 0
var _timer := 0.0
var _clock := 0.0               # since the lights went out
var _to_line := -1.0            # from lights out to the start line, where the first lap begins
var _times: Array[float] = []


func _ready() -> void:
	clock.lap_completed.connect(_on_lap)


func start(lap_count: int) -> void:
	laps = lap_count
	clock.laps = laps
	_times = []
	_clock = 0.0
	_to_line = -1.0
	_lit = 0
	_timer = first_wait
	state = State.LIGHTS if laps > 0 else State.OFF
	car.held = laps > 0


## Back to the menu, or a new start.
func stop() -> void:
	state = State.OFF
	car.held = false


func _physics_process(delta: float) -> void:
	match state:
		State.LIGHTS:
			_timer -= delta
			if _timer > 0.0:
				return
			if _lit < LIGHTS:
				_lit += 1
				_timer = light_gap if _lit < LIGHTS else randf_range(hold_min, hold_max)
				light_on.emit(_lit)
			else:
				state = State.RUNNING
				car.held = false
				lights_out.emit()
		State.RUNNING:
			_clock += delta
			if _to_line < 0.0 and clock.running:
				_to_line = _clock - clock.lap_time
		State.DONE:
			_timer -= delta
			if _timer <= 0.0:
				state = State.OFF
				finished.emit(_times, _to_line + _sum(_times))


func _on_lap(number: int, time: float, _is_best: bool) -> void:
	if state != State.RUNNING:
		return
	_times.append(time)
	if number >= laps:
		state = State.DONE
		_timer = finish_wait
		announced.emit("Finish")
	elif number == laps - 1:
		announced.emit("Final lap")


func _sum(list: Array[float]) -> float:
	var s := 0.0
	for t in list:
		s += t
	return s
