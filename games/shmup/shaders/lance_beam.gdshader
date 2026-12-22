// Redline Zero: the lance's beam, its bomb (D-908, D-910). See beam.gdshaderinc.
// Depth tested: each point is moved along its line of sight (so it stays
// where it is on the screen), lower round the jet, which is seen over it,
// and higher ahead, over whatever it burns.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// The quad's UV, kept as it is on the screen: moving the points would bend
// it (it is interpolated in perspective; UV * w over w undoes that).
varying vec3 flat_uv;
#define LANCE_BEAM
#include "beam.gdshaderinc"

void vertex() {
	float ahead = UV.y * size.y - start;
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(v * mix(1.04, 0.88, smoothstep(1.0, 2.4, ahead)), 1.0);
	flat_uv = vec3(UV * POSITION.w, POSITION.w);
}
