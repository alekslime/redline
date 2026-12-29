#[compute]
#version 450
// Blurs the world along the way it moved on screen since the last frame, like a camera shutter.
// Cars stay sharp, tyres included: motion_blur_mask.glsl marked their pixels. They are never smeared, and are
// never smeared into the world around them either.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0) uniform sampler2D color_tex;
layout(set = 0, binding = 1) uniform sampler2D depth_tex;
layout(set = 0, binding = 2, rgba16f) uniform restrict writeonly image2D out_image;
layout(set = 0, binding = 3, std140) uniform Data {
	mat4 to_prev;      // this frame's clip space -> last frame's clip space, for the still world
	vec4 params;       // x strength, y longest blur (fraction of the screen), z samples
} d;                   // more follows, for motion_blur_mask.glsl

layout(set = 0, binding = 4) uniform sampler2D mask_tex;

vec4 clip_at(vec2 uv) {
	// The projection Godot hands out already includes the flipped Y and reversed depth
	return vec4(uv * 2.0 - 1.0, textureLod(depth_tex, uv, 0.0).r, 1.0);
}

// How far this pixel moved on screen since the last frame if it were part of the still world (uv units)
vec2 world_move(vec2 uv, vec4 at) {
	vec4 prev = d.to_prev * at;
	if (prev.w <= 0.0) {
		return vec2(0.0);
	}
	return uv - (prev.xy / prev.w * 0.5 + 0.5);
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = imageSize(out_image);
	if (px.x >= size.x || px.y >= size.y) {
		return;
	}
	vec2 uv = (vec2(px) + 0.5) / vec2(size);
	vec4 col = texelFetch(color_tex, px, 0);
	if (texelFetch(mask_tex, px, 0).r > 0.5) {
		imageStore(out_image, px, col);
		return;
	}
	vec2 move = world_move(uv, clip_at(uv)) * d.params.x;
	float len = length(move);
	if (len * float(size.x) < 1.0) {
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
		if (any(lessThan(at, vec2(0.0))) || any(greaterThan(at, vec2(1.0))) || textureLod(mask_tex, at, 0.0).r > 0.5) {
			continue;
		}
		sum += min(textureLod(color_tex, at, 0.0), vec4(20.0));    // lamps may streak, not explode
		w += 1.0;
	}
	imageStore(out_image, px, sum / w);
}
