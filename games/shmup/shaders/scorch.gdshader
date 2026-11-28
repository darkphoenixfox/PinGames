// Redline Zero: what burning wreckage leaves on the ground (D-594): a
// ragged scorched patch, or (crater > 0) a small crater: burnt out in the
// middle, a rim of thrown-up earth round it, soot beyond. A flat quad on
// the ground, in the land's own chunky texels.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float seed = 0.0;
uniform float crater = 0.0;
uniform float texels = 14.0;   // across the quad
uniform float show = 1.0;      // D-595: 0..1 as it burns in, from the middle outwards
uniform float glow = 0.0;      // embers in the middle, while it is fresh

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 uv = floor(UV * texels) / texels + 0.5 / texels;
	vec2 p = uv * 2.0 - 1.0;
	float r = length(p) * 1.12 + (vnoise(p * 3.0 + 4.0) - 0.5) * 0.5;
	float soot = smoothstep(0.95, 0.3, r);
	vec3 col = vec3(0.05, 0.04, 0.035) * (0.7 + 0.6 * hash(uv * 31.0));
	float a = soot * 0.82;
	if (crater > 0.0) {
		float rim = smoothstep(0.42, 0.52, r) * smoothstep(0.7, 0.58, r);
		col = mix(col, vec3(0.33, 0.25, 0.16) * (0.8 + 0.4 * hash(uv * 17.0)), rim);
		col = mix(col, vec3(0.0), smoothstep(0.4, 0.1, r) * 0.6);
		a = max(a, rim * 0.95);
	}
	float ember = glow * smoothstep(0.45, 0.0, r) * step(0.6, hash(uv * 53.0)) * (0.6 + 0.4 * sin(TIME * 9.0 + hash(uv * 7.0) * 20.0));
	ALBEDO = col + vec3(1.0, 0.4, 0.08) * ember;
	ALPHA = a * smoothstep(r - 0.35, r + 0.1, show * 1.45 - 0.1);
}
