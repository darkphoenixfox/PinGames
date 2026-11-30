// Redline Zero (D-619): a blue glow laid over the bomb's model: brightest
// round its edges, throbbing.
shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never;

uniform vec4 tint : source_color = vec4(0.25, 0.7, 1.0, 1.0);
uniform float power = 1.0;
uniform float grow = 0.03;

void vertex() {
	VERTEX += NORMAL * grow;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float throb = 0.75 + 0.25 * sin(TIME * 6.0);
	ALBEDO = tint.rgb * (0.22 + 1.7 * rim) * throb * power;
}
