// D-874: the jukebox's record: the director's vinyl, its label the game's
// logo on the game's colour, a spindle hole. On a flat square, UV 0..1.
shader_type spatial;

uniform sampler2D vinyl : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D logo : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 label_color : source_color = vec4(0.1, 0.12, 0.2, 1.0);
uniform vec4 ring_color : source_color = vec4(1.0, 0.8, 0.2, 1.0);
uniform float label_r = 0.19;          // the label's radius (UV; the disc is 0.5)
uniform vec2 logo_half = vec2(0.14, 0.08);

void fragment() {
	vec2 d = UV - 0.5;
	float r = length(d);
	vec4 v = texture(vinyl, UV);
	if (v.a < 0.5) {
		discard;
	}
	vec3 c = v.rgb;
	float rough = 0.3;
	if (r < label_r) {
		c = label_color.rgb;
		if (r > label_r - 0.008) {
			c = ring_color.rgb;
		}
		vec2 lu = d / (logo_half * 2.0) + 0.5;
		if (lu.x >= 0.0 && lu.x <= 1.0 && lu.y >= 0.0 && lu.y <= 1.0) {
			vec4 l = texture(logo, lu);
			c = mix(c, l.rgb, l.a);
		}
		if (r < 0.011) {
			c = vec3(0.02);
		}
		rough = 0.8;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.6;
}
