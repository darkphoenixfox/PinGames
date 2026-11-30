// Redline Zero (D-645): red lightning crawling over the jet while it barrel
// rolls: thin forked arcs (the zero lines of a moving noise) that jump to
// new places several times a second, over a faint red glow at its edges.
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never;

uniform vec4 tint : source_color = vec4(1.0, 0.12, 0.08, 1.0);
uniform float power = 1.0;
uniform float grow = 0.02;
uniform float density = 7.0;

varying vec3 at;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

void vertex() {
	at = VERTEX;
	VERTEX += NORMAL * grow;
}

void fragment() {
	// The arcs hold still for a moment, then are somewhere else.
	float step_t = floor(TIME * 14.0);
	vec3 p = at * density + vec3(step_t * 7.3, step_t * 3.1, TIME * 2.0);
	float n = noise(p) + 0.5 * noise(p * 2.3 + 11.0) + 0.25 * noise(p * 5.1 + 5.0);
	float arc = 1.0 - smoothstep(0.0, 0.045, abs(n - 0.875));
	float halo = 1.0 - smoothstep(0.0, 0.16, abs(n - 0.875));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 col = tint.rgb * (0.9 * halo + 0.5 * rim) + vec3(1.0, 0.8, 0.75) * arc * 1.6;
	ALBEDO = col * power;
}
