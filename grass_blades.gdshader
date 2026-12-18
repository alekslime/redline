shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Blades of grass (grass_blades.gd). The colour is worked out like the ground's in surface.gdshader, once per
// blade, so they melt into it. They shrink away at the end of their sight, so none of them pops up.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float metres = 0.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform float saturation = 1.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float patches = 0.25;
uniform float wetness = 0.0;
uniform float snow = 0.0;
uniform float sight = 42.0;
uniform float wider = 0.0007;          // metres a blade gains for each metre away: thin ones would only flicker
uniform float wind = 0.35;
uniform float tip_light = 1.5;         // tips catch the light
uniform float root_dark = 0.75;

varying vec3 colour;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float away = distance(CAMERA_POSITION_WORLD, root);
	float grown = 1.0 - smoothstep(0.6, 1.0, away / sight);
	VERTEX.xz += NORMAL.xz * clamp((away - 5.0) * wider, 0.0, 0.03);
	VERTEX.y *= grown * (1.0 - 0.4 * snow);          // pressed down
	float gust = textureLod(noise_tex, root.xz / 40.0 + TIME * vec2(0.03, 0.02), 2.0).r - 0.5;
	VERTEX.xz += UV.y * grown * VERTEX.y * wind * (gust * 2.0 + 0.4 * sin(TIME * 5.0 + root.x * 3.0 + UV.x * 6.0));
	float tile = metres > 0.0 ? metres : 6.0;
	vec3 tex = textureLod(albedo_tex, root.xz / tile, 4.0).rgb;
	colour = mix(vec3(dot(tex, vec3(0.3, 0.59, 0.11))), tex, saturation) * tint;
	float big = textureLod(noise_tex, root.xz / 61.0, 0.0).r * 0.6 + textureLod(noise_tex, root.zx / 23.0, 0.0).r * 0.4;
	colour *= 1.0 + (big - 0.5) * patches + (fract(UV.x * 7.3) - 0.5) * 0.35;
	colour *= mix(root_dark, tip_light, UV.y) * mix(1.0, 0.7, wetness);
	colour = mix(colour, vec3(0.70, 0.73, 0.78), snow * mix(0.55, 0.95, UV.y));
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = colour;
	ROUGHNESS = 0.95;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);     // lit like the ground it stands on
}
