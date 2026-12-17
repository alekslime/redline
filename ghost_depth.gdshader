shader_type spatial;
render_mode unshaded, depth_draw_always, cull_back, shadows_disabled, fog_disabled;
// Drawn before ghost.gdshader: invisible, but it fills the depth, so only the outside of the ghost shows
// and not every part behind it.

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
