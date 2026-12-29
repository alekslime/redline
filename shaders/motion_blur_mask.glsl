#[compute]
#version 450
// Marks the pixels of cars (1) for motion_blur.glsl, which keeps them sharp, tyres included: those inside the box
// around a car, inside one of the player's wheels, or behind the see-through ghost. The boxes come from the game.
// The renderer's motion vectors would tell cars apart too, but asking for them makes Godot compile every material
// in a second, much larger set of versions: the game stood still for 2 to 5 seconds at each car seen the first time.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

const int MOST_CARS = 12;       // as in motion_blur.gd

struct Box {
	mat4 to_car;       // this frame's clip space -> the car's own space
	vec4 lo;
	vec4 hi;
};

layout(set = 0, binding = 0, r8) uniform restrict writeonly image2D out_mask;
layout(set = 0, binding = 1) uniform sampler2D depth_tex;
layout(set = 0, binding = 2, std140) uniform Data {
	mat4 to_prev;      // these two are for motion_blur.glsl
	vec4 params;
	mat4 to_world;     // this frame's clip space -> world space
	vec4 wheel[4];     // xyz the player's wheel centres in the world, w the radius
	vec4 axle;         // xyz the car's sideways direction, w half the tyre width
	vec4 count;        // x how many of `cars` are in use
	Box ghost;         // a see-through car; its box is empty when there is none
	Box cars[MOST_CARS];
} d;

bool on_car(vec2 uv) {
	// The projection Godot hands out already includes the flipped Y and reversed depth
	vec4 at = vec4(uv * 2.0 - 1.0, textureLod(depth_tex, uv, 0.0).r, 1.0);
	if (at.z <= 0.0) {
		return false;      // the sky
	}
	for (int i = 0; i < int(d.count.x); i++) {
		vec4 p = d.cars[i].to_car * at;
		p.xyz /= p.w;
		if (all(greaterThan(p.xyz, d.cars[i].lo.xyz)) && all(lessThan(p.xyz, d.cars[i].hi.xyz))) {
			return true;
		}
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
	// The ghost is see-through, so the depth is that of the world behind it. Any pixel that looks
	// through its box on the way there counts.
	if (d.ghost.hi.x <= d.ghost.lo.x) {
		return false;
	}
	vec4 far = d.ghost.to_car * at;
	vec4 near = d.ghost.to_car * vec4(at.xy, 1.0, 1.0);
	vec3 from = near.xyz / near.w;
	vec3 way = far.xyz / far.w - from;
	vec3 a = (d.ghost.lo.xyz - from) / way;
	vec3 b = (d.ghost.hi.xyz - from) / way;
	vec3 lo = min(a, b);
	vec3 hi = max(a, b);
	float enter = max(max(lo.x, lo.y), max(lo.z, 0.0));
	float leave = min(min(hi.x, hi.y), min(hi.z, 1.0));
	return enter < leave;
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = imageSize(out_mask);
	if (px.x < size.x && px.y < size.y) {
		imageStore(out_mask, px, vec4(on_car((vec2(px) + 0.5) / vec2(size)) ? 1.0 : 0.0));
	}
}
