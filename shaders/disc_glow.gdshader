shader_type spatial;
render_mode unshaded, blend_add, cull_back, shadows_disabled, fog_disabled;
// Heat of a brake disc, drawn over it: only the ring the pads press on glows, not the hub or the caliper's mount.

uniform mat4 to_wheel = mat4(1.0);      // from the mesh to the middle of the wheel
uniform float outer = 0.19;             // metres, radius of the disc
uniform float inner_share = 0.58;       // where the ring begins, as a share of that
uniform vec3 colour = vec3(0.0);

varying vec3 at;

void vertex() {
	at = (to_wheel * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float r = length(at.yz) / outer;
	// Nothing past the disc's edge: a model that merges the disc with the rim or tyre must not light those up
	float ring = smoothstep(inner_share - 0.05, inner_share + 0.12, r) * (1.0 - smoothstep(0.9, 1.0, r));
	ALBEDO = colour * ring;
}
