// Redline Zero ground (D-545): one big plane under the action, drawn from
// code so a stage needs no scenery art yet (placeholder for painted or
// generated terrain). Chunky texels, like the 16-bit look of the bundle.
// `scroll` slides it; p.y below is the distance along the route.
// D-552: the route is terrain_a up to edge_d and terrain_b beyond it, so
// any scenery can follow any other; each one goes on for ever until the
// next edge is set. Where sea meets land there is a noisy coast with a
// beach; two kinds of land run into each other raggedly.
// Terrains: 0 sea, 1 desert, 2 jungle, 3 forest, 4 ruined city, 5 snow, 6 the metropolis (D-770).
// D-652: the land is painted: each terrain has a tiling ground texture
// (made with Qwen-Image), laid at two sizes and angles so its repeat does
// not show, and shaded by the old drawn features (dunes, tracks, the river,
// streets). The chunky texels are gone from the land.
// D-842: two shaders are made from this file: the land's (ground.gdshader,
// GROUND_LAND) and the sea's (ground_sea.gdshader, GROUND_SEA), each on its
// own plane, the sea's just under the land's. As one shader it was more than
// a phone's GPU (Adreno 840) drew right: blocks of the screen came out dark.
// Every pixel is one or the other: the land leaves out (discards) the water's.
uniform highp float scroll = 0.0;
uniform highp int terrain_a = 0;
uniform highp int terrain_b = 0;
uniform highp float edge_d = 1000000.0;
// D-683: the forest's and the jungle's greens, muted: how much of their colour is kept, and of their light.
const float GREEN_KEPT = 0.7;
const float GREEN_LIGHT = 0.92;
// D-675: the river bends round the airfield: where along the route, half how
// long, the x it swings out to, how much.
uniform highp vec4 strip_gap = vec4(-1000000.0, 0.0, 0.0, 0.0);
// D-720: the river does not begin at the jungle's edge: it comes in from off
// the screen's left a little way into the jungle and turns north, and before
// the jungle ends it turns away off the right. Where the jungle begins and
// ends along the route.
uniform highp vec2 river_span = vec2(-1000000.0, 1000000.0);
const float RIVER_IN = 7.0;     // how far inside the jungle its arm lies
const float RIVER_TURN = 3.2;   // how tight the turn is
const float RIVER_REACH = 10.0; // how far along the route the turn is felt
#ifdef GROUND_LAND
uniform sampler2D tex_desert : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_jungle : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_forest : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_city : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_snow : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_metro : source_color, filter_linear_mipmap, repeat_enable;
uniform highp float texels = 10.0;   // per unit (the land; the water is smooth, D-586)
#endif
#ifdef GROUND_SEA
// D-586: the ships that leave a wake: world x, world z, half width, half length.
uniform highp int wake_n = 0;
uniform highp vec4 wakes[6];
// D-593: each ship's wake is a trail it has laid: the places its stern has
// been (newest first), each with its age. 10 to a ship: world x, world z, age.
// wake_info: how many, how far its foam has drifted (for the foam's
// texture to ride with it), how strong its bow wave is (0..1: it grows as
// the ship gets under way, 0 once it is sunk), and how far from the ship
// its wake reaches.
uniform highp vec4 trail[60];
uniform highp vec4 wake_info[6];
const float TRAIL_LIFE = 3.0;
// D-591: what has just fallen into the water: world x, world z, age (s), size.
uniform highp int splash_n = 0;
uniform highp vec4 splashes[24];
const float SPLASH_LIFE = 1.8;
#endif
varying highp vec3 wpos;
// D-842: the water's clock, from the game (not TIME, whose precision a
// shader cannot set).
uniform highp float t_now = 0.0;

// The land's grain (of texels).
highp float grain(highp vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Of whole cells, in integers: the sine hash above breaks up into blocks
// far along the route, which the smooth water shows (D-586).
highp float hash(highp vec2 p) {
	highp ivec2 i = ivec2(floor(p));
	highp uint n = uint(i.x) * 1597334677u ^ uint(i.y) * 3812015801u;
	n ^= n >> 16u;
	n *= 0x7feb352du;
	n ^= n >> 15u;
	n *= 0x846ca68bu;
	n ^= n >> 16u;
	return float(n >> 8u) / 16777215.0;
}

highp float vnoise(highp vec2 p) {
	highp vec2 i = floor(p);
	highp vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

highp float fbm(highp vec2 p) {
	return vnoise(p) * 0.55 + vnoise(p * 2.1 + 3.7) * 0.3 + vnoise(p * 4.3 + 7.1) * 0.15;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

#ifdef GROUND_SEA
// --- water (D-586) ---
// The height of the surface (0..1): a long swell, a chop pushed about by
// the swell, and ripples.
highp float wave_h(highp vec2 p) {
	highp float t = t_now;
	highp float h = vnoise(p * vec2(0.5, 0.85) + vec2(t * 0.22, t * 0.36)) * 0.58;
	h += vnoise(p * vec2(1.6, 2.5) + vec2(-t * 0.55, t * 0.75) + h * 1.6) * 0.3;
	h += vnoise(p * vec2(4.6, 6.8) + vec2(t * 1.0, -t * 0.85) + h) * 0.12;
	return h;
}

// --- wakes and splashes (D-591) ---
// They are part of the water: each one moves the surface (so the light,
// the glitter and the scattering follow it) and leaves foam on it.

// Foam's texture: bright threads round dark holes. With little foam only
// the threads are left, so it breaks up into lace as it thins.
highp float lace(highp vec2 x) {
	highp vec2 q = x + (vec2(vnoise(x * 1.3), vnoise(x * 1.3 + 7.3)) - 0.5) * 0.9;
	highp float a = 1.0 - abs(2.0 * vnoise(q * 2.2) - 1.0);
	highp float b = 1.0 - abs(2.0 * vnoise(q * 5.1 + 3.1) - 1.0);
	return a * 0.65 + b * 0.35;
}

// Where the bow wave's arm is, `sb` behind the bow: along the hull, then out.
highp float arm_at(highp float sb, highp float hw, highp float hl) {
	return hw * (1.0 - exp(-sb / (hl * 0.45))) + max(sb - hl * 0.5, 0.0) * 0.34;
}

// How far the ships and the splashes lift the surface at `w` (world).
highp float disturb(highp vec2 w) {
	highp float h = 0.0;
	for (int i = 0; i < wake_n; i++) {
		highp float strong = wake_info[i].z;
		highp vec2 d = w - wakes[i].xy;      // d.y > 0: astern (down the screen)
		highp float hw = wakes[i].z;
		highp float hl = wakes[i].w;
		highp float sb = d.y + hl * 0.9;
		if (strong <= 0.0 || sb < 0.0 || abs(d.x) > hw * 2.0 + sb * 0.6) {
			continue;
		}
		highp float lat = abs(d.x);
		highp float ax = arm_at(sb, hw, hl);
		// The waves that spread from the bow, lying along its arms; they run outwards.
		highp float fan = smoothstep(ax + 0.5 * hw, ax - 0.3 * hw, lat) * smoothstep(hw * 0.3, hw * 1.1, lat);
		h += strong * 0.07 * sin((lat - sb * 0.34) * 11.0 / sqrt(hw) - t_now * 5.0) * fan * exp(-sb / (hl * 5.0));
		// The crest of the arm itself.
		h += strong * 0.16 * exp(-pow((lat - ax) / (hw * 0.22 + sb * 0.03), 2.0)) * exp(-sb / (hl * 4.0));
	}
	for (int i = 0; i < splash_n; i++) {
		highp vec2 d = w - splashes[i].xy;
		highp float age = splashes[i].z;
		highp float sz = splashes[i].w;
		highp float r = length(d);
		highp float reach = sz * (0.25 + 1.5 * pow(age, 0.7));
		if (r > reach * 1.3) {
			continue;
		}
		highp float fade = 1.0 - age / SPLASH_LIFE;
		// Rings going out, the outermost the newest and highest.
		highp float band = exp(-pow((r - reach * 0.7) / (reach * 0.42 + 0.03), 2.0));
		h += 0.14 * fade * fade * sin((r - reach) * 17.0 / sqrt(sz)) * band;
		// The hollow and the rebound where it went in.
		h += 0.25 * exp(-r * r / (sz * sz * 0.05)) * cos(age * 9.0) * exp(-age * 3.5);
	}
	return h;
}

// Foam left by the ships and the splashes: x = how much (over 1: solid),
// y = air in the water round it (it turns turquoise), z = how far that
// foam has drifted from the water it was made in.
highp vec3 white_water(highp vec2 w) {
	highp float f = 0.0;
	highp float air = 0.0;
	highp float drift = 0.0;
	for (int i = 0; i < wake_n; i++) {
		highp vec2 d = w - wakes[i].xy;
		highp float hw = wakes[i].z;
		highp float hl = wakes[i].w;
		if (length(d) > wake_info[i].w) {
			continue;
		}
		highp float got = 0.0;
		// The trail of churned water: young foam is thick and narrow, old
		// foam has spread, thinned to lace and is nearly gone.
		highp int count = int(wake_info[i].x);
		highp float rag = (vnoise(vec2((w.y - wake_info[i].y) * 0.9, w.x * 0.9 + float(i) * 9.1)) - 0.5) * hw * 0.5;
		for (int j = 0; j < count - 1; j++) {
			highp vec4 a = trail[i * 10 + j];
			highp vec4 b = trail[i * 10 + j + 1];
			highp vec2 ab = b.xy - a.xy;
			highp float t = clamp(dot(w - a.xy, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
			highp float dist = abs(length(w - a.xy - ab * t) + rag);
			highp float age = mix(a.z, b.z, t);
			highp float wide = hw * (0.75 + age * 0.4);
			highp float life = exp(-age * 0.75) * smoothstep(TRAIL_LIFE, TRAIL_LIFE * 0.6, age);
			got = max(got, smoothstep(wide, wide * 0.15, dist) * 1.35 * life);
			air = max(air, smoothstep(wide * 1.7, wide * 0.4, dist) * exp(-age * 0.45) * smoothstep(TRAIL_LIFE, TRAIL_LIFE * 0.5, age));
		}
		// The bow wave's arms: a breaking crest near the ship, lace further out.
		highp float sb = d.y + hl * 0.9;
		if (wake_info[i].z > 0.0 && sb > 0.0) {
			highp float ax = arm_at(sb, hw, hl);
			highp float arm = wake_info[i].z * smoothstep(hw * 0.26 + sb * 0.035, 0.0, abs(abs(d.x) - ax + rag * 0.3)) * exp(-sb / (hl * 3.2));
			got = max(got, arm * 1.05);
			air = max(air, arm * 0.5);
		}
		if (got > f) {
			f = got;
			drift = wake_info[i].y;
		}
	}
	for (int i = 0; i < splash_n; i++) {
		highp vec2 d = w - splashes[i].xy;
		highp float age = splashes[i].z;
		highp float sz = splashes[i].w;
		highp float r = length(d);
		highp float reach = sz * (0.25 + 1.5 * pow(age, 0.7));
		if (r > reach * 1.3) {
			continue;
		}
		// the patch where it went in, and at first the crown thrown up round it
		highp float patch = pow(clamp(1.0 - age / 1.1, 0.0, 1.0), 1.4) * smoothstep(sz * (0.32 + 0.45 * age), sz * 0.08, r);
		highp float crown = smoothstep(0.28, 0.0, age) * smoothstep(sz * 0.07 + 0.02, 0.0, abs(r - reach));
		highp float got = max(patch * 1.1, crown * 0.95);
		if (got > f) {
			f = got;
			drift = 0.0;
		}
		air = max(air, (1.0 - age / SPLASH_LIFE) * smoothstep(sz * (0.5 + 0.6 * age), sz * 0.1, r) * 0.8);
	}
	return vec3(f, air, drift);
}

highp vec3 sea(highp vec2 p, highp float depth, highp vec2 w) {
	// depth: 0 at the shore, 1 in open water.
	const float EPS = 0.07;
	highp float hd = disturb(w);
	highp float h = wave_h(p) + hd;
	// (p.y runs the other way from the world's z.)
	highp vec3 n = normalize(vec3(h - wave_h(p + vec2(EPS, 0.0)) - disturb(w + vec2(EPS, 0.0)), EPS * 3.2,
		h - wave_h(p + vec2(0.0, EPS)) - disturb(w - vec2(0.0, EPS))));
	const vec3 SUN = vec3(-0.42, 0.78, -0.46);
	// The body of the water: dark where it is deep, turquoise over the shallows.
	highp vec3 col = mix(vec3(0.0, 0.08, 0.16), vec3(0.01, 0.19, 0.27), clamp(h, 0.0, 1.0));
	col = mix(vec3(0.07, 0.5, 0.5), col, smoothstep(0.0, 1.0, depth) * 0.9 + 0.1 * clamp(h, 0.0, 1.0));
	highp vec3 ww = white_water(w);
	col = mix(col, vec3(0.04, 0.4, 0.42), ww.y * 0.65);   // aerated water
	// Sub-surface scattering: sunlight that goes into a wave comes out of
	// its crest and its sunward face green-blue.
	highp float thin = smoothstep(0.5, 0.9, h + hd);
	highp float toward = clamp(0.55 + dot(n.xz, SUN.xz) * 2.2, 0.0, 1.0);
	col += vec3(0.0, 0.3, 0.26) * thin * toward * 0.5;
	// The sky in the slopes, and the sun's glitter.
	col = mix(col, vec3(0.42, 0.6, 0.78), clamp((1.0 - n.y) * 0.8, 0.0, 0.3));
	highp float glint = pow(max(dot(n, normalize(SUN + vec3(0.0, 1.0, 0.0))), 0.0), 500.0);
	col += vec3(0.6, 0.8, 0.85) * glint * 0.2;   // D-909: dim, or it is taken for bullets (white, 0.7)
	// Foam: breaking crests, the shore, wakes and splashes.
	// D-909: the open sea's crests are only a paler blue; the white is for the shore, wakes and splashes.
	highp float crest = smoothstep(0.8, 0.9, h) * smoothstep(0.4, 0.7, vnoise(p * 9.0 + t_now * 0.4)) * depth;
	col = mix(col, vec3(0.2, 0.5, 0.6), crest * 0.35);
	highp float foam = smoothstep(0.16, 0.06, depth + 0.05 * sin(t_now * 1.5 + p.x * 2.0) + 0.06 * vnoise(p * 6.0));
	// The foam's texture rides with the foam (the water's own drift, and the
	// wake's), and boils: two patterns, each fading into the other.
	highp vec2 fc = vec2(w.x, w.y + scroll - ww.z) * 3.2;
	highp float boil = t_now * 0.9;
	highp float threads = mix(lace(fc + floor(boil) * 7.7), lace(fc + floor(boil + 0.5) * 7.7 + 3.3), abs(fract(boil) * 2.0 - 1.0));
	highp float white = smoothstep(0.0, 0.3, threads - (1.0 - ww.x));
	// Foam is lit like the water under it: brighter towards the sun, greyer away.
	highp vec3 foam_col = mix(vec3(0.62, 0.8, 0.84), vec3(1.0), clamp(0.35 + threads * 0.5 + dot(n.xz, SUN.xz) * 1.5, 0.0, 1.0));
	col = mix(col, foam_col, white * (0.55 + 0.45 * clamp(ww.x, 0.0, 1.0)));
	return mix(col, vec3(0.9, 0.97, 0.98), foam);
}

#endif   // GROUND_SEA

#ifdef GROUND_LAND
// A ground texture at `p`: once at 4.8 units a tile, once turned and 12
// units a tile. `dx`, `dy`: p's change per pixel (taken outside any branch).
highp vec3 paint(sampler2D t, highp vec2 p, highp vec2 dx, highp vec2 dy) {
	highp vec3 near = textureGrad(t, p * 0.21, dx * 0.21, dy * 0.21).rgb;
	highp vec2 r = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) * 0.083 + 0.37;
	highp vec3 far = textureGrad(t, r, dx * 0.083, dy * 0.083).rgb;
	return mix(near, far, 0.4);
}

highp vec3 desert(highp vec2 q, highp vec3 t) {
	highp float n = fbm(q * 0.35);
	highp float dune = sin(q.y * 1.3 + n * 9.0 + q.x * 0.35) * 0.5 + 0.5;
	highp vec3 col = t * mix(0.82, 1.12, dune);
	col = mix(col, col * vec3(0.7, 0.68, 0.7), smoothstep(0.62, 0.7, fbm(q * 0.6 + 21.0)));   // rocky flats
	highp float road = abs(q.x - sin(q.y * 0.11) * 2.4 - 0.6);
	col = mix(col * vec3(0.8, 0.76, 0.72), col, smoothstep(0.3, 0.42, road));                  // a dirt track
	return col;
}

#endif   // GROUND_LAND

// How far `q` is from the jungle river's bank (< 0: in the river). Both
// shaders ask (D-842): the land's to leave the river out, the sea's to draw it.
highp float river_at(highp vec2 q) {
	highp float mid = sin(q.y * 0.13) * 3.2 - 1.2;
	mid = mix(mid, strip_gap.z, smoothstep(strip_gap.y + 16.0, strip_gap.y + 2.0, abs(q.y - strip_gap.x)) * strip_gap.w);
	// D-720: the turns at its ends: a curve that runs out sideways (K / u), so
	// its width is measured across it, not across the screen.
	highp float u = q.y - (river_span.x + RIVER_IN);
	highp float v = (river_span.y - RIVER_IN) - q.y;
	// The turn is the curve (x - mid) * u = -K (shifted so it meets the
	// straight river at RIVER_REACH); how far a point is from it is F / |grad F|.
	highp float across = abs(q.x - mid);
	highp float shift = RIVER_TURN / RIVER_REACH;
	if (u < RIVER_REACH) {
		highp float dx = q.x - mid - shift;
		across = max(abs(dx * u + RIVER_TURN) / length(vec2(u, dx)), dx);   // (the curve is all to the left of dx = 0)
	} else if (v < RIVER_REACH) {
		highp float dx = q.x - mid + shift;
		across = max(abs(dx * v - RIVER_TURN) / length(vec2(v, dx)), -dx);
	}
	highp float river = across - 0.75 - 0.3 * sin(q.y * 0.5);
	if (u <= 0.0 || v <= 0.0) {
		river = 1.0;
	}
	return river;
}

#ifdef GROUND_LAND
// Jungle land; `water` is set to the river's depth (0..1) where the river
// runs, otherwise left at -1 (the sea is drawn once, in fragment()).
highp vec3 jungle(highp vec2 q, highp vec3 t, out highp float water) {
	highp float n = fbm(q * 1.1);
	highp vec3 col = t * mix(0.72, 1.15, n);
	col = mix(col, col * vec3(1.45, 1.3, 1.0), smoothstep(0.66, 0.72, fbm(q * 0.3 + 9.0)));   // clearings
	highp float river = river_at(q);
	water = -1.0;
	if (river < 0.0) {
		water = clamp(-river * 2.5, 0.0, 1.0);
		return col;
	}
	col = mix(vec3(0.75, 0.68, 0.45), col, smoothstep(0.0, 0.18, river));              // banks
	return col;
}

// D-652: forest: meadow and wood floor, darker where the trees stand thick, a dirt track through it.
highp vec3 forest(highp vec2 q, highp vec3 t) {
	highp float n = fbm(q * 0.5 + 40.0);
	highp vec3 col = t * mix(0.74, 1.12, n);
	col = mix(col, col * vec3(1.25, 1.2, 0.85), smoothstep(0.6, 0.7, fbm(q * 0.22 + 3.0)));   // sunlit meadows
	highp float track = abs(q.x + sin(q.y * 0.09) * 3.0 - 1.0);
	col = mix(vec3(0.4, 0.31, 0.2) * (0.85 + 0.3 * vnoise(q * 6.0)), col, smoothstep(0.28, 0.5, track));
	return col;
}

// D-652: a ruined city: rubble and broken slabs, an avenue down the middle and cross streets, cracked.
highp vec3 city(highp vec2 q, highp vec3 t) {
	highp float n = fbm(q * 0.6 + 70.0);
	highp vec3 col = t * mix(0.8, 1.1, n);
	highp float avenue = abs(q.x);
	highp float cross_st = abs(mod(q.y + 7.0, 14.0) - 7.0);
	highp float street = min(avenue - 1.5, cross_st - 1.0);                  // < 0: on a street
	highp float broken = smoothstep(0.55, 0.75, fbm(q * 1.3 + 5.0));          // where it is buried in rubble
	highp vec3 tar = vec3(0.17, 0.17, 0.19) * (0.85 + 0.3 * vnoise(q * 9.0));
	highp float dash = step(0.5, fract(q.y * 0.5)) * (1.0 - smoothstep(0.03, 0.07, avenue));
	tar = mix(tar, vec3(0.62, 0.6, 0.5), dash * 0.7);
	col = mix(col, tar, (1.0 - smoothstep(-0.12, 0.05, street)) * (1.0 - broken * 0.85));
	return col;
}

// D-652: snow: drifts, blue in their hollows, bare rock showing through here and there.
highp vec3 snow(highp vec2 q, highp vec3 t) {
	highp float n = fbm(q * 0.45 + 90.0);
	highp float drift = sin(q.y * 0.9 + n * 7.0 - q.x * 0.5) * 0.5 + 0.5;
	// D-856: dimmer and a little blue (it was 0.9 to 1.06, and with the sun on it all white: the screen glared and bullets were lost on it).
	highp vec3 col = t * mix(0.3, 0.4, drift) * vec3(0.9, 0.95, 1.0);
	col = mix(col, col * vec3(0.78, 0.87, 1.0), smoothstep(0.55, 0.3, n));                 // hollows in shadow
	// D-856: grass where the snow has gone: big patches, thinly snowed over at their edges.
	highp float bare = fbm(q * 0.3 + 57.0) + 0.12 * vnoise(q * 3.0);
	highp vec3 grass = vec3(0.05, 0.09, 0.035) * (0.75 + 0.5 * vnoise(q * 7.0));
	grass = mix(grass, vec3(0.1, 0.08, 0.05), smoothstep(0.55, 0.8, vnoise(q * 1.7 + 9.0)) * 0.5);   // dry earth in it
	col = mix(col, grass, smoothstep(0.5, 0.58, bare) * 0.92);
	col = mix(col, vec3(0.3, 0.31, 0.34) * (0.8 + 0.4 * vnoise(q * 5.0)), smoothstep(0.71, 0.76, fbm(q * 0.8 + 13.0)));   // rock
	return col;
}

// D-770: the metropolis: paved blocks between streets. A boulevard down the
// middle (METRO_BLVD half wide: the tanks' and the boss's ground), a cross
// street every METRO_BLOCK along the route, a side street at METRO_SIDE_X
// each side; kerbs and pavements along them all, lanes, a double line down
// the boulevard's middle, zebra crossings where streets meet. The view's
// buildings stand on the blocks (game.gd: the same numbers).
const float METRO_BLVD = 3.0;
const float METRO_BLOCK = 14.0;
const float METRO_CROSS = 1.3;
const float METRO_SIDE_X = 8.9;
const float METRO_SIDE = 0.7;
const float METRO_WALK = 0.55;
highp vec3 metro(highp vec2 q, highp vec3 t) {
	highp float ax = abs(q.x);
	highp float cy = abs(mod(q.y + METRO_BLOCK * 0.5, METRO_BLOCK) - METRO_BLOCK * 0.5);   // from the cross street's middle
	highp float sx = abs(ax - METRO_SIDE_X);
	highp float blvd = ax - METRO_BLVD;
	highp float cross_st = cy - METRO_CROSS;
	highp float side = sx - METRO_SIDE;
	highp float street = min(min(blvd, cross_st), side);   // < 0: on tarmac
	// The blocks: paving.
	highp vec3 col = t * mix(0.48, 0.6, fbm(q * 0.5 + 30.0));
	// The pavement along every street: lighter slabs, a kerb at its edge.
	highp vec2 slab = abs(fract(q * 2.2) - 0.5);
	highp vec3 walk = vec3(0.36, 0.36, 0.355) * (0.93 + 0.12 * vnoise(q * 5.0)) * (1.0 - 0.18 * smoothstep(0.44, 0.49, max(slab.x, slab.y)));
	col = mix(col, walk, 1.0 - smoothstep(METRO_WALK - 0.04, METRO_WALK, street));
	col = mix(col, vec3(0.46, 0.46, 0.45), (1.0 - smoothstep(0.03, 0.09, street)) * smoothstep(-0.02, 0.02, street));   // the kerb
	// Tarmac: patched and worn, darker in the wheel tracks.
	highp vec3 tar = vec3(0.115, 0.12, 0.13) * (0.86 + 0.2 * vnoise(q * 8.0)) * mix(0.9, 1.08, fbm(q * 0.9 + 11.0));
	tar *= 1.0 - 0.1 * smoothstep(0.6, 0.75, fbm(q * vec2(3.0, 0.4) + 50.0));
	// Markings. On the boulevard, clear of the crossings:
	highp float open_blvd = step(blvd, -0.02) * smoothstep(METRO_CROSS + 1.5, METRO_CROSS + 1.6, cy);
	highp float dash = step(0.45, fract(q.y * 0.42));
	highp float centre = (1.0 - smoothstep(0.02, 0.045, abs(ax - 0.09)));                       // the double line
	highp float lanes = (1.0 - smoothstep(0.025, 0.05, abs(ax - 1.4))) * dash;
	highp float edge_line = 1.0 - smoothstep(0.025, 0.05, abs(ax - (METRO_BLVD - 0.3)));
	tar = mix(tar, vec3(0.78, 0.62, 0.16), centre * open_blvd * 0.85);
	tar = mix(tar, vec3(0.5, 0.5, 0.48), clamp(lanes + edge_line, 0.0, 1.0) * open_blvd * 0.75);
	// Zebra crossings over the boulevard, either side of each cross street.
	highp float zebra = step(blvd, -0.25) * step(METRO_CROSS + 0.35, cy) * step(cy, METRO_CROSS + 1.25) * step(0.5, fract(q.x * 1.8));
	tar = mix(tar, vec3(0.5, 0.5, 0.48), zebra * 0.7);
	// Stop lines and a dashed middle line on the cross and side streets.
	highp float on_cross = step(cross_st, -0.02) * step(0.0, blvd + 0.0);
	tar = mix(tar, vec3(0.72, 0.72, 0.68), (1.0 - smoothstep(0.02, 0.045, cy)) * step(0.5, fract(q.x * 0.5)) * on_cross * step(METRO_WALK + 0.3, min(blvd, side)) * 0.7);
	highp float on_side = step(side, -0.02) * step(METRO_CROSS + 0.8, cy);
	tar = mix(tar, vec3(0.72, 0.72, 0.68), (1.0 - smoothstep(0.02, 0.045, sx)) * dash * on_side * 0.7);
	// A few manhole covers and oil stains.
	highp vec2 cell = floor(q / 3.5);
	highp vec2 in_cell = fract(q / 3.5) * 3.5 - vec2(0.7 + 2.1 * hash(cell), 0.7 + 2.1 * hash(cell + 9.0));
	tar = mix(tar, vec3(0.1, 0.1, 0.11), step(0.86, hash(cell + 3.0)) * (1.0 - smoothstep(0.16, 0.19, length(in_cell))) * 0.8);
	col = mix(col, tar, 1.0 - smoothstep(-0.03, 0.01, street));
	return col;
}

#endif   // GROUND_LAND

void fragment() {
	highp vec2 p = vec2(wpos.x, scroll - wpos.z);
	highp vec2 q = p;   // D-652: the land is no longer drawn in texels
#ifdef GROUND_LAND
	highp vec2 gx = dFdx(p);
	highp vec2 gy = dFdy(p);
#endif
	highp vec2 w = wpos.xz;
	highp float along = p.y + (fbm(p * vec2(0.22, 0.5)) - 0.5) * 6.0 - edge_d;   // > 0: past the edge
	// Pick the one terrain this pixel is, then draw it once: the sea's loops
	// (wakes, trails, splashes) are huge, and the browser's shader compiler
	// unrolls them at every call site (minutes to compile, the page frozen).
	highp int kind = terrain_b;
	highp int other = terrain_b;
	highp float dist = 100.0;
	if (terrain_a == terrain_b) {
		kind = terrain_b;
	} else if (terrain_a != 0 && terrain_b != 0) {
		// Land into land: patches of the new ground spread through the old.
		highp float mixn = along + (vnoise(q * 1.7) - 0.5) * 5.0;
		kind = mixn > 0.0 ? terrain_b : terrain_a;
		other = kind;
	} else if (along > 0.0) {
		kind = terrain_b;
		other = terrain_a;
		dist = along;
	} else {
		kind = terrain_a;
		other = terrain_b;
		dist = -along;
	}
	highp float water = -1.0;
	highp vec3 tint = vec3(1.0);
	highp vec3 col = vec3(0.0);
	if (kind == 0) {
		water = other == 0 ? 1.0 : clamp(dist * 0.45, 0.0, 1.0);
	} else {
#ifdef GROUND_LAND
		if (kind == 1) {
			col = desert(q, paint(tex_desert, p, gx, gy));
		} else if (kind == 2) {
			col = jungle(q, paint(tex_jungle, p, gx, gy), water);
			col = mix(vec3(dot(col, vec3(0.3, 0.59, 0.11))), col, GREEN_KEPT) * GREEN_LIGHT;   // D-683: muted
		} else if (kind == 3) {
			col = forest(q, paint(tex_forest, p, gx, gy));
			col = mix(vec3(dot(col, vec3(0.3, 0.59, 0.11))), col, GREEN_KEPT) * GREEN_LIGHT;   // D-683: muted
		} else if (kind == 4) {
			col = city(q, paint(tex_city, p, gx, gy));
		} else if (kind == 5) {
			col = snow(q, paint(tex_snow, p, gx, gy));
		} else {
			col = metro(q, paint(tex_metro, p, gx, gy));
		}
		if (water < 0.0 && other == 0) {
			col = mix(vec3(0.7, 0.62, 0.42), col, smoothstep(0.5, 0.9, dist));   // the beach
		}
#else
		if (kind == 2) {   // the jungle's river
			highp float river = river_at(q);
			if (river < 0.0) {
				water = clamp(-river * 2.5, 0.0, 1.0);
				tint = vec3(0.8, 1.0, 0.85);
			}
		}
#endif
	}
#ifdef GROUND_LAND
	if (water >= 0.0) {
		discard;   // water: the sea's plane, just under this one, shows
	}
#else
	// Under the land (its plane covers this one) only a sand colour, so a
	// pixel the two shaders round differently at the water's edge is a bank's.
	col = vec3(0.72, 0.65, 0.44);
	if (water >= 0.0) {
		col = sea(p, water, w) * tint;
	}
#endif
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
