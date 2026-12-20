shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// The see-through car: faint where you look straight at it, clearer along its edges, so its shape reads.

uniform vec3 color : source_color = vec3(0.9, 0.93, 0.96);
uniform float brightness = 1.0;
uniform float body : hint_range(0.0, 1.0) = 0.16;
uniform float edge : hint_range(0.0, 1.0) = 0.6;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = color * brightness;
	ALPHA = mix(body, edge, rim) * fade;
}
