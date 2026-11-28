// Redline Zero rings (D-545): the shock wave of a bomb, the shield bubble and
// the bomb charge dial. `radius` 0..1 of the quad, `arc` 0..1 how much of the
// circle is drawn (clockwise from the top), `fill` a faint disc inside.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.4, 0.8, 1.0, 1.0);
uniform float radius = 0.8;
uniform float width = 0.08;
uniform float arc = 1.0;
uniform float fill = 0.0;
uniform float alpha = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float a = fract(atan(p.x, -p.y) / 6.28318 + 1.0);
	float ring = smoothstep(width, 0.0, abs(d - radius)) * step(a, arc);
	float disc = fill * smoothstep(radius, radius * 0.2, d) * step(d, radius);
	ALBEDO = tint.rgb;
	ALPHA = clamp(ring + disc, 0.0, 1.0) * alpha * tint.a;
}
