shader_type spatial;
// Maasdam cheese with bites: every bite is a sphere (xyz in the mesh's local space, w = radius)
// whose inside is discarded with a jagged "teeth" edge. Back faces seen through a bite are drawn as
// the inner paste, so the cut looks solid; hole cavities inside the mesh show up when bitten open.
render_mode cull_disabled, depth_draw_opaque;

uniform vec3 base_color : source_color = vec3(1.0, 0.86, 0.45);
uniform vec3 inner_color : source_color = vec3(0.98, 0.8, 0.38);
uniform float rind = 0.0;
uniform float gloss = 0.5;
uniform int bite_count = 0;
uniform vec4 bites[96];

varying vec3 lpos;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i + vec3(0, 0, 0)), hash(i + vec3(1, 0, 0)), f.x),
				   mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			   mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
				   mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	float edge = 10.0;
	for (int i = 0; i < bite_count; i++) {
		vec4 b = bites[i];
		vec3 d = lpos - b.xyz;
		float dist = length(d);
		float ang = atan(d.z, d.x);
		float r = b.w * (1.0 + 0.085 * sin(ang * 13.0 + d.y * 30.0 + b.w * 90.0)
						 + 0.05 * sin(d.y * 70.0 + ang * 5.0));
		if (dist < r) {
			discard;
		}
		edge = min(edge, dist - r);
	}
	float n = noise(lpos * 38.0) * 0.6 + noise(lpos * 9.0) * 0.4;
	vec3 col = base_color;
	if (rind > 0.5) {
		col *= 0.9 + 0.14 * n;
	} else {
		col *= 0.95 + 0.08 * n;
	}
	float rough = mix(0.62, 0.38, gloss);
	if (!FRONT_FACING) {
		col = inner_color * (0.93 + 0.08 * n);
		rough = 0.75;
		EMISSION = inner_color * 0.18;
	}
	// freshly bitten edge: a little darker and moister
	float e = smoothstep(0.0, 0.035, edge);
	col *= mix(0.8, 1.0, e);
	ALBEDO = col;
	EMISSION += col * 0.07;   // a hint of light passing through the paste
	RIM = 0.35;
	RIM_TINT = 0.6;
	ROUGHNESS = rough;
	SPECULAR = rind > 0.5 ? 0.55 : 0.4;
}
