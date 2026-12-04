// Redline Zero (D-770): the walls of the metropolis's buildings: rows of
// windows drawn from where on the wall a point is (the box's own space), so
// any size of box has whole windows. Some are lit, some mirror the sky.
shader_type spatial;
render_mode cull_back;

instance uniform vec3 wall : source_color = vec3(0.5, 0.5, 0.52);
instance uniform vec3 glass : source_color = vec3(0.12, 0.2, 0.3);
instance uniform float seed = 0.0;
varying vec3 lpos;
varying vec3 lnorm;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	lpos = VERTEX;
	lnorm = NORMAL;
}

void fragment() {
	// Across the wall, and up it.
	float u = abs(lnorm.x) > 0.5 ? lpos.z : lpos.x;
	vec2 g = vec2(u / 0.34, lpos.y / 0.4);
	vec2 cell = floor(g);
	vec2 f = fract(g);
	float pane = step(0.16, f.x) * step(f.x, 0.84) * step(0.2, f.y) * step(f.y, 0.8);
	float r = hash(cell + seed);
	vec3 pane_col = mix(glass, glass * 2.4 + vec3(0.1, 0.14, 0.18), step(0.72, r));   // the sky in some
	pane_col = mix(pane_col, vec3(0.95, 0.82, 0.5), step(0.93, r));                    // a light on in a few
	vec3 col = mix(wall * (0.94 + 0.1 * hash(cell * 0.37 + seed)), pane_col, pane);
	col = mix(col, wall, step(0.5, abs(lnorm.y)));   // (its top and bottom are plain; the roof lies over the top)
	ALBEDO = col;
	ROUGHNESS = mix(0.9, 0.25, pane);
	SPECULAR = mix(0.2, 0.6, pane);
}
