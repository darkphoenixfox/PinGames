// TURBO RUN car shards (D-510): a flat piece of bodywork showing a patch of
// the car's own texture, repainted as the car is (the hue rules of
// car.gdshader, D-312), lit by the scene on both faces.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D tex : source_color, filter_linear;
uniform float hue = 0.0;
uniform vec4 paint = vec4(0.0);   // a look's paint, w = its brightness in `tex` (0 = none)

vec3 hue_rotate(vec3 c, float a) {
	const vec3 k = vec3(0.57735);
	float ca = cos(a);
	return c * ca + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - ca);
}

void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float hi = max(c.r, max(c.g, c.b));
	float lo = min(c.r, min(c.g, c.b));
	float sat = hi > 0.001 ? (hi - lo) / hi : 0.0;
	vec3 painted = hue_rotate(c, hue * 6.2831853);
	if (paint.w > 0.0) {   // D-929
		painted = mix(c, paint.rgb * clamp(hi / paint.w, 0.0, 1.25), smoothstep(0.35, 0.55, sat));
	}
	ALBEDO = clamp(painted, 0.0, 1.0);
	ROUGHNESS = 0.6;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
