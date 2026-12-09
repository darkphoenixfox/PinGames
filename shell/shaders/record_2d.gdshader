// D-874: the jukebox's record for the game picker (2D): the director's vinyl,
// its label the shell's logo on a dark disc with a gold ring.
shader_type canvas_item;

uniform sampler2D logo : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 label_color : source_color = vec4(0.06, 0.06, 0.1, 1.0);
uniform vec4 ring_color : source_color = vec4(1.0, 0.82, 0.24, 1.0);
uniform vec4 rim_color : source_color = vec4(0.45, 0.75, 1.0, 1.0);
uniform float label_r = 0.19;
uniform vec2 logo_half = vec2(0.15, 0.07);

varying vec4 tint;

void vertex() {
	tint = COLOR;   // the node's modulate (the fragment's COLOR has the texture in it already)
}

void fragment() {
	vec2 d = UV - 0.5;
	float r = length(d);
	vec4 v = texture(TEXTURE, UV);
	vec4 c = v;
	// D-875: lifted, with a light rim, to stand out on the dark menu
	c.rgb = c.rgb * 1.5 + vec3(0.03, 0.035, 0.05);
	float rim = smoothstep(0.465, 0.485, r);
	c.rgb = mix(c.rgb, rim_color.rgb, rim * 0.85);
	if (r < label_r) {
		c = vec4(label_color.rgb, 1.0);
		if (r > label_r - 0.008) {
			c.rgb = ring_color.rgb;
		}
		vec2 lu = d / (logo_half * 2.0) + 0.5;
		if (lu.x >= 0.0 && lu.x <= 1.0 && lu.y >= 0.0 && lu.y <= 1.0) {
			vec4 l = texture(logo, lu);
			c.rgb = mix(c.rgb, l.rgb, l.a);
		}
		if (r < 0.011) {
			c.a = 0.0;
		}
	}
	COLOR = c * tint;
}
