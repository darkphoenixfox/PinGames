// Redline Zero low cloud (D-545): a soft noisy puff on a flat quad, under the
// jets and over the ground. Placeholder for painted cloud sprites.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float seed = 0.0;
uniform float alpha = 0.42;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 13.0) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 q = floor(p * 40.0) / 40.0;   // chunky, like the ground
	float n = vnoise(q * 2.2 + seed) * 0.6 + vnoise(q * 5.0 + seed * 2.0) * 0.4;
	float body = smoothstep(1.0, 0.25, length(q * vec2(1.0, 1.35)) + (n - 0.5) * 0.9);
	ALBEDO = mix(vec3(0.8, 0.86, 0.94), vec3(1.0), n);
	ALPHA = step(0.35, body) * alpha * (0.7 + 0.3 * step(0.6, body));
}
