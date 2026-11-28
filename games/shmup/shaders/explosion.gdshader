// Redline Zero explosion (D-545): a fireball on a flat quad. `age` runs 0..1:
// a white flash, yellow then orange flame with a billowing edge, then dark
// smoke that thins out. Placeholder for sprite-sheet explosions.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform float age = 0.0;
uniform float seed = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.0) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.1 + 3.7) * 0.3 + vnoise(p * 4.3 + 7.1) * 0.15;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float grow = 1.0 - pow(1.0 - age, 3.0);
	float radius = mix(0.25, 0.85, grow);
	float n = fbm(p * 3.0 - normalize(p + 1e-4) * age * 2.0 + seed);
	float shape = d / radius + (n - 0.5) * 0.55;
	float body = smoothstep(1.0, 0.82, shape);
	float heat = clamp((1.0 - shape) * 1.7 * (1.0 - age * 1.25) + (n - 0.5) * 0.3, 0.0, 1.0);
	vec3 smoke = vec3(0.16, 0.14, 0.13);
	vec3 col = mix(smoke, vec3(0.95, 0.3, 0.05), smoothstep(0.0, 0.3, heat));
	col = mix(col, vec3(1.0, 0.8, 0.2), smoothstep(0.3, 0.6, heat));
	col = mix(col, vec3(1.0), smoothstep(0.6, 0.9, heat));
	ALBEDO = col;
	ALPHA = body * (1.0 - smoothstep(0.55, 1.0, age)) * mix(1.0, 0.75, smoothstep(0.3, 0.6, age));
}
