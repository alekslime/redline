shader_type spatial;
// A race livery laid around the body like a vinyl wrap, for models without a layout for a painted picture.
// The picture comes from tools/make_wraps.py: the car's left side, right side and top below each other.

uniform mat4 to_car = mat4(1.0);                       // from this part of the model to the car
uniform sampler2D wrap : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float coat_roughness = 0.05;
uniform float coat = 0.5;
uniform float paint_roughness = 0.35;

uniform float size = 1.0;                              // of the car beside a normal one; CarSpec.wrap_scale

const vec3 BOX = vec3(2.2, 1.8, 5.4);                  // metres the picture covers: wide, high, long
const float LOW = 0.1;                                 // the side views begin this high
const float SIDE = 684.0 / 2200.0;                     // share of the picture each side view takes
const float TOP = 832.0 / 2200.0;

varying vec3 at;
varying vec3 out_way;

void vertex() {
	at = (to_car * vec4(VERTEX, 1.0)).xyz / size;
	out_way = mat3(to_car) * NORMAL;
}

void fragment() {
	vec3 n = normalize(out_way);
	float u = at.z / BOX.z + 0.5;
	// All three are read, so the sharpness is right along the edges between them
	float v = clamp(1.0 - (at.y - LOW) / BOX.y, 0.002, 0.998) * SIDE;
	vec3 left = texture(wrap, vec2(u, v)).rgb;
	vec3 right = texture(wrap, vec2(1.0 - u, v + SIDE)).rgb;
	vec3 above = texture(wrap, vec2(u, 2.0 * SIDE + clamp(0.5 - at.x / BOX.x, 0.002, 0.998) * TOP)).rgb;
	vec3 side = at.x < 0.0 ? left : right;
	ALBEDO = mix(side, above, smoothstep(0.62, 0.70, n.y));
	METALLIC = 0.0;
	ROUGHNESS = paint_roughness;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = coat_roughness;
}
