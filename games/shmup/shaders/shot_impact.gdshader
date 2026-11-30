// Redline Zero (D-708): where a shot of the jet's strikes: a burst of energy
// on what it hit. A white-hot heart at the point of impact (the top of the
// quad's middle), the splash thrown out to the sides and curling back, a
// spike of it running back the way the shot came (down the quad), and drops.
// `age` runs 0..1; `seed` makes each one different.
shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, cull_disabled, shadows_disabled;

uniform float age = 0.0;
uniform float seed = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 0.35, 0.25, 1.0);
uniform vec4 rim : source_color = vec4(0.9, 0.04, 0.08, 1.0);

float hash(vec2 p) {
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
	vec2 p = (UV - 0.5) * 2.0 - vec2(0.0, -0.4);   // from the point of impact; +y is back down the shot's way
	float grow = 1.0 - (1.0 - age) * (1.0 - age);
	float open = 0.35 + 0.65 * grow;
	float r = length(p);
	float ang = atan(p.x, p.y);   // 0: straight back down; +-PI: on up past the impact
	// The heart of it.
	float heart = exp(-r * r * 26.0 / (open * open)) * 1.6;
	// The spike back along the shot's way, tapering to a point, a little bent.
	float along = p.y / (1.25 * open);
	float bend = (vnoise(vec2(p.y * 3.0, seed)) - 0.5) * 0.1 * along;
	float width = 0.16 * pow(clamp(1.0 - along, 0.0, 1.0), 1.6) * open;
	float spike = smoothstep(width, width * 0.25, abs(p.x + bend)) * step(0.0, p.y) * step(along, 1.0);
	// The splash: rays out from the heart, most of it sideways and curling
	// back, each as long as the noise says; ragged along its length.
	float side = smoothstep(0.35, 1.2, abs(ang)) * smoothstep(3.3, 2.3, abs(ang));
	float ray_n = vnoise(vec2(ang * 5.0 + seed * 3.1, seed));
	float fine = vnoise(vec2(ang * 17.0 - seed, r * 5.0 - age * 6.0));
	float reach = (0.25 + 0.75 * ray_n) * 0.95 * open;
	float rays = side * pow(ray_n, 2.0) * smoothstep(reach, reach * 0.35, r) * smoothstep(0.25, 0.7, fine + 0.25 * (1.0 - r));
	// Drops thrown clear of it.
	vec2 g = p * 9.0 / open;
	vec2 cell = floor(g);
	float pick = hash(cell + 7.0);
	vec2 at = vec2(hash(cell + 1.3), hash(cell + 4.7)) * 0.6 + 0.2;
	float drops = step(0.8, pick) * smoothstep(0.16, 0.06, length(fract(g) - at)) * smoothstep(1.0, 0.5, r / open) * smoothstep(0.1, 0.3, r);
	float body = clamp(spike * 0.9 + rays + drops * 0.8, 0.0, 1.0);
	float fade = pow(1.0 - age, 1.4);
	// It covers the picture (added to bright ground, its colour was lost): red
	// at its edges (D-709: it was blue), lighter in its thick, white at the heart and up the spike.
	float white = clamp(heart + spike * smoothstep(0.6, 0.0, along) * 0.8, 0.0, 1.0);
	vec3 col = mix(rim.rgb, tint.rgb, clamp(body * 1.4 - r * 0.5 + 0.3, 0.0, 1.0));
	ALBEDO = mix(col, vec3(1.0), white);
	ALPHA = clamp(body + heart, 0.0, 1.0) * smoothstep(0.0, 0.5, fade);
}
