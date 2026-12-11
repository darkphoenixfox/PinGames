// Redline Zero (D-887): the lock-on reticle round an enemy Smart shots chase:
// a thin ring broken in four, with a tick at each break. Drawn additively.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.35, 1.0, 0.4, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a = atan(p.y, p.x);
	float seg = abs(sin(a * 2.0));                 // 0 at the four axes
	float arcs = smoothstep(0.80, 0.84, d) * smoothstep(0.90, 0.86, d) * step(0.28, seg);
	float ticks = step(0.70, d) * step(d, 0.97) * step(seg, 0.06);
	ALBEDO = tint.rgb * 1.4;
	ALPHA = clamp(arcs + ticks, 0.0, 1.0);
}
