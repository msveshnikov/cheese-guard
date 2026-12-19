shader_type canvas_item;
// Soft warm vignette: draws the eye to the table.
uniform float strength = 0.42;
uniform vec3 tint : source_color = vec3(0.25, 0.1, 0.03);

void fragment() {
	vec2 uv = SCREEN_UV - 0.5;
	float d = length(uv * vec2(1.0, 1.15));
	float v = smoothstep(0.42, 0.85, d) * strength;
	COLOR = vec4(tint, v);
}
