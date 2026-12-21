// Redline Zero (D-907): the Smart gun's shot: a thin green missile, nose
// first along its way (UV.y 0 is ahead), with small fins and a short exhaust.
// Flat quads in the play plane, like the other shots.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

const vec2 DRAWN = vec2(0.34, 1.15);   // the size it is drawn at below; the quad's own size scales it
varying float phase;

void vertex() {
	phase = float(INSTANCE_ID) * 1.9;   // (each exhaust flickers by itself)
}

// 1 inside a half width w at x across, soft at the edge.
float within(float x, float w, float soft) {
	return 1.0 - smoothstep(w - soft, w + soft, x);
}

void fragment() {
	float x = abs(UV.x - 0.5) * DRAWN.x;
	float y = UV.y * DRAWN.y;   // from the nose's tip back
	const float NOSE = 0.24;
	const float TAIL = 0.76;
	const float HALF = 0.055;
	float soft = max(fwidth(x), 0.004);
	float along = step(0.02, y) * step(y, TAIL);
	float w = HALF * sqrt(clamp((y - 0.02) / NOSE, 0.0, 1.0));
	// Fins: swept back, at the tail.
	float fin = clamp((y - 0.54) / 0.18, 0.0, 1.0) * 0.075;
	float body = within(x, w, soft) * along;
	float fins = within(x, HALF + fin, soft) * step(0.54, y) * step(y, TAIL + 0.02);
	float shape = max(body, fins);
	// A dark edge, a green skin, a bright line down the middle and a pale nose.
	vec3 col = mix(vec3(0.02, 0.28, 0.08), vec3(0.12, 0.95, 0.25), within(x, max(w - 0.016, 0.0), soft) * along);
	col = mix(col, vec3(0.8, 1.0, 0.75), within(x, w * 0.35, soft) * along);
	col = mix(col, vec3(0.85, 1.0, 0.8), (1.0 - smoothstep(0.1, 0.16, y)) * body);
	// The exhaust, and a faint glow round it all.
	float reach = 0.3 + 0.07 * sin(TIME * 45.0 + phase * 3.0);
	float t = clamp((y - TAIL) / reach, 0.0, 1.0);
	float fire = step(TAIL, y) * (1.0 - t) * within(x, 0.05 * (1.0 - t * 0.7), 0.02);
	float halo = exp(-x * x / 0.006) * smoothstep(0.0, 0.25, y) * (1.0 - smoothstep(0.7, 1.1, y)) * 0.28;
	vec3 fire_col = mix(vec3(0.95, 1.0, 0.7), vec3(0.2, 1.0, 0.35), t);
	float a = max(shape, max(fire, halo));
	ALBEDO = mix(mix(vec3(0.2, 1.0, 0.35), fire_col, clamp(fire * 2.0, 0.0, 1.0)), col, shape);
	ALPHA = a;
}
