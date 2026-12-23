class_name Race
extends Node
## Runs one race: start lights, counting the laps, the finish. game.gd creates it and calls start().
## With 0 laps there are no lights and no end: free practice.

signal light_on(count: int)                  ## one more red light, 1 to 5
signal lights_out                            ## go
signal announced(words: String, player: int)  ## player -1 = everyone
signal player_finished(player: int)          ## right as a player takes the flag
signal finished(lap_times: Array[float], total: float)

enum State { OFF, LIGHTS, RUNNING, DONE }

var cars: Array[Car] = []        ## the players' (two in split screen); set_players() fills these
var limits: TrackLimits          ## its penalties go on the time at the finish (game.gd sets it)
var clocks: Array[LapClock] = []

@export_group("Start lights")
@export var first_wait := 1.2                ## seconds on the grid before the first light
@export var light_gap := 0.9                 ## seconds between two lights
@export var hold_min := 0.6                  ## all five are on for a random time, so nobody can count it out
@export var hold_max := 2.0

@export_group("Finish")
@export var finish_wait := 2.6               ## seconds you keep driving before the results come up
@export var finish_grace := 45.0             ## split screen: seconds the other player has left once one has finished

const LIGHTS := 5

var laps := 0
var state := State.OFF

var _lit := 0
var _hold_time := 1.0
var _timer := 0.0
var _clock := 0.0               # since the lights went out
var _to_line := -1.0            # from lights out to the start line, where the first lap begins
var _times: Array[float] = []    # player one's laps, for the results of a race alone
var _done := {}                  # clocks that saw the flag
var _grace := -1.0               # running out once the first player has finished


func set_players(new_cars: Array[Car], new_clocks: Array[LapClock]) -> void:
	for k in clocks:
		if k.lap_completed.is_connected(_on_lap):
			k.lap_completed.disconnect(_on_lap)
	cars = new_cars
	clocks = new_clocks
	for k in clocks:
		k.lap_completed.connect(_on_lap.bind(k))


## `hold` fixes how long all five lights stay on (online everybody gets the same); below 0 it is random.
func start(lap_count: int, hold := -1.0) -> void:
	laps = lap_count
	_hold_time = hold if hold >= 0.0 else randf_range(hold_min, hold_max)
	for k in clocks:
		k.laps = laps
	_times = []
	_done = {}
	_grace = -1.0
	_clock = 0.0
	_to_line = -1.0
	_lit = 0
	_timer = first_wait
	state = State.LIGHTS if laps > 0 else State.OFF
	_hold(laps > 0)


## Back to the menu, or a new start.
func stop() -> void:
	state = State.OFF
	_hold(false)


func _hold(on: bool) -> void:
	for c in cars:
		c.held = on


func _physics_process(delta: float) -> void:
	match state:
		State.LIGHTS:
			_timer -= delta
			if _timer > 0.0:
				return
			if _lit < LIGHTS:
				_lit += 1
				_timer = light_gap if _lit < LIGHTS else _hold_time
				light_on.emit(_lit)
			else:
				state = State.RUNNING
				_hold(false)
				lights_out.emit()
		State.RUNNING:
			_clock += delta
			if _to_line < 0.0 and clocks[0].running:
				_to_line = _clock - clocks[0].lap_time
			if _grace >= 0.0:
				_grace -= delta
				if _grace < 0.0:
					_flag()
		State.DONE:
			_timer -= delta
			if _timer <= 0.0:
				state = State.OFF
				finished.emit(_times, _to_line + _sum(_times) + (limits.penalty_of(cars[0]) if limits else 0.0))


func _on_lap(number: int, time: float, _is_best: bool, k: LapClock) -> void:
	if state != State.RUNNING or _done.has(k):
		return
	var who := clocks.find(k) if clocks.size() > 1 else -1
	if k == clocks[0]:
		_times.append(time)
	if number >= laps:
		_done[k] = true
		announced.emit("Finish", who)
		player_finished.emit(clocks.find(k))
		if _done.size() == clocks.size():
			_flag()
		elif _grace < 0.0:
			_grace = finish_grace
	elif number == laps - 1:
		announced.emit("Final lap", who)


## Everybody has finished, or the time for the last one ran out.
func _flag() -> void:
	state = State.DONE
	_timer = finish_wait


func _sum(list: Array[float]) -> float:
	var s := 0.0
	for t in list:
		s += t
	return s
