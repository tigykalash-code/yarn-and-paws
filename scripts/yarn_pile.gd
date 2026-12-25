extends Area3D

const YARN_BALL_SCRIPT: Script = preload("res://scripts/yarn_ball.gd")
const YARN_APPEARANCE_SCRIPT: Script = preload("res://scripts/yarn_appearance.gd")
const MAX_ACTIVE_PHYSICS_BALLS: int = 36
const WAKE_RADIUS: float = 5.4
var wake_cooldown: float = 0.0

var shop_owner: Node
var ball_positions: Array[Vector3] = []
var ball_colors: Array[Color] = []
var collected_indices: Dictionary = {}
var active_physics_balls: Dictionary = {}
var yarn_multimesh: MultiMesh
var band_multimesh: MultiMesh
var ball_radius: float = 0.085


func configure(owner: Node, positions: Array[Vector3], colors: Array[Color], restore_indices: Array = [], restore_physics_balls: Array = []) -> void:
	shop_owner = owner
	ball_positions = positions
	ball_colors = colors
	collision_layer = 2
	collision_mask = 1
	monitoring = true
	monitorable = true
	var hit_shape := CollisionShape3D.new()
	hit_shape.name = "YarnPileInteractionShape"
	var hit_box := BoxShape3D.new()
	hit_box.size = Vector3(8.2, 7.8, 5.8)
	hit_shape.shape = hit_box
	hit_shape.position = Vector3(0.0, 3.55, -20.2)
	add_child(hit_shape)
	body_entered.connect(_on_body_entered)
	var yarn_mesh := SphereMesh.new()
	yarn_mesh.radius = ball_radius
	yarn_mesh.height = ball_radius * 2.0
	yarn_mesh.radial_segments = 14
	yarn_mesh.rings = 10
	var yarn_material: Material = YARN_APPEARANCE_SCRIPT.create_material(Color.WHITE, true)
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
	for raw_ball in restore_physics_balls:
		if raw_ball is Dictionary:
			var saved_index := int(raw_ball.get("index", -1))
			if saved_index >= 0 and saved_index < ball_positions.size() and not collected_indices.has(saved_index):
				_spawn_physics_ball(saved_index, Vector3.ZERO, raw_ball)


func _physics_process(delta: float) -> void:
	if shop_owner == null or not is_instance_valid(shop_owner):
		return
	var player_node := shop_owner.get("player") as Node3D
	if player_node == null or not is_instance_valid(player_node):
		return
	wake_cooldown = maxf(0.0, wake_cooldown - delta)
	var pile_center := to_global(Vector3(0.0, 2.7, -20.2))
	if player_node.global_position.distance_squared_to(pile_center) > 8.0 * 8.0:
		return
	if wake_cooldown <= 0.0 and active_physics_balls.size() < MAX_ACTIVE_PHYSICS_BALLS:
		_wake_nearby_balls(player_node.global_position)
		wake_cooldown = 0.55


func _make_multimesh(source_mesh: Mesh, material: Material) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = source_mesh
	multi.instance_count = ball_positions.size()
	# Headless smoke tests validate layout/counts and interaction state, not pixels.
	# Keep the full instance count but skip per-instance render data in CI only.
	if not OS.has_environment("YARN_AND_PAWS_SMOKE_TEST"):
		for index in range(ball_positions.size()):
			var color := ball_colors[index]
			var instance_basis := Basis.from_euler(_get_instance_rotation(index)).scaled(YARN_APPEARANCE_SCRIPT.get_shape_scale(index))
			multi.set_instance_transform(index, Transform3D(instance_basis, ball_positions[index]))
			multi.set_instance_color(index, color if source_mesh is SphereMesh else color.darkened(0.15))
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = multi
	visual.material_override = material
	add_child(visual)
	return multi


func _get_instance_rotation(index: int) -> Vector3:
	return Vector3(deg_to_rad(35.0 + float(index % 5) * 9.0), deg_to_rad(float(index % 13) * 27.0), deg_to_rad(float(index % 7) * 18.0))


func _show_instance(index: int) -> void:
	if index < 0 or index >= ball_positions.size():
		return
	var instance_basis := Basis.from_euler(_get_instance_rotation(index)).scaled(YARN_APPEARANCE_SCRIPT.get_shape_scale(index))
	var instance_transform := Transform3D(instance_basis, ball_positions[index])
	yarn_multimesh.set_instance_transform(index, instance_transform)
	band_multimesh.set_instance_transform(index, instance_transform)


func restore_state(restore_indices: Array, restore_physics_balls: Array) -> void:
	# Reuse existing render instances on load. Only restore entries that were hidden.
	var indices_to_show: Dictionary = {}
	for raw_index in collected_indices.keys():
		indices_to_show[int(raw_index)] = true
	for raw_index in active_physics_balls.keys():
		indices_to_show[int(raw_index)] = true
	for raw_index in indices_to_show.keys():
		_show_instance(int(raw_index))
	for raw_ball in active_physics_balls.values():
		var old_ball := raw_ball as RigidBody3D
		if old_ball != null and is_instance_valid(old_ball):
			old_ball.remove_from_group("yarn_physics_balls")
			old_ball.queue_free()
	active_physics_balls.clear()
	collected_indices.clear()
	for raw_index in restore_indices:
		var index := int(raw_index)
		if index >= 0 and index < ball_positions.size():
			collected_indices[index] = true
			_hide_instance(index)
	for raw_ball in restore_physics_balls:
		if raw_ball is Dictionary:
			var saved_index := int(raw_ball.get("index", -1))
			if saved_index >= 0 and saved_index < ball_positions.size() and not collected_indices.has(saved_index):
				_spawn_physics_ball(saved_index, Vector3.ZERO, raw_ball)


func _hide_instance(index: int) -> void:
	var hidden_transform := Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0.0, -100.0, 0.0))
	yarn_multimesh.set_instance_transform(index, hidden_transform)
	band_multimesh.set_instance_transform(index, hidden_transform)


func get_interaction_text() -> String:
	if get_remaining_count() <= 0:
		return "В этой части горы мотки закончились."
	if shop_owner != null and shop_owner.has_method("_get_inventory_total") and int(shop_owner.call("_get_inventory_total")) >= int(shop_owner.call("_get_inventory_capacity")):
		return "Инвентарь заполнен — освободи место."
	return "ПКМ — задеть мотки и поднять выкатившуюся пряжу"


func _on_body_entered(body: Node3D) -> void:
	if shop_owner == null or not is_instance_valid(shop_owner):
		return
	if body == shop_owner.get("player"):
		_wake_nearby_balls(body.global_position)


func _wake_nearby_balls(world_position: Vector3) -> void:
	var local_center := to_local(world_position)
	var spawned := 0
	while active_physics_balls.size() < MAX_ACTIVE_PHYSICS_BALLS and spawned < 14:
		var best_index := -1
		var best_distance := WAKE_RADIUS * WAKE_RADIUS
		for index in range(ball_positions.size()):
			if collected_indices.has(index) or active_physics_balls.has(index):
				continue
			var distance := ball_positions[index].distance_squared_to(local_center)
			if distance < best_distance:
				best_distance = distance
				best_index = index
		if best_index < 0:
			break
		var away := (to_global(ball_positions[best_index]) - world_position).normalized()
		_spawn_physics_ball(best_index, away * 0.20 + Vector3.UP * 0.30)
		spawned += 1


func interact_at(ray_origin: Vector3, ray_direction: Vector3) -> String:
	var direction := ray_direction.normalized()
	# First check already moving balls; the Area3D may be hit before their colliders.
	for raw_index in active_physics_balls.keys():
		var index := int(raw_index)
		var ball := active_physics_balls[raw_index] as RigidBody3D
		if ball == null or not is_instance_valid(ball):
			continue
		var offset := ball.global_position - ray_origin
		var along_ray := offset.dot(direction)
		if along_ray < 0.0 or along_ray > 5.0:
			continue
		var closest_point := ray_origin + direction * along_ray
		if ball.global_position.distance_squared_to(closest_point) <= 0.09:
			return str(ball.call("interact"))

	var local_origin := to_local(ray_origin)
	var local_direction := (global_transform.basis.inverse() * direction).normalized()
	var best_index := -1
	var best_distance_squared := 0.30
	for index in range(ball_positions.size()):
		if collected_indices.has(index) or active_physics_balls.has(index):
			continue
		var offset := ball_positions[index] - local_origin
		var along_ray := offset.dot(local_direction)
		if along_ray < 0.0 or along_ray > 5.0:
			continue
		var closest_point := local_origin + local_direction * along_ray
		var distance_squared := ball_positions[index].distance_squared_to(closest_point)
		if distance_squared < best_distance_squared:
			best_distance_squared = distance_squared
			best_index = index
	if best_index < 0:
		_wake_nearby_balls(ray_origin)
		return "Задень мотки прицелом чуть ближе — гора начнёт осыпаться."
	if not _spawn_physics_ball(best_index, direction * 0.18 + Vector3.UP * 0.28):
		return "Рядом уже много движущихся мотков. Подбери несколько и продолжай."
	return "Ты задел гору! Моток выкатился — наведи на него прицел и нажми ПКМ ещё раз."


func _spawn_physics_ball(index: int, impulse: Vector3 = Vector3.ZERO, saved_state: Dictionary = {}) -> bool:
	if index < 0 or index >= ball_positions.size() or collected_indices.has(index) or active_physics_balls.has(index):
		return false
	if active_physics_balls.size() >= MAX_ACTIVE_PHYSICS_BALLS:
		return false
	var ball := RigidBody3D.new()
	ball.name = "YarnPhysics_%04d" % index
	ball.set_script(YARN_BALL_SCRIPT)
	ball.set("yarn_color", ball_colors[index])
	ball.set("shop_owner", shop_owner)
	ball.set("pile_owner", self)
	ball.set("pile_index", index)
	ball.mass = 0.045
	ball.linear_damp = 1.35
	ball.angular_damp = 1.7
	ball.collision_layer = 1
	ball.collision_mask = 1
	var physics_material := PhysicsMaterial.new()
	physics_material.friction = 0.86
	physics_material.bounce = 0.06
	ball.physics_material_override = physics_material
	var collision := CollisionShape3D.new()
	var shape_scale: Vector3 = YARN_APPEARANCE_SCRIPT.get_shape_scale(index)
	var sphere_shape := SphereShape3D.new()
	sphere_shape.radius = ball_radius * maxf(shape_scale.x, maxf(shape_scale.y, shape_scale.z))
	collision.shape = sphere_shape
	ball.add_child(collision)
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = ball_radius
	sphere_mesh.height = ball_radius * 2.0
	sphere_mesh.radial_segments = 14
	sphere_mesh.rings = 10
	var visual := MeshInstance3D.new()
	visual.name = "YarnSurface"
	visual.mesh = sphere_mesh
	visual.scale = shape_scale
	var yarn_material: Material = YARN_APPEARANCE_SCRIPT.create_material(ball_colors[index])
	visual.material_override = yarn_material
	ball.add_child(visual)
	var band := MeshInstance3D.new()
	var band_mesh := TorusMesh.new()
	band_mesh.inner_radius = 0.064
	band_mesh.outer_radius = 0.076
	band_mesh.ring_segments = 8
	band_mesh.rings = 6
	band.mesh = band_mesh
	band.scale = shape_scale
	band.rotation = Vector3(deg_to_rad(35.0 + float(index % 5) * 9.0), deg_to_rad(float(index % 13) * 27.0), deg_to_rad(float(index % 7) * 18.0))
	var band_material := StandardMaterial3D.new()
	band_material.albedo_color = ball_colors[index].darkened(0.15)
	band_material.roughness = 1.0
	band.material_override = band_material
	ball.add_child(band)
	ball.add_to_group("yarn_physics_balls")
	shop_owner.add_child(ball)
	var default_position := to_global(ball_positions[index]) + Vector3(0.0, 0.015, 0.0)
	ball.global_position = _array_to_vector3(saved_state.get("position", []), default_position)
	ball.global_rotation = _array_to_vector3(saved_state.get("rotation", []), Vector3.ZERO)
	ball.linear_velocity = _array_to_vector3(saved_state.get("linear_velocity", []), Vector3.ZERO)
	ball.angular_velocity = _array_to_vector3(saved_state.get("angular_velocity", []), Vector3.ZERO)
	active_physics_balls[index] = ball
	_hide_instance(index)
	if impulse.length_squared() > 0.0 and not saved_state.has("position"):
		ball.apply_central_impulse(impulse)
	return true


func _array_to_vector3(value: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if not (value is Array) or value.size() < 3:
		return fallback
	return Vector3(float(value[0]), float(value[1]), float(value[2]))


func collect_physics_ball(index: int, ball: RigidBody3D) -> String:
	if index < 0 or index >= ball_positions.size() or collected_indices.has(index):
		return "Этот моток уже подобран."
	if shop_owner == null or not is_instance_valid(shop_owner):
		return "Сейчас нельзя подобрать пряжу."
	if not bool(shop_owner.call("_can_collect_yarn")):
		return "Инвентарь заполнен. Освободи место или улучши рюкзак."
	collected_indices[index] = true
	active_physics_balls.erase(index)
	_hide_instance(index)
	if ball != null and is_instance_valid(ball):
		ball.remove_from_group("yarn_physics_balls")
		ball.queue_free()
	shop_owner.call("_on_yarn_collected", ball_colors[index])
	shop_owner.call_deferred("_save_game")
	return "Моток пряжи добавлен в инвентарь!"


func collect_yarn_index(index: int) -> String:
	if index < 0 or index >= ball_positions.size() or collected_indices.has(index):
		return "Этот моток уже подобран."
	if shop_owner == null or not is_instance_valid(shop_owner):
		return "Сейчас нельзя подобрать пряжу."
	if not bool(shop_owner.call("_can_collect_yarn")):
		return "Инвентарь заполнен. Улучши рюкзак или используй пряжу."
	collected_indices[index] = true
	if active_physics_balls.has(index):
		var moving_ball := active_physics_balls[index] as RigidBody3D
		if moving_ball != null and is_instance_valid(moving_ball):
			moving_ball.remove_from_group("yarn_physics_balls")
			moving_ball.queue_free()
		active_physics_balls.erase(index)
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
	var saved_active_balls: Array[Dictionary] = []
	for raw_index in active_physics_balls.keys():
		var ball := active_physics_balls[raw_index] as RigidBody3D
		if ball == null or not is_instance_valid(ball):
			continue
		saved_active_balls.append({
			"index": int(raw_index),
			"position": [ball.global_position.x, ball.global_position.y, ball.global_position.z],
			"rotation": [ball.global_rotation.x, ball.global_rotation.y, ball.global_rotation.z],
			"linear_velocity": [ball.linear_velocity.x, ball.linear_velocity.y, ball.linear_velocity.z],
			"angular_velocity": [ball.angular_velocity.x, ball.angular_velocity.y, ball.angular_velocity.z]
		})
	return {"format": "multimesh_yarn_v2", "collected_indices": saved_indices, "active_balls": saved_active_balls}
