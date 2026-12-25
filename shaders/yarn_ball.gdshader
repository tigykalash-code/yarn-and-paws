shader_type spatial;
render_mode diffuse_toon, specular_toon;

uniform vec4 yarn_tint : source_color = vec4(1.0);
uniform bool use_instance_color = false;

void fragment() {
	vec2 uv = UV;

	// Broad crossed strands read clearly at a distance and need only a few shader operations.
	float strand_a = sin((uv.x * 8.0 + uv.y * 2.1) * TAU);
	float strand_b = sin((uv.x * 2.0 - uv.y * 7.0 + 0.16) * TAU);
	float groove_a = 1.0 - smoothstep(0.10, 0.42, abs(strand_a));
	float groove_b = 1.0 - smoothstep(0.10, 0.42, abs(strand_b));
	float ridge_a = smoothstep(0.18, 0.86, abs(strand_a));
	float ridge_b = smoothstep(0.18, 0.86, abs(strand_b));

	float thread_shading = 0.82
		+ 0.13 * max(ridge_a, ridge_b)
		+ 0.035 * min(ridge_a, ridge_b)
		- 0.13 * max(groove_a, groove_b);

	vec3 base_color = yarn_tint.rgb;
	if (use_instance_color) {
		base_color *= COLOR.rgb;
	}

	ALBEDO = base_color * thread_shading;
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
	SPECULAR = 0.18;
}
