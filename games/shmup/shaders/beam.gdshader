// Redline Zero boss beam (D-609, D-739, D-757): a quad from just behind the
// boss's gun along the beam's way (UV.x across it, UV.y along it). `size` is
// the quad in field units, `start` how far along it the gun is, so the shapes
// keep their size however long the beam. `power` 0: the thin blinking line
// that shows where it will be while it charges; 1: the beam, after the
// director's reference: a white-hot flare at the muzzle with rays bursting
// out of it, a thick white core in a coloured glow, lightning crackling along
// it, and streaks of plasma racing down it towards the target, fanning out.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform float power = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 0.22, 0.12, 1.0);
uniform vec2 size = vec2(4.0, 12.0);
uniform float start = 1.4;

const float CORE = 0.4;        // the core's half width (the sim's BEAM_HALF is 0.5)
const float BOLT_RATE = 18.0;  // times a second the lightning is drawn anew
const float PLASMA_SPEED = 26.0;

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

// Smooth 1D value noise.
float vnoise(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(i), hash(i + 1.0), f);
}

vec4 over(vec4 under, vec3 col, float a) {
	a = clamp(a, 0.0, 1.0);
	return vec4(mix(under.rgb, col, a), a + under.a * (1.0 - a));
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * size.x, UV.y * size.y - start);
	float ax = abs(p.x);
	float t = TIME;
	vec3 hot = vec3(1.9, 1.85, 1.75);              // white, over 1: it glows
	vec3 lit = mix(tint.rgb * 2.2, hot, 0.2);      // the colour, bright

	// Charging: a thin blinking line where it will burn.
	float warn = (smoothstep(0.12, 0.0, ax) * 0.9 + smoothstep(0.7, 0.1, ax) * 0.18) * (0.6 + 0.4 * sin(t * 28.0));
	warn *= smoothstep(-0.1, 0.2, p.y);

	vec4 acc = vec4(0.0);
	float on = smoothstep(-0.2, 0.3, p.y);   // the beam starts at the muzzle

	// The glow round it, widening a little along it.
	float gw = CORE + 0.55 + p.y * 0.02;
	acc = over(acc, tint.rgb * 1.5, smoothstep(gw, CORE * 0.6, ax) * 0.6 * on);

	// The core: white in the middle, the colour at its edge, pulsing in waves along it.
	float pulse = 0.5 + 0.5 * sin(p.y * 3.0 - t * 34.0);
	float r = CORE + 0.05 * pulse;
	float body = smoothstep(r, r - 0.08, ax) * on;
	float centre = smoothstep(r * 0.5, r * 0.08, ax);   // a thin white heart in the colour
	vec3 core_col = mix(tint.rgb * 1.7 + vec3(0.15), hot, centre);
	core_col *= 0.93 + 0.07 * sin(t * 97.0);
	acc = over(acc, core_col, body);

	// Plasma: streaks racing away from the gun, spreading as they go.
	for (int i = 0; i < 7; i++) {
		float fi = float(i);
		float speed = PLASMA_SPEED * (0.75 + 0.5 * hash(fi * 3.1));
		float cell_len = 2.2 + 1.6 * hash(fi * 5.7);
		float y = p.y - t * speed - fi * 1.37;
		float cell = floor(y / cell_len);
		float in_cell = fract(y / cell_len) * cell_len;   // 0 at the streak's head end of its cell
		float len = 0.5 + 0.9 * hash(cell * 1.7 + fi * 9.1);
		float spread = 0.55 + max(p.y, 0.0) * 0.13;
		float lane = (hash(cell * 3.3 + fi * 2.9) - 0.5) * 2.0 * spread;
		float show = step(0.3, hash(cell * 7.7 + fi));
		float along = smoothstep(len, 0.0, in_cell) * smoothstep(0.0, 0.08, in_cell);   // bright head, fading tail
		float w = 0.035 + 0.03 * hash(cell + fi * 4.4);
		float streak = smoothstep(w, 0.0, abs(p.x - lane)) * along * show * smoothstep(0.4, 1.5, p.y);
		acc = over(acc, mix(lit, hot, along * 0.6), streak);
	}

	// Lightning: three bolts crackling along it, drawn anew BOLT_RATE times a second.
	float frame = floor(t * BOLT_RATE);
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float seed = frame * 7.31 + fi * 41.7;
		float reach = 0.45 + 0.35 * hash(seed + 3.0) + p.y * 0.015;
		float bx = (vnoise(p.y * 1.6 + seed) - 0.5) * 2.0 * reach
			+ (vnoise(p.y * 7.0 + seed * 1.3) - 0.5) * 0.35;   // the jags
		float seg = smoothstep(0.35, 0.6, vnoise(p.y * 0.45 + seed * 2.1));   // in pieces, not one long line
		float d = abs(p.x - bx);
		float bolt = (smoothstep(0.03, 0.0, d) + smoothstep(0.12, 0.0, d) * 0.35) * seg * smoothstep(0.2, 0.8, p.y);
		acc = over(acc, mix(lit, hot, smoothstep(0.03, 0.0, d)), bolt);
	}

	// The muzzle: rays bursting out of it (longer forward), flickering, round a white-hot flare.
	float d0 = length(p);
	float ang = atan(p.x, p.y);   // 0 along the beam
	float rays = 0.0;
	for (int i = 0; i < 2; i++) {
		float fi = float(i);
		float k = 14.0 + fi * 9.0;
		float n = vnoise(ang * k + frame * 5.3 + fi * 17.0);
		float ray_len = (0.7 + 1.1 * hash(floor(ang * k) + frame * 3.7 + fi)) * (1.0 + 0.8 * max(cos(ang), 0.0));
		rays += pow(n, 6.0) * smoothstep(ray_len, 0.0, d0);
	}
	acc = over(acc, lit, clamp(rays, 0.0, 1.0));
	acc = over(acc, tint.rgb * 1.5, smoothstep(1.0, 0.25, d0) * 0.6);   // its halo
	float flare_r = 0.42 + 0.06 * sin(t * 60.0);
	acc = over(acc, hot, smoothstep(flare_r, flare_r * 0.4, d0));

	vec4 col = mix(vec4(tint.rgb * 1.3, warn), acc, power);
	ALBEDO = col.rgb;
	ALPHA = clamp(col.a, 0.0, 1.0);
}
