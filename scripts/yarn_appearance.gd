extends RefCounted

const YARN_SHADER: Shader = preload("res://shaders/yarn_ball.gdshader")


static func create_material(base_color: Color = Color.WHITE, use_instance_color: bool = false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = YARN_SHADER
	material.set_shader_parameter("yarn_tint", base_color)
	material.set_shader_parameter("use_instance_color", use_instance_color)
	return material


static func get_shape_scale(index: int) -> Vector3:
	var shape_index := absi(index) % 8
	var size_factor := 0.90 + float(absi(index * 37 + 11) % 18) * 0.012
	var profile := Vector3.ONE
	match shape_index:
		1:
			profile = Vector3(1.14, 0.91, 0.97)
		2:
			profile = Vector3(0.91, 1.13, 0.96)
		3:
			profile = Vector3(1.04, 0.88, 1.14)
		4:
			profile = Vector3(0.94, 1.07, 1.12)
		5:
			profile = Vector3(1.12, 1.04, 0.88)
		6:
			profile = Vector3(0.87, 1.08, 1.01)
		7:
			profile = Vector3(1.07, 0.93, 1.09)
	return profile * size_factor
