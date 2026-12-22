// Turbo Run's HD gauges (D-926): the glowing track round the scale. It fills up
// to the needle, green in the perfect-shift band, red in the red zone. Drawn on
// a square the gauge's own size; angles as dial.gd's sweep.
shader_type canvas_item;

uniform float value = 0.0;
uniform float red_from = 2.0;
uniform float good_from = 2.0;
uniform float good_to = 2.0;
uniform vec4 lit : source_color = vec4(0.2, 0.8, 1.0, 1.0);
uniform float sweep_from = 2.705;
uniform float sweep_to = 6.370;

const vec3 RED = vec3(1.0, 0.13, 0.09);
const vec3 GOOD = vec3(0.22, 1.0, 0.4);
const float IN = 0.785;
const float OUT = 0.845;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	a += a < sweep_from - 0.6 ? 6.2831853 : 0.0;
	float f = (a - sweep_from) / (sweep_to - sweep_from);
	float px = fwidth(r);
	float pf = px / max(r, 0.1) / (sweep_to - sweep_from);   // a pixel along the track
	float in_scale = smoothstep(-pf, pf, f) * (1.0 - smoothstep(1.0 - pf, 1.0 + pf, f));
	float track = smoothstep(IN - px, IN + px, r) * (1.0 - smoothstep(OUT - px, OUT + px, r)) * in_scale;
	float good = smoothstep(good_from - pf, good_from + pf, f) * (1.0 - smoothstep(good_to - pf, good_to + pf, f));
	float red = smoothstep(red_from - pf, red_from + pf, f);
	vec3 col = mix(mix(lit.rgb, GOOD, good), RED, red);
	float on = 1.0 - smoothstep(value - pf, value + pf, f);
	// A lit tube: brightest along its middle, and towards the needle.
	float mid = 1.0 - abs(r - (IN + OUT) * 0.5) / ((OUT - IN) * 0.5);
	float head = smoothstep(value - 0.5, value, f);
	vec3 bright = mix(col * (0.55 + 0.45 * head), vec3(1.0), 0.45 * mid * mid * head);
	vec3 dim = mix(vec3(0.05, 0.06, 0.08), col * 0.34, max(good, red));
	vec4 tube = vec4(mix(dim, bright, on), track);
	// Its glow on the face either side.
	float far = max(IN - r, r - OUT);
	float glow = exp(-max(far, 0.0) * 34.0) * on * in_scale * (0.12 + 0.38 * head) * step(r, 0.88);
	COLOR = vec4(mix(col, tube.rgb, track), max(tube.a, glow * (1.0 - track)));
}
