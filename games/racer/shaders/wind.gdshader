// TURBO RUN wind streaks (D-916): thin lines of air standing in the world,
// along the road (the instance's Z axis, as long as the streak), which the
// car rushes past. Turned to face the camera, never thinner than a pixel.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

uniform float strength = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
varying float fade;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[2].xyz;
	vec3 world = centre + axis * VERTEX.y;
	vec3 to_cam = CAMERA_POSITION_WORLD - world;
	float dist = max(length(to_cam), 0.001);
	vec3 side = cross(normalize(axis), to_cam / dist);
	side = length(side) > 0.001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	float px = 2.0 * dist / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	world += side * VERTEX.x * max(0.03, px * 1.5);
	fade = smoothstep(1.0, 5.0, dist) * (1.0 - smoothstep(45.0, 80.0, dist));
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float along = sin(clamp(UV.y, 0.0, 1.0) * 3.14159);
	float across = clamp(1.0 - abs(UV.x - 0.5) * 2.0, 0.0, 1.0);
	ALBEDO = tint.rgb;
	ALPHA = clamp(strength * fade * along * smoothstep(0.0, 0.7, across), 0.0, 1.0);
}
