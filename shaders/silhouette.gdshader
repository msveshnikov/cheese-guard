shader_type spatial;
// Drawn only where the mouse is hidden behind something (the cheese, the slipper, the table edge),
// so mice gnawing at the far side of the cheese stay visible. The pass is pulled toward the camera
// by `pull` so the mouse's own parts (head in front of body) don't count as occluders.
render_mode unshaded, depth_test_inverted, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 color : source_color = vec4(0.3, 0.16, 0.08, 0.5);
uniform float pull = 0.45;

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz += normalize(-v.xyz) * pull;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
