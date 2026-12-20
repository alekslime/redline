shader_type sky;
// Clean gradient sky with soft clouds and a sun disc. The clouds stand still on purpose:
// a sky that never changes lets Godot render the reflections once instead of every frame.

uniform vec3 top_color : source_color;
uniform vec3 horizon_color : source_color;
uniform vec3 ground_color : source_color = vec3(0.2, 0.21, 0.2);
uniform vec3 cloud_color : source_color;
uniform vec3 cloud_shade : source_color;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform float cloud_cover = 0.3;
uniform float energy = 1.0;
uniform float stars = 0.0;

void sky() {
	float up = EYEDIR.y;
	vec3 col = mix(horizon_color, top_color, pow(clamp(up, 0.0, 1.0), 0.45));
	float facing = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	vec3 sun_tint = LIGHT0_COLOR * LIGHT0_ENERGY;
	if (stars > 0.0 && up > 0.0 && !AT_CUBEMAP_PASS) {
		vec3 g = EYEDIR * 140.0;
		vec3 cell = floor(g);
		vec3 h = fract(sin(vec3(dot(cell, vec3(12.9, 78.2, 37.7)), dot(cell, vec3(39.3, 11.1, 83.1)), dot(cell, vec3(73.1, 52.2, 9.1)))) * 43758.5);
		float d = length(fract(g) - 0.3 - h * 0.4);
		col += vec3(0.9, 0.95, 1.0) * step(0.985, h.x) * smoothstep(0.2, 0.05, d) * stars * (0.3 + h.y) * smoothstep(0.0, 0.35, up);
	}
	if (up > 0.0) {
		// Seen on a flat layer above, so clouds crowd together towards the horizon like real ones
		vec2 uv = EYEDIR.xz / (up + 0.12) * 0.13 + 0.35;
		float n = texture(cloud_noise, uv).r * 0.75 + texture(cloud_noise, uv * 3.7 + 0.2).r * 0.25;
		float edge = mix(0.78, 0.12, cloud_cover);
		float cloud = smoothstep(edge, edge + 0.32, n);
		float thick = smoothstep(edge + 0.1, edge + 0.5, n);
		vec3 lit = mix(cloud_color, cloud_shade, thick * 0.8);
		lit += sun_tint * pow(facing, 12.0) * 0.06;
		cloud *= smoothstep(0.02, 0.2, up);               // melt into the haze at the horizon
		col += sun_tint * (pow(facing, 10.0) * 0.04 + pow(facing, 200.0) * 0.2);
		col = mix(col, lit, cloud * 0.92);
		// The disc is kept out of the reflections, where it would turn into bright speckles
		if (!AT_CUBEMAP_PASS) {
			col += sun_tint * smoothstep(0.99988, 0.99996, facing) * 6.0 * (1.0 - cloud);
		}
	} else {
		col = mix(horizon_color, ground_color, smoothstep(0.0, 0.12, -up));
	}
	COLOR = col * energy;
}
