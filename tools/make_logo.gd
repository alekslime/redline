extends SceneTree
## Draws the logo: a rev counter with its needle in the red zone, next to the name in light, widely spaced Saira italic.
## The letters become plain outlines, so the files look the same on machines without the font.
## Run:  godot --headless --path . -s res://tools/make_logo.gd     (writes logo/*.svg, logo/*.png, icon.svg)

const RED := "#c8102e"
const WHITE := "#f4f4f2"
const BLACK := "#0a0a0b"
const CAP := 100.0               ## height of the capitals; everything else is measured from this
const FROM := 135.0              ## the scale starts down on the left (degrees, clockwise from the right)...
const SWEEP := 270.0             ## ...and goes three quarters of the way round
const RED_FROM := 0.78           ## where the red zone starts, along the scale
const NEEDLE := 0.89             ## where the needle points: in the red


func _initialize() -> void:
	var word := _word("REDLINE", 520, 0.16)
	for v in [["light", WHITE], ["dark", BLACK]]:
		# The gauge a little taller than the letters, its middle level with theirs
		var r := CAP * 0.72
		var c := Vector2(r, CAP * 0.5 + r * 0.146)
		var mark := _gauge(c, r, v[1], 11)
		var gap := r * 2.0 + 58.0
		var body: String = mark + '<path fill="%s" transform="translate(%.2f 0)" d="%s"/>' % [v[1], gap, word[0]]
		var box := Rect2(-r * 0.08, c.y - r * 1.06, gap + word[1] + r * 0.16, r * 1.85)
		_save("logo/redline_%s" % v[0], body, box, 2.0)
		if v[0] == "light":
			_save("logo/splash", body, box, 0.8)    # shown while the game starts
		# The mark alone, as in the corner of the menus: fewer ticks, so it stays clear when small
		var small := _gauge(Vector2(r, r * 1.06), r, v[1], 7)
		_save("logo/mark_%s" % v[0], small, Rect2(-r * 0.08, 0, r * 2.16, r * 1.85), 4.0)
	# App icon: the gauge on a black rounded square
	var icon := '<rect width="256" height="256" rx="52" fill="%s"/>' % BLACK + _gauge(Vector2(128, 140), 92.0, WHITE, 9)
	_save("icon", icon, Rect2(0, 0, 256, 256), 0.0)
	_save("logo/icon", icon, Rect2(0, 0, 256, 256), 2.0)
	quit()


## Where along the scale t (0 to 1) lies, as a direction from the middle.
func _along(t: float) -> Vector2:
	var a := deg_to_rad(FROM + SWEEP * t)
	return Vector2(cos(a), sin(a))


## A rev counter round c: `ticks` marks (every other one longer), a solid red zone along the outside,
## and a slim needle pointing into it from a hub.
func _gauge(c: Vector2, r: float, color: String, ticks: int) -> String:
	var s := ""
	# The red zone: a band along the outer edge, from RED_FROM to the end of the scale
	var steps := 24
	var band := r * 0.14
	var outer := PackedStringArray()
	var inner := PackedStringArray()
	for i in steps + 1:
		var t := lerpf(RED_FROM, 1.0, float(i) / steps)
		var d := _along(t)
		outer.append("%.2f %.2f" % [c.x + d.x * r, c.y + d.y * r])
		inner.insert(0, "%.2f %.2f" % [c.x + d.x * (r - band), c.y + d.y * (r - band)])
	s += '<path fill="%s" d="M%sL%sZ"/>' % [RED, "L".join(outer), "L".join(inner)]
	# The marks, inside the band
	for i in ticks:
		var t := float(i) / (ticks - 1)
		var d := _along(t)
		var long := i % 2 == 0
		var a := c + d * (r - band - r * (0.26 if long else 0.15))
		var b := c + d * (r - band - r * 0.04)
		s += '<line x1="%.2f" y1="%.2f" x2="%.2f" y2="%.2f" stroke="%s" stroke-width="%.2f"/>' % [
			a.x, a.y, b.x, b.y, RED if t >= RED_FROM else color, r * (0.12 if long else 0.08)]
	# The needle: long and thin, a short tail behind the hub
	var nd := _along(NEEDLE)
	var side := Vector2(-nd.y, nd.x)
	var tip := c + nd * r * 0.84
	var tail := c - nd * r * 0.18
	s += '<path fill="%s" d="M%.2f %.2fL%.2f %.2fL%.2f %.2fZ"/>' % [RED, tail.x + side.x * r * 0.07, tail.y + side.y * r * 0.07,
		tip.x, tip.y, tail.x - side.x * r * 0.07, tail.y - side.y * r * 0.07]
	s += '<circle cx="%.2f" cy="%.2f" r="%.2f" fill="%s"/>' % [c.x, c.y, r * 0.13, color]
	return s


## The text as one SVG path, capitals from y = 0 to CAP. Returns [path data, width].
func _word(text: String, weight: int, air := 0.012) -> Array:
	var ts := TextServerManager.get_primary_interface()
	var font := FontVariation.new()
	font.base_font = load("res://fonts/Saira-Italic.ttf")
	font.variation_opentype = {ts.name_to_tag("wght"): weight}
	var rid: RID = font.get_rids()[0]
	var size := 256
	var cap := 0.0
	var pen := 0.0
	var glyphs := []
	var left := INF
	var right := 0.0
	for i in text.length():
		var g := ts.font_get_glyph_index(rid, size, text.unicode_at(i), 0)
		var c := ts.font_get_glyph_contours(rid, size, g)
		for p: Vector3 in c.points:
			cap = maxf(cap, absf(p.y))
			left = minf(left, p.x + pen)
			right = maxf(right, p.x + pen)
		glyphs.append([c, pen])
		pen += ts.font_get_glyph_advance(rid, size, g).x + size * air    # air between letters
	var k := CAP / cap
	var flip: bool = glyphs[0][0].points[0].y > 0.0 or glyphs[0][0].points[1].y > 0.0    # font units count upwards
	var d := ""
	for g in glyphs:
		var pts: PackedVector3Array = g[0].points
		var from := 0
		for end: int in g[0].contours:
			var loop := []
			for i in range(from, end + 1):
				var y := CAP - pts[i].y * k if flip else CAP + pts[i].y * k
				loop.append([Vector2((pts[i].x + g[1] - left) * k, y), int(pts[i].z) == TextServer.CONTOUR_CURVE_TAG_ON])
			d += _contour(loop)
			from = end + 1
	return [d, (right - left) * k]


## TrueType outlines: quadratic curves, with the points between two control points left out.
func _contour(loop: Array) -> String:
	var n := loop.size()
	var start := 0
	while start < n and not loop[start][1]:
		start += 1
	var d := "M%.2f %.2f" % [loop[start][0].x, loop[start][0].y]
	var i := 1
	while i <= n:
		var p: Array = loop[(start + i) % n]
		if p[1]:
			d += "L%.2f %.2f" % [p[0].x, p[0].y]
			i += 1
			continue
		var q: Array = loop[(start + i + 1) % n]
		var to: Vector2 = q[0] if q[1] else (p[0] + q[0]) * 0.5
		d += "Q%.2f %.2f %.2f %.2f" % [p[0].x, p[0].y, to.x, to.y]
		i += 2 if q[1] else 1
	return d + "Z"


func _save(path: String, body: String, box: Rect2, png_scale: float) -> void:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%.0f" height="%.0f" viewBox="%.2f %.2f %.2f %.2f">%s</svg>\n' % [
		box.size.x, box.size.y, box.position.x, box.position.y, box.size.x, box.size.y, body]
	if path == "icon" or path.begins_with("logo/") and not path in ["logo/icon", "logo/splash"]:
		var f := FileAccess.open("res://%s.svg" % path, FileAccess.WRITE)
		f.store_string(svg)
		f.close()
	if png_scale > 0.0:
		var img := Image.new()
		img.load_svg_from_string(svg, png_scale)
		img.save_png("res://%s.png" % path)
		print(path, " ", img.get_size())
