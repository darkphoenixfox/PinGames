// TURBO RUN, HD: a puff of smoke or dust (D-915): a ragged, turning cloud,
// lit a little from above, that thins out into wisps as it ages. The pixel
// modes keep their own puffs.
// Per puff: COLOR (alpha: how strong it is now) and INSTANCE_CUSTOM (x: its
// own look 0..1, y: its age 0..1).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float light = 1.0;        // the hour: 1 by day
varying vec2 look;                // its own look, its age
varying float near;
varying vec2 up;                  // the sky's direction, in the puff's own turn

void vertex() {
	look = INSTANCE_CUSTOM.xy;
	float turn = look.x * 6.2832 + (look.x - 0.5) * 1.6 * look.y;
	float c = cos(turn);
	float s = sin(turn);
	vec3 at = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec2 p = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xy * length(MODEL_MATRIX[0].xyz) * 1.3;   // (its edge is thin air)
	up = vec2(s, -c);
	near = smoothstep(1.5, 5.0, -at.z);   // none of it fills the screen as the camera goes through
	VERTEX = at + vec3(p, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	vec2 at = UV * 0.42 + vec2(look.x * 7.3, look.x * 3.7);
	float big = texture(noise, at + look.y * 0.05).r;
	float fine = texture(noise, at * 2.7 - look.y * 0.08).r;
	float cloud = 1.0 - length(d) + (big - 0.5) * 0.9 + (fine - 0.5) * 0.45;
	float thin = 0.12 + 0.3 * look.y;
	float body = smoothstep(thin, thin + 0.6, cloud) * (1.0 - smoothstep(0.75, 1.0, length(d)));
	float lit = 0.84 + 0.16 * clamp(dot(d, up) + (big - 0.5) * 1.5, -1.0, 1.0);
	ALBEDO = COLOR.rgb * lit * light;
	ALPHA = clamp(COLOR.a * body * near, 0.0, 1.0);
}
