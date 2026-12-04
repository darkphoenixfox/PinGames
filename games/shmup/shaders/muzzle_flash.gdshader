// Redline Zero muzzle flash (D-760): a flat quad lying on the field, from
// the tip of the cannon (UV.y 0) out the way it points (UV.y 1). A hot glow
// on the tip, a tongue of flame narrowing ahead of it, and two short spikes
// to the sides, as a cannon's flash has. `fade` 0..1 over its short life.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform vec4 colour : source_color = vec4(0.55, 0.8, 1.0, 1.0);
uniform float fade = 0.0;
uniform float seed = 0.0;

void fragment() {
	float x = UV.x * 2.0 - 1.0;   // across, -1..1
	float y = UV.y;               // along, 0 at the tip
	// The tongue: widest near the tip, to a point at the far end.
	float w = mix(0.42, 0.02, y) * (0.85 + 0.15 * sin(seed * 7.0));
	float tongue = smoothstep(w, w * 0.25, abs(x)) * smoothstep(1.0, 0.55, y) * smoothstep(0.0, 0.04, y);
	// Its white-hot heart, close to the tip.
	float heart = smoothstep(0.22, 0.0, length(vec2(x * 0.9, (y - 0.08) * 2.2)));
	// Two short spikes out to the sides, just ahead of the tip.
	float spikes = smoothstep(0.035, 0.0, abs(y - 0.12 - 0.03 * sin(seed * 3.0))) * smoothstep(0.95, 0.2, abs(x)) * smoothstep(0.0, 0.25, abs(x));
	// A soft glow round the tip.
	float glow = smoothstep(0.45, 0.0, length(vec2(x * 0.7, y * 1.6))) * 0.5;
	float k = 1.0 - fade;
	vec3 hot = vec3(1.8, 1.85, 1.9);
	vec3 c = colour.rgb * 1.6 * (tongue * 0.9 + spikes * 0.8 + glow) + hot * heart;
	ALBEDO = c * k;
	ALPHA = clamp((tongue + spikes + glow + heart) * k, 0.0, 1.0);
}
