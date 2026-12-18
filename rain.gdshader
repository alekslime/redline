shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Rain that can't be outrun: every drop lives in a box that wraps around the camera, so it looks the
// same at 0 and at 300 km/h. The streaks point along the drop's speed as seen from the moving camera.

uniform vec3 box = vec3(26.0, 14.0, 26.0);
uniform vec3 fall = vec3(1.2, -15.0, 0.7);
uniform vec3 camera_velocity = vec3(0.0);
uniform vec4 color : source_color = vec4(0.8, 0.85, 0.9, 0.22);
uniform float flake = 0.0;             // 1 = snow: round, light and slow
uniform float streak_time = 0.016;     // seconds of movement one streak shows

varying float fade;

vec3 hash3(float n) {
	return fract(sin(vec3(n, n + 1.7, n + 3.1) * 12.9898) * vec3(43758.5, 22578.1, 19642.3));
}

void vertex() {
	vec3 centre = CAMERA_POSITION_WORLD + CAMERA_DIRECTION_WORLD * box.z * 0.35;
	vec3 pos = hash3(float(INSTANCE_ID)) * box + fall * mod(TIME, 600.0);
	pos = mod(pos - centre + box * 0.5, box) - box * 0.5 + centre;
	vec3 rel = fall - camera_velocity;
	float len = clamp(length(rel) * streak_time, mix(0.12, 0.02 + distance(pos, CAMERA_POSITION_WORLD) * 0.0016, flake), mix(0.9, 0.6, flake));
	vec3 dir = normalize(rel);
	vec3 to = pos - CAMERA_POSITION_WORLD;
	float dist = length(to);
	vec3 side = normalize(cross(dir, to));
	pos += dir * VERTEX.y * len + side * VERTEX.x * mix(0.004 + dist * 0.0007, 0.02 + dist * 0.0016, flake);
	fade = smoothstep(0.8, 2.5, dist) * (1.0 - smoothstep(box.z * 0.45, box.z * 0.8, dist));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(pos, 1.0);
}

void fragment() {
	ALBEDO = color.rgb;
	float streak = smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.75, UV.y);
	ALPHA = color.a * fade * mix(streak, smoothstep(0.5, 0.15, length(UV - 0.5)), flake);
}
