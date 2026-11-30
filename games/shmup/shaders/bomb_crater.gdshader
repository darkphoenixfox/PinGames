// Redline Zero (D-672): what the bomb leaves on the ground: the director's
// painted crater (cracked rock, glowing cracks, on black), alive: the
// cracks pulse and cool, and smoke drifts over it. A flat quad on the ground.
// The picture has no alpha (masks never go in PNG alpha): what is black
// outside the crater is cut away here.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D art : source_color, filter_linear, repeat_disable;
uniform float seed = 0.0;
uniform float show = 1.0;   // 0..1 as it opens, from the middle outwards
uniform float glow = 1.0;   // 1 fresh .. 0 cold

float hash(vec2 p) {
	// (No sine: with the seed added inside it, sin() of a big number gave
	// two neighbouring cells different values for the corner they share.)
	vec3 q = fract(vec3(p.xyx) * 0.1031 + seed * 0.0173);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec3 t = texture(art, UV).rgb;
	float lum = max(t.r, max(t.g, t.b));
	// The glowing parts are the red ones.
	float hot = clamp((t.r - max(t.g, t.b)) * 2.4, 0.0, 1.0);
	float pulse = 0.6 + 0.4 * sin(TIME * 4.0 + vnoise(UV * 16.0) * 14.0) * vnoise(UV * 5.0 + TIME * 0.5);
	vec3 cold = vec3(lum) * vec3(0.3, 0.2, 0.19);
	vec3 col = mix(t, mix(cold, t * (0.75 + 0.9 * pulse), glow), hot);
	// Solid inside, ragged at the edge (where the picture is black it is not there).
	float a = max(smoothstep(0.72, 0.45, r), smoothstep(0.03, 0.14, lum)) * smoothstep(0.98, 0.8, r);
	// Smoke drifting over it, thinner as it cools.
	// D-699: the noise is square-celled: two noises multiplied and cut off
	// showed its squares as straight-edged patches. The smoke's place is bent
	// by a slow swirl first, and it is three layers, each turned from the
	// last, added and cut off softly.
	vec2 w = p + 0.3 * (vec2(vnoise(p * 1.6 + TIME * 0.11), vnoise(p * 1.6 + 7.3 - TIME * 0.09)) - 0.5);
	float s = vnoise(w * 2.2 + vec2(TIME * 0.16, -TIME * 0.3)) * 0.5
		+ vnoise(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * w * 4.3 + vec2(-TIME * 0.22, -TIME * 0.12) + 9.0) * 0.32
		+ vnoise(mat2(vec2(0.28, 0.96), vec2(-0.96, 0.28)) * w * 8.7 + vec2(TIME * 0.2, TIME * 0.17) + 3.0) * 0.18;
	float smoke = smoothstep(0.46, 0.78, s) * smoothstep(1.0, 0.35, r) * (0.25 + 0.4 * glow);
	col = mix(col, vec3(0.34, 0.3, 0.3), smoke);
	a = max(a, smoke * 0.8);
	ALBEDO = col;
	ALPHA = a * smoothstep(r - 0.3, r + 0.05, show * 1.4 - 0.05);
}
