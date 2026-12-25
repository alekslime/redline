shader_type spatial;
render_mode specular_disabled;
// The showroom floor. Near the car it is lit grey floor with the car's shadow on it; further out it turns into the
// background gradient of shaders/stage_lamps.gdshader, worked out here the same way, so there is no line where
// the floor ends. showroom.gd sets the colours of both.

uniform vec3 albedo : source_color = vec3(0.4);
uniform vec3 horizon : source_color = vec3(0.52);
uniform vec3 top : source_color = vec3(0.26);
uniform vec3 low : source_color = vec3(0.44);
uniform float fade_from = 3.5;       // metres from the car where the floor starts to fade
uniform float fade_to = 16.0;        // and where only the background is left

varying vec3 world_pos;

// The same as the screen part of stage_lamps.gdshader
vec3 background(vec3 d) {
	float up = smoothstep(0.0, 0.42, d.y);
	float down = smoothstep(0.0, -0.3, d.y);
	return mix(mix(horizon, top, up * (2.0 - up)), low, down);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float f = smoothstep(fade_from, fade_to, distance(world_pos.xz, NODE_POSITION_WORLD.xz));
	vec3 d = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	ALBEDO = albedo * (1.0 - f);
	EMISSION = background(d) * f;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;      // or the lamps of the paint, blurred, light the floor near the horizon and show its edge
}
