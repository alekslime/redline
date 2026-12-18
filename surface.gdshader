shader_type spatial;
render_mode cull_disabled;
// Road, grass and sand. Keeps the model's own texture but takes the colour cast out of it, adds fine
// grain in world space (the originals are stretched along the track), and can get wet.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
uniform float metres = 0.0;            // > 0: lay the texture out evenly, one tile this wide, instead of as modelled
uniform vec3 tint : source_color = vec3(1.0);
uniform float saturation = 1.0;
uniform float base_roughness = 0.9;

// red: the noise. green, blue: how it rises along x and z, worked out beforehand to save two lookups
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float grain_size = 1.2;        // metres the noise covers before it repeats
uniform float grain = 0.4;             // how strongly the grain shows
uniform float bump = 0.4;
uniform float patches = 0.25;          // large, soft light and dark areas

uniform float wetness = 0.0;           // 0 = dry, 1 = soaked
uniform float puddles = 0.0;           // how much standing water this surface can hold

uniform float snow = 0.0;
uniform float snow_hold = 1.0;         // how much of it stays lying here; on the road the asphalt shows through

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 tex;
	if (metres > 0.0) {
		// A second, larger and turned copy hides that the same tile repeats
		vec2 turned = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * world.xz;
		tex = mix(texture(albedo_tex, world.xz / metres).rgb, texture(albedo_tex, turned / (metres * 3.7)).rgb, 0.4);
	} else {
		tex = texture(albedo_tex, UV * uv_scale + uv_offset).rgb;
	}
	vec3 col = mix(vec3(dot(tex, vec3(0.3, 0.59, 0.11))), tex, saturation) * tint;

	vec2 p = world.xz / grain_size;
	vec3 noise = texture(noise_tex, p).rgb;
	float n = noise.r;
	float big = texture(noise_tex, world.xz / 61.0).r * 0.6 + texture(noise_tex, world.zx / 23.0).r * 0.4;
	col *= 1.0 + (n - 0.5) * grain + (big - 0.5) * patches;

	// The ground is close to flat, so the bump can simply lean the up direction
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (up.y < 0.0) {
		up = -up;
	}
	vec2 slope = (noise.gb - 128.0 / 255.0) * 0.512;
	float water = smoothstep(0.50, 0.66, big) * puddles * wetness;
	slope *= bump * (1.0 - water);
	if (water > 0.01) {
		// Small moving ripples from the rain
		vec2 q = world.xz / 0.9;
		float r1 = texture(noise_tex, q + vec2(TIME * 0.31, TIME * 0.23)).r;
		float r2 = texture(noise_tex, q * 1.3 - vec2(TIME * 0.27, TIME * 0.35)).r;
		slope += (vec2(r1, r2) - 0.5) * 0.05 * water;
	}
	up = normalize(up + vec3(slope.x, 0.0, slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);

	ALBEDO = col * mix(1.0, 0.5, wetness * (0.6 + 0.4 * puddles));    // wet ground is darker
	float wet_rough = mix(base_roughness, 0.3 + n * 0.18, wetness * (0.25 + 0.75 * puddles));
	ROUGHNESS = mix(wet_rough, 0.04, water);
	SPECULAR = mix(0.35, 0.5, wetness);
	if (snow > 0.0) {
		float cover = smoothstep(0.0, 0.4, snow * snow_hold * 1.4 - big * 0.7 - n * 0.3);
		vec3 white = vec3(0.74, 0.77, 0.82) * (0.9 + n * 0.16 + big * 0.1) * mix(0.45, 1.0, snow_hold);    // driven over, it turns grey
		ALBEDO = mix(ALBEDO, white, cover);
		ROUGHNESS = mix(ROUGHNESS, 0.8, cover);
		SPECULAR = mix(SPECULAR, 0.3, cover);
	}
}
