shader_type sky;
// Not a sky: what the paint mirrors in the showroom. Three long soft lamps, one above the car and one on each
// side, in a dark room. Lacquer only mirrors the sky, so this is the one place where they can be.

uniform float light = 4.0;
uniform vec3 tint : source_color = vec3(1.0, 0.985, 0.96);

// A soft-edged rectangle, `size` from the middle to the edge
float box(vec2 p, vec2 size, float soft) {
	vec2 d = smoothstep(size + soft, size - soft, abs(p));
	return d.x * d.y;
}

void sky() {
	vec3 d = EYEDIR;
	float lamps = 0.0;
	if (d.y > 0.02) {
		vec2 p = d.xz / d.y * 4.3;
		lamps += box(p, vec2(0.95, 3.6), 0.35) * 0.9;
	}
	if (abs(d.x) > 0.05) {
		vec2 p = vec2(d.z, d.y) / abs(d.x) * 5.0;
		lamps += box(p - vec2(0.4, 1.7), vec2(4.2, 0.45), 0.5) * (d.x < 0.0 ? 1.0 : 0.6);
	}
	// The curtain, faintly lit near the floor
	float wall = 0.035 * exp(-pow((d.y - 0.08) / 0.16, 2.0));
	COLOR = tint * (lamps * light + wall + 0.006);
}
