class_name Slipstream
extends RefCounted
## The hole in the air behind a moving car. A car close behind another has less air to push away, so it gains speed
## on a straight and can pull out and pass. rivals.gd works out every car's `tow` on each physics step, for the
## people as for the opponents; car.gd takes that share of `strength` off its drag. Alone on the road there is none,
## so time trials, medals and the leaderboard stay as they were.

const REACH := 70.0           ## metres from bumper to bumper where the last of it is gone
const FROM_SPEED := 18.0      ## m/s the car in front must do before it leaves a hole worth the name; full 10 m/s later
const EASE_IN := 3.0          ## 1/s: how fast it builds up, and is lost after pulling out
const EASE_OUT := 1.6

const DAMPING_SHARE := 0.2    ## of `strength` for a car's air_damping: the car that has it then gains about as much as the others

static var strength := 0.6    ## share of the drag that is gone right behind another car; 0 switches it off (the tools do)


## Eases the `tow` of every car in the race towards what the cars in front of it give.
static func update(field: Array[Racer], delta: float) -> void:
	for r in field:
		if r.remote:
			continue                         # its own computer works that out
		var most := 0.0
		for other in field:
			if other != r:
				most = maxf(most, behind(r.car, other.car))
		var rate := EASE_IN if most > r.car.tow else EASE_OUT
		r.car.tow = lerpf(r.car.tow, most, 1.0 - exp(-rate * delta))


## How deep `c` is in the hole behind `ahead`: 1 right behind its bumper, 0 beside it or out of reach.
static func behind(c: Car, ahead: Car) -> float:
	var off := ahead.global_position - c.global_position
	if off.length_squared() > (REACH + 15.0) * (REACH + 15.0):
		return 0.0
	var speed := ahead.linear_velocity.length()
	if speed < FROM_SPEED:
		return 0.0
	var way := ahead.linear_velocity / speed
	var along := off.dot(way)
	var mine := c.spec.half_size()
	var its := ahead.spec.half_size()
	var gap := along - mine.y - its.y
	if gap < -1.0 or gap > REACH or c.linear_velocity.dot(way) < speed * 0.5:
		return 0.0
	# Full behind the middle, gone when the cars no longer overlap; it widens a little further back
	var side := (off - way * along).slide(Vector3.UP).length()
	var width := (mine.x + its.x) * (1.0 + 0.3 * maxf(gap, 0.0) / REACH)
	return (1.0 - pow(maxf(gap, 0.0) / REACH, 1.6)) * (1.0 - smoothstep(width * 0.35, width, side)) \
			* clampf((speed - FROM_SPEED) / 10.0, 0.0, 1.0)
