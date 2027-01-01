class_name RacingDriver
extends RefCounted
## Drives one car around the circuit. It uses the same pedals and steering as you do: no extra grip or power.
## It overtakes where there is room, waits where there isn't, and sometimes takes a risk that ends in a crash. It
## covers the inside before a corner when somebody comes close, and makes mistakes with a car on its bumper for long.
## Make one with the car and the circuit, then set `car.driver`. Alone on the track it needs nothing else;
## in a race rivals.gd gives it `me` and `field`.

const CAR_LENGTH := 5.6       ## closer than this, two cars are side by side; more for long ones, see _length_with()
const SIDE_GAP := 2.5         ## metres between the middles of two cars side by side; more for wide ones
const RISKY_GAP := 2.05       ## the same during a risky move: that close, they may touch
const RISKY_SPEED := 1.22     ## how much too fast it goes into a corner then
const FAR_POINTS := 24        ## a car more points of the line away than this (118 m) does not matter yet
const WHITE_LINE := 1.2       ## middle of the car stays this far inside the white line
const TOW_SPEED := 30.0       ## m/s from which it stays in a slipstream before it pulls out
const TOW_LOOK := 2.5         ## seconds without a corner to brake for, or it does not
const SWERVE := 4.0           ## m/s sideways at most, when it changes its place on the road
const DEFEND_FROM := 0.45     ## seconds: a car closer behind than this is worth defending against
const DEFEND_BY := 2.4        ## metres it moves to the inside then
const DEFEND_AHEAD := 4.5     ## seconds before the corner it makes up its mind
const PRESSED := 7.0          ## seconds with a car on its bumper until it is as likely to slip as it gets
const SLIP_CHANCE := 0.5      ## at every corner then, for a driver without any calm
const LATE_BRAKING := 0.1     ## how much faster towards a corner beside the car it is passing, with all the nerve there is
const CLOSING := 0.5          ## share of its brakes it counts on to lose what it is faster than a car ahead on a straight
const GIVE_WAY := 3.0         ## metres: a car on the inside that is no further back than this gets the corner
const WET_BRAKING := 0.85     ## on a wet road the cars stop shorter than their cornering grip says (measured); planned with this share

var skill := 1.0              ## 1 = uses all the grip there is; 0.9 = brakes earlier and corners slower
var nerve := 0.5              ## 0 = careful, 1 = close behind and often a risky move
var guard := 0.5              ## how often it defends its place, 0 to 1
var calm := 0.7               ## 1 = never makes a mistake under pressure
var slips := 0                ## mistakes made, and
var guards := 0               ## places defended, since the start (for the tests)
var throttle := 0.0
var brake := 0.0
var steer := 0.0
var index := 0                ## the point of the racing line it is at
var offset := 0.0             ## metres it drives beside the line, right is positive
var open := false             ## fast, and no corner to brake for soon; whoever is behind can count on it
var lost := 0.0               ## seconds it has got nowhere; rivals.gd puts it back on the road

var me: Racer
var field: Array[Racer] = []

var _car: Car
var _circuit: Circuit
var _line: PackedVector3Array
var _speeds := PackedFloat32Array()      # m/s allowed at every point
var _bends := PackedFloat32Array()       # 1 / radius, positive = turns right
var _made_for := Vector3(-1.0, -1.0, -1.0)     # skill, wetness and snow the speeds were made for
var _brakes := 8.0                       # m/s² it can brake with on this road
var _limit := INF                        # m/s because of a car in front
var _rush := 0.0                         # seconds left of a risky move
var _next_rush := 5.0
var _backing := 0.0
var _pressure := 0.0                     # seconds somebody has been right behind
var _slip := 0.0                         # seconds left of a mistake
var _corner := 0                         # point of the next corner, and
var _inside := 0.0                       # its inside: 1 = right, -1 = left, 0 = none near
var _judged := -1                        # the corner it has decided about whether to defend
var _guarding := false
var _braked := false
var _attacks := false                    # has pulled out beside the car in front


func _init(car: Car, circuit: Circuit) -> void:
	_car = car
	_circuit = circuit
	_line = circuit.line_points()
	index = circuit.nearest_index(car.global_position)


## Forget the last race. `beside` is where it stands on the grid.
func reset(beside: float) -> void:
	index = _circuit.nearest_index(_car.global_position)
	offset = beside
	lost = 0.0
	_rush = 0.0
	_backing = 0.0
	_pressure = 0.0
	_slip = 0.0
	_judged = -1
	_guarding = false
	slips = 0
	guards = 0
	_next_rush = randf_range(6.0, 25.0)


## m/s that every point of the line allows this car in this weather (the line on the road is coloured by them).
func speeds() -> PackedFloat32Array:
	if _made_for != Vector3(skill, _car.wetness, _car.snow):
		_plan_speeds()
	return _speeds


## The car became another one.
func forget_speeds() -> void:
	_made_for = Vector3(-1.0, -1.0, -1.0)


## Sets the pedals and the wheel. Called by the car on every physics step.
func drive(delta: float) -> void:
	if _made_for != Vector3(skill, _car.wetness, _car.snow):
		_plan_speeds()
	index = _circuit.follow(index, _car.global_position)
	var v := _car.linear_velocity.length()
	if _car.held:
		throttle = 0.5 + 0.3 * sin(Time.get_ticks_msec() * 0.004 + _car.get_instance_id() % 7)      # revs on the grid
		brake = 0.0
		steer = 0.0
		return
	if _get_unstuck(v, delta):
		return
	_limit = INF
	if me:
		_watch_traffic(v, delta)
	var ahead := 5.0 + v * 0.28
	_steer_to(_ahead(ahead), v)
	# Looks a moment ahead, because pedals and tyres need time to work
	var want := minf(_speed_at(v * 0.05), _speed_at(v * 0.25)) * _off_line_factor(v)
	if _rush > 0.0:
		want *= lerpf(1.08, RISKY_SPEED, nerve)
	if me:
		_maybe_slip(want < v - 1.0, delta)
		if _attacks:
			# Later on the brakes, but no faster through the corner itself: there is no grip left for that
			var bend := absf(_bends[(index + int(v * 0.6 / Circuit.LINE_STEP)) % _bends.size()])
			want *= 1.0 + LATE_BRAKING * nerve * (1.0 - smoothstep(0.002, 0.007, bend))
		if _slip > 0.0:
			want *= 1.1                    # brakes too late, and runs wide (_watch_traffic)
	want = minf(want, _limit)
	var over := v - want
	brake = clampf(over * 0.5, 0.0, 1.0) if over > 0.4 and v > 2.0 else 0.0     # the brake is also reverse
	throttle = clampf(-over * 0.6, 0.0, clampf(0.3 + 0.7 * skill, 0.0, 1.0)) if brake == 0.0 else 0.0
	if _car.shaken > 0.4:
		throttle = 0.0


## Metres between the middles of this car and another at which they are side by side, and from there not yet touching.
func _length_with(r: Racer) -> float:
	return maxf(CAR_LENGTH, _car.spec.half_size().y + r.car.spec.half_size().y)


func _side_gap(r: Racer) -> float:
	return maxf(SIDE_GAP, _car.spec.half_size().x + r.car.spec.half_size().x + 0.3)


## Where to drive and how fast, with the other cars in mind.
func _watch_traffic(v: float, delta: float) -> void:
	var free := _free_road(v)          # x = furthest left, y = furthest right, beside the racing line
	var beside_gap := RISKY_GAP if _rush > 0.0 else SIDE_GAP
	var in_way: Racer = null
	var chaser: Racer = null
	var chaser_gap := -(6.0 + v * DEFEND_FROM)
	_attacks = false
	var in_way_far := clampf(14.0 + v * 0.9, 15.0, 75.0)
	var in_way_gap := in_way_far
	open = v > TOW_SPEED and _speed_at(v * TOW_LOOK) > v + 1.0
	var turning := absf(_bends[index]) > 0.004 or _speed_at(v) < v            # in one, or about to be
	for r in field:
		if r == me or absi(wrapi(r.index - index, -_line.size() / 2, _line.size() / 2)) > FAR_POINTS:
			continue
		var gap := gap_to(r)
		if gap > -2.0 and gap < 16.0 and r.speed > 20.0 and absf(r.beside - me.beside) > _side_gap(r) - 0.6 \
				and absf(r.beside - me.beside) < 6.0:
			_attacks = true
		if turning and v > 12.0 and gap < 0.5 and gap > -GIVE_WAY and (r.beside - me.beside) * _inside > 1.0:
			_limit = minf(_limit, maxf(r.speed - 1.5, 8.0))      # it has the inside, beside this car: the corner is its own
		if absf(gap) < _length_with(r):
			var wide := beside_gap + _side_gap(r) - SIDE_GAP
			if r.beside > me.beside:
				free.y = minf(free.y, r.beside - wide)
			else:
				free.x = maxf(free.x, r.beside + wide)
			if free.x > free.y and gap > 0.5:
				_limit = minf(_limit, maxf(r.speed - 1.5, 3.0))       # no room for both: the one behind gives way
		elif gap > 0.0 and gap < in_way_gap and r.speed < v + 1.5 and absf(r.beside - offset) < _side_gap(r) + 0.3:
			in_way = r
			in_way_gap = gap
		elif gap < 0.0 and gap > chaser_gap:
			chaser = r
			chaser_gap = gap
		if gap > _length_with(r) - 1.0 and gap < in_way_far and r.speed < v and absf(r.beside - me.beside) < _side_gap(r) - 0.4:
			# Never faster than it can still brake for, whatever it is up to
			var left := maxf(gap - _length_with(r) - 0.8, 0.0)
			var most := sqrt(r.speed * r.speed + 2.0 * _brakes * left)
			# That is for a car that may brake as hard as it can, as before a corner. On an open straight it drives on, and
			# only the difference has to go: at 200 km/h the rule above left 3 km/h for using its slipstream
			if open and (r.driver == null or r.driver.open):       # another kind of car may have to brake much sooner
				most = maxf(most, r.speed + sqrt(2.0 * _brakes * CLOSING * left))
			_limit = minf(_limit, maxf(most, 3.0))
	_rush = maxf(_rush - delta, 0.0)
	# Somebody close ahead or alongside is a reason to try something
	if in_way and in_way_gap < 22.0 or free.y - free.x < 9.0:
		_next_rush -= delta
		if _next_rush <= 0.0:
			_rush = randf_range(1.5, 3.2)
			_next_rush = lerpf(45.0, 8.0, nerve) * randf_range(0.6, 1.5)
	var goal := 0.0
	if in_way:
		var side_gap := _side_gap(in_way)
		var past := [in_way.beside - side_gap - 0.4, in_way.beside + side_gap + 0.4]
		var best := INF
		for p in past:
			var cost: float = absf(p - me.beside) + 0.3 * absf(p) - 1.2 * signf(p - in_way.beside) * _inside      # the inside wins the corner
			if p >= free.x and p <= free.y and cost < best:
				best = cost
				goal = p
		var straight := best < INF and v > TOW_SPEED and _speed_at(v * TOW_LOOK) > v + 1.0
		var tucked := straight and _sits_in_tow(in_way, in_way_gap, v)
		if tucked:
			goal = in_way.beside
		if absf(me.beside - in_way.beside) < side_gap - 0.4 or best == INF:
			# Still behind it: no faster than that car, plus what the distance allows
			var close := lerpf(9.0, 6.0, nerve) + _length_with(in_way) - CAR_LENGTH
			if _rush <= 0.0:
				var behind := maxf(in_way.speed + (in_way_gap - close) * 0.7, 3.0)
				if straight and not tucked:
					# Pulling out: keeps the speed it has gained, as long as it is beside that car before it reaches it
					var aside := (side_gap - absf(me.beside - in_way.beside)) / SWERVE + 0.2
					behind = maxf(behind, in_way.speed + (in_way_gap - _length_with(in_way)) / aside)
				_limit = minf(_limit, behind)
	_pressure = clampf(_pressure + (delta if chaser and chaser_gap > -(6.0 + v * 0.3) else -2.0 * delta), 0.0, PRESSED)
	if _slip > 0.0:
		goal = -_inside * 3.0
	elif _defends(chaser, chaser_gap, v) and (in_way == null or in_way_gap > 30.0):
		goal = _inside * DEFEND_BY
	if free.x > free.y:                # squeezed from both sides: the middle of what is left
		goal = (free.x + free.y) * 0.5
	else:
		goal = clampf(goal, free.x, free.y)
	offset = move_toward(offset, goal, clampf(v * 0.1, 1.0, SWERVE) * delta)


## Looks for the next corner, and once for each one decides whether to cover its inside against the car behind. It
## moves over once and in time, never across the nose of a car that is there already.
func _defends(chaser: Racer, gap: float, v: float) -> bool:
	var n := _bends.size()
	if absf(_bends[index]) > 0.004:        # in the corner: back to the racing line
		_guarding = false
		return false
	if _guarding:
		return chaser != null
	_inside = 0.0
	for k in range(4, int(v * DEFEND_AHEAD / Circuit.LINE_STEP) + 5, 2):
		var i := (index + k) % n
		if absf(_bends[i]) > 0.006 and _speeds[i] < v:
			_corner = i
			_inside = signf(_bends[i])
			break
	if chaser == null or _inside == 0.0 or v < 25.0 or absi(_corner - _judged) < 12 or chaser.speed < v - 1.0:
		return false
	_judged = _corner
	var there := (chaser.beside - me.beside) * _inside > 1.0 and gap > -_length_with(chaser) - 6.0
	_guarding = not there and randf() < guard * 0.6
	guards += int(_guarding)
	return _guarding


## Now and then, with somebody on its bumper for long, it brakes too late for a corner.
func _maybe_slip(braking: bool, delta: float) -> void:
	_slip = maxf(_slip - delta, 0.0)
	if braking and not _braked and _inside != 0.0 and _rush <= 0.0 and randf() < SLIP_CHANCE * (1.0 - calm) * _pressure / PRESSED:
		_slip = randf_range(1.0, 1.8)
		_pressure = 0.0
		slips += 1
	_braked = braking


## Whether it stays behind the car in front on a straight, for its slipstream, and pulls out later: until it has
## just the room left to get past at the speed it gains.
func _sits_in_tow(r: Racer, gap: float, v: float) -> bool:
	if Slipstream.strength <= 0.0 or _rush > 0.0:
		return false
	var room := _length_with(r) + 5.0 + maxf(v - r.speed, 0.0) * 1.4
	if absf(me.beside - r.beside) > 1.2:
		room += 12.0                   # on its way out already: does not turn back for a little more
	return gap > room


## Metres to another car along the road, from middle to middle; negative = it is behind.
func gap_to(r: Racer) -> float:
	var n := _line.size()
	var points := wrapi(r.index - index, -n / 2, n / 2)
	if absi(points) < 6:
		return (r.car.global_position - _car.global_position).dot(_circuit.direction(index))
	return points * Circuit.LINE_STEP


func _free_road(v: float) -> Vector2:
	var free := Vector2(-INF, INF)
	for k in range(0, 6 + int(v * 0.15), 2):
		var r := _circuit.room((index + k) % _line.size())
		free.x = maxf(free.x, WHITE_LINE - r.x)
		free.y = minf(free.y, r.y - WHITE_LINE)
	return free


## Beside the racing line a bend is tighter on the inside and wider on the outside.
func _off_line_factor(v: float) -> float:
	var bend := _bends[(index + int(v * 0.15 / Circuit.LINE_STEP)) % _bends.size()]
	return sqrt(clampf(1.0 - absf(bend * offset) if bend * offset > 0.0 else 1.0, 0.4, 1.0))


## True while it is busy turning round or backing away from something.
func _get_unstuck(v: float, delta: float) -> bool:
	var way := _circuit.direction(index)
	var nose := -_car.global_basis.z
	var wrong := nose.dot(way) < 0.0
	if _backing > 0.0:
		_backing -= delta
		lost += delta
		throttle = 0.0
		brake = 1.0
		steer = -1.0 if nose.cross(way).y > 0.0 else 1.0
		return true
	if v < 2.5 or wrong:
		lost += delta
		if v < 2.5 and fmod(lost, 3.0) > 1.6:
			_backing = 1.3
	else:
		lost = maxf(lost - delta * 2.0, 0.0)
	if wrong:
		throttle = 0.45 if v < 9.0 else 0.0
		brake = 0.0 if v < 12.0 else 0.6
		steer = 1.0 if nose.cross(way).y > 0.0 else -1.0
		return true
	return false


## The point to steer at, so many metres further along the line.
func _ahead(metres: float) -> Vector3:
	var n := _line.size()
	var i := index
	var left := metres + (_car.global_position - _line[index]).dot(_circuit.direction(index))
	while left > _line[i].distance_to(_line[(i + 1) % n]):
		left -= _line[i].distance_to(_line[(i + 1) % n])
		i = (i + 1) % n
	var p := _line[i].move_toward(_line[(i + 1) % n], maxf(left, 0.0))
	return p + _circuit.direction(i).cross(Vector3.UP) * offset


func _steer_to(target: Vector3, v: float) -> void:
	var to := _car.global_transform.affine_inverse() * target
	var flat := Vector2(to.x, to.z)
	# The circle through the car that touches its direction and passes through the target
	var bend := -2.0 * flat.x / maxf(flat.length_squared(), 1.0)
	steer = clampf(atan(bend * _car.wheelbase) / _car.steer_limit(v), -1.0, 1.0)


func _speed_at(metres: float) -> float:
	return _speeds[(index + int(metres / Circuit.LINE_STEP)) % _speeds.size()]


## How fast every point can be taken: first from the bend alone, then backwards, so there is room to brake.
func _plan_speeds() -> void:
	_made_for = Vector3(skill, _car.wetness, _car.snow)
	var n := _line.size()
	var grip := Circuit.grip_on(Circuit.FEEL["asph"], _car.wetness, _car.snow) * skill
	var corner := _car.spec.corner_accel * grip
	var slow := (_car.spec.driver_brake if _car.spec.driver_brake > 0.0 else _car.spec.brake_accel) * grip * lerpf(1.0, WET_BRAKING, _car.wetness)
	_brakes = slow
	_speeds.resize(n)
	_bends.resize(n)
	for i in n:
		_bends[i] = _circuit.bend(i)
		_speeds[i] = minf(sqrt(corner / maxf(absf(_bends[i]), 0.0005)), 120.0)
	for k in 2 * n:              # twice around, as the braking for turn one starts on the lap before
		var i := posmod(-k, n)
		var next := _speeds[(i + 1) % n]
		var step := _line[i].distance_to(_line[(i + 1) % n])
		# Downhill a car stops more slowly, uphill sooner: gravity along the road (Suzuka's last chicane lies on a
		# 5 % slope, and in the rain that is a fifth of the braking)
		var climb := (_line[(i + 1) % n].y - _line[i].y) / maxf(step, 0.1)
		var brake := maxf(slow + 9.8 * climb, slow * 0.4)
		_speeds[i] = minf(_speeds[i], sqrt(next * next + 2.0 * brake * step))
