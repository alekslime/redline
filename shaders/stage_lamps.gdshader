shader_type sky;
// The dark studio around the car. On screen: near black, a little lighter just above the floor, with two red stripes
// leaning like the slashes of the logo, glowing in the middle and fading out at both ends. In the reflections of the
// paint: long bright strip lamps over and beside the car in a black room, which draw the white streaks along the body.
// Lacquer only mirrors the sky, so this is the one place where they can be.
// shaders/stage_floor_fade.gdshader works out the same background, so the floor melts into it with no line.

uniform float light = 4.0;
uniform vec3 tint : source_color = vec3(1.0, 0.985, 0.96);
uniform vec3 horizon : source_color = vec3(0.035);     // just above the floor
uniform vec3 top : source_color = vec3(0.006);         // high up
uniform vec3 low : source_color = vec3(0.02);          // the floor far away
uniform vec3 stripe : source_color = vec3(0.89, 0.06, 0.12);
uniform float stripe_light = 1.6;
uniform float aspect = 1.778;                          // width / height of the screen, from showroom.gd
uniform vec2 stripe_move = vec2(0.0);                // shifts the stripes on the screen (the icon, tools/make_icon.gd)

// A soft-edged rectangle, `size` from the middle to the edge
float box(vec2 p, vec2 size, float soft) {
	vec2 d = smoothstep(size + soft, size - soft, abs(p));
	return d.x * d.y;
}

// The two stripes, fixed on the screen like a printed backdrop
float stripes(vec2 uv) {
	vec2 q = vec2(uv.x * aspect, uv.y) + stripe_move;
	float s = q.x + q.y;              // across the stripes
	float t = q.x - q.y;              // along them
	float edge = 0.004;
	float a = smoothstep(1.33 - edge, 1.33 + edge, s) * smoothstep(1.45 + edge, 1.45 - edge, s);
	float b = smoothstep(1.51 - edge, 1.51 + edge, s) * smoothstep(1.63 + edge, 1.63 - edge, s);
	float glow = exp(-pow((t - 0.6) / 0.34, 2.0));          // brightest behind the car, gone at both ends
	return (a + b * 0.85) * glow * smoothstep(0.66, 0.46, uv.y);    // and gone before the floor
}

vec3 background(vec3 d, vec2 uv) {
	float up = smoothstep(0.0, 0.42, d.y);
	float down = smoothstep(0.0, -0.3, d.y);
	vec3 c = mix(mix(horizon, top, up * (2.0 - up)), low, down);
	return c + stripe * stripe_light * stripes(uv);
}

void sky() {
	vec3 d = EYEDIR;
	if (AT_CUBEMAP_PASS) {
		float lamps = 0.0;
		if (d.y > 0.02) {
			// Three long thin lamps over the car, a little across it, for streaks over bonnet, roof and boot
			vec2 p = d.xz / d.y * 4.3;
			mat2 turn = mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94));
			vec2 r = turn * p;
			lamps += box(r - vec2(-1.1, 0.0), vec2(0.16, 4.2), 0.08);
			lamps += box(r - vec2(0.0, 0.0), vec2(0.22, 4.2), 0.1);
			lamps += box(r - vec2(1.2, 0.0), vec2(0.12, 4.2), 0.06) * 0.8;
		}
		if (abs(d.x) > 0.05) {
			// A long low lamp on each side, for a line along the flanks
			vec2 p = vec2(d.z, d.y) / abs(d.x) * 5.0;
			lamps += box(p - vec2(0.4, 1.4), vec2(4.6, 0.14), 0.08) * (d.x < 0.0 ? 1.0 : 0.7);
			lamps += box(p - vec2(0.4, 2.6), vec2(4.6, 0.1), 0.06) * 0.5;
		}
		// The red stripes of the backdrop, faintly, behind the car
		float wall = 0.01 * exp(-pow((d.y - 0.08) / 0.16, 2.0));
		COLOR = tint * (lamps * light + wall + 0.002);
	} else {
		COLOR = background(d, SCREEN_UV);
	}
}
