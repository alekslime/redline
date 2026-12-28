class_name CarSpec
extends Resource
## Everything that belongs to one car: its model, size, engine, grip and camera places.
## The cars are cars/*.tres: open one in the Inspector to tune it. The defaults here are the Maserati's.
## car.gd copies every value it has a variable of the same name for.
## Positions are in car space: x right, y up, -z forward, the road at y 0.1.

@export var label := ""
@export_file("*.glb") var model_path := ""

@export_group("Race")
@export_enum("race", "road", "heavy") var race_class := "race"     ## which cars it meets in a race of "My class"
## The computer's best lap with it, skill 1, dry road. Measure it again when the engine, grip or aero change:
## it decides the grid, and how hard a faster car drives against you in "My class".
@export var lap_seconds := 140.0

@export_group("Model")
@export var model_yaw_degrees := 180.0        ## turns the nose to -Z: 180 if it faces +Z in the model, 0 if it is right already
@export var body_lift := 0.10                 ## raises the body over the wheels; lower = lower stance
## Parts are found by material name. A part of the name is enough; with $ at the end it must be the whole name.
@export var paint_material := "Carpaint"
@export var tyre_material := "Tyre"
@export var wheel_materials: Array[String] = ["Tyre", "EXT_RIM", "EXT_Disc"]    ## everything that turns with the wheels
@export var disc_material := "EXT_Disc"        ## the brake discs among them, which glow when hot; empty = none to see
@export var shadow_materials: Array[String] = ["Carpaint", "baked_EXT"]         ## the outer shell; the rest casts no shadow
## The cabin, by the start of the name: drawn with less detail when seen from outside
@export var cabin_materials: Array[String] = ["INT_"]
@export var tail_material := "Emissive_Light_Rear"
## Painted lamps behind clear glass, if the model has them: they light up through their own picture
@export var tail_picture_material := ""
@export var head_picture := false             ## the same for head_material
@export var head_material := "Emissive_Light_Front"
@export var exhaust_material := "ESCAPAMENTO"  ## flames come from its two tips (material or part name); empty = no flames
@export var exhaust_tips: PackedVector3Array = []   ## or the pipes' ends themselves, in the car's own metres (+z backwards)
## Materials used at both ends of the car. They are cut in two, named "..._Front" and "..._Rear" from then on,
## so a tail light can be red without the headlight turning red too.
@export var split_ends: Array[String] = []
## Repairs for materials the model file describes badly: full name -> [colour, metallic, roughness]
@export var finishes := {}
@export var has_livery := true                ## the model brings its own painted design
## The Maserati stores its livery's coordinates about 900 times too large, with a correction that the import drops.
## Without it the whole livery repeats on every few millimetres. 1 = the model is right as it is.
@export var livery_scale := 0.00111

## How much larger than a normal car the design laid around it is: 1 covers 5.4 m of length and 1.8 m of height
@export var wrap_scale := 1.0
## Lamps under lids: how far the model's node "Popup_Lamps" swings up while the lights are on, in degrees
@export var popup_degrees := 0.0

## Colours only this car comes in, at most eight, new ones at the end: [name, colour], or for a race livery [name, colour of the card, picture]:
## "model" is the picture in the model, a file from tools/make_liveries.py, or one from tools/make_wraps.py. Empty = the usual ones, GameSettings.PAINTS.
@export var own_paints: Array = []

@export_group("Look")
@export var under_shadow_size := Vector2(2.75, 5.6)    ## soft dark patch on the road, width and length
@export var sharp_box := AABB(Vector3(-1.25, 0.22, -2.75), Vector3(2.5, 1.38, 5.5))   ## no motion blur in here
@export var headlight_position := Vector3(0.68, 0.72, -2.3)
@export var headlight_energy := 50.0          ## how much they light the road
@export var headlight_range := 130.0
@export var headlight_spread := 34.0          ## soft extra light on the road just ahead of the car
@export var headlight_color := Color(0.93, 0.96, 1.0)
@export var brake_glow := 10.0                ## tail lights when braking; large lamps need less
@export var tail_light_position := Vector3(0.0, 0.7, 2.9)

@export_group("Cameras")
@export var roof_offset := Vector3(0.0, 1.5, 0.25)
@export var bonnet_offset := Vector3(0.0, 1.02, -1.35)
@export var cockpit_offset := Vector3(-0.32, 1.0, 0.0)
@export var cockpit_tilt := -3.0              ## degrees; negative looks down at the wheel
@export var garage_distance := 0.0            ## metres further back in the garage, for a tall car
@export var chase_lift := 0.0                 ## metres the chase views are raised, for a tall car
@export var chase_back := 0.0                 ## metres they stay further behind, for a long car

@export_group("Layout")
@export var wheelbase := 2.75
@export var track := 1.8
@export var wheel_radius := 0.34
@export var axle_height := 0.55               ## raise/lower to change ride height
@export var car_mass := 1800.0
@export var center_of_mass_offset := Vector3(0.0, 0.25, -0.1)
## The collision body, as rings from the floor up: height, half width, half length
@export var body_rings: Array[Vector3] = [Vector3(0.25, 0.96, 2.05), Vector3(0.42, 1.0, 2.3), Vector3(0.80, 1.0, 2.3), Vector3(1.0, 0.8, 1.7)]

@export_group("Drive (real newtons)")
@export var front_wheel_drive := false
@export var four_wheel_drive := false        ## every wheel gets a quarter: half the load per tyre on wet road and grass
@export var reverse_power_n := 4500.0        ## total push when reversing
@export var brake_strength := 35.0            ## pedal fully down
@export var brake_bias_front := 0.6

@export_group("Engine & Gearbox")
@export var peak_torque := 1200.0              ## Nm
## Share of the peak torque at each engine speed
@export var torque_rpm: Array[float] = [1000.0, 2500.0, 4000.0, 5500.0, 6500.0, 7300.0, 7800.0]
@export var torque_share: Array[float] = [0.6, 0.85, 1.0, 1.0, 0.93, 0.75, 0.0]
@export var idle_rpm := 1000.0
@export var redline_rpm := 7500.0
@export var upshift_rpm := 7000.0             ## auto mode
@export var downshift_rpm := 3000.0           ## auto mode, coasting
@export var kickdown_rpm := 1500.0            ## added to it at full throttle
@export var launch_rpm := 3500.0              ## clutch slip in 1st gear for strong launches
@export var gear_ratios: Array[float] = [3.6, 2.4, 1.75, 1.35, 1.08, 0.88]
@export var final_drive := 3.4
@export var drivetrain_efficiency := 0.9
@export var shift_time := 0.15                ## seconds of torque cut per shift

@export_group("Sound")
@export var sound_set := "maserati_gt3"       ## an engine of tools/make_engine_sounds.js
@export_range(0.0, 1.0) var sound_volume := 1.0
@export_range(0.0, 1.0) var turbo := 0.0          ## how loud its turbo whistles and blows off; 0 = it has none
@export var air_brakes := false                   ## a lorry or bus: the brakes hiss when they let go
@export var crackle := true                   ## exhaust pops on lift-off and shifts

@export_group("Steering")
@export var max_steer := 0.5
@export var min_steer := 0.09
@export var steer_fade_speed := 60.0

@export_group("Grip & Suspension")
@export var corner_accel := 18.0              ## m/s² this car holds in a corner on dry asphalt; computer drivers plan with it
@export var brake_accel := 4.3               ## the same for braking
## Computer drivers plan their braking with this instead, when it is set: for a car that really stops shorter
## than brake_accel says (the garage keeps showing brake_accel).
@export var driver_brake := 0.0
@export var front_grip := 2.4              ## keep grip BELOW the tip-over limit; front > rear = understeer
@export var rear_grip := 2.3
@export var suspension_stiffness := 60.0
@export var suspension_max_force := 20000.0    ## newtons per wheel; too low and the outer side sinks in fast corners
@export var damping_compression := 3.0
@export var damping_relaxation := 3.6
@export var roll_influence := 0.2

@export_group("Aero")
@export var downforce := 0.90
@export var downforce_rear := 0.3            ## metres behind the middle where it pushes; more = calmer tail at speed
@export var drag := 0.34                     ## grows with the square of the speed
@export var air_damping := 0.1                ## grows with the speed itself; this is what limits the Maserati's top speed


var _half := Vector2.ZERO


## Half the width and half the length of the body, in metres.
func half_size() -> Vector2:
	if _half == Vector2.ZERO:             # asked hundreds of times a step by the computer drivers
		for ring in body_rings:
			_half = _half.max(Vector2(ring.y, ring.z))
	return _half
