#[compute]
#version 450
// Blurs the world along the way it moved since the last frame. Pixels inside a car's box stay sharp
// and are never smeared into the background, because the camera travels with the car.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0) uniform sampler2D color_tex;
layout(set = 0, binding = 1) uniform sampler2D depth_tex;
layout(set = 0, binding = 2, rgba16f) uniform restrict writeonly image2D out_image;
layout(set = 0, binding = 3, std140) uniform Data {
	mat4 to_prev;      // this frame's clip space -> last frame's clip space
	mat4 to_car;       // this frame's clip space -> car space
	vec4 box_min;
	vec4 box_max;
	mat4 to_other;     // the same for a second car (the ghost); its box is empty when there is none
	vec4 other_min;
	vec4 other_max;
	vec4 params;       // x strength, y longest blur (fraction of the screen), z samples
} d;

vec4 clip_at(vec2 uv) {
	// The projection Godot hands out already includes the flipped Y and reversed depth
	return vec4(uv * 2.0 - 1.0, textureLod(depth_tex, uv, 0.0).r, 1.0);
}

bool on_car(vec2 uv) {
	vec4 at = clip_at(uv);
	vec4 p = d.to_car * at;
	p.xyz /= p.w;
	if (all(greaterThan(p.xyz, d.box_min.xyz)) && all(lessThan(p.xyz, d.box_max.xyz))) {
		return true;
	}
	// The ghost is see-through, so the depth is that of the world behind it. Any pixel that looks
	// through its box on the way there counts.
	if (d.other_max.x <= d.other_min.x) {
		return false;
	}
	vec4 far = d.to_other * at;
	vec4 near = d.to_other * vec4(at.xy, 1.0, 1.0);
	vec3 from = near.xyz / near.w;
	vec3 way = far.xyz / far.w - from;
	vec3 a = (d.other_min.xyz - from) / way;
	vec3 b = (d.other_max.xyz - from) / way;
	vec3 lo = min(a, b);
	vec3 hi = max(a, b);
	float enter = max(max(lo.x, lo.y), max(lo.z, 0.0));
	float leave = min(min(hi.x, hi.y), min(hi.z, 1.0));
	return enter < leave;
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = imageSize(out_image);
	if (px.x >= size.x || px.y >= size.y) {
		return;
	}
	vec2 uv = (vec2(px) + 0.5) / vec2(size);
	vec4 col = texelFetch(color_tex, px, 0);
	if (on_car(uv)) {
		imageStore(out_image, px, col);
		return;
	}
	vec4 prev = d.to_prev * clip_at(uv);
	vec2 prev_uv = prev.xy / prev.w * 0.5 + 0.5;
	vec2 move = (uv - prev_uv) * d.params.x;
	float len = length(move);
	if (prev.w <= 0.0 || len * float(size.x) < 1.0) {
		imageStore(out_image, px, col);
		return;
	}
	move *= min(1.0, d.params.y / len);
	// A different start for each pixel turns visible steps into fine grain
	float jitter = fract(52.9829189 * fract(dot(vec2(px), vec2(0.06711056, 0.00583715)))) - 0.5;
	int n = int(d.params.z);
	vec4 sum = col;
	float w = 1.0;
	for (int i = 0; i < n; i++) {
		vec2 at = uv + move * ((float(i) + 0.5 + jitter) / float(n) - 0.5);
		if (any(lessThan(at, vec2(0.0))) || any(greaterThan(at, vec2(1.0))) || on_car(at)) {
			continue;
		}
		sum += min(textureLod(color_tex, at, 0.0), vec4(20.0));    // lamps may streak, not explode
		w += 1.0;
	}
	imageStore(out_image, px, sum / w);
}
