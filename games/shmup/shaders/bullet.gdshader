// Redline Zero shots and bullets (D-545): flat quads in the play plane. A
// white-hot core, a coloured body and a dark rim, so they read over bright
// sand as well as dark sea (GDD pillar 4). Never hidden behind a model.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.25, 0.55, 1.0);
uniform float pulse = 0.0;   // enemy bullets throb
// D-585: 0 = round (or an ellipse on a long quad); 1 = a bolt: a rounded head
// and a long tail drawn out to a point; 2 = a fireball: a round head and a
// short ragged tail. The head is at the quad's -Z end (the way it flies).
uniform int shape = 0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	if (shape != 0) {
		float t = UV.y;                       // 0 at the nose, 1 at the tail's end
		float head = shape == 1 ? 0.16 : 0.45;
		float w;
		if (t < head) {
			float u = (head - t) / head;
			w = sqrt(max(0.0, 1.0 - u * u));
		} else {
			float u = (t - head) / (1.0 - head);
			w = shape == 1 ? pow(1.0 - u, 1.25)
				: (1.0 - u) * (0.72 + 0.28 * sin(p.x * 11.0 + TIME * 34.0)) * step(u, 0.98);
		}
		d = abs(p.x) / max(w, 0.001);
	}
	float k = 1.0 + pulse * 0.12 * sin(TIME * 18.0);
	vec3 col = mix(vec3(1.0), tint.rgb, smoothstep(0.3 * k, 0.55 * k, d));
	col = mix(col, tint.rgb * 0.12, smoothstep(0.72, 0.84, d));
	ALBEDO = col;
	ALPHA = smoothstep(1.0, 0.9, d);
}
