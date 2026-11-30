// Redline Zero bomb blast (D-604): the director's sprite sheet (4 x 4 frames,
// colour on black). `age` runs 0..1 through the frames, each fading into the
// next; a white-hot flash at the start, and the energy flickers round the ring.
// D-684, D-694: red. The sheet is blue on black: how bright it is says how
// much of the blast is there, and what its three channels share (its white)
// is the hot heart of it. It covers the picture (it was added to it: over a
// bright sea, red came out salmon).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;   // depth tested: the jet, up above it, hides it (D-606)

uniform sampler2D sheet : source_color, filter_linear, repeat_disable;
uniform float age = 0.0;
uniform float gain = 1.5;
const float FRAMES = 16.0;

vec3 frame(float i, vec2 uv) {
	i = clamp(i, 0.0, FRAMES - 1.0);
	vec2 cell = vec2(mod(i, 4.0), floor(i / 4.0));
	// (kept a texel inside its cell, so the next frame never bleeds in)
	return texture(sheet, (cell + clamp(uv, 0.002, 0.998)) * 0.25).rgb;
}

void fragment() {
	float f = age * (FRAMES - 1.0);
	vec3 col = mix(frame(floor(f), UV), frame(floor(f) + 1.0, UV), fract(f));
	float hi = max(col.r, max(col.g, col.b));
	float lo = min(col.r, min(col.g, col.b));
	vec2 p = UV * 2.0 - 1.0;
	float ang = atan(p.y, p.x);
	float flicker = 0.85 + 0.15 * sin(ang * 9.0 + TIME * 31.0) * sin(ang * 4.0 - TIME * 17.0);
	float flash = pow(1.0 - age, 6.0);
	float power = gain * flicker * (1.0 + 2.5 * flash);
	// The heart of it burns white before the ring opens.
	float heart = flash * smoothstep(0.3, 0.0, length(p)) * 1.5;
	// D-696: the sheet's own picture, its colours turned: its blue is the red,
	// the little red it has (what makes its light blue light, and its white
	// white) is the green and, less, the blue. So deep blue is deep red, light
	// blue is orange, and white stays a warm white.
	vec3 fire = vec3(col.b, col.r * 0.8 + (col.g - col.r) * 0.12, col.r * 0.5);
	// It covers the picture by how bright it is, at its full colour (added to
	// a bright sea it washed out; the glow is the thin edge of the alpha).
	ALBEDO = clamp(fire / max(hi, 0.001), 0.0, 1.0) + vec3(1.0, 0.9, 0.7) * heart;
	// The sheet's last frames are already faint; this takes them to nothing.
	ALPHA = clamp(hi * power * 1.25 + heart, 0.0, 1.0) * (1.0 - smoothstep(0.8, 1.0, age));
}
