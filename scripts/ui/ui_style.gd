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


## A parallelogram filling `r`, leaning like the letters used to.
static func slanted(r: Rect2) -> PackedVector2Array:
	var s := r.size.y * SLANT
	return PackedVector2Array([r.position + Vector2(s, 0), Vector2(r.end.x, r.position.y), r.end - Vector2(s, 0), Vector2(r.position.x, r.end.y)])
