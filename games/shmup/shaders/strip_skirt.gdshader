// Redline Zero (D-675): the ground round the airfield, so its slab does not
// end in a knife edge: a ragged border of gravel all round it, and beyond
// each end of the runway its overrun, worn tarmac breaking up into the land.
// A flat quad on the ground under the airfield, bigger than it.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec2 quad = vec2(19.0, 44.0);   // the quad's size
uniform vec2 slab = vec2(5.45, 12.0);   // the airfield's half size
uniform float runway_x = 1.39;          // the runway's middle, from the slab's
uniform float runway_half = 1.7;
uniform float overrun = 8.5;            // how far the tarmac runs on
uniform float border = 2.6;             // how far the gravel reaches

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * quad;
	vec2 q = abs(p) - slab;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	float big = vnoise(p * 0.55 + 3.0);
	float mid = vnoise(p * 2.1);
	float fine = vnoise(p * 9.0);
	// Gravel: solid at the slab, eaten away in bays further out.
	float reach = border * (0.45 + 0.9 * big);
	float gravel = smoothstep(reach, reach * 0.3, d + (mid - 0.5) * 0.9 + (fine - 0.5) * 0.35);
	// (Colours are linear: these are a mid grey-brown and a dark grey on screen.)
	vec3 col = vec3(0.15, 0.125, 0.1) * (0.75 + 0.5 * fine) * (0.85 + 0.3 * mid);
	float a = gravel * 0.95;
	// The overrun: tarmac in line with the runway, in patches towards its end.
	float out_d = abs(p.y) - slab.y;
	float k = clamp(out_d / overrun, 0.0, 1.0);
	float across = abs(p.x - runway_x) + (mid - 0.5) * 0.5 * k;
	float lane = smoothstep(runway_half, runway_half - 0.3, across) * step(0.0, out_d);
	float broken = smoothstep(k * 1.1 - 0.35, k * 1.1 + 0.05, big * 0.4 + mid * 0.35 + fine * 0.25 + 0.15) * (1.0 - k * k);
	float tar = lane * broken;
	vec3 tarmac = vec3(0.04, 0.04, 0.046) * (0.8 + 0.4 * fine);
	// Tyre marks down its middle, fading out.
	tarmac *= 1.0 - 0.3 * smoothstep(0.7, 0.2, abs(abs(p.x - runway_x) - 0.45)) * (1.0 - k);
	col = mix(col, tarmac, tar);
	a = max(a, tar);
	ALBEDO = col;
	ALPHA = a * smoothstep(0.5, 0.42, max(abs(UV.x - 0.5), abs(UV.y - 0.5)));
}
