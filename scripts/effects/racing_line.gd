class_name RacingLine
extends Node3D
## A line of dashes on the road ahead of a player's car: green = full speed, yellow = lift off, red = brake. It is the
## opponents' own line, and the speeds they would take it at with some care (racing_driver.gd), so it fits every car,
## circuit and weather. Settings > Driving > Racing line. Set `car` and `circuit` (game.gd does).

@export var car: Car
@export var circuit: Circuit
@export var care := 0.88              ## share of the grip its speeds use
@export var ahead := 46               ## dashes, one for every point of the racing line (4.9 m)
@export var dash := Vector2(0.42, 2.5)
@export var lift := 0.035             ## metres above the road
@export_range(0.0, 1.0) var strength := 0.75
@export var go := Color(0.1, 0.85, 0.25)
@export var ease_off := Color(1.0, 0.75, 0.05)
@export var stop := Color(1.0, 0.06, 0.04)

const FIRST := 2                      ## the first dash, so many points in front of the car
const BEND := 0.004                   ## 1 / radius from where "Corners only" shows the line

var forced := false                   ## the driving school shows all of it, whatever the settings say

var _mm := MultiMesh.new()
var _shown := MultiMeshInstance3D.new()
var _plan: RacingDriver               # only for its speeds
var _index := 0


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_receive_shadows = true
	var quad := PlaneMesh.new()
	quad.size = dash
	quad.material = mat
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = quad
	_mm.instance_count = ahead
	_shown.multimesh = _mm
	_shown.custom_aabb = AABB(Vector3(-5000, -200, -5000), Vector3(10000, 400, 10000))
	_shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shown.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_shown)
	_plan = RacingDriver.new(car, circuit)
	_plan.skill = care
	car.rebuilt.connect(_plan.forget_speeds)


func _process(_delta: float) -> void:
	var how := 2 if forced else GameSettings.racing_line
	visible = how > 0 and car.is_inside_tree() and car.driver == null
	if not visible:
		return
	_index = circuit.follow(_index, car.global_position)
	var line := circuit.line_points()
	var speeds := _plan.speeds()
	var n := line.size()
	var v := car.linear_velocity.length()
	for k in ahead:
		var i := (_index + FIRST + k) % n
		var next := line[(i + 1) % n]
		var way := (next - line[i]).normalized()
		var side := way.cross(Vector3.UP).normalized()
		var up := side.cross(way)
		_mm.set_instance_transform(k, Transform3D(Basis(side, up, -way), (line[i] + next) * 0.5 + up * lift))
		var over := v - speeds[i]
		var c := go.lerp(ease_off, smoothstep(-3.0, 0.0, over)).lerp(stop, smoothstep(1.0, 4.0, over))
		c.a = strength * (1.0 - smoothstep(0.6, 1.0, float(k) / ahead)) * smoothstep(0.0, 3.0, k + 1.0)
		if how == 1 and over < -3.0 and absf(circuit.bend(i)) < BEND:
			c.a = 0.0
		_mm.set_instance_color(k, c)


## The colour under the car's nose: 0 go, 1 lift, 2 brake (for the tests).
func advice() -> int:
	var over := car.linear_velocity.length() - _plan.speeds()[(_index + FIRST) % circuit.line_points().size()]
	return 0 if over < -1.5 else 1 if over < 2.0 else 2
