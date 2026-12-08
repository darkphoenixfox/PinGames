// Redline Zero (D-852): the energy bubble round the jet while a barrel roll
// keeps it safe: a sphere, bright at its rim, with a faint honeycomb that a
// band of light runs over, nose to tail.
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.25, 0.75, 1.0, 1.0);
uniform float alpha = 1.0;
uniform float cells = 5.0;
// D-853: where bullets struck it (unit vectors from its middle) and how old each is, 0 new .. 1 gone.
uniform vec3 hit_dir[6];
uniform float hit_age[6];

varying vec3 at;

void vertex() {
	at = VERTEX;
}

// How far `p` is from the middle of its honeycomb cell: 0.5 on an edge.
float comb(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 c = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - c.xy * s, p - (c.zw + 0.5) * s);
	vec2 q = abs(dot(h.xy, h.xy) < dot(h.zw, h.zw) ? h.xy : h.zw);
	return max(q.x, dot(q, s * 0.5));
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	float line = smoothstep(0.4, 0.5, comb(at.xz * cells));
	float band = pow(0.5 + 0.5 * sin(at.z * 3.5 + TIME * 10.0), 3.0);
	float glow = rim * 1.25 + line * (0.1 + 0.5 * band) * (0.45 + rim) + 0.05;
	// A struck place: a white flash that dies at once, a ring running out from it, and the honeycomb lit round it.
	vec3 n = normalize(at);
	float struck = 0.0;
	for (int i = 0; i < 6; i++) {
		float age = hit_age[i];
		if (age < 1.0) {
			float d = acos(clamp(dot(n, hit_dir[i]), -1.0, 1.0));
			float fade = 1.0 - age;
			struck += fade * smoothstep(0.5, 0.0, d) * 2.4;
			struck += fade * smoothstep(0.14, 0.0, abs(d - age * 1.3)) * 1.4;
			struck += fade * line * smoothstep(0.75, 0.0, d) * 0.8;
		}
	}
	glow += struck;
	ALBEDO = mix(tint.rgb, vec3(1.0), clamp(rim * rim * 0.65 + struck * 0.6, 0.0, 1.0));
	ALPHA = clamp(glow, 0.0, 1.0) * alpha * tint.a;
}
