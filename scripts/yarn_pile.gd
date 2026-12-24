extends Area3D

var shop_owner: Node
var ball_positions: Array[Vector3] = []
var ball_colors: Array[Color] = []
var collected_indices: Dictionary = {}
var yarn_multimesh: MultiMesh
var band_multimesh: MultiMesh
var ball_radius: float = 0.085


func configure(owner: Node, positions: Array[Vector3], colors: Array[Color], restore_indices: Array = []) -> void:
	shop_owner = owner
	ball_positions = positions
	ball_colors = colors
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	monitorable = true
	var hit_shape := CollisionShape3D.new()
	hit_shape.name = "YarnPileInteractionShape"
	var hit_box := BoxShape3D.new()
	hit_box.size = Vector3(8.2, 7.8, 5.8)
	hit_shape.shape = hit_box
	hit_shape.position = Vector3(0.0, 3.55, -20.2)
	add_child(hit_shape)
	var yarn_mesh := SphereMesh.new()
	yarn_mesh.radius = ball_radius
	yarn_mesh.height = ball_radius * 2.0
	yarn_mesh.radial_segments = 10
	yarn_mesh.rings = 7
	var yarn_material := StandardMaterial3D.new()
	yarn_material.albedo_color = Color.WHITE
	yarn_material.vertex_color_use_as_albedo = true
	yarn_material.roughness = 0.98
	yarn_multimesh = _make_multimesh(yarn_mesh, yarn_material)
	var band_mesh := TorusMesh.new()
	band_mesh.inner_radius = 0.064
	band_mesh.outer_radius = 0.076
	band_mesh.ring_segments = 8
	band_mesh.rings = 6
	var band_material := StandardMaterial3D.new()
	band_material.albedo_color = Color.WHITE
	band_material.vertex_color_use_as_albedo = true
	band_material.roughness = 1.0
	band_multimesh = _make_multimesh(band_mesh, band_material)
	for raw_index in restore_indices:
		var index := int(raw_index)
		if index >= 0 and index < ball_positions.size():
			collected_indices[index] = true
			_hide_instance(index)


func _make_multimesh(source_mesh: Mesh, material: Material) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = source_mesh
	multi.instance_count = ball_positions.size()
	for index in range(ball_positions.size()):
		var color := ball_colors[index]
		var rotation := Vector3(deg_to_rad(35.0 + float(index % 5) * 9.0), deg_to_rad(float(index % 13) * 27.0), deg_to_rad(float(index % 7) * 18.0))
		multi.set_instance_transform(index, Transform3D(Basis.from_euler(rotation), ball_positions[index]))
		multi.set_instance_color(index, color if source_mesh is SphereMesh else color.darkened(0.15))
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = multi
	visual.material_override = material
	add_child(visual)
	return multi


func _hide_instance(index: int) -> void:
	var hidden_transform := Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0.0, -100.0, 0.0))
	yarn_multimesh.set_instance_transform(index, hidden_transform)
	band_multimesh.set_instance_transform(index, hidden_transform)


func get_interaction_text() -> String:
	if get_remaining_count() <= 0:
		return "В этой части горы мотки закончились."
	if shop_owner != null and shop_owner.has_method("_get_inventory_total") and int(shop_owner.call("_get_inventory_total")) >= int(shop_owner.call("_get_inventory_capacity")):
		return "Инвентарь заполнен — освободи место."
	return "ПКМ — взять моток пряжи"


func interact_at(ray_origin: Vector3, ray_direction: Vector3) -> String:
	var direction := ray_direction.normalized()
	var best_index := -1
	var best_distance_squared := 0.055
	for index in range(ball_positions.size()):
		if collected_indices.has(index):
			continue
		var offset := ball_positions[index] - ray_origin
		var along_ray := offset.dot(direction)
		if along_ray < 0.0 or along_ray > 3.0:
			continue
		var closest_point := ray_origin + direction * along_ray
		var distance_squared := ball_positions[index].distance_squared_to(closest_point)
		if distance_squared < best_distance_squared:
			best_distance_squared = distance_squared
			best_index = index
	if best_index < 0:
		return "Наведи прицел на отдельный видимый моток пряжи."
	return collect_yarn_index(best_index)


func collect_yarn_index(index: int) -> String:
	if index < 0 or index >= ball_positions.size() or collected_indices.has(index):
		return "Этот моток уже подобран."
	if shop_owner == null or not is_instance_valid(shop_owner):
		return "Сейчас нельзя подобрать пряжу."
	if not bool(shop_owner.call("_can_collect_yarn")):
		return "Инвентарь заполнен. Улучши рюкзак или используй пряжу."
	collected_indices[index] = true
	_hide_instance(index)
	shop_owner.call("_on_yarn_collected", ball_colors[index])
	shop_owner.call_deferred("_save_game")
	return "Моток пряжи добавлен в инвентарь!"


func is_collected(index: int) -> bool:
	return collected_indices.has(index)


func get_remaining_count() -> int:
	return ball_positions.size() - collected_indices.size()


func get_save_record() -> Dictionary:
	var saved_indices: Array[int] = []
	for index in collected_indices:
		saved_indices.append(int(index))
	return {"format": "multimesh_yarn_v1", "collected_indices": saved_indices}
