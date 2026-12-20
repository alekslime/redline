class_name LookPreset
extends Resource
## One time of day: sun, sky, air and grade. The presets are looks/*.tres: open one in the Inspector to tune it.
## atmosphere.gd applies it.

@export var label := ""

@export_group("Sun")
@export_range(0.0, 90.0) var sun_height := 40.0          ## degrees above the horizon; lower = longer shadows
@export_range(-180.0, 180.0) var sun_direction := 0.0    ## compass direction, degrees
@export var sun_energy := 2.0
@export var sun_color := Color.WHITE
@export_range(0.0, 5.0) var sun_softness := 0.5          ## size of the sun in degrees; larger = softer shadow edges

@export_group("Sky")
@export var sky_top := Color(0.13, 0.33, 0.66)
@export var sky_horizon := Color(0.66, 0.79, 0.9)
@export var sky_energy := 1.0
@export_range(0.0, 1.0) var cloud_cover := 0.3           ## 0 = clear, 1 = closed
@export var cloud_color := Color.WHITE
@export var cloud_shade := Color(0.6, 0.65, 0.72)        ## underside of thick cloud

@export_range(0.0, 1.0) var stars := 0.0

@export_group("Weather and lamps")
@export_range(0.0, 1.0) var rain := 0.0                  ## falling rain and wheel spray
@export_range(0.0, 1.0) var wetness := 0.0               ## how wet the ground is: its shine, and the grip (Circuit.FEEL)
@export_range(0.0, 1.0) var snow := 0.0                  ## falling snow, how white the ground is, and the grip (Circuit.FEEL)
@export var headlights := false
@export var sun_shadows := true                          ## off at night: the floodlights outshine the moon, and it saves 6 ms
@export var floodlights := 0.0                           ## brightness of the masts along the track; 0 = off
@export var window_glow := 0.0                           ## lit windows in the buildings

@export_range(0.0, 1.0) var ghost_light := 1.0           ## brightness of the ghost car; lower in the dark, or it glows

@export_group("Air")
@export var ambient_energy := 1.0                        ## light in the shadows; lower = more contrast
@export var shadow_color := Color(0.5, 0.53, 0.58)       ## light in the shadows where it is not the sky's own colour
@export_range(0.0, 1.0) var shadow_neutral := 0.0        ## how much of shadow_color is used; 0 = all sky (blue)
@export var haze_color := Color(0.7, 0.8, 0.9)
@export var haze_density := 0.0003

@export_group("Grade")
@export var exposure := 1.25
@export var contrast := 1.05
@export var saturation := 1.05


## The kind of road: lap times are only compared on the same one.
func road() -> String:
	return "snow" if snow > 0.5 else "wet" if wetness > 0.5 else "dry"
