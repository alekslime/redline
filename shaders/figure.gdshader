shader_type spatial;
render_mode cull_disabled, specular_disabled;
// People beside the track (figure.gd). The colour of each one is its clothes; `own` gives skin, hair and rhythm.

uniform float lively = 1.0;          // how much they move

varying vec3 look;

void vertex() {
	vec4 own = INSTANCE_CUSTOM;      // x: moment in the rhythm, y: skin, z: hair and trousers, w: how excited
	vec3 skin = mix(vec3(0.60, 0.37, 0.26), vec3(0.13, 0.06, 0.035), own.y);
	vec3 hair = mix(vec3(0.015, 0.011, 0.009), vec3(0.22, 0.13, 0.06), own.z * own.z);
	vec3 trousers = mix(vec3(0.012, 0.014, 0.02), vec3(0.06, 0.08, 0.13), own.z);
	// UV.x is the part of the body, see figure.gd
	look = UV.x < 0.5 ? pow(COLOR.rgb, vec3(2.2)) : (UV.x < 1.5 ? skin : (UV.x < 2.5 ? hair : trousers));
	float high = max(VERTEX.y, 0.0);
	float t = TIME * (0.7 + own.w) + own.x * 6.283;
	VERTEX.x += sin(t) * high * 0.05 * lively;
	VERTEX.z += sin(t * 0.63 + own.x * 40.0) * high * 0.06 * lively;
	VERTEX.y += max(sin(t * 5.0), 0.0) * 0.07 * lively * step(0.9, own.w);
}

void fragment() {
	ALBEDO = look;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
