shader_type spatial;
render_mode diffuse_toon, specular_toon;

uniform vec4 yarn_tint : source_color = vec4(1.0);
uniform bool use_instance_color = false;

varying float yarn_instance_visibility;

void vertex() {
	yarn_instance_visibility = INSTANCE_CUSTOM.r;
}

void fragment() {
	if (use_instance_color && yarn_instance_visibility < 0.5) {
		discard;
	}
	vec2 uv = UV;

	// Three softly wavering wraps create a hand-wound cartoon yarn-ball pattern.
	float wrap_a = uv.x * 7.6
		+ 0.22 * sin(uv.y * TAU * 2.0)
		+ 0.07 * sin(uv.y * TAU * 5.0);
	float wrap_b = uv.x * 3.8 - uv.y * 7.4
		+ 0.19 * sin(uv.x * TAU * 2.0);
	float wrap_c = uv.x * 9.2 + uv.y * 3.3
		+ 0.11 * sin(uv.y * TAU * 3.0);

	float thread_a = abs(sin(wrap_a * TAU));
	float thread_b = abs(sin(wrap_b * TAU));
	float thread_c = abs(sin(wrap_c * TAU));

	// Bright rounded thread ridges sit beside darker grooves, like painted wool strands.
	float ridge_a = 1.0 - smoothstep(0.12, 0.42, thread_a);
	float ridge_b = 1.0 - smoothstep(0.12, 0.42, thread_b);
	float ridge_c = 1.0 - smoothstep(0.12, 0.42, thread_c);
	float groove_a = smoothstep(0.44, 0.58, thread_a) * (1.0 - smoothstep(0.62, 0.78, thread_a));
	float groove_b = smoothstep(0.44, 0.58, thread_b) * (1.0 - smoothstep(0.62, 0.78, thread_b));
	float groove_c = smoothstep(0.44, 0.58, thread_c) * (1.0 - smoothstep(0.62, 0.78, thread_c));

	float raised_thread = max(ridge_a, max(ridge_b, ridge_c));
	float thread_groove = max(groove_a, max(groove_b, groove_c));
	float crossed_wrap = max(ridge_a * ridge_b, max(ridge_a * ridge_c, ridge_b * ridge_c));

	// A fine secondary fiber adds a soft illustrated texture without a noise texture.
	float fiber_line = abs(sin((uv.x * 29.0 + uv.y * 13.0
		+ sin(uv.y * TAU * 2.0) * 0.8) * TAU));
	float fiber_glint = 1.0 - smoothstep(0.05, 0.24, fiber_line);

	vec3 base_color = yarn_tint.rgb;
	if (use_instance_color) {
		base_color *= COLOR.rgb;
	}

	float yarn_shading = 0.66
		+ 0.39 * raised_thread
		+ 0.065 * crossed_wrap
		+ 0.035 * fiber_glint
		- 0.24 * thread_groove;

	ALBEDO = base_color * clamp(yarn_shading, 0.48, 1.12);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.10;
}
