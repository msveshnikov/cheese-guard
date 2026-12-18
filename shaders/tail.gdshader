shader_type spatial;
// Mouse tail: vertex colours, a travelling wave that grows toward the tip.
// Phase comes from the node's world position, so every mouse wiggles differently.
render_mode cull_back;

void vertex() {
	float t = clamp(VERTEX.z / 0.55, 0.0, 1.0);
	float ph = dot(NODE_POSITION_WORLD, vec3(3.1, 0.0, 2.7));
	VERTEX.x += sin(TIME * 9.0 - t * 5.0 + ph) * 0.09 * t * t;
	VERTEX.y += sin(TIME * 6.0 - t * 3.0 + ph * 1.3) * 0.025 * t;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.6;
}
