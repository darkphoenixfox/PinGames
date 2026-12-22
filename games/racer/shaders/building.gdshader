// TURBO RUN city buildings (D-216): one unit box per building, scaled by its
// MultiMesh instance transform. The facade is drawn procedurally in metres:
// floors of windows (lit at random at night), a shopfront band on the ground
// floor, a parapet line and a flat roof. INSTANCE_CUSTOM: r = style (0..1 over
// 6 styles), g = a per-building seed.
shader_type spatial;

uniform float night = 0.0;     // 0 day .. 1 night (Night.level)
uniform bool hd = false;

varying vec3 lp;      // metres from the box centre
varying vec3 ln;      // local normal
// D-228: per building, so not interpolated: blended values came out with tiny
// per-pixel differences that the hash turned into flickering speckle.
varying flat vec3 bsize;   // building size (m)
varying flat vec4 cust;
varying vec3 look;     // from the camera to here, along the building's own axes (m)

// A sin-free hash (stable on every GPU for the large inputs used here).
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// D-918, HD: what is behind a lit window: a room (`size`: width, height, depth
// in metres) seen from `at` (its near lower left corner is 0) along `dir`
// (z: inwards). Ceiling lamps, a back wall with furniture against it, a
// curtain at some. Returns the light there, 0..1.
float inside(vec2 at, vec3 dir, vec3 size, vec2 id) {
	vec3 d = vec3(dir.xy, max(dir.z, 0.001));
	float tx = d.x > 0.0 ? (size.x - at.x) / d.x : (d.x < 0.0 ? -at.x / d.x : 1e5);
	float ty = d.y > 0.0 ? (size.y - at.y) / d.y : (d.y < 0.0 ? -at.y / d.y : 1e5);
	float tz = size.z / d.z;
	float t = min(tx, min(ty, tz));
	vec3 p = vec3(at, 0.0) + d * t;
	float deep = p.z / size.z;
	float l;
	if (t == ty) {
		if (d.y > 0.0) {   // the ceiling, its lamps in rows
			vec2 g = abs(fract(vec2(p.x / 2.8, p.z / 2.4)) - 0.5);
			l = (g.x < 0.3 && g.y < 0.12) ? 1.0 : 0.5;
		} else {
			l = 0.2;
		}
	} else if (t == tz) {   // the back wall: a door or a cupboard against it here and there
		float w = floor(p.x / 0.9);
		float tall = hash(id + vec2(w, 3.0));
		l = 0.62 - 0.12 * (1.0 - p.y / size.y);
		if (p.y < tall * 2.3) {
			l *= 0.35 + 0.3 * hash(id + vec2(w, 7.0));
		}
	} else {
		l = 0.42;
	}
	return l * (1.0 - 0.3 * deep);
}

void vertex() {
	bsize = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	lp = VERTEX * bsize;
	ln = NORMAL;
	cust = INSTANCE_CUSTOM;
	vec3 rel = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
	look = vec3(dot(rel, MODEL_MATRIX[0].xyz) / bsize.x, dot(rel, MODEL_MATRIX[1].xyz) / bsize.y, dot(rel, MODEL_MATRIX[2].xyz) / bsize.z);
}

void fragment() {
	int style = int(cust.r * 6.0 + 0.5) % 6;
	float seed = cust.g * 97.0;
	// D-225: darker facades; the lit rooms carry the night.
	vec3 wall;
	vec3 glass;
	vec2 win = vec2(0.64, 0.55);   // window size as a fraction of its cell (w, h)
	float bay = 2.8;               // m between windows
	bool office = false;           // whole floors lit in bands (glass towers)
	if (style == 0) { wall = vec3(0.26, 0.31, 0.38); glass = vec3(0.08, 0.13, 0.2); win = vec2(0.92, 0.8); office = true; }
	else if (style == 1) { wall = vec3(0.42, 0.38, 0.32); glass = vec3(0.08, 0.1, 0.13); }
	else if (style == 2) { wall = vec3(0.34, 0.17, 0.14); glass = vec3(0.07, 0.08, 0.11); win = vec2(0.5, 0.55); }
	else if (style == 3) { wall = vec3(0.33, 0.34, 0.36); glass = vec3(0.09, 0.12, 0.16); win = vec2(0.8, 0.4); bay = 3.6; }
	else if (style == 4) { wall = vec3(0.48, 0.48, 0.47); glass = vec3(0.1, 0.13, 0.18); }
	else { wall = vec3(0.12, 0.13, 0.16); glass = vec3(0.05, 0.08, 0.13); win = vec2(0.9, 0.78); office = true; }
	float y = lp.y + bsize.y * 0.5;   // metres up from the ground
	vec3 col;
	float lit = 0.0;
	vec3 room = vec3(1.0, 0.8, 0.48);
	if (abs(ln.y) > 0.5) {
		// Flat roof: dark, with a few plant boxes.
		col = vec3(0.14, 0.14, 0.16) * (0.85 + 0.15 * hash(floor(lp.xz / 3.0) + seed));
	} else {
		float u = abs(ln.x) > 0.5 ? lp.z : lp.x;
		float fh = 3.4;
		vec2 cellid = vec2(floor(u / bay), floor(y / fh));
		vec2 f = vec2(fract(u / bay), fract(y / fh));
		bool in_win = abs(f.x - 0.5) < win.x * 0.5 && abs(f.y - 0.55) < win.y * 0.5;
		col = wall * (0.9 + 0.1 * hash(cellid * 0.37 + seed));
		// Rooms: offices lit in runs along a floor, flats window by window.
		vec2 roomid = office ? vec2(floor(u / (bay * 4.0)), cellid.y) : cellid;
		float on = hash(roomid + seed);
		// Each room's light: warm tungsten, cool office white or a TV blue.
		float tone = hash(roomid * 1.7 + seed + 5.0);
		room = tone < 0.55 ? vec3(1.0, 0.78, 0.45) : (tone < 0.9 ? vec3(0.82, 0.92, 1.0) : vec3(0.45, 0.6, 1.0));
		if (y < 4.2) {
			// Ground floor: shop windows under a dark band, nearly all lit.
			bool shop = abs(fract(u / 6.0) - 0.5) < 0.42 && y > 0.4 && y < 3.6;
			col = y > 3.6 ? wall * 0.4 : (shop ? vec3(0.06, 0.08, 0.1) : wall * 0.6);
			if (shop) {
				lit = step(0.15, hash(vec2(floor(u / 6.0), seed))) * mix(0.35, 0.7, hash(vec2(floor(u / 6.0), seed + 4.0)));
				room = vec3(1.0, 0.9, 0.7);
			}
		} else if (y > bsize.y - 1.0) {
			col = wall * 0.7;   // parapet
		} else if (in_win) {
			// Glass: a little sky reflection up each pane by day.
			col = mix(glass, glass + vec3(0.1, 0.12, 0.14), f.y);
			lit = step(office ? 0.45 : 0.55, on);
			// Inside: brighter towards the ceiling lights; some have blinds.
			float wy = (f.y - (0.55 - win.y * 0.5)) / win.y;
			lit *= 0.65 + 0.55 * wy;
			if (hash(roomid + seed + 9.0) > 0.7) {
				lit *= 0.55 + 0.45 * step(0.5, fract(wy * 7.0));
			}
			// D-918: no two rooms as bright: many are only a lamp left on.
			float bright = hash(roomid * 2.3 + seed + 21.0);
			lit *= mix(0.16, 0.75, bright * bright);
			if (hd && lit > 0.0) {
				float rw = office ? bay * 4.0 : bay;
				vec3 dir = abs(ln.x) > 0.5 ? vec3(look.z, look.y, -look.x * ln.x) : vec3(look.x, look.y, -look.z * ln.z);
				float room_l = inside(vec2(mod(u, rw), f.y * fh), dir, vec3(rw, fh, office ? 7.0 : 4.5), roomid + seed);
				// Far off a room is only its light.
				lit *= mix(room_l * 1.7, 0.85, smoothstep(60.0, 160.0, length(look)));
				// Curtains drawn part of the way in some of the flats.
				if (!office && abs(f.x - 0.5) > win.x * mix(0.18, 0.5, hash(cellid + seed + 33.0))) {
					lit *= 0.45;
				}
			}
		}
	}
	// A dim scattering of lights by day; the city lights up at night.
	float lv = mix(0.12, 1.0, night);
	// At night the walls fall into shadow (D-225): only the rooms glow.
	ALBEDO = col * (1.0 - 0.7 * min(lit, 1.0) * night) * (1.0 - 0.6 * night);
	EMISSION = room * lit * lv * 2.4;
	ROUGHNESS = 0.6;
	SPECULAR = 0.4;
}
