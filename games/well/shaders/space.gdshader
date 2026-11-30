// NEON MAW (D-654): what is beyond the well: a painted starfield, drifting, and stars that twinkle.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform float drift = 0.0;
uniform float bright = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV * vec2(5.6, 2.0) + vec2(drift * 0.01, drift * 0.004);
	vec3 c = (texture(tex, uv).rgb * 0.55 + texture(tex, uv * 0.37 + vec2(0.31, 0.17)).rgb * 0.7) * tint * 0.8;
	vec2 g = floor(UV * vec2(3080.0, 1100.0));
	float h = hash(g);
	float star = step(0.9965, h) * (0.5 + 0.5 * sin(TIME * (2.0 + h * 5.0) + h * 40.0));
	c += vec3(star) * mix(tint, vec3(1.0), 0.6);
	ALBEDO = c * bright;
}
