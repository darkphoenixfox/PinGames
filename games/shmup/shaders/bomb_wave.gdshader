// Redline Zero (D-673): the bomb going off over water: a round wall of water
// thrown up and rolling outwards, seen from above. A foaming crest, the dark
// of its steep face ahead of it and its shadow behind, churned white water
// left inside the ring, and a boil of foam in the middle at first.
// A flat quad on the water. `age` runs 0..1 over its life.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform float age = 0.0;
uniform float seed = 0.0;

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
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = abs(atan(p.y, p.x));
	float grow = 1.0 - (1.0 - age) * (1.0 - age);
	float ring = mix(0.06, 0.88, grow);
	// The wall is tall at first and sinks as it spreads; its edge is ragged.
	float tall = 1.0 - age;
	float ragged = (vnoise(vec2(ang * 5.0, age * 3.0)) - 0.5) * 0.035 + (vnoise(vec2(ang * 17.0, age * 5.0)) - 0.5) * 0.015;
	float d = r - ring + ragged;
	float wide = 0.035 + 0.05 * tall;
	float crest = smoothstep(wide, wide * 0.25, abs(d));
	float face = smoothstep(wide * 3.4, wide * 0.6, d) * step(0.0, d);          // ahead: the steep dark face
	float lee = smoothstep(-wide * 4.5, -wide * 0.8, d) * step(d, 0.0);         // behind: its shadow
	// Inside: churned water, fading towards the middle and with time.
	float churn = step(d, 0.0) * smoothstep(0.0, ring, r) * vnoise(vec2(ang * 26.0, r * 16.0 - age * 5.0)) * vnoise(p * 5.0 + age * 1.5) * (1.0 - age * 0.6);
	float boil = smoothstep(0.22, 0.0, r) * smoothstep(0.5, 0.0, age) * (0.55 + 0.45 * vnoise(p * 26.0 + age * 9.0));
	float foam = clamp(crest * (0.75 + 0.5 * vnoise(vec2(ang * 40.0, r * 30.0 - age * 6.0))) + churn * 1.5 + boil, 0.0, 1.0);
	float dark = clamp(face * 0.95 + lee * 0.6, 0.0, 1.0) * (0.55 + 0.45 * tall);
	vec3 col = mix(vec3(0.02, 0.13, 0.25), vec3(0.95, 0.98, 1.0), foam / max(foam + dark, 0.001));
	float fade = smoothstep(1.0, 0.7, age) * smoothstep(1.0, 0.94, r);
	ALBEDO = col;
	ALPHA = clamp(foam + dark * 0.9, 0.0, 1.0) * fade;
}
