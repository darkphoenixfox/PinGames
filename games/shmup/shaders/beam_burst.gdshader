// Redline Zero (D-910, D-911): the flare where a boss's beam leaves its gun,
// and where the lance's meets a boss: a white-hot heart that fades softly into
// the beam's colours, plasma boiling outwards from it, and fine streaks of
// light. It leans along the beam (UV.y) by `lean` (0: the same all round).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.85, 0.08, 0.04, 1.0);
uniform vec4 body_tint : source_color = vec4(1.0, 0.45, 0.12, 1.0);
uniform vec4 pale_tint : source_color = vec4(1.0, 0.92, 0.6, 1.0);
uniform float lean = 0.5;

float hash(vec2 p) {
	vec2 q = fract(p * vec2(0.1031, 0.1130));
	q += dot(q, q.yx + 33.33);
	return fract((q.x + q.y) * q.x * 7.13);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.5 + vnoise(p * 2.1 + 7.3) * 0.3 + vnoise(p * 4.3 + 19.1) * 0.2;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	vec2 dir = p / max(d, 0.001);
	float t = mod(TIME, 100.0);
	float k = d / (1.0 + lean * dir.y);   // further out along the beam

	// Plasma: noise carried outwards (two layers, each fading in and out as it
	// goes, so it never stretches), folded into itself.
	float smokes = 0.0;
	for (int i = 0; i < 2; i++) {
		float at = fract(t * 2.2 + float(i) * 0.5);
		vec2 q = p * (5.5 - 3.2 * at) + float(i) * 13.7 + floor(t * 2.2 + float(i) * 0.5) * 5.1 + 40.0;
		float fold = fbm(q + 1.6 * vec2(fbm(q + 3.1), fbm(q + 8.7)));
		smokes += fold * (1.0 - abs(at * 2.0 - 1.0));
	}
	float plasma = smoothstep(0.25, 0.75, smokes);

	// Streaks: thin lines of light of every length, flickering (dir, not the
	// angle, so there is no seam).
	float s1 = vnoise(dir * 13.0 + vec2(60.0 + floor(t * 24.0) * 3.7, 60.0));
	float s2 = vnoise(dir * 29.0 + vec2(90.0, 90.0 + floor(t * 30.0) * 2.3));
	float streak = pow(s1, 5.0) * 1.6 + pow(s2, 7.0) * 1.4;

	float heart = exp(-k * k * 38.0) * (0.95 + 0.05 * sin(t * 70.0));
	float cloud = exp(-k * k * 9.0) * (0.3 + 0.95 * plasma);
	float halo = exp(-k * k * 5.0) * 0.28;
	float rays = streak * exp(-k * 5.2) * 0.9;
	float power = heart * 1.6 + cloud * 0.85 + halo + rays;

	// The hotter, the whiter.
	vec3 col = mix(tint.rgb, body_tint.rgb, smoothstep(0.12, 0.45, power));
	col = mix(col, pale_tint.rgb, smoothstep(0.45, 0.85, power));
	col = mix(col, vec3(1.25), smoothstep(0.85, 1.35, power));
	ALBEDO = col;
	ALPHA = clamp(power * 1.05, 0.0, 0.96) * (1.0 - smoothstep(0.8, 1.0, d));
}
