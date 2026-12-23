class_name TrackLimits
extends Node
## Track limits for the people driving (not the computer: its trips off the road are mistakes, never shortcuts).
## A cut is every wheel that touches the ground off the asphalt and kerbs for `cut_time` seconds at speed.
## A lap with a cut never counts as a best lap. In a race the first `warnings` cuts are warned about, and every
## one after them adds `penalty` seconds to that driver's time at the finish (rivals.gd and race.gd add it).
## game.gd makes it beside the race and adds the players' cars with watch().

signal cut(car: Car, count: int, penalty: float)

@export var cut_time := 0.3          ## seconds with every wheel off before it counts
@export var cut_speed := 10.0        ## m/s; slower than this is a spin or a crawl back, not a cut
@export var back_time := 1.0         ## seconds back on the road before the next cut can count
@export var warnings := 2            ## cuts in a race that only get a warning
@export var penalty := 5.0           ## seconds for each cut after them

var race: Race

var _watched: Array[Car] = []
var _clocks: Array[LapClock] = []
var _off := {}            # car -> seconds with every wheel off now
var _on := {}             # car -> seconds back on the road
var _counted := {}        # car -> this trip off the road was counted already
var _cuts := {}           # car -> cuts in this race
var _added := {}          # car -> seconds to add at the finish


## The order of watch() calls is the player number announcements go to (0 = player one, 1 = player two).
func watch(car: Car, clock: LapClock) -> void:
	if car in _watched:
		return
	_watched.append(car)
	_clocks.append(clock)


func forget(car: Car) -> void:
	var i := _watched.find(car)
	if i >= 0:
		_watched.remove_at(i)
		_clocks.remove_at(i)


## A new race or session: no cuts yet.
func reset() -> void:
	_off.clear()
	_on.clear()
	_counted.clear()
	_cuts.clear()
	_added.clear()


## Seconds this car gets added to its race time.
func penalty_of(car: Car) -> float:
	return _added.get(car, 0.0)


func cuts_of(car: Car) -> int:
	return _cuts.get(car, 0)


func _physics_process(delta: float) -> void:
	for i in _watched.size():
		var c := _watched[i]
		if not is_instance_valid(c) or not c.is_inside_tree() or c.driver != null:
			continue
		if _all_off(c) and c.linear_velocity.length() > cut_speed and c.shaken <= 0.0:
			_off[c] = _off.get(c, 0.0) + delta
			_on[c] = 0.0
			if _off[c] >= cut_time and not _counted.get(c, false):
				_counted[c] = true
				_count(c, _clocks[i], i)
		else:
			_off[c] = 0.0
			_on[c] = _on.get(c, 0.0) + delta
			if _on[c] >= back_time:
				_counted[c] = false


func _all_off(c: Car) -> bool:
	var touching := 0
	for w: VehicleWheel3D in c.wheels():
		if not w.is_in_contact():
			continue
		touching += 1
		if c.is_on_road(w):
			return false
	return touching > 0


func _count(c: Car, clock: LapClock, player: int) -> void:
	var racing := race != null and race.state == Race.State.RUNNING and race.laps > 0
	if clock and clock.running:
		clock.lap_counts = false
	if not racing:
		_say("Track limits: lap not counted", player)
		cut.emit(c, 0, 0.0)
		return
	_cuts[c] = _cuts.get(c, 0) + 1
	var n: int = _cuts[c]
	if n <= warnings:
		_say("Track limits: warning %d of %d" % [n, warnings], player)
	else:
		_added[c] = _added.get(c, 0.0) + penalty
		_say("Track limits: +%d s" % roundi(penalty), player)
	cut.emit(c, n, _added.get(c, 0.0))


func _say(words: String, player: int) -> void:
	if race:
		race.announced.emit(words, player if _watched.size() > 1 else -1)
