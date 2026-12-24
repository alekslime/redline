class_name WeatherChange
extends Node
## Weather that changes during a race (GameSettings.changing_weather): some time after the start a dry sky
## clouds over and it rains, or the rain stops and the track dries, at the same time of day. The sky turns first,
## then the rain comes or goes, and the road follows slowly. It blends two looks into atmosphere.look and says
## so with `changed`; game.gd spreads that to everything (_apply_look). Snow stays snow.

signal changed                    ## atmosphere.look is another blend now
signal announced(text: String)

@export var clouds_seconds := 70.0      ## the sky closes or opens
@export var wetting_seconds := 150.0    ## the road, from dry to wet, once it rains
@export var drying_seconds := 300.0     ## the road, from wet to dry, once the rain has stopped
@export var earliest := 0.2             ## share of the race before it can begin
@export var latest := 0.5
@export var step := 0.5                 ## seconds between two blends
@export var wet_steps := 0.05           ## the road's wetness moves in steps of this, so the computer drivers
										## plan their speeds again 20 times, not every half second

## Where each look goes: clear and overcast to rain, rain to overcast (indices into Atmosphere.LOOKS)
const NEXT := {0: 4, 2: 4, 1: 7, 6: 7, 3: 10, 9: 10, 4: 2, 7: 6, 10: 9}

## Blended one by one; the rest of a look is taken from where it goes once it is half way
const COLOURS := ["sun_color", "sky_top", "sky_horizon", "cloud_color", "cloud_shade", "shadow_color", "haze_color"]
const NUMBERS := ["sun_height", "sun_direction", "sun_energy", "sun_softness", "sky_energy", "cloud_cover", "stars",
		"floodlights", "window_glow", "ghost_light", "ambient_energy", "shadow_neutral", "haze_density", "exposure",
		"contrast", "saturation"]

var atmosphere: Atmosphere
var race: Race

var _from: LookPreset
var _to: LookPreset
var _mix: LookPreset
var _start := 0.0                 # seconds of racing before it begins
var _t := 0.0
var _wait := 0.0
var _active := false
var _touched := false             # the look on screen is not the one chosen any more


## Plans a change for a race of about `race_seconds`, starting from look `index`. Returns false when that look
## stays as it is (snow).
## When it starts, in seconds after lights out, for a race of `race_seconds`: somewhere between `earliest` and
## `latest` of it. The host picks it online and sends it, so every computer changes at the same moment.
func pick_start(race_seconds: float) -> float:
	return race_seconds * randf_range(earliest, latest)


func plan(index: int, race_seconds: float, start := -1.0) -> bool:
	stop()
	if not NEXT.has(index):
		return false
	_from = load(Atmosphere.LOOKS[index])
	_to = load(Atmosphere.LOOKS[NEXT[index]])
	_mix = _from.duplicate()
	_start = start if start >= 0.0 else pick_start(race_seconds)
	_t = 0.0
	_wait = 0.0
	_active = true
	return true


## Ends a planned or running change. True when the look on screen was changed: then show the chosen one again.
func stop() -> bool:
	_active = false
	var was := _touched
	_touched = false
	return was


func raining_soon() -> bool:
	return _active and _to.rain > _from.rain


func _process(delta: float) -> void:
	if not _active or race == null or race.state != Race.State.RUNNING:
		return
	_t += delta
	_wait -= delta
	var s := _t - _start
	if s < 0.0 or _wait > 0.0:
		return
	_wait = step
	var rains := _to.rain > _from.rain
	if not _touched:
		announced.emit("Rain is coming" if rains else "The rain is stopping")
	var sky := clampf(s / clouds_seconds, 0.0, 1.0)
	var fall := clampf((s - clouds_seconds * 0.5) / (clouds_seconds * 0.5), 0.0, 1.0) if rains \
			else clampf(s / (clouds_seconds * 0.5), 0.0, 1.0)
	var road := clampf((s - clouds_seconds * 0.6) / wetting_seconds, 0.0, 1.0) if rains \
			else clampf((s - clouds_seconds * 0.5) / drying_seconds, 0.0, 1.0)
	_blend(sky, fall, road)
	_touched = true
	atmosphere.look = _mix
	atmosphere.apply()
	changed.emit()
	if sky >= 1.0 and fall >= 1.0 and road >= 1.0:
		_active = false
		announced.emit("Full wet" if rains else "The track is dry")


func _blend(sky: float, fall: float, road: float) -> void:
	for p: String in COLOURS:
		_mix.set(p, (_from.get(p) as Color).lerp(_to.get(p), sky))
	for p: String in NUMBERS:
		_mix.set(p, lerpf(_from.get(p), _to.get(p), sky))
	_mix.rain = lerpf(_from.rain, _to.rain, fall)
	_mix.wetness = snappedf(lerpf(_from.wetness, _to.wetness, road), wet_steps)
	var half := _to if sky >= 0.5 else _from
	_mix.headlights = half.headlights
	_mix.sun_shadows = half.sun_shadows
