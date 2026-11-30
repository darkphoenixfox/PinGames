// Redline Zero (D-671): what a tank's tracks press into the sand: two ridged
// bands along a strip laid behind it (its length runs along UV.y).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;

uniform float tread = 0.2;     // each band's width, as a share of the strip's
uniform float ridges = 2.0;    // cleat marks along the strip
uniform vec3 ink : source_color = vec3(0.3, 0.2, 0.1);

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;   // 0 in the middle, 1 at the edge
	float inner = 1.0 - tread * 2.0;
	float band = smoothstep(inner - 0.05, inner, x) * smoothstep(1.0, 0.94, x);
	float cleat = 0.7 + 0.3 * step(0.5, fract(UV.y * ridges));
	ALBEDO = ink;
	ALPHA = band * cleat * 0.5;
}
