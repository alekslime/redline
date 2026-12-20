#[compute]
#version 450
// Puts the blurred picture back where the renderer expects it. A plain copy is not allowed without anti-aliasing.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0) uniform sampler2D blurred;
layout(set = 0, binding = 1, rgba16f) uniform restrict writeonly image2D picture;

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (all(lessThan(px, imageSize(picture)))) {
		imageStore(picture, px, texelFetch(blurred, px, 0));
	}
}
