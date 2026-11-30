// Redline Zero (D-672): the snow a hovercraft's fans blow out from under its
// skirts: streaks of powder racing outwards from the hull's edge, thinning as
// they go. A flat quad on the ground under the craft, bigger than it.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec2 quad = vec2(9.5, 11.75);  // the quad's size
uniform vec2 hull = vec2(1.62, 2.69);  // the craft's half size
uniform float reach = 2.75;           // how far the snow is thrown
uniform float speed = 3.2;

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
	// How far outside the hull (a rounded box), and which way is out.
	vec2 q = abs(p) - hull + 0.5;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.5;
	// Round the hull by its angle; mirrored, so there is no seam where the angle wraps.
	float ang = abs(atan(p.y, p.x));
	float out_t = d * 1.6 - TIME * speed;
	// Streaks along the way out, in gusts, with finer powder over them.
	float streak = vnoise(vec2(ang * 9.0, out_t)) * vnoise(vec2(ang * 23.0 + 5.0, out_t * 2.3));
	float gust = 0.6 + 0.4 * vnoise(vec2(ang * 2.0, TIME * 1.3));
	float powder = vnoise(p * 5.0 - normalize(p + 0.001) * TIME * speed * 0.6);
	float k = clamp(d / reach, 0.0, 1.0);
	float band = smoothstep(-0.25, 0.1, d) * pow(1.0 - k, 1.6);
	// On white snow white powder does not show: the thick of each streak is
	// bright, its edges the blue-grey of snow in shadow.
	float thick = clamp(streak * 2.6 + powder * 0.35, 0.0, 1.0);
	ALBEDO = mix(vec3(0.5, 0.62, 0.82), vec3(1.0), smoothstep(0.35, 0.75, thick));
	ALPHA = band * gust * smoothstep(0.08, 0.5, thick) * 0.85;
}
