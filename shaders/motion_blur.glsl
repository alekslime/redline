#[compute]
#version 450
// Blurs the world along the way it moved on screen since the last frame, like a camera shutter.
// Cars stay sharp, tyres included: a pixel belongs to a car when it moves on screen differently from how the
// still world would (the renderer's motion vectors tell), when it is inside the player's car box, or inside
// one of its wheels. Car pixels are never smeared, and are never smeared into the world around them either.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0) uniform sampler2D color_tex;
layout(set = 0, binding = 1) uniform sampler2D depth_tex;
layout(set = 0, binding = 2, rgba16f) uniform restrict writeonly image2D out_image;
layout(set = 0, binding = 3, std140) uniform Data {
	mat4 to_prev;      // this frame's clip space -> last frame's clip space, for the still world
	mat4 to_world;     // this frame's clip space -> world space
	mat4 to_car;       // this frame's clip space -> the player's car space
	vec4 box_min;      // the player's car body, in its own space
	vec4 box_max;
	mat4 to_other;     // the same for a see-through car (the ghost); its box is empty when there is none
	vec4 other_min;
	vec4 other_max;
	vec4 wheel[4];     // xyz the player's wheel centres in the world, w the radius
	vec4 axle;         // xyz the car's sideways direction, w half the tyre width
	vec4 params;       // x strength, y longest blur (fraction of the screen), z samples, w 1 = motion vectors exist
} d;

layout(set = 0, binding = 4) uniform sampler2D velocity_tex;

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

bool in_box(vec4 at, mat4 to, vec4 lo, vec4 hi) {
	vec4 p = to * at;
	p.xyz /= p.w;
	return all(greaterThan(p.xyz, lo.xyz)) && all(lessThan(p.xyz, hi.xyz));
}

bool on_car(vec2 uv, ivec2 size) {
	vec4 at = clip_at(uv);
	if (at.z <= 0.0) {
		return false;      // the sky
	}
	if (d.box_max.x > d.box_min.x && in_box(at, d.to_car, d.box_min, d.box_max)) {
		return true;
	}
	vec4 w = d.to_world * at;
	vec3 p = w.xyz / w.w;
	for (int i = 0; i < 4; i++) {
		if (d.wheel[i].w <= 0.0) {
			continue;
		}
		vec3 off = p - d.wheel[i].xyz;
		float side = dot(off, d.axle.xyz);
		// The road under a tyre is never nearer the axle than the radius; the tyre always is
		if (abs(side) < d.axle.w && length(off - side * d.axle.xyz) < d.wheel[i].w * 1.01) {
			return true;
		}
	}
	if (d.params.w > 0.5) {
		// Anything moving on screen in its own way is a car (or a wheel spinning): keep it out of the blur
		vec2 own = -textureLod(velocity_tex, uv, 0.0).xy;     // Godot stores where it was, minus where it is
		vec2 still = world_move(uv, at);
		float gap = length((own - still) * vec2(size));
		if (gap > 2.0 + 0.15 * length(still * vec2(size))) {
			return true;
		}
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
	if (on_car(uv, size)) {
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
		if (any(lessThan(at, vec2(0.0))) || any(greaterThan(at, vec2(1.0))) || on_car(at, size)) {
			continue;
		}
		sum += min(textureLod(color_tex, at, 0.0), vec4(20.0));    // lamps may streak, not explode
		w += 1.0;
	}
	imageStore(out_image, px, sum / w);
}
