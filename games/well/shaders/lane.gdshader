// NEON MAW (D-654): one lane of the well: a quad from the rim (UV.y 0) to the
// bottom (UV.y 1), UV.x across it. Drawn as light: its two edges, the rim,
// rungs that run down it, a faint floor. Lines keep their width on screen
// however far down they are.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform vec3 colour : source_color = vec3(0.1, 0.6, 1.0);
uniform float hot = 0.0;      // the rider is in this lane
uniform float flash = 0.0;    // a warning, fading
uniform vec3 flash_colour : source_color = vec3(1.0, 0.2, 0.2);
uniform float fade = 1.0;     // the whole well coming and going
uniform float scroll = 0.0;   // the rungs' run

void fragment() {
	float wx = fwidth(UV.x);
	float wy = fwidth(UV.y);
	float ex = min(UV.x, 1.0 - UV.x);
	float edge = 1.0 - smoothstep(wx * 1.0, wx * 2.6, ex);
	float rim = 1.0 - smoothstep(wy * 2.5, wy * 5.0, UV.y);
	float end = 1.0 - smoothstep(wy * 1.5, wy * 3.5, 1.0 - UV.y);
	float ry = fract(UV.y * 9.0 - scroll);
	float rung = (1.0 - smoothstep(wy * 9.0, wy * 22.0, min(ry, 1.0 - ry))) * 0.3;
	float deep = mix(1.0, 0.4, UV.y);
	vec3 c = colour * (edge * 1.5 + rim * 2.2 + end + rung) * deep;
	c += colour * (0.035 + 0.55 * hot) * (1.0 - UV.y * 0.75);
	c += colour * hot * edge * 1.2;
	c += flash_colour * flash * (0.3 + 0.9 * edge + 0.5 * rung);
	ALBEDO = c * fade;
}
