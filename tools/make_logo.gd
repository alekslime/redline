extends SceneTree
## Draws the logo: REDLINE in very wide, heavy Saira italic, under a red line that starts from two red slashes on the
## left and ends in a point coming down on the right. The square icon is the same with only the R.
## The letters become plain outlines, so the files look the same on machines without the font.
## Run:  godot --headless --path . -s res://tools/make_logo.gd
## Writes logo/*.svg, logo/*.png, icon.svg, and scripts/ui/logo_art.gd (the logo as text, so the menus can draw it sharp at any size).

const RED := "#e3101e"
const WHITE := "#f4f4f2"
const BLACK := "#0a0a0b"
const INK := "#121315"           ## the letters on the light grey of the car selection
const CAP := 100.0               ## height of the capitals; everything else is measured from this
const LEAN := 0.2                ## leaning the letters a little further than the font does
const RISE := 0.72               ## how far the slashes lean: sideways per unit up
const LINE_TOP := -30.0          ## the red line over the letters
const LINE_LOW := -17.0
const FOOT := 102.0              ## where the slashes and the point end, just under the letters


func _initialize() -> void:
	var art := {}
	for v in [["light", WHITE], ["dark", INK]]:
		var logo := _logo("REDLINE", v[1])
		_save("logo/redline_%s" % v[0], logo[0], logo[1], 2.0)
		art[v[0]] = _svg(logo[0], logo[1])
		if v[0] == "light":
			_save("logo/splash", logo[0], logo[1], 0.8)    # shown while the game starts
		var mark := _logo("R", v[1])
		_save("logo/mark_%s" % v[0], mark[0], mark[1], 4.0)
	# App icon: a big R under the line, its slashes running off the left edge of the black rounded square
	var m := _logo("R", WHITE)
	var r_w: float = _word("R", 900, 0.0, 125)[1]
	var k := 150.0 / (FOOT - LINE_TOP)
	var at := Vector2(138.0 - (r_w * 0.5 - CAP * 0.1) * k, 128.0 - (LINE_TOP + FOOT) * 0.5 * k)
	var icon := ('<defs><clipPath id="sq"><rect width="256" height="256" rx="52"/></clipPath></defs>' +
		'<rect width="256" height="256" rx="52" fill="%s"/><g clip-path="url(#sq)"><g transform="translate(%.2f %.2f) scale(%.4f)">%s</g></g>') % [
		BLACK, at.x, at.y, k, m[0]]
	_save("icon", icon, Rect2(0, 0, 256, 256), 0.0)
	_save("logo/icon", icon, Rect2(0, 0, 256, 256), 2.0)
	var f := FileAccess.open("res://scripts/ui/logo_art.gd", FileAccess.WRITE)
	f.store_string("class_name LogoArt\n## The logo as SVG text, written by tools/make_logo.gd: do not change it by hand.\n\nconst LIGHT := %s\nconst DARK := %s\n" % [
		JSON.stringify(art.light), JSON.stringify(art.dark)])
	f.close()
	quit()


## The word under the red line, with the two slashes before it and the point after it. Returns [svg, box].
func _logo(text: String, color: String) -> Array:
	var word := _word(text, 900, 0.0, 125)
	var w: float = word[1]
	var low_right := w - CAP * (0.2126 + LEAN)        # the bottom right corner of the last letter
	var s := '<path fill="%s" transform="matrix(1 0 %.4f 1 %.2f 0)" d="%s"/>' % [color, -LEAN, CAP * LEAN, word[0]]
	var up := FOOT - LINE_TOP
	var thick := 40.0
	# Two slashes; the second runs into the line
	# The second slash as close to the first letter at the top as the letters are to each other
	var x2 := CAP * (0.2126 + LEAN) - 20.0 - thick - FOOT * RISE
	var x1 := x2 - thick - 30.0
	s += _shape([Vector2(x1, FOOT), Vector2(x1 + up * RISE, LINE_TOP), Vector2(x1 + up * RISE + thick, LINE_TOP), Vector2(x1 + thick, FOOT)])
	var end := w + CAP * (1.05 if text.length() > 1 else 0.62)
	var point := Vector2(low_right + 26.0, FOOT)
	s += _shape([Vector2(x2, FOOT), Vector2(x2 + up * RISE, LINE_TOP), Vector2(end, LINE_TOP), point,
		Vector2(w + CAP * (0.42 if text.length() > 1 else 0.3), LINE_LOW), Vector2(x2 + thick + (FOOT - LINE_LOW) * RISE, LINE_LOW), Vector2(x2 + thick, FOOT)])
	var box := Rect2(x1 - 4.0, LINE_TOP - 4.0, end - x1 + 8.0, FOOT - LINE_TOP + 8.0)
	return [s, box]


func _shape(points: Array) -> String:
	var d := ""
	for i in points.size():
		d += ("M" if i == 0 else "L") + "%.2f %.2f" % [points[i].x, points[i].y]
	return '<path fill="%s" d="%sZ"/>' % [RED, d]


## The text as one SVG path, capitals from y = 0 to CAP. Returns [path data, width].
func _word(text: String, weight: int, air := 0.012, width := 100) -> Array:
	var ts := TextServerManager.get_primary_interface()
	var font := FontVariation.new()
	font.base_font = load("res://fonts/Saira-Italic.ttf")
	font.variation_opentype = {ts.name_to_tag("wght"): weight, ts.name_to_tag("wdth"): width}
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


func _svg(body: String, box: Rect2) -> String:
	return '<svg xmlns="http://www.w3.org/2000/svg" width="%.0f" height="%.0f" viewBox="%.2f %.2f %.2f %.2f">%s</svg>\n' % [
		box.size.x, box.size.y, box.position.x, box.position.y, box.size.x, box.size.y, body]


func _save(path: String, body: String, box: Rect2, png_scale: float) -> void:
	var svg := _svg(body, box)
	if path == "icon" or path.begins_with("logo/") and not path in ["logo/icon", "logo/splash"]:
		var f := FileAccess.open("res://%s.svg" % path, FileAccess.WRITE)
		f.store_string(svg)
		f.close()
	if png_scale > 0.0:
		var img := Image.new()
		img.load_svg_from_string(svg, png_scale)
		img.save_png("res://%s.png" % path)
		print(path, " ", img.get_size())
