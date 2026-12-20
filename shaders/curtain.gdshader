shader_type spatial;
// The black curtain behind the car in the showroom. The folds are drawn, not built: UV.x runs along it in
// metres, UV.y from the floor (0) to the top (1). The light is drawn too, so it is the same from every side.
render_mode unshaded, cull_disabled;

uniform vec3 cloth : source_color = vec3(0.2);
uniform float light = 1.0;
uniform float folds = 3.2;          // per metre
uniform float length_m = 60.0;      // all the way round, so the ends meet

float hash(float n) { return fract(sin(n * 91.7) * 43758.5); }

// Smooth noise that repeats after `turn` steps
float noise(float x, float turn) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(mod(i, turn)), hash(mod(i + 1.0, turn)), f);
}

float depth(float x, float y) {
	float turn = floor(length_m * folds);
	float s = x / length_m * turn;
	s += (noise(s * 0.5 + 7.0, turn * 0.5) - 0.5) * 1.6 + (y - 0.5) * 0.25 * (noise(s + 3.0, turn) - 0.5);
	float wide = noise(s, turn);
	float fine = noise(s * 3.0 + 11.0, turn * 3.0);
	return wide * 0.72 + fine * 0.28;
}

void fragment() {
	float x = UV.x;
	float d = depth(x, UV.y);
	float slope = depth(x + 0.03, UV.y) - depth(x - 0.03, UV.y);
	// Deep folds are black, the edges that stand out catch the lamp on one side
	float lit = smoothstep(0.25, 0.95, d) * 0.55 + smoothstep(0.02, 0.3, slope) * 0.6;
	float pool = exp(-pow((UV.y - 0.16) / 0.30, 2.0)) * (0.65 + 0.35 * noise(x * 0.25, floor(length_m * 0.25)));
	pool *= smoothstep(0.0, 0.05, UV.y);
	ALBEDO = cloth * light * (lit + 0.05) * pool;
}
