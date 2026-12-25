class_name UiStyle
extends RefCounted
## The colours and fonts every menu and HUD part uses: thin white upright letters, narrowed a little, with a soft
## shadow so they read on any picture. Yellow is the one accent (what is chosen, what is better); red only warns.

const RED := Color(0.62, 0.045, 0.075)        ## for filled shapes that warn
const RED_LIT := Color(1.0, 0.23, 0.19)       ## warnings, the redline, slower times
const YELLOW := Color(0.961, 0.773, 0.094)    ## the accent: the choice, a better time, the gear
const BLACK := Color(0.025, 0.025, 0.028)
const WHITE := Color(0.96, 0.96, 0.96)
const INK := Color(0.07, 0.075, 0.08)         ## dark letters, on the light grey of the car selection

const SLANT := 0.2126                         ## the lean of slanted shapes (12 degrees)
const NARROW := 78.0                          ## width of the letters, percent of normal
const SHADOW := Color(0, 0, 0, 0.5)

static var _fonts := {}
static var _round := {}          # pictures of dots and rings, by size and line width


## `italic` is kept for older callers: every letter is upright now.
static func font(weight: int, _italic := false, spacing := 0) -> Font:
	var key := "%d_%d" % [weight, spacing]
	if not _fonts.has(key):
		var f := FontVariation.new()
		f.base_font = load("res://fonts/Saira.ttf")
		var ts := TextServerManager.get_primary_interface()
		f.variation_opentype = {ts.name_to_tag("wght"): weight, ts.name_to_tag("wdth"): NARROW}
		# Saira joins "TT" into one sign, which leaves a notch in heavy titles
		f.opentype_features = {ts.name_to_tag("liga"): 0}
		f.spacing_glyph = spacing
		_fonts[key] = f
	return _fonts[key]


## The small spaced-out capitals over values and lists ("BEST", "LAP", "CAR SELECTION").
static func label_font() -> Font:
	return font(500, false, 3)


static func dim(alpha: float) -> Color:
	return Color(WHITE, alpha)


static func slab(alpha: float) -> Color:
	return Color(BLACK, alpha)


## Text with its soft shadow. `align` and `width` as in draw_string.
static func text(on: CanvasItem, f: Font, at: Vector2, words: String, size: int, color := WHITE,
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	if color.a > 0.05 and color.v > 0.5:            # dark letters need no shadow
		on.draw_string(f, at + Vector2(0, 1.5), words, align, width, size, Color(SHADOW, SHADOW.a * color.a))
	on.draw_string(f, at, words, align, width, size, color)


static func text_width(f: Font, words: String, size: int) -> float:
	return f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Round dots, rings and four-cornered shapes for parts that are drawn again every frame. Godot's draw_circle,
## draw_arc and draw_colored_polygon each cost 50 to 90 microseconds on the CPU (Godot 4.8), so a HUD with a few
## dozen of them took 2 to 3 ms a frame. These draw a small picture or a single primitive instead, for about 1.

## A filled round dot with a soft edge, like draw_circle(centre, radius, color, true, -1, true).
static func disc(on: CanvasItem, centre: Vector2, radius: float, color: Color) -> void:
	ring(on, centre, radius * 0.5, radius, color)


## A round line `width` wide whose middle is `radius` from the centre, like draw_circle(..., false, width, true).
static func ring(on: CanvasItem, centre: Vector2, radius: float, width: float, color: Color) -> void:
	var outer := radius + width * 0.5
	if outer <= 0.0:
		return
	on.draw_texture_rect(_round_picture(outer, minf(width / outer, 1.0)), Rect2(centre - Vector2.ONE * outer, Vector2.ONE * outer * 2.0), false, color)


## A filled shape of three or four corners, like draw_colored_polygon.
static func shape(on: CanvasItem, corners: PackedVector2Array, color: Color) -> void:
	on.draw_primitive(corners, PackedColorArray([color]), PackedVector2Array())


# White on clear, drawn at two to four times the size it is shown, with an edge two texels soft.
static func _round_picture(outer: float, thick: float) -> ImageTexture:
	var px := clampi(nearest_po2(ceili(outer * 4.0)), 16, 64)
	var key := Vector2i(px, roundi(thick * 40.0))
	if not _round.has(key):
		var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
		var mid := px * 0.5
		var r := mid - 1.0
		var inner := r * (1.0 - key.y / 40.0)
		for y in px:
			for x in px:
				var d := Vector2(x + 0.5 - mid, y + 0.5 - mid).length()
				var a := clampf((r - d) * 0.5 + 0.5, 0.0, 1.0)
				if key.y < 40:
					a *= clampf((d - inner) * 0.5 + 0.5, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_round[key] = ImageTexture.create_from_image(img)
	return _round[key]


## A parallelogram filling `r`, leaning like the letters used to.
static func slanted(r: Rect2) -> PackedVector2Array:
	var s := r.size.y * SLANT
	return PackedVector2Array([r.position + Vector2(s, 0), Vector2(r.end.x, r.position.y), r.end - Vector2(s, 0), Vector2(r.position.x, r.end.y)])


static var _logos := {}


## The logo drawn from its outlines (LogoArt), `height` pixels tall at the design size of the menus. Drawn at twice
## that and with mipmaps, so it stays sharp on bigger screens and when shown smaller. Kept once made.
static func logo(dark: bool, height: float) -> Texture2D:
	var key := "%s%d" % [dark, roundi(height)]
	if not _logos.has(key):
		var svg: String = LogoArt.DARK if dark else LogoArt.LIGHT
		var tall := float(svg.get_slice('height="', 1).get_slice('"', 0))
		var img := Image.new()
		img.load_svg_from_string(svg, maxf(height * 2.0 / tall, 0.05))
		img.generate_mipmaps()
		_logos[key] = ImageTexture.create_from_image(img)
	return _logos[key]
