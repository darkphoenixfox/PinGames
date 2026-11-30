// Redline Zero cloud (D-646): one of the director's painted clouds on a flat
// quad, tinted and faded. The same shader, dark, draws its shadow on the
// ground. (D-545's noisy puff was the placeholder for these.)
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D tex : source_color, filter_linear, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float alpha = 0.8;
uniform float flat_colour = 0.0;   // 1 = only the tint (a shadow)

void fragment() {
	vec4 c = texture(tex, UV);
	ALBEDO = mix(c.rgb * tint.rgb, tint.rgb, flat_colour);
	ALPHA = c.a * alpha;
}
