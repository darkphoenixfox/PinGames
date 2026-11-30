// Redline Zero boss beam (D-609): a quad from the boss's guns down the screen
// (UV.x across it, UV.y along it). `power` 0: the thin blinking line that
// shows where it will be while it charges; 1: the beam, a white core in a
// coloured sheath with streaks racing down it.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform float power = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 0.22, 0.12, 1.0);

void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float warn = (smoothstep(0.22, 0.0, x) * 0.9 + smoothstep(1.0, 0.2, x) * 0.12) * (0.6 + 0.4 * sin(TIME * 28.0));
	float core = smoothstep(0.5, 0.0, x);
	float sheath = smoothstep(1.0, 0.15, x);
	float streak = 0.5 + 0.5 * sin(UV.y * 46.0 - TIME * 70.0 + sin(UV.x * 11.0 + TIME * 23.0) * 2.0);
	float ripple = 0.5 + 0.5 * sin(UV.y * 9.0 - TIME * 31.0);
	vec3 beam = tint.rgb * sheath * (0.55 + 0.3 * streak + 0.15 * ripple) + vec3(1.0, 0.95, 0.85) * core * core * 1.5;
	beam *= 0.9 + 0.1 * sin(TIME * 95.0);
	beam *= smoothstep(0.0, 0.025, UV.y);   // it swells out of the gun
	ALBEDO = mix(tint.rgb * warn, beam, power);
}
