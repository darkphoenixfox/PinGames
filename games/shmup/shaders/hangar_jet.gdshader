// The two paintings share a texture, Talon above Lance. Zero aspect is the
// compact join portrait, which needs no backing for stats.
shader_type canvas_item;

uniform float shade = 0.0;
uniform float plane = 0.0;
uniform float aspect = 0.0;

void fragment() {
	vec2 p = UV;
	if (aspect > 0.0) {
		// Keep the full wingspan, with the front of the plane above the readout.
		float spread = max(1.0, aspect / 1.85);
		p.x = 1.0 - (1.0 - p.x) * spread;
		// Extend only the cloud bank on the left when the table is wide.
		if (p.x < 0.095) {
			p.x = 0.095 * UV.x / (1.0 - 0.905 / spread);
		}
		p.y *= max(2.0 / aspect, 2.0 / 1.85);
	}
	vec2 uv = clamp(p, vec2(0.002), vec2(0.998));
	uv.y = 0.5 * (uv.y + plane);
	vec3 art = texture(TEXTURE, uv).rgb;
	float grey = dot(art, vec3(0.299, 0.587, 0.114));
	art = mix(art, grey * vec3(0.52, 0.66, 0.87), 0.72 * shade);
	vec3 ink = vec3(0.018, 0.045, 0.097);
	float fade = 1.0;
	if (aspect > 0.0) {
		fade = 1.0 - smoothstep(0.82, 0.995, p.y);
		fade *= 1.0 - smoothstep(0.71, 0.87, UV.y);
		fade *= 1.0 - 0.86 * smoothstep(0.53, 0.76, UV.y) * smoothstep(0.35, 0.55, p.x);
		fade *= 1.0 - 0.9 * smoothstep(0.58, 0.76, UV.y) * (1.0 - smoothstep(0.0, 0.12, p.x));
	}
	COLOR = vec4(mix(ink, art, fade * (1.0 - shade * 0.37)), 1.0);
}
