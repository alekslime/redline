shader_type spatial;
// Large polished black tiles. Every tile lies a hair out of level and is a little worn, so the mirror image
// of the car breaks at the joints and the lamps spread unevenly, as on a real floor.
uniform vec3 color : source_color = vec3(0.02);
uniform float roughness : hint_range(0.0, 1.0) = 0.12;
uniform float tile = 1.15;          // metres
uniform float joint = 0.006;        // half its width
uniform float wear : hint_range(0.0, 1.0) = 0.5;

varying vec2 spot;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { spot = VERTEX.xz; }

void fragment() {
	vec2 p = mat2(vec2(0.866, 0.5), vec2(-0.5, 0.866)) * spot / tile;     // turned, so no joint runs along the car
	vec2 id = floor(p);
	vec2 edge = min(fract(p), 1.0 - fract(p)) * tile;
	float blur = max(fwidth(p.x), fwidth(p.y)) * tile;
	float gap = 1.0 - smoothstep(joint, joint + max(blur, 0.004), min(edge.x, edge.y));
	gap *= clamp(joint * 3.0 / max(blur, 0.0001), 0.0, 1.0);             // thinner than a pixel: fade, do not flicker
	float stain = noise(spot * 2.3) * 0.6 + noise(spot * 9.0) * 0.4;
	ALBEDO = mix(color * (0.8 + 0.4 * hash(id)), vec3(0.10), gap * 0.35);
	ROUGHNESS = clamp(roughness + wear * 0.22 * stain * stain + gap * 0.5, 0.03, 1.0);
	SPECULAR = 0.28;
	vec2 lean = (vec2(hash(id + 3.1), hash(id + 8.7)) - 0.5) * 0.012;
	lean += (vec2(noise(spot * 14.0), noise(spot * 14.0 + 40.0)) - 0.5) * 0.008 * wear;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(lean.x, 1.0, lean.y)), 0.0)).xyz);
}
