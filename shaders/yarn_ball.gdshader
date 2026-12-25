shader_type spatial;
render_mode diffuse_toon, specular_toon;

uniform vec4 yarn_tint : source_color = vec4(1.0);
uniform bool use_instance_color = false;

void fragment() {
	vec2 uv = UV;

	// Wide crossed strands stay readable on low-poly balls, even at a distance.
	float strand_a = abs(sin((uv.x * 7.0 + uv.y * 2.2) * TAU));
	float strand_b = abs(sin((uv.x * 2.1 - uv.y * 6.5 + 0.14) * TAU));
	float ridge_a = smoothstep(0.62, 0.96, strand_a);
	float ridge_b = smoothstep(0.62, 0.96, strand_b);
	float groove_a = 1.0 - smoothstep(0.04, 0.34, strand_a);
	float groove_b = 1.0 - smoothstep(0.04, 0.34, strand_b);
	float raised_thread = max(ridge_a, ridge_b);
	float thread_gap = max(groove_a, groove_b);
	float crossed_stitch = ridge_a * ridge_b;

	vec3 base_color = yarn_tint.rgb;
	if (use_instance_color) {
		base_color *= COLOR.rgb;
	}

	// Soft painted bands plus dark, narrow grooves create a rounded cartoon-yarn look.
	float thread_value = 0.78
		+ 0.23 * raised_thread
		+ 0.035 * crossed_stitch
		- 0.17 * thread_gap;
	ALBEDO = base_color * thread_value;
	ROUGHNESS = 0.96;
	METALLIC = 0.0;
	SPECULAR = 0.12;
}
