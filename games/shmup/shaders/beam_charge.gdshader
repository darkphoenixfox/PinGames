// Redline Zero (D-910, D-912): a boss's beam charging: hundreds of tiny motes
// of light stream in from all sides to the tip of the gun, thicker as it goes
// on, and a spiral of light spins where they meet. `charge` runs 0..1 over
// `lasts` seconds; the quad is `span` across.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.85, 0.08, 0.04, 1.0);
uniform vec4 body_tint : source_color = vec4(1.0, 0.45, 0.12, 1.0);
uniform vec4 pale_tint : source_color = vec4(1.0, 0.92, 0.6, 1.0);
uniform float charge = 0.0;
uniform float span = 8.0;
uniform float lasts = 1.5;
uniform float seed = 0.0;     // (another pattern for each shot)
const float SECTORS = 44.0;   // each layer's motes, side by side round the gun
const int LAYERS = 4;
const int WAVES = 3;          // ... and one behind the other

float hash(vec2 p) {
	vec2 q = fract(p * vec2(0.1031, 0.1130));
	q += dot(q, q.yx + 33.33);
	return fract((q.x + q.y) * q.x * 7.13);
}

void fragment() {
	vec2 p = (UV - 0.5) * span;
	float d = length(p);
	float ang = atan(p.y, p.x);
	vec4 c = vec4(body_tint.rgb, 0.4 * charge * exp(-d * d / (0.3 + 0.9 * charge)));   // its light
	// The motes: each pixel only asks about those of its own sector (hundreds
	// in all, a dozen to look at).
	for (int i = 0; i < LAYERS; i++) {
		float fi = float(i);
		float turn = fract(ang / 6.28318 + 0.5 + fi * 0.37 / SECTORS) * SECTORS;
		float sector = floor(turn);
		for (int j = 0; j < WAVES; j++) {
			float fj = float(j);
			vec2 id = vec2(sector + fi * 61.0 + 3.0, fj * 17.0 + 5.0);
			float takes = 0.42 + 0.25 * hash(id);   // s from where it starts to the gun
			float run = charge * lasts / takes + hash(id + 31.0 + seed) + fj / float(WAVES);
			float u = fract(run);
			vec2 now = id + vec2(seed, floor(run) * 3.0 + 60.0);   // (another one each time)
			float left_at = charge - u * takes / lasts;   // how far the charge was when it set out
			// D-913: none sets out that could not be in the gun by the time it fires.
			if (left_at <= 0.0 || left_at + takes / lasts > 0.97 || hash(now) > 0.35 + 0.8 * left_at) {
				continue;
			}
			float out_at = (1.7 + 2.1 * hash(now + 7.0)) * (1.0 - u * u);
			float lane = (turn - sector - 0.3 - 0.4 * hash(now + 13.0)) * 6.28318 / SECTORS * d;
			float big = mix(0.03 + 0.035 * hash(now + 19.0), 0.018, u);
			// Drawn out a little the way it goes, more as it speeds up.
			float off = length(vec2(lane, (d - out_at) / (1.2 + 1.6 * u)));
			float lit = (1.0 - smoothstep(big * 0.55, big, off)) * smoothstep(0.0, 0.12, u);
			float glow = exp(-off * off / (big * big * 5.0)) * 0.45 * smoothstep(0.0, 0.12, u);
			c = mix(c, vec4(body_tint.rgb, max(c.a, glow)), glow * (1.0 - c.a));
			c = mix(c, vec4(mix(pale_tint.rgb, vec3(1.15), 0.5), 1.0), lit);
		}
	}
	// D-914: the swirl: arms of light winding into a white-hot point, like a
	// galaxy, spinning faster and growing as it charges. (Whole numbers of
	// arms, so there is no seam; the logarithm makes them wind tighter inwards.)
	float wide = 0.3 + 0.75 * charge;
	float x = d / wide;
	float spin = charge * lasts * (9.0 + 9.0 * charge);
	float wind = log(max(x, 0.02)) * 3.4;
	float arms = pow(0.5 + 0.5 * cos(2.0 * ang + 2.0 * wind + 2.0 * spin), 2.6);
	float wisps = pow(0.5 + 0.5 * cos(5.0 * ang + 5.0 * wind * 0.8 + 3.0 * spin + 1.3), 4.0);
	float fade = 1.0 - smoothstep(0.35, 1.0, x);
	float heart = exp(-x * x * 34.0);
	float power = (arms * 0.95 + wisps * 0.35) * fade * smoothstep(0.0, 0.12, charge) + heart * 1.7 + exp(-x * x * 7.0) * 0.35;
	vec3 swirl = mix(tint.rgb, body_tint.rgb, smoothstep(0.1, 0.4, power));
	swirl = mix(swirl, pale_tint.rgb, smoothstep(0.45, 0.85, power));
	swirl = mix(swirl, vec3(1.25), smoothstep(0.85, 1.3, power));
	float cover = clamp(power * 1.1, 0.0, 0.97);
	c = vec4(mix(c.rgb, swirl, cover), max(c.a, cover));
	ALBEDO = c.rgb;
	ALPHA = clamp(c.a, 0.0, 1.0);
}
