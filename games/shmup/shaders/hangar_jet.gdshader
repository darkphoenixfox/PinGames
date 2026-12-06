// Redline Zero jet select (D-780): a jet's picture on the deck. `shade` 1:
// the jet not chosen, its colour drained and a little darker.
shader_type canvas_item;

uniform float shade = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float grey = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(c.rgb, vec3(grey), 0.9 * shade) * (1.0 - 0.3 * shade);
	COLOR = c;
}
