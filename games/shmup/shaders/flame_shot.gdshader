// Redline Zero (D-885): the Smart gun's shot: the director's ball of green
// flame, spinning, drawn additively (its ground is black, so it adds nothing
// round it). Flat quads in the play plane, like the other shots.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform sampler2D flame : source_color, filter_linear_mipmap;
uniform float spin = 7.0;        // rad/s
uniform float glow = 1.6;
varying float phase;

void vertex() {
	phase = float(INSTANCE_ID) * 1.9;   // (each shot spins from its own angle)
}

void fragment() {
	vec2 p = UV - 0.5;
	float a = TIME * spin + phase;
	vec2 q = vec2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a)) + 0.5;
	ALBEDO = texture(flame, q).rgb * glow;
}
