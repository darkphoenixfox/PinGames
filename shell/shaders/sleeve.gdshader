// D-874: a record's sleeve: the game's backglass art (the middle of it, cut
// square), or the shell's logo on a dark ground; a thin dark edge.
shader_type spatial;

uniform sampler2D art : source_color, filter_linear_mipmap, repeat_disable;
uniform bool has_art = false;
uniform vec2 art_scale = vec2(1.0, 1.0);   // the part of the art across the square
uniform sampler2D logo : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 logo_half = vec2(0.4, 0.2);
uniform vec4 bg_color : source_color = vec4(0.05, 0.05, 0.09, 1.0);

void fragment() {
	vec3 c;
	if (has_art) {
		c = texture(art, 0.5 + (UV - 0.5) * art_scale).rgb;
	} else {
		c = bg_color.rgb;
		vec2 lu = (UV - 0.5) / (logo_half * 2.0) + 0.5;
		if (lu.x >= 0.0 && lu.x <= 1.0 && lu.y >= 0.0 && lu.y <= 1.0) {
			vec4 l = texture(logo, lu);
			c = mix(c, l.rgb, l.a);
		}
	}
	vec2 e = min(UV, 1.0 - UV);
	if (min(e.x, e.y) < 0.012) {
		c *= 0.35;
	}
	ALBEDO = c;
	ROUGHNESS = 0.55;
}
