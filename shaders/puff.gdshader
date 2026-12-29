shader_type spatial;
render_mode vertex_lighting, specular_disabled, shadows_disabled, cull_disabled, depth_draw_never;
// Smoke, dust and spray: cards that turn to the camera but are lit as if they faced the sky.
// Shaded as plain cards they go black when you look towards the sun.

uniform sampler2D cloud_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float opacity = 0.5;
uniform float ground_fade = 0.5;     // metres before the ground where a cloud starts to fade, so no hard edge shows

uniform vec2 camera_fade = vec2(0.8, 3.0);      // gone at x metres from the camera, whole at y: no veil over the screen

void vertex() {
	float c = cos(INSTANCE_CUSTOM.x);
	float s = sin(INSTANCE_CUSTOM.x);
	float size = length(MODEL_MATRIX[0].xyz);
	mat4 card = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX = vec3(c * VERTEX.x + s * VERTEX.y, c * VERTEX.y - s * VERTEX.x, 0.0) * size;
	MODELVIEW_MATRIX = VIEW_MATRIX * card;
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX);
	NORMAL = vec3(0.0, 1.0, 0.0);
	// Too close to be seen, or not there yet: not drawn at all, as such a cloud would cover the whole screen
	if (-(MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).z < camera_fade.x || COLOR.a * opacity < 0.004) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec4 tex = texture(cloud_tex, UV);
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	ALBEDO = tex.rgb * COLOR.rgb;
	ALPHA = tex.a * COLOR.a * opacity * clamp(gap / ground_fade, 0.0, 1.0)
			* smoothstep(camera_fade.x, camera_fade.y, -VERTEX.z);
}
