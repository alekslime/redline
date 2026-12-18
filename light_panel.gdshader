shader_type spatial;
render_mode unshaded, shadows_disabled;
// The marshals' light panel: a field of small lamps. `lamp` black = off.

instance uniform vec3 lamp = vec3(0.0);
uniform float lamps = 16.0;           // across
uniform float glow = 2.2;

void fragment() {
	vec2 cell = fract(UV * vec2(lamps, lamps * 0.75)) - 0.5;
	float dot_ = smoothstep(0.42, 0.3, length(cell));
	// Further away the single lamps melt into one field, before they begin to flicker
	float blur = clamp(fwidth(UV.x) * lamps * 1.6, 0.0, 1.0);
	float on = mix(dot_, 0.42, blur);
	ALBEDO = vec3(0.012) + vec3(0.02) * on + lamp * on * glow;
}
