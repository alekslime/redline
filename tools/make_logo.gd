extends SceneTree
## Draws the logo: rising rev bars with the last one in the red, next to the name in heavy Saira italic.
## The letters become plain outlines, so the files look the same on machines without the font.
## Run:  godot --headless --path . -s res://tools/make_logo.gd     (writes logo/*.svg, logo/*.png, icon.svg)

const RED := "#b3131c"
const WHITE := "#ffffff"
const BLACK := "#0a0a0b"
const SLANT := 0.2126            ## the lean of the letters (12 degrees), used for the bars too
const CAP := 100.0               ## height of the capitals; everything else is measured from this


func _initialize() -> void:
	var word := _word("REDLINE", 800)
	for v in [["light", WHITE], ["dark", BLACK]]:
		var mark := _bars(Vector2.ZERO, CAP, v[1])
		var gap: float = mark[1] + 30.0
		var body: String = mark[0] + '<path fill="%s" transform="translate(%.2f 0)" d="%s"/>' % [v[1], gap, word[0]]
		_save("logo/redline_%s" % v[0], body, Rect2(-2, -2, gap + word[1] + 4, CAP + 4), 2.0)
		if v[0] == "light":
			_save("logo/splash", body, Rect2(-2, -2, gap + word[1] + 4, CAP + 4), 0.8)    # shown while the game starts
		_save("logo/mark_%s" % v[0], mark[0], Rect2(-2, -2, mark[1] + 4, CAP + 4), 4.0)
	# App icon: the mark on a black rounded square
	var m := _bars(Vector2.ZERO, 150.0, WHITE)
	var icon := '<rect width="256" height="256" rx="52" fill="%s"/><g transform="translate(%.2f 53)">%s</g>' % [BLACK, (256.0 - m[1]) * 0.5, m[0]]
	_save("icon", icon, Rect2(0, 0, 256, 256), 0.0)
	_save("logo/icon", icon, Rect2(0, 0, 256, 256), 2.0)
	quit()


## Four slanted bars, each taller than the last. Returns [svg, width].
func _bars(at: Vector2, h: float, color: String) -> Array:
	var w := h * 0.2
	var step := w + h * 0.085
	var out := ""
	var heights := [0.34, 0.56, 0.78, 1.0]
	for i in 4:
		var x: float = at.x + i * step
		var top: float = h * (1.0 - heights[i])
		out += '<path fill="%s" d="M%.2f %.2fL%.2f %.2fL%.2f %.2fL%.2f %.2fZ"/>' % [RED if i == 3 else color,
			x, at.y + h, x + (h - top) * SLANT, at.y + top, x + (h - top) * SLANT + w, at.y + top, x + w, at.y + h]
	return [out, step * 3.0 + w + h * SLANT]


## The text as one SVG path, capitals from y = 0 to CAP. Returns [path data, width].
func _word(text: String, weight: int) -> Array:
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
		pen += ts.font_get_glyph_advance(rid, size, g).x + size * 0.012    # a touch of air between letters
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
