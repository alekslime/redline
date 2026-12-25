class_name TrackSpec
extends Resource
## Everything that differs from one circuit to the next. circuit.gd is the same for all of them.
## The files are tracks/*.tres; GameSettings.TRACKS lists them in the order of the menu.

@export var label := "Silverstone"
@export var model_path := "res://models/tracks/silverstone/silverstone.glb"
## The racing line: a script with static line() and room(), made by a tool (see tools/make_line*.py).
@export var line_path := "res://scripts/track/circuit_data.gd"
@export var records := "silverstone"          ## start of the names of its best-lap files; never change it once used
## Rays that look for the ground start this far above a point. Below a bridge they must start under it.
@export var ray_height := 40.0
## Where the crowd sits, by material name. Rows: upright strips with a picture of seats on them; `seat_heights` are
## the heights in that picture where the middle of a seat is. Slopes: stands without seats, sloping to the road.
@export var seat_rows: Array[String] = []
@export var seat_heights: Array[float] = []
@export var seat_slopes: Array[String] = []
## Stands whose seats are modelled: long flat benches get a row of people along their middle, single seats one each.
@export var seat_benches: Array[String] = []
## Pictures of every look on the race screen, made by tools/make_pictures.gd; %d is the look.
@export var cards := "res://ui/look_%d.webp"
