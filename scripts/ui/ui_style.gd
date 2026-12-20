class_name UiStyle
extends RefCounted
## The three colours and two fonts every menu and HUD part uses.

const RED := Color(0.62, 0.045, 0.075)        ## the accent, for filled shapes
const RED_LIT := Color(0.86, 0.12, 0.14)      ## the same red for thin lines and small marks, which look darker than they are
const BLACK := Color(0.025, 0.025, 0.028)
const WHITE := Color(0.96, 0.96, 0.96)

const SLANT := 0.2126                         ## the lean of the italic letters (12 degrees); slanted shapes follow it

static var _fonts := {}


static func font(weight: int, italic := false) -> Font:
	var key := "%d%s" % [weight, italic]
	if not _fonts.has(key):
		var f := FontVariation.new()
		f.base_font = load("res://fonts/Saira-Italic.ttf" if italic else "res://fonts/Saira.ttf")
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		# Saira joins "TT" into one sign, which leaves a notch in heavy titles
		f.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("liga"): 0}
		_fonts[key] = f
	return _fonts[key]


static func dim(alpha: float) -> Color:
	return Color(WHITE, alpha)


static func slab(alpha: float) -> Color:
	return Color(BLACK, alpha)


## A parallelogram filling `r`, leaning like the letters.
static func slanted(r: Rect2) -> PackedVector2Array:
	var s := r.size.y * SLANT
	return PackedVector2Array([r.position + Vector2(s, 0), Vector2(r.end.x, r.position.y), r.end - Vector2(s, 0), Vector2(r.position.x, r.end.y)])
