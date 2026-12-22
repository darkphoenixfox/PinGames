// Redline Zero's beams (D-910): a column of white light with a round foot
// where it starts (the boss's gun; round the jet itself for the lance's),
// ragged edges of light, mid and deep colour streaming along it, and straight
// rays racing up it. Two shaders are made from this: beam.gdshader (a boss's,
// drawn over everything) and lance_beam.gdshader (the jet's: under the jet,
// over what is ahead of it).
// UV.x is across the quad, UV.y along the beam; `size` is the quad in field
// units, `start` how far along it the gun is, `half_w` the beam's half width.
// `power` 0: the thin blinking line that shows where it will be; 1: the beam.
uniform float power = 0.0;
uniform vec4 tint : source_color = vec4(0.85, 0.08, 0.04, 1.0);     // its outer edge
uniform vec4 body_tint : source_color = vec4(1.0, 0.45, 0.12, 1.0);  // inside that
uniform vec4 pale_tint : source_color = vec4(1.0, 0.92, 0.6, 1.0);   // next to the white
uniform vec2 size = vec2(4.0, 12.0);
uniform float start = 1.4;
uniform float half_w = 0.62;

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

// The tongues along the edge: big, middling and fine.
vec3 tongues(float flow, float e, float own) {
	return vec3(vnoise(vec2(flow * 0.9 - e * 1.6 + own, own)),
		vnoise(vec2(flow * 2.3 - e * 3.5 + own, e * 2.0 + own + 11.0)),
		vnoise(vec2(flow * 4.0 - e * 5.0 + own, e * 9.0 + own + 23.0)));
}

void fragment() {
#ifdef LANCE_BEAM
	vec2 uv = flat_uv.xy / flat_uv.z;   // (see its vertex())
#else
	vec2 uv = UV;
#endif
	vec2 p = vec2((uv.x - 0.5) * size.x, uv.y * size.y - start);
	float ax = abs(p.x);
	float t = mod(TIME, 100.0);
	float r = max(half_w, 0.01);

	// How far out (1: the edge), round the foot too, and how far along that edge.
	float d = length(vec2(ax, min(p.y, 0.0)));
	float e = d / r;
	float s = p.y > 0.0 ? p.y : -atan(-p.y, max(ax, 0.0001)) * r;
	float flow = s / r - t * 9.0;
	// Each side is ragged in its own way; round the foot they are alike, and meet.
	vec3 n = tongues(flow, e, 0.0);
	float apart = step(0.0, p.x) * smoothstep(-0.9 * r, 0.6 * r, s);
	if (apart > 0.0) {
		n = mix(n, tongues(flow, e, 37.0), apart);
	}
	float big = n.x;
	float mid = n.y;
	float fine = n.z;
	float rag = (big - 0.5) * 0.2 + (mid - 0.5) * 0.16 + (fine - 0.5) * 0.1;
	float c = e + rag;

	vec3 deep = tint.rgb;
	vec3 body = body_tint.rgb;
	vec3 pale = pale_tint.rgb;
	const vec3 WHITE = vec3(1.12);
	float soft = 0.035;
	vec3 col = deep;
	col = mix(col, body, 1.0 - smoothstep(0.97 - soft, 0.97 + soft, c + (fine - 0.5) * 0.12));
	col = mix(col, pale, 1.0 - smoothstep(0.83 - soft, 0.83 + soft, c + (mid - 0.5) * 0.2));
	col = mix(col, WHITE, 1.0 - smoothstep(0.68 - soft, 0.68 + soft, c));
	// Bright strands in the edge, drawn out along it.
	float strand = smoothstep(0.66, 0.78, vnoise(vec2(flow * 0.8 - e * 2.0, e * 15.0 + 41.0 * step(0.0, p.x)))) * smoothstep(0.0, 0.8 * r, p.y);
	col = mix(col, WHITE, strand * smoothstep(0.62, 0.72, e) * (1.0 - smoothstep(0.95, 1.05, c)) * 0.85);
	float a = 1.0 - smoothstep(1.08 - soft, 1.08 + soft, c);
	// D-911: light, not paint: what is under it shows through, more at the
	// edges, and through the heart in streams.
	float stream = vnoise(vec2(p.x / r * 5.0 + 60.0, s * 0.55 / r - t * 7.0 + 900.0));
	a *= mix(0.66 + 0.16 * stream, 0.55, smoothstep(0.55, 1.0, c));
	// A little light on what is beside it.
	float glow = (1.0 - smoothstep(0.9, 1.4, e)) * 0.35;
	col = mix(tint.rgb, col, smoothstep(0.0, 0.5, a));
	a = max(a, glow);

	// The rays: thin straight lines, each in its own lane, racing up the beam;
	// the colour on the white, white over the edges and just outside.
	for (int k = 0; k < 2; k++) {
		float fk = float(k);
		float lane_w = r * (0.085 + 0.05 * fk);
		float lane = floor(p.x / lane_w + fk * 0.5);
		float off = abs(fract(p.x / lane_w + fk * 0.5) - 0.5) * lane_w;
		float seed = hash(vec2(lane + 71.0, fk * 13.0 + 5.0));
		float cell_len = 5.0 + 4.0 * seed;
		float y = p.y - t * (26.0 + 16.0 * seed) + seed * 40.0;
		float cell = floor(y / cell_len);
		float at = fract(y / cell_len) * cell_len;
		float lit = step(0.45, hash(vec2(lane + 17.0, cell + 300.0 + fk)));
		float len = 1.6 + 2.0 * hash(vec2(cell + 400.0, lane + 9.0));
		float line = smoothstep(0.0, len, at) * step(at, len);   // a bright head, a fading tail
		line *= lit * smoothstep(0.03, 0.012, off) * smoothstep(-0.3 * r, 0.5 * r, p.y) * (1.0 - smoothstep(1.15, 1.3, e));
		vec3 ray = mix(body_tint.rgb, WHITE, smoothstep(0.6, 0.8, e));
		col = mix(col, ray, line);
		a = max(a, line * 0.8);
	}

#ifdef BOSS_BEAM
	// Two ribbons winding round it, now in front, now behind.
	for (int k = 0; k < 2; k++) {
		float ph = p.y * 0.95 - t * 11.0 + float(k) * 3.14159;
		float turn = cos(ph);
		float mid_x = sin(ph) * r * 1.55;
		float wide = 0.05 + 0.13 * abs(turn);
		float band = smoothstep(wide, wide - 0.025, abs(p.x - mid_x)) * smoothstep(0.5, 1.6, p.y);
		float front = step(0.0, turn);
		band *= mix(1.0 - a, 1.0, front);
		col = mix(col, mix(tint.rgb, body_tint.rgb, 0.25 + 0.75 * front), band);
		a = max(a, band * mix(0.45, 0.7, front));
	}
	// Motes beside it.
	vec2 mp = vec2(p.x * 3.2, p.y * 2.2 - t * 14.0);
	vec2 mc = floor(mp);
	vec2 mo = fract(mp) - 0.25 - 0.5 * vec2(hash(mc + 90.0), hash(mc + 130.0));
	float mote = step(0.8, hash(mc + 210.0)) * smoothstep(0.13, 0.07, length(mo * vec2(1.0, 1.45))) * (1.0 - smoothstep(1.9, 2.3, e)) * step(0.3, p.y);
	col = mix(col, pale_tint.rgb * 1.1, mote);
	a = max(a, mote);
#endif

	// Charging: a thin blinking line where it will burn.
	float warn = (smoothstep(0.12, 0.0, ax) * 0.9 + smoothstep(0.7, 0.1, ax) * 0.18) * (0.6 + 0.4 * sin(t * 28.0));
	warn *= smoothstep(-0.1, 0.2, p.y);
	ALBEDO = mix(tint.rgb * 1.3, col, power);
	ALPHA = clamp(mix(warn, a, power), 0.0, 1.0);
}
