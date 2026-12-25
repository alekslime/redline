shader_type spatial;
// The studio floor: dark and a little glossy near the car, so the car shows in it (screen-space reflections) with
// its shadow; further out it turns into the background of shaders/stage_lamps.gdshader, worked out here the same
// way, so there is no line where the floor ends. showroom.gd sets the colours of both.

uniform vec3 albedo : source_color = vec3(0.03);
uniform vec3 horizon : source_color = vec3(0.035);
uniform vec3 top : source_color = vec3(0.006);
uniform vec3 low : source_color = vec3(0.02);
uniform vec3 stripe : source_color = vec3(0.89, 0.06, 0.12);
uniform float stripe_light = 1.6;
uniform float aspect = 1.778;
uniform vec2 stripe_move = vec2(0.0);                // shifts the stripes on the screen (the icon, tools/make_icon.gd)
uniform float fade_from = 3.5;       // metres from the car where the floor starts to fade
uniform float fade_to = 16.0;        // and where only the background is left
uniform float gloss = 0.06;          // how much the floor mirrors, near the car

varying vec3 world_pos;

// The same as the screen part of stage_lamps.gdshader
float stripes(vec2 uv) {
	vec2 q = vec2(uv.x * aspect, uv.y) + stripe_move;
	float s = q.x + q.y;
	float t = q.x - q.y;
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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float f = smoothstep(fade_from, fade_to, distance(world_pos.xz, NODE_POSITION_WORLD.xz));
	vec3 d = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	ALBEDO = albedo * (1.0 - f);
	EMISSION = background(d, SCREEN_UV) * f;
	ROUGHNESS = 0.35;
	SPECULAR = gloss * (1.0 - f);
}
