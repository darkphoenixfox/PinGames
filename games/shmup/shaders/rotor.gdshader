// Redline Zero (D-670): a quadcopter's rotor turning fast: two blades blurred
// into streaks that trail off behind them, over a faint disc, round a dark hub.
// A flat quad over each hub of the drones (their own blades are modelled still).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;

uniform float speed = 38.0;    // rad/s; its sign is the way it turns
uniform float phase = 0.0;
uniform float blades = 2.0;    // D-731: how many
uniform float strength = 1.0;  // how dark the disc and its streaks are (the gunship's big rotor: more)
uniform vec3 ink : source_color = vec3(0.06, 0.06, 0.07);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x) - TIME * speed + phase;
	// Two blades: sharp at the leading edge, smeared out behind it.
	float turn = fract(a * blades / TAU);
	float blade = pow(1.0 - turn, 3.0) * smoothstep(0.0, 0.04, turn);
	float disc = smoothstep(1.0, 0.9, r);
	float hub = smoothstep(0.2, 0.12, r);
	ALBEDO = ink;
	ALPHA = clamp(disc * (0.16 + 0.6 * blade * smoothstep(0.1, 0.3, r)) * strength + hub * 0.6, 0.0, 1.0);
}
