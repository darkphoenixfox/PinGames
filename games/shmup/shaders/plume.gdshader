// Redline Zero: a jet's exhaust plume (D-580), on a cone whose wide end is
// at the nozzle. White-hot at the nozzle, pink to orange down its length,
// with the beads of an afterburner (shock diamonds) running along it.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 hot : source_color = vec3(1.0, 0.97, 0.92);
uniform vec3 cool : source_color = vec3(1.0, 0.5, 0.3);
uniform float beads = 5.0;
uniform float strength = 1.0;

varying float along;

void vertex() {
	along = VERTEX.y + 0.5;   // 0 at the nozzle, 1 at the tip
}

void fragment() {
	float fade = pow(1.0 - along, 1.4);
	float bead = 0.62 + 0.38 * cos(along * beads * 6.2832 - TIME * 26.0);
	float flick = 0.9 + 0.1 * sin(TIME * 61.0 + along * 9.0);
	ALBEDO = mix(cool, hot, fade * fade);
	ALPHA = clamp(fade * bead * flick * strength, 0.0, 1.0);
}
