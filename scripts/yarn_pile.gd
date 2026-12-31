extends Area3D

const YARN_APPEARANCE_SCRIPT: Script = preload("res://scripts/yarn_appearance.gd")
const BALL_RADIUS: float = 0.37
const COMPACTION_NEIGHBOR_DISTANCE: float = 0.90
const MAX_COMPACTION_STEPS: int = 14

var shop_owner: Node
var ball_radius: float = BALL_RADIUS
# Fixed positions are the invisible slots occupied by the visible balls.
var ball_positions: Array[Vector3] = []
# Color and identity belong to the ball, not its current slot.
var ball_colors: Array[Color] = []
var collected_indices: Dictionary = {}
var slot_occupants: Array[int] = []
var current_ball_positions: Array[Vector3] = []
var target_ball_positions: Array[Vector3] = []
var active_shifts: Dictionary = {}
var yarn_multimesh: MultiMesh
var walkable_body: StaticBody3D
var ball_collision_shapes: Array[CollisionShape3D] = []


func configure(owner: Node, positions: Array[Vector3], colors: Array[Color], restore_indices: Array = [], _legacy_physics_balls: Array = [], restore_slots: Array = []) -> void:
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
	hit_box.size = Vector3(15.8, 8.4, 12.2)
	hit_shape.shape = hit_box
	hit_shape.position = Vector3(0.0, 3.0, -20.2)
	add_child(hit_shape)

	var yarn_mesh := SphereMesh.new()
	yarn_mesh.radius = BALL_RADIUS
	yarn_mesh.height = BALL_RADIUS * 2.0
	yarn_mesh.radial_segments = 20
	yarn_mesh.rings = 14
	var yarn_material: Material = YARN_APPEARANCE_SCRIPT.create_material(Color.WHITE, true)
	yarn_multimesh = _make_multimesh(yarn_mesh, yarn_material)
	_apply_restore_state(restore_indices, restore_slots)
	_create_walkable_surface()


func _make_multimesh(source_mesh: Mesh, material: Material) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.use_custom_data = true
	multi.mesh = source_mesh
	multi.instance_count = ball_positions.size()
	# Every ball deliberately shares the same sphere size and orientation.
	for index in range(ball_positions.size()):
		multi.set_instance_transform(index, Transform3D(Basis.IDENTITY, ball_positions[index]))
		multi.set_instance_color(index, ball_colors[index])
		multi.set_instance_custom_data(index, Color(1.0, 0.0, 0.0, 1.0))
	var visual := MultiMeshInstance3D.new()
	visual.name = "YarnPileVisual"
	visual.multimesh = multi
	visual.material_override = material
	add_child(visual)
	return multi


func _apply_restore_state(restore_indices: Array, restore_slots: Array) -> void:
	collected_indices.clear()
	for raw_index in restore_indices:
		var index := int(raw_index)
		if index >= 0 and index < ball_positions.size():
			collected_indices[index] = true

	_pack_remaining_balls()
	if not restore_slots.is_empty() and restore_slots.size() <= ball_positions.size():
		var restored_slots: Array[int] = []
		var seen_ids: Dictionary = {}
		var valid_slots := true
		for raw_ball_id in restore_slots:
			var ball_id := int(raw_ball_id)
			if ball_id >= 0:
				if ball_id >= ball_positions.size() or collected_indices.has(ball_id) or seen_ids.has(ball_id):
					valid_slots = false
				else:
					seen_ids[ball_id] = true
			restored_slots.append(ball_id)
		# Old saves stop at ID 618. Append newly added balls after their saved slots.
		for ball_id in range(restore_slots.size(), ball_positions.size()):
			if collected_indices.has(ball_id):
				restored_slots.append(-1)
			else:
				restored_slots.append(ball_id)
				seen_ids[ball_id] = true
		if valid_slots and restored_slots.size() == ball_positions.size() and seen_ids.size() == get_remaining_count():
			slot_occupants = restored_slots

	current_ball_positions.resize(ball_positions.size())
	target_ball_positions.resize(ball_positions.size())
	active_shifts.clear()
	for ball_id in range(ball_positions.size()):
		current_ball_positions[ball_id] = ball_positions[ball_id]
		target_ball_positions[ball_id] = ball_positions[ball_id]
	for slot_index in range(slot_occupants.size()):
		var ball_id := slot_occupants[slot_index]
		if ball_id >= 0:
			current_ball_positions[ball_id] = ball_positions[slot_index]
			target_ball_positions[ball_id] = ball_positions[slot_index]
	for ball_id in range(ball_positions.size()):
		if collected_indices.has(ball_id):
			_hide_instance(ball_id)
		else:
			_set_instance_position(ball_id, current_ball_positions[ball_id])


func _pack_remaining_balls() -> void:
	var remaining_ids: Array[int] = []
	for ball_id in range(ball_positions.size()):
		if not collected_indices.has(ball_id):
			remaining_ids.append(ball_id)
	slot_occupants.resize(ball_positions.size())
	for slot_index in range(ball_positions.size()):
		slot_occupants[slot_index] = remaining_ids[slot_index] if slot_index < remaining_ids.size() else -1


func _create_walkable_surface() -> void:
	walkable_body = StaticBody3D.new()
	walkable_body.name = "YarnPileBallCollisions"
	# Each visible yarn ball gets its own real spherical collision on the player layer.
	# Empty slots have no collider, so the player can step down through a cleared area.
	walkable_body.collision_layer = 4
	walkable_body.collision_mask = 0
	add_child(walkable_body)

	ball_collision_shapes.resize(ball_positions.size())
	for ball_id in range(ball_positions.size()):
		var collision := CollisionShape3D.new()
		collision.name = "YarnBallCollision_%04d" % ball_id
		var sphere := SphereShape3D.new()
		sphere.radius = BALL_RADIUS
		collision.shape = sphere
		collision.position = current_ball_positions[ball_id]
		collision.disabled = collected_indices.has(ball_id)
		walkable_body.add_child(collision)
		ball_collision_shapes[ball_id] = collision


func _process(delta: float) -> void:
	if active_shifts.is_empty():
		return
	var blend := 1.0 - exp(-delta * 8.0)
	for raw_ball_id in active_shifts.keys():
		var ball_id := int(raw_ball_id)
		# A ball can be collected while it is sliding into a vacancy.
		# Its old animation must never make the collected instance visible again.
		if collected_indices.has(ball_id):
			active_shifts.erase(ball_id)
			_hide_instance(ball_id)
			continue
		var next_position := current_ball_positions[ball_id].lerp(target_ball_positions[ball_id], blend)
		if next_position.distance_squared_to(target_ball_positions[ball_id]) < 0.0009:
			next_position = target_ball_positions[ball_id]
			active_shifts.erase(ball_id)
		current_ball_positions[ball_id] = next_position
		_set_instance_position(ball_id, next_position)


func _set_instance_position(ball_id: int, position: Vector3) -> void:
	if yarn_multimesh == null or ball_id < 0 or ball_id >= ball_positions.size():
		return
	# Keep collected instances hidden even if a stale animation tries to update them.
	if collected_indices.has(ball_id):
		_hide_instance(ball_id)
		return
	yarn_multimesh.set_instance_transform(ball_id, Transform3D(Basis.IDENTITY, position))
	yarn_multimesh.set_instance_color(ball_id, ball_colors[ball_id])
	yarn_multimesh.set_instance_custom_data(ball_id, Color(1.0, 0.0, 0.0, 1.0))
	if ball_id < ball_collision_shapes.size():
		var collision := ball_collision_shapes[ball_id]
		if collision != null and is_instance_valid(collision):
			collision.disabled = false
			collision.set_deferred("position", position)


func _hide_instance(ball_id: int) -> void:
	if yarn_multimesh == null or ball_id < 0 or ball_id >= ball_positions.size():
		return
	# Custom per-instance RGBA data is preserved separately from RGB instance colors.
	# The shader discards this ball when its custom alpha is zero.
	yarn_multimesh.set_instance_custom_data(ball_id, Color(0.0, 0.0, 0.0, 1.0))
	if ball_id < ball_collision_shapes.size():
		var collision := ball_collision_shapes[ball_id]
		if collision != null and is_instance_valid(collision):
			collision.disabled = true

func reveal_secret_hatch_patch(global_center: Vector3, radius: float, maximum_height: float = 8.0) -> int:
	if yarn_multimesh == null:
		return 0
	var local_center := to_local(global_center)
	var cleared := 0
	for slot_index in range(slot_occupants.size()):
		var ball_id := slot_occupants[slot_index]
		if ball_id < 0 or collected_indices.has(ball_id):
			continue
		var ball_position: Vector3 = current_ball_positions[ball_id]
		var horizontal_distance := Vector2(ball_position.x - local_center.x, ball_position.z - local_center.z).length()
		if horizontal_distance > radius or ball_position.y > maximum_height:
			continue
		collected_indices[ball_id] = true
		slot_occupants[slot_index] = -1
		active_shifts.erase(ball_id)
		current_ball_positions[ball_id] = ball_positions[ball_id]
		target_ball_positions[ball_id] = ball_positions[ball_id]
		_hide_instance(ball_id)
		cleared += 1
	return cleared


func _find_slot_for_ball(ball_id: int) -> int:
	for slot_index in range(slot_occupants.size()):
		if slot_occupants[slot_index] == ball_id:
			return slot_index
	return -1


func _compact_vacancy(start_slot: int) -> void:
	var vacancy := start_slot
	var visited_slots: Dictionary = {start_slot: true}
	for step in range(MAX_COMPACTION_STEPS):
		var vacancy_position := ball_positions[vacancy]
		var best_slot := -1
		var best_score := INF
		for candidate_slot in range(slot_occupants.size()):
			if visited_slots.has(candidate_slot):
				continue
			var candidate_id := slot_occupants[candidate_slot]
			if candidate_id < 0:
				continue
			var candidate_position := ball_positions[candidate_slot]
			var distance_squared := candidate_position.distance_squared_to(vacancy_position)
			if distance_squared > COMPACTION_NEIGHBOR_DISTANCE * COMPACTION_NEIGHBOR_DISTANCE:
				continue
			var score := distance_squared
			if candidate_position.y > vacancy_position.y + 0.02:
				score -= 0.025
			elif candidate_position.y < vacancy_position.y - 0.02:
				score += 0.025
			if score < best_score:
				best_score = score
				best_slot = candidate_slot
		if best_slot < 0:
			break
		var moving_ball_id := slot_occupants[best_slot]
		slot_occupants[vacancy] = moving_ball_id
		slot_occupants[best_slot] = -1
		target_ball_positions[moving_ball_id] = ball_positions[vacancy]
		active_shifts[moving_ball_id] = true
		vacancy = best_slot
		visited_slots[vacancy] = true


func get_interaction_text() -> String:
	if get_remaining_count() <= 0:
		return "В этой части горы мотки закончились."
	if shop_owner != null and shop_owner.has_method("_get_inventory_total") and int(shop_owner.call("_get_inventory_total")) >= int(shop_owner.call("_get_inventory_capacity")):
		return "Инвентарь заполнен — освободи место."
	return "ПКМ — подобрать моток пряжи"


func interact_at(ray_origin: Vector3, ray_direction: Vector3) -> String:
	if shop_owner == null or not is_instance_valid(shop_owner):
		return "Сейчас нельзя подобрать пряжу."
	if not bool(shop_owner.call("_can_collect_yarn")):
		return "Инвентарь заполнен. Освободи место или улучши рюкзак."
	var direction := ray_direction.normalized()
	var local_origin := to_local(ray_origin)
	var local_direction := (global_transform.basis.inverse() * direction).normalized()
	var best_ball_id := -1
	var best_along := INF
	for ball_id in range(ball_positions.size()):
		if collected_indices.has(ball_id):
			continue
		var offset := current_ball_positions[ball_id] - local_origin
		var along := offset.dot(local_direction)
		if along < 0.0 or along > 5.5 or along >= best_along:
			continue
		var closest_point := local_origin + local_direction * along
		if current_ball_positions[ball_id].distance_squared_to(closest_point) <= BALL_RADIUS * BALL_RADIUS * 1.18:
			best_ball_id = ball_id
			best_along = along
	if best_ball_id < 0:
		return "Наведи прицел прямо на видимый моток и нажми ПКМ."
	if NetworkManager.is_session_active():
		return NetworkManager.request_yarn_pile_collection(best_ball_id)
	return _collect_ball_id(best_ball_id)


func is_ball_available(ball_id: int) -> bool:
	return ball_id >= 0 and ball_id < ball_positions.size() and not collected_indices.has(ball_id) and _find_slot_for_ball(ball_id) >= 0


func get_ball_global_position(ball_id: int) -> Vector3:
	if ball_id < 0 or ball_id >= current_ball_positions.size():
		return global_position
	return to_global(current_ball_positions[ball_id])


func get_ball_color(ball_id: int) -> Color:
	if ball_id < 0 or ball_id >= ball_colors.size():
		return Color.WHITE
	return ball_colors[ball_id]


func _mark_ball_collected(ball_id: int) -> bool:
	if not is_ball_available(ball_id):
		return false
	var slot_index := _find_slot_for_ball(ball_id)
	collected_indices[ball_id] = true
	# Stop this ball's compaction animation before hiding it. Otherwise the
	# next _process() frame can move the already-collected ball back on screen.
	active_shifts.erase(ball_id)
	slot_occupants[slot_index] = -1
	_hide_instance(ball_id)
	_compact_vacancy(slot_index)
	return true


func apply_network_collection(ball_id: int) -> bool:
	return _mark_ball_collected(ball_id)


func apply_network_state(collected_ids: Array) -> void:
	_apply_restore_state(collected_ids, [])


func _collect_ball_id(ball_id: int) -> String:
	if ball_id < 0 or ball_id >= ball_positions.size() or collected_indices.has(ball_id):
		return "Этот моток уже подобран."
	if shop_owner == null or not is_instance_valid(shop_owner):
		return "Сейчас нельзя подобрать пряжу."
	if not bool(shop_owner.call("_can_collect_yarn")):
		return "Инвентарь заполнен. Улучши рюкзак или используй пряжу."
	if not _mark_ball_collected(ball_id):
		return "Этот моток уже подобран."
	shop_owner.call("_on_yarn_collected", ball_colors[ball_id])
	shop_owner.call_deferred("_save_game")
	return "Моток пряжи добавлен в инвентарь! Соседние клубки сдвинулись на его место."


func collect_yarn_index(index: int) -> String:
	return _collect_ball_id(index)


func collect_physics_ball(index: int, _ball: RigidBody3D) -> String:
	return _collect_ball_id(index)


func _wake_nearby_balls(_world_position: Vector3) -> void:
	# Kept as a harmless compatibility hook for older tests and saves.
	pass


func is_collected(index: int) -> bool:
	return collected_indices.has(index)


func get_remaining_count() -> int:
	return ball_positions.size() - collected_indices.size()


func restore_state(restore_indices: Array, _legacy_physics_balls: Array, restore_slots: Array = []) -> void:
	for old_ball in get_tree().get_nodes_in_group("yarn_physics_balls"):
		old_ball.remove_from_group("yarn_physics_balls")
		old_ball.queue_free()
	_apply_restore_state(restore_indices, restore_slots)


func get_save_record() -> Dictionary:
	var saved_indices: Array[int] = []
	for index in collected_indices:
		saved_indices.append(int(index))
	return {
		"format": "pile_yarn_v4",
		"collected_indices": saved_indices,
		"slot_occupants": slot_occupants.duplicate()
	}