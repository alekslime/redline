shader_type canvas_item;
// The game behind the pause menu, soft and darker, so the menu reads on any picture.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float softness = 3.2;
uniform float light = 0.5;

void fragment() {
	vec3 c = vec3(0.0);
	// A few nearby samples of a small mip level: smoother than one sample of a very small one
	for (int i = 0; i < 4; i++) {
		vec2 o = vec2(float(i % 2) - 0.5, float(i / 2) - 0.5) * SCREEN_PIXEL_SIZE * 6.0;
		c += textureLod(screen, SCREEN_UV + o, softness).rgb;
	}
	COLOR = vec4(c * 0.25 * light, 1.0);
}
