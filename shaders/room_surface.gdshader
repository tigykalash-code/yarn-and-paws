shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.7, 0.6, 0.5, 1.0);
uniform int surface_style = 0;
uniform float detail_scale = 1.0;
uniform float detail_strength = 0.16;

varying vec3 room_world_position;
varying vec3 room_world_normal;

float hash21(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise21(vec2 point) {
	vec2 cell = floor(point);
	vec2 local = fract(point);
	vec2 blend = local * local * (3.0 - 2.0 * local);
	float a = hash21(cell);
	float b = hash21(cell + vec2(1.0, 0.0));
	float c = hash21(cell + vec2(0.0, 1.0));
	float d = hash21(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, blend.x), mix(c, d, blend.x), blend.y);
}

float plaster_pattern(vec2 point) {
	float soft_variation = noise21(point * 1.7);
	float fine_grain = noise21(point * 13.0);
	return 0.5 + (soft_variation - 0.5) * 0.22 + (fine_grain - 0.5) * 0.18;
}

float wood_pattern(vec2 point) {
	float warp = noise21(point * vec2(0.55, 4.2)) * 2.6;
	float fibers = 0.5 + 0.5 * sin(point.x * 8.0 + warp);
	float knots = noise21(point * 2.4);
	return 0.38 + fibers * 0.34 + knots * 0.28;
}

float concrete_pattern(vec2 point) {
	float broad = noise21(point * 3.1);
	float chips = noise21(point * 24.0);
	return 0.5 + (broad - 0.5) * 0.30 + (chips - 0.5) * 0.14;
}

float grass_pattern(vec2 point) {
	float patches = noise21(point * 1.35);
	float blades = noise21(point * 18.0);
	float speckles = noise21(point * 42.0);
	return 0.48 + (patches - 0.5) * 0.46 + (blades - 0.5) * 0.18 + (speckles - 0.5) * 0.10;
}

float stone_pattern(vec2 point) {
	vec2 tiles = point * 0.78;
	vec2 tile_edge = abs(fract(tiles) - vec2(0.5));
	float seam = 1.0 - smoothstep(0.465, 0.495, max(tile_edge.x, tile_edge.y));
	float stone = noise21(point * 5.0) * 0.16 + noise21(point * 27.0) * 0.08;
	return 0.38 + seam * 0.18 + stone;
}

void vertex() {
	room_world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	room_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 blend_weights = pow(abs(normalize(room_world_normal)), vec3(4.0));
	blend_weights /= max(blend_weights.x + blend_weights.y + blend_weights.z, 0.0001);
	vec3 point = room_world_position * detail_scale;
	float pattern_x = plaster_pattern(point.yz);
	float pattern_y = plaster_pattern(point.xz);
	float pattern_z = plaster_pattern(point.xy);

	if (surface_style == 1) {
		pattern_x = wood_pattern(point.yz);
		pattern_y = wood_pattern(point.xz);
		pattern_z = wood_pattern(point.xy);
	} else if (surface_style == 2) {
		pattern_x = concrete_pattern(point.yz);
		pattern_y = concrete_pattern(point.xz);
		pattern_z = concrete_pattern(point.xy);
	} else if (surface_style == 3) {
		pattern_x = grass_pattern(point.yz);
		pattern_y = grass_pattern(point.xz);
		pattern_z = grass_pattern(point.xy);
	} else if (surface_style == 4) {
		pattern_x = stone_pattern(point.yz);
		pattern_y = stone_pattern(point.xz);
		pattern_z = stone_pattern(point.xy);
	}

	float pattern = pattern_x * blend_weights.x + pattern_y * blend_weights.y + pattern_z * blend_weights.z;
	float variation = (pattern - 0.5) * detail_strength;
	ALBEDO = max(base_color.rgb * (1.0 + variation), vec3(0.0));
	ROUGHNESS = 0.94;
}
