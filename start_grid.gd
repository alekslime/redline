class_name StartGrid
extends Node3D
## The painted start line and grid boxes. They are projected onto the road, so they follow every bump.
## Set `circuit` (circuit.gd does).

@export var circuit: Circuit
@export var road_width := 14.5               ## between the white edge lines
@export var road_middle := 0.35              ## metres the road's middle lies right of the racing line here
@export var line_depth := 1.0                ## of the chequered line, metres
@export_range(0.0, 1.0) var paint := 0.9     ## how well the paint covers the road
@export_range(0.0, 1.0) var wear := 0.45     ## how much of it has been driven off

const PX := 64.0                ## pixels per metre


func _ready() -> void:
	var at := circuit.along(0.0)
	_project(_chequered(), Vector2(road_width, line_depth), at.translated_local(Vector3(road_middle, 0.0, 0.0)))
	var box := _bracket()
	for i in Circuit.GRID_SLOTS:
		# The line is just ahead of the nose of a car that stands in its slot
		_project(box, Vector2(2.9, 1.8), circuit.grid_slot(i).translated_local(Vector3(0.0, 0.0, -2.2)))


func _project(tex: Texture2D, size: Vector2, at: Transform3D) -> void:
	var d := Decal.new()
	d.texture_albedo = tex
	d.size = Vector3(size.x, 1.0, size.y)
	d.transform = at
	d.position.y = circuit.ground_y(at.origin, at.origin.y)
	d.upper_fade = 0.01
	d.lower_fade = 0.01
	d.cull_mask = 1                # the ground, not the cars
	d.distance_fade_enabled = true
	d.distance_fade_begin = 260.0
	d.distance_fade_length = 60.0
	add_child(d)


func _chequered() -> Texture2D:
	return _picture(Vector2(road_width, line_depth), func(m: Vector2) -> Color:
		var square := line_depth * 0.5
		return Color(0.02, 0.02, 0.02) if (int(m.x / square) + int(m.y / square)) % 2 == 0 else Color(0.86, 0.86, 0.84))


## A bar across the front with two short legs pointing back.
func _bracket() -> Texture2D:
	return _picture(Vector2(2.9, 1.8), func(m: Vector2) -> Color:
		var on := m.y < 0.16 or m.x < 0.12 or m.x > 2.9 - 0.12
		return Color(0.86, 0.86, 0.84, 1.0 if on else 0.0))


## Asks `color_at` for every pixel (position in metres) and rubs some of the paint off.
func _picture(size: Vector2, color_at: Callable) -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.frequency = 0.09
	noise.fractal_octaves = 4
	var w := roundi(size.x * PX)
	var h := roundi(size.y * PX)
	var img := Image.create(w, h, true, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var c: Color = color_at.call(Vector2(x + 0.5, y + 0.5) / PX)
			c.a *= paint * (1.0 - wear * smoothstep(-0.05, 0.4, noise.get_noise_2d(x, y)))
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
