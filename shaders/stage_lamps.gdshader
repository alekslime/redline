shader_type sky;
// The showroom around the car. On screen: a soft grey gradient, lightest just above the floor behind the car and
// darker towards the top. In the reflections of the paint: three long soft lamps, one above the car and one on each
// side, in a dark room. Lacquer only mirrors the sky, so this is the one place where they can be.
// shaders/stage_floor_fade.gdshader works out the same gradient, so the floor melts into it with no line.

uniform float light = 4.0;
uniform vec3 tint : source_color = vec3(1.0, 0.985, 0.96);
uniform vec3 horizon : source_color = vec3(0.52);      // just above the floor
uniform vec3 top : source_color = vec3(0.26);          // high up
uniform vec3 low : source_color = vec3(0.44);          // the floor far away

// A soft-edged rectangle, `size` from the middle to the edge
float box(vec2 p, vec2 size, float soft) {
	vec2 d = smoothstep(size + soft, size - soft, abs(p));
	return d.x * d.y;
}

void sky() {
	vec3 d = EYEDIR;
	if (AT_CUBEMAP_PASS) {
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
	} else {
		float up = smoothstep(0.0, 0.42, d.y);
		float down = smoothstep(0.0, -0.3, d.y);
		COLOR = mix(mix(horizon, top, up * (2.0 - up)), low, down);
	}
}
