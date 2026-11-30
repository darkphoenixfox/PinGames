// Redline Zero shock wave (D-604): a ring of bent air that runs out from the
// bomb. What is behind it is drawn pushed outwards across the ring's front
// (and pulled back behind it), with a thin bright edge. `radius` 0..1 of the quad.
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;   // depth tested: the jet, up above it, hides it (D-606)

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float radius = 0.1;
uniform float width = 0.1;
uniform float strength = 0.035;
uniform float fade = 1.0;
uniform vec4 tint : source_color = vec4(0.55, 0.8, 1.0, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float x = (d - radius) / width;          // -1..1 across the wave
	float band = clamp(1.0 - abs(x), 0.0, 1.0);
	band *= band * (3.0 - 2.0 * band);
	// Compressed air ahead of the front, thin air behind it.
	float push = band * -x * 1.6 * strength * fade;
	vec2 dir = p / max(d, 0.0001);
	vec3 col = texture(screen, SCREEN_UV + vec2(dir.x, dir.y) * push).rgb;
	float edge = smoothstep(0.25, 0.0, abs(x - 0.35));
	col += tint.rgb * edge * 0.35 * fade;
	ALBEDO = col;
	ALPHA = smoothstep(0.0, 0.15, band) * step(d, 1.0);
}
