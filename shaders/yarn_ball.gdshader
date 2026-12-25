shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 yarn_tint : source_color = vec4(1.0);
uniform bool use_instance_color = false;

const float TAU = 6.28318530718;

void fragment() {
	vec2 uv = UV;

	// Two crossing, slightly wandering strands create the look of hand-wound wool.
	float strand_a = sin((uv.x * 42.0 + sin(uv.y * TAU * 5.0) * 0.12) * TAU);
	float strand_b = sin((uv.y * 38.0 - sin(uv.x * TAU * 6.0) * 0.14) * TAU);
	float ridge_a = 1.0 - smoothstep(0.18, 0.72, abs(strand_a));
	float ridge_b = 1.0 - smoothstep(0.18, 0.72, abs(strand_b));
	float crossing = ridge_a * ridge_b;

	// Fine irregular fibers keep the surface from looking like plastic or rubber.
	float fuzz = sin(uv.x * TAU * 187.0 + sin(uv.y * TAU * 131.0) * 1.8);
	float fiber_value = clamp(
		0.82 + 0.12 * max(ridge_a, ridge_b) + 0.045 * crossing + 0.012 * fuzz,
		0.72,
		1.0
	);

	vec3 base_color = yarn_tint.rgb;
	if (use_instance_color) {
		base_color *= COLOR.rgb;
	}

	ALBEDO = base_color * fiber_value;
	ROUGHNESS = 0.98;
	METALLIC = 0.0;
	SPECULAR = 0.12;

	vec3 fiber_normal = normalize(vec3((ridge_a - 0.5) * 0.20, (ridge_b - 0.5) * 0.20, 1.0));
	NORMAL_MAP = fiber_normal * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.22;
}
