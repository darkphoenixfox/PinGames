// TURBO RUN cars (D-089, D-091): the car's 256 px texture sampled nearest (16-bit
// look); traffic cars recolour the paint with a per-instance hue rotation.
// Cel shading: the sun light falls in 3 flat bands with one hard highlight
// (toon = false restores smooth lighting for comparison, --rc-no-toon).
shader_type spatial;
// Per-object values: instance uniforms, or plain uniforms (one material per
// object) in the Compatibility renderer, where instance uniforms don't arrive
// in WebGL (D-175, core/util/inst_param.gd).
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define INST
#else
#define INST instance
#endif

uniform sampler2D tex : source_color, filter_nearest;
// D-195 HD graphics: the model's original high-res texture, smoothly filtered.
uniform sampler2D tex_hd : source_color, filter_linear_mipmap_anisotropic;
uniform bool hd = false;
uniform bool toon = true;
INST uniform float hue = 0.0;
INST uniform float bright = 1.0;
// D-120: the model's own lamps light up (no billboards). lamps = night lights
// 0..1, brake = brake lights 0..1. Lamp areas are boxes in model space (the red
// car: nose +Z, rear -Z, origin on the ground); only bright-ish texels glow so
// the bodywork around the lenses stays dark.
INST uniform float lamps = 0.0;
INST uniform float brake = 0.0;
// D-143: turning wheels. The wheels are part of the body mesh, so their rims
// get animated spoke streaks around each axle that blur into a solid disc as
// the car speeds up. spin = 0 turns the effect off (traffic models differ).
// D-153: tunnel lamp passing overhead, 0..1 (fakes the orange sodium light).
INST uniform float overhead = 0.0;
INST uniform float spin = 0.0;       // 1 = hero car
INST uniform float wheel_phase = 0.0;
INST uniform float wheel_blur = 0.0; // 0 still .. 1 fast
uniform vec3 tail_min = vec3(0.2, 0.7, -9.0);
uniform vec3 tail_max = vec3(0.7, 0.9, -1.95);
uniform vec3 head_min = vec3(0.45, 0.55, 1.85);
uniform vec3 head_max = vec3(0.82, 0.8, 9.0);
// D-144: per model. Non-red cars light only the red texels in the tail box.
uniform bool tail_red_only = false;
// D-481: what counts as red there: (least red, times over green and blue).
uniform vec2 tail_red = vec2(0.3, 1.8);
uniform float tail_round = 0.0;   // D-484: the tail box's corner radius (m), seen from behind
uniform float tail_soft = 0.06;   // D-478: the tail box's feather (m); thin strips need less
// D-391: how far inside the lamp boxes a repaint leaves the texture alone.
uniform float keep_inset = 0.035;

// D-921: a rival's livery (prepare_racer_liveries.py): its own paint colour (w =
// the paint's brightness in the model's texture, 0 = no livery) and a picture
// projected from the sides, above and behind. livery_px > 0: that many px a metre.
uniform vec4 livery_paint = vec4(0.0);
uniform sampler2D livery : source_color, filter_linear_mipmap;
uniform float livery_px = 0.0;

// D-929: the player's cars' looks (looks.gd): hue 20 and up is a look, four to a
// model: its paint (fading to `look_tail` at the back) and its decals, a layer each.
uniform vec4 look_paint[4];
uniform vec4 look_tail[4];
uniform float look_ref = 0.5;
uniform vec4 look_stripe[4];   // the model's white stripes: w = 1 this colour, 2 the paint's, 0 none
uniform sampler2DArray looks : source_color, filter_linear_mipmap, repeat_disable;

varying vec3 mp;

// D-250: turning wheels. Each wheel's rim (centre z, y and radius, model
// space, measured per axle) gets a rim picture drawn over it, turned by
// wheel_phase; the model's own tyre stays. Only outward-facing surfaces at the
// sides take it.
uniform vec3 wheels[6];
uniform int wheel_n = 0;
uniform sampler2D rim_tex : source_color, filter_linear_mipmap;
varying vec3 mn;

void vertex() {
	mp = VERTEX;
	mn = NORMAL;
}

// D-198: a box with soft edges (fading over `f` metres), so lamp light has
// no hard rectangle round it.
float soft_box(vec3 p, vec3 lo, vec3 hi, float f) {
	vec3 q = vec3(abs(p.x), p.y, p.z);
	vec3 a = smoothstep(lo - f, lo + f, q);
	vec3 b = 1.0 - smoothstep(hi - f, hi + f, q);
	return a.x * a.y * a.z * b.x * b.y * b.z;
}

// D-484: the same with rounded corners in x/y (radius r), for pill-shaped lamps.
float round_box(vec3 p, vec3 lo, vec3 hi, float f, float r) {
	vec2 q = abs(vec2(abs(p.x), p.y) - (lo.xy + hi.xy) * 0.5) - (hi.xy - lo.xy) * 0.5 + r;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
	return (1.0 - smoothstep(-f, f, d)) * smoothstep(lo.z - f, lo.z + f, p.z) * (1.0 - smoothstep(hi.z - f, hi.z + f, p.z));
}

float in_box(vec3 p, vec3 lo, vec3 hi) {
	vec3 q = vec3(abs(p.x), p.y, p.z);
	return step(lo.x, q.x) * step(q.x, hi.x) * step(lo.y, q.y) * step(q.y, hi.y) * step(lo.z, q.z) * step(q.z, hi.z);
}

vec3 hue_rotate(vec3 c, float a) {
	const vec3 k = vec3(0.57735);
	float ca = cos(a);
	return c * ca + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - ca);
}

// The livery at a point of the body: the picture's four parts are the right side,
// the left side, the top and the rear, 4.8 m to its width and 6.3 m to its height.
vec4 livery_at(vec3 p, vec3 n, int look) {
	if (livery_px > 0.0) {
		p = (floor(p * livery_px) + 0.5) / livery_px;
	}
	vec3 a = abs(n);
	vec2 m;
	bool back = n.z < -0.5 && a.z > a.x;   // (a hatchback's sloping window too)
	if (!back && a.y > 0.45 && n.y > 0.0 && a.y > a.x * 0.8) {
		if (abs(p.x) > 1.04) {
			return vec4(0.0);
		}
		m = vec2(p.z + 2.4, 2.7 + 1.05 - p.x);
	} else if (back) {
		if (p.y > 1.49) {
			return vec4(0.0);
		}
		m = vec2(1.05 - p.x, 4.8 + 1.5 - p.y);
	} else if (a.x > 0.45 && p.y < 1.34) {
		m = p.x < 0.0 ? vec2(p.z + 2.4, 1.35 - p.y) : vec2(2.4 - p.z, 2.7 - p.y);
	} else {
		return vec4(0.0);
	}
	float lod = livery_px > 0.0 ? 1.5 : 0.0;
	if (look >= 0) {
		return textureLod(looks, vec3(m / vec2(4.8, 6.3), float(look)), lod);
	}
	return textureLod(livery, m / vec2(4.8, 6.3), lod);
}

void fragment() {
	vec3 c = hd ? texture(tex_hd, UV).rgb : texture(tex, UV).rgb;
	vec3 painted = hue_rotate(c, hue * 6.2831853);
	int look = hue >= 19.5 ? int(hue + 0.5) % 4 : -1;   // (20 is a multiple of 4)
	vec4 coat = livery_paint;
	if (look >= 0) {
		coat = vec4(mix(look_tail[look].rgb, look_paint[look].rgb, smoothstep(-1.7, 1.7, mp.z)), look_ref);
	}
	if (coat.w > 0.0) {
		float l_hi = max(c.r, max(c.g, c.b));
		float l_lo = min(c.r, min(c.g, c.b));
		float shade = clamp(l_hi / coat.w, 0.0, 1.25);
		float l_sat = l_hi > 0.001 ? (l_hi - l_lo) / l_hi : 0.0;
		float on = smoothstep(0.35, 0.55, l_sat);
		if (look >= 0) {
			for (int i = 0; i < min(wheel_n, 6); i++) {   // coloured rims are not bodywork
				vec2 w = vec2(mp.z - wheels[i].x, mp.y - wheels[i].y);
				on *= abs(mp.x) > 0.5 && dot(w, w) < wheels[i].z * wheels[i].z * 1.3 ? 0.0 : 1.0;
			}
			bool plate = mp.z < -1.7 && abs(mp.x) < 0.27 && mp.y > 0.35 && mp.y < 0.53;
			if (look_stripe[look].w > 0.5 && abs(mp.x) < 0.38 && l_hi > 0.4 && l_sat < 0.25 && !plate) {
				coat.rgb = look_stripe[look].w > 1.5 ? coat.rgb : look_stripe[look].rgb;
				on = 1.0;
			}
		}
		painted = mix(c, coat.rgb * shade, on);
	}
	float redness = (c.r > tail_red.x && c.r > c.g * tail_red.y && c.r > c.b * tail_red.y) ? 1.0 : 0.0;
	// D-391: a repaint leaves the lamps their own colours: the tail lamps
	// (the same area that lights up when braking) and the head lamps.
	float tail_area = tail_round > 0.0 ? round_box(mp, tail_min, tail_max, tail_soft, tail_round) : soft_box(mp, tail_min, tail_max, tail_soft);
	float tail_mask = tail_area * (tail_red_only ? redness : 1.0);
	// The kept area is the tail box drawn in a little (keep_inset), so the
	// paint round the lenses is still repainted. Where the box is wider than
	// the lamps (tail_red_only), only lens colours stay: strong reds (colours
	// are linear here, so orange and yellow paint is well below 5:1) and the
	// dark housings.
	float c_hi = max(c.r, max(c.g, c.b));
	float lens = (c.r > 0.05 && c.r > c.g * 5.0 && c.r > c.b * 5.0) ? 1.0 : 1.0 - smoothstep(0.1, 0.18, c_hi);
	vec3 inset = vec3(keep_inset, keep_inset, 0.0);
	float lamp_keep = max(soft_box(mp, tail_min + inset, tail_max - inset, 0.012) * (tail_red_only ? lens : 1.0),
		soft_box(mp, head_min + inset, head_max - inset, 0.012));
	painted = mix(painted, c, lamp_keep);
	if (coat.w > 0.0) {   // (after the lamps: a lamp box may take in the rear window)
		vec4 art = livery_at(mp, normalize(mn), look);
		painted = mix(painted, art.rgb, art.a);
	}
	ALBEDO = painted * bright;
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	if (spin > 0.5 && wheel_n > 0 && abs(mp.x) > 0.5 && mn.x * sign(mp.x) > 0.3) {
		for (int i = 0; i < 6; i++) {
			if (i >= wheel_n) {
				break;
			}
			vec2 d = vec2(mp.z - wheels[i].x, mp.y - wheels[i].y);
			float rr = wheels[i].z;
			if (dot(d, d) < rr * rr) {
				// Seen from its own side; rolling forward turns the top to +Z.
				float ca = cos(wheel_phase);
				float sa = sin(wheel_phase);
				vec2 q = vec2(d.x * ca - d.y * sa, d.x * sa + d.y * ca);
				vec2 uv = vec2(-q.x * sign(mp.x), -q.y) / (2.0 * rr) + 0.5;
				vec4 rim = texture(rim_tex, uv);
				ALBEDO = mix(ALBEDO, rim.rgb, rim.a);
				break;
			}
		}
	}
	// Tail lamps (D-198): a dim running glow at night, full brightness braking
	// (with a hot core), instead of one flat level.
	float tail = tail_mask * max(lamps * 0.3, brake);
	float head = soft_box(mp, head_min, head_max, 0.05) * lamps;
	float top_k = clamp((mp.y - 0.3) / 0.9, 0.0, 1.0);   // the roof catches it most
	EMISSION = ALBEDO * vec3(1.0, 0.62, 0.25) * overhead * (0.35 + 0.9 * top_k)
		+ tail * vec3(1.0, 0.1, 0.06) * (0.4 + lum * 2.2) * 1.8
		+ tail_mask * brake * vec3(1.0, 0.5, 0.4) * lum * 0.9
		+ head * vec3(1.0, 0.95, 0.8) * (0.3 + lum * 1.6) * 1.4;
	ROUGHNESS = toon ? 0.8 : 0.35;
	METALLIC = toon ? 0.0 : 0.25;
	SPECULAR = toon ? 0.25 : 0.7;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	if (toon) {
		float band = ndl > 0.45 ? 1.0 : (ndl > 0.0 ? 0.62 : 0.3);
		DIFFUSE_LIGHT += band * ATTENUATION * LIGHT_COLOR / PI;
		vec3 h = normalize(VIEW + LIGHT);
		float hl = step(0.965, dot(NORMAL, h)) * step(0.0, ndl);
		SPECULAR_LIGHT += hl * 0.6 * ATTENUATION * LIGHT_COLOR / PI;
	} else {
		DIFFUSE_LIGHT += clamp(ndl, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
		vec3 h = normalize(VIEW + LIGHT);
		SPECULAR_LIGHT += pow(clamp(dot(NORMAL, h), 0.0, 1.0), 40.0) * 0.5 * ATTENUATION * LIGHT_COLOR / PI;
	}
}
