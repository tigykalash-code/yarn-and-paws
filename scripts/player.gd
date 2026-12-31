extends CharacterBody3D

signal prompt_changed(text: String)

@export var walk_speed: float = 4.4
@export var sprint_speed: float = 6.8
@export var crouch_speed: float = 2.2
@export var jump_velocity: float = 4.8
@export var gravity: float = 18.0
@export var mouse_sensitivity: float = 0.0018
@export var acceleration: float = 22.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var interaction_ray: RayCast3D = $Head/Camera3D/InteractionRay
@onready var collision_shape: CollisionShape3D = $CollisionShape3D

var is_crouching: bool = false
var _prompt_cache: String = ""
var _standing_camera_height: float = 1.58
var _crouching_camera_height: float = 1.08
var _standing_capsule_height: float = 1.8
var _crouching_capsule_height: float = 1.25
var tool_rig: Node3D
var tool_tween: Tween
var tool_rest_position: Vector3 = Vector3.ZERO
var tool_rest_rotation: Vector3 = Vector3.ZERO
var _footstep_timer: float = 0.0
var is_seated: bool = false
var is_sleeping: bool = false
var _resting_exit_position: Vector3 = Vector3.ZERO
var _resting_original_position: Vector3 = Vector3.ZERO
var _resting_original_yaw: float = 0.0
var _resting_original_pitch: float = 0.0
var network_peer_id: int = 1
var is_local_controlled: bool = true


func _ready() -> void:
	interaction_ray.collide_with_areas = true
	interaction_ray.hit_from_inside = true
	interaction_ray.collision_mask = 3
	camera.current = is_local_controlled
	if is_local_controlled:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		interaction_ray.enabled = false
	var capsule := collision_shape.shape as CapsuleShape3D
	if capsule != null:
		collision_shape.shape = capsule.duplicate()
	interaction_ray.add_exception(self)
	# Collision layer 4 is the invisible, walkable surface of the yarn mountain.
	collision_mask = collision_mask | 4
	if is_local_controlled:
		_create_first_person_crochet_hook()


func configure_network_identity(peer_id: int, local_controlled: bool = true) -> void:
	network_peer_id = maxi(1, peer_id)
	is_local_controlled = local_controlled
	set_multiplayer_authority(network_peer_id, true)


func _unhandled_input(event: InputEvent) -> void:
	if not is_local_controlled:
		return
	if (is_seated or is_sleeping) and event.is_action_pressed("jump") and not event.is_echo():
		leave_resting_place()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-86.0), deg_to_rad(86.0))


func _physics_process(delta: float) -> void:
	if not is_local_controlled:
		return
	if is_seated or is_sleeping:
		velocity = Vector3.ZERO
		return
	var mouse_captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var wants_crouch := mouse_captured and Input.is_action_pressed("crouch")
	if wants_crouch != is_crouching:
		_set_crouching(wants_crouch)

	var target_camera_height := _crouching_camera_height if is_crouching else _standing_camera_height
	head.position.y = move_toward(head.position.y, target_camera_height, delta * 5.5)

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif mouse_captured and Input.is_action_just_pressed("jump") and not is_crouching:
		velocity.y = jump_velocity

	if not mouse_captured:
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)
		move_and_slide()
		return

	var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var local_direction := Vector3(input_vector.x, 0.0, input_vector.y)
	var move_direction := (global_transform.basis * local_direction).normalized()

	var target_speed := walk_speed
	if is_crouching:
		target_speed = crouch_speed
	elif Input.is_action_pressed("sprint"):
		target_speed = sprint_speed

	if input_vector.length_squared() > 0.001:
		velocity.x = move_toward(velocity.x, move_direction.x * target_speed, acceleration * delta)
		velocity.z = move_toward(velocity.z, move_direction.z * target_speed, acceleration * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
		velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)

	move_and_slide()
	_update_footstep_audio(delta)


func _update_footstep_audio(delta: float) -> void:
	if not is_on_floor() or Vector2(velocity.x, velocity.z).length() < 0.35:
		_footstep_timer = 0.0
		return
	_footstep_timer -= delta
	if _footstep_timer > 0.0:
		return
	var sound_name := "footstep_wood"
	if global_position.z > 8.0:
		sound_name = "footstep_grass"
	elif global_position.z < -7.0:
		sound_name = "footstep_concrete"
	AudioManager.play_sound(sound_name, "Effects", -8.0)
	_footstep_timer = 0.34 if Input.is_action_pressed("sprint") else 0.48


func _process(_delta: float) -> void:
	if not is_local_controlled:
		return
	interaction_ray.force_raycast_update()
	var new_prompt := ""
	if interaction_ray.is_colliding():
		var target := interaction_ray.get_collider()
		if target != null and target.has_method("get_interaction_text"):
			new_prompt = str(target.get_interaction_text())
	if new_prompt.is_empty():
		var nearby_hatch := _get_nearby_golden_hatch()
		if nearby_hatch != null:
			new_prompt = str(nearby_hatch.call("get_interaction_text"))

	if new_prompt != _prompt_cache:
		_prompt_cache = new_prompt
		prompt_changed.emit(_prompt_cache)


func _set_crouching(value: bool) -> void:
	is_crouching = value
	var capsule := collision_shape.shape as CapsuleShape3D
	if capsule != null:
		capsule.height = _crouching_capsule_height if is_crouching else _standing_capsule_height
		collision_shape.position.y = capsule.height * 0.5



func sit_down(seat_position: Vector3, seat_yaw: float, exit_position: Vector3) -> void:
	_begin_resting_pose("seat", seat_position, seat_yaw, exit_position)


func sleep_in_bed(bed_position: Vector3, bed_yaw: float, exit_position: Vector3) -> void:
	_begin_resting_pose("sleep", bed_position, bed_yaw, exit_position)


func _begin_resting_pose(rest_mode: String, target_position: Vector3, target_yaw: float, exit_position: Vector3) -> void:
	if is_seated or is_sleeping:
		return
	_resting_original_position = global_position
	_resting_original_yaw = rotation.y
	_resting_original_pitch = head.rotation.x
	_resting_exit_position = exit_position
	is_seated = rest_mode == "seat"
	is_sleeping = rest_mode == "sleep"
	global_position = target_position
	rotation.y = target_yaw
	velocity = Vector3.ZERO
	head.position.y = 1.13 if is_seated else 0.84
	head.rotation.x = 0.06 if is_seated else -0.10
	collision_shape.set_deferred("disabled", true)
	if tool_rig != null:
		tool_rig.visible = false
	var avatar := get_node_or_null("CharacterAvatar")
	if avatar != null:
		if avatar.has_method("set_crafting_pose"):
			avatar.call("set_crafting_pose", is_seated)


func leave_resting_place() -> void:
	if not is_seated and not is_sleeping:
		return
	is_seated = false
	is_sleeping = false
	global_position = _resting_exit_position if not _resting_exit_position.is_zero_approx() else _resting_original_position
	rotation.y = _resting_original_yaw
	head.position.y = _standing_camera_height
	head.rotation.x = _resting_original_pitch
	velocity = Vector3.ZERO
	collision_shape.set_deferred("disabled", false)
	if tool_rig != null:
		tool_rig.visible = true
	var avatar := get_node_or_null("CharacterAvatar")
	if avatar != null and avatar.has_method("set_crafting_pose"):
		avatar.call("set_crafting_pose", false)



func _get_nearby_golden_hatch(max_distance: float = 2.4) -> Node:
	if not is_local_controlled:
		return null
	var closest_hatch: Node3D
	var closest_distance := max_distance
	for candidate in get_tree().get_nodes_in_group("golden_hatch"):
		var hatch_node := candidate as Node3D
		if hatch_node == null or not is_instance_valid(hatch_node) or not hatch_node.visible:
			continue
		var offset := hatch_node.global_position - global_position
		if absf(offset.y) > 2.0:
			continue
		var distance := Vector2(offset.x, offset.z).length()
		if distance <= closest_distance:
			closest_distance = distance
			closest_hatch = hatch_node
	return closest_hatch


func get_interaction_target() -> Object:
	interaction_ray.force_raycast_update()
	if not interaction_ray.is_colliding():
		return null
	return interaction_ray.get_collider()


func try_interact() -> String:
	var nearby_hatch := _get_nearby_golden_hatch()
	if nearby_hatch != null:
		return str(nearby_hatch.call("interact_by", self))
	interaction_ray.force_raycast_update()
	var target: Object = interaction_ray.get_collider() if interaction_ray.is_colliding() else null
	var target_is_interactable := target != null and (
		target.has_method("interact_by")
		or target.has_method("interact_at")
		or target.has_method("interact")
	)
	if not target_is_interactable:
		var nearby_hatch := _get_nearby_golden_hatch()
		if nearby_hatch != null:
			return str(nearby_hatch.call("interact_by", self))
	if target == null:
		return "Посмотри на предмет поближе."
	if target != null and target.has_method("interact_by"):
		return str(target.call("interact_by", self))
	if target != null and target.has_method("interact_at"):
		return str(target.call("interact_at", interaction_ray.global_position, -interaction_ray.global_transform.basis.z))
	if target != null and target.has_method("interact"):
		return str(target.interact())

	return "С этим предметом пока нельзя взаимодействовать."



func _create_first_person_crochet_hook() -> void:
	tool_rig = Node3D.new()
	tool_rig.name = "FirstPersonCrochetHook"
	# Keep the tool visible in first person without a floating hand or sleeve.
	tool_rig.position = Vector3(0.18, -0.25, -0.58)
	camera.add_child(tool_rig)
	tool_rest_position = tool_rig.position
	tool_rest_rotation = tool_rig.rotation
	var hook := MeshInstance3D.new()
	hook.name = "WoodenCrochetHook"
	var hook_mesh := CylinderMesh.new()
	hook_mesh.top_radius = 0.020
	hook_mesh.bottom_radius = 0.028
	hook_mesh.height = 0.52
	hook_mesh.radial_segments = 12
	hook.mesh = hook_mesh
	hook.position = Vector3(0.22, 0.10, -0.12)
	hook.rotation.z = deg_to_rad(-32.0)
	tool_rig.add_child(hook)
	var hook_tip := MeshInstance3D.new()
	hook_tip.name = "CrochetHookTip"
	var tip_mesh := SphereMesh.new()
	tip_mesh.radius = 0.052
	tip_mesh.height = 0.104
	tip_mesh.radial_segments = 16
	tip_mesh.rings = 10
	hook_tip.mesh = tip_mesh
	hook_tip.position = Vector3(0.345, 0.305, -0.12)
	tool_rig.add_child(hook_tip)
	set_crochet_hook_upgrade(0)

func set_crochet_hook_upgrade(level: int) -> void:
	var hook := tool_rig.get_node_or_null("WoodenCrochetHook") as MeshInstance3D if tool_rig != null else null
	var hook_tip := tool_rig.get_node_or_null("CrochetHookTip") as MeshInstance3D if tool_rig != null else null
	var material := StandardMaterial3D.new()
	match clampi(level, 0, 4):
		1:
			material.albedo_color = Color(0.66, 0.72, 0.80)
			material.metallic = 0.86
			material.roughness = 0.24
		2:
			material.albedo_color = Color(1.0, 0.72, 0.18)
			material.metallic = 0.94
			material.roughness = 0.18
		3:
			material.albedo_color = Color(0.32, 0.84, 0.97)
			material.metallic = 0.72
			material.roughness = 0.16
			material.emission_enabled = true
			material.emission = Color(0.12, 0.52, 0.78)
			material.emission_energy_multiplier = 0.28
		4:
			material.albedo_color = Color(0.72, 0.46, 1.0)
			material.metallic = 0.82
			material.roughness = 0.12
			material.emission_enabled = true
			material.emission = Color(0.40, 0.14, 0.88)
			material.emission_energy_multiplier = 0.72
		_:
			material.albedo_color = Color(0.75, 0.43, 0.22)
			material.metallic = 0.0
			material.roughness = 0.82
	if hook != null:
		hook.material_override = material
	if hook_tip != null:
		hook_tip.material_override = material

func _play_tool_action(position_offset: Vector3, rotation_offset: Vector3, duration: float = 0.22) -> void:
	if tool_rig == null:
		return
	if tool_tween != null and tool_tween.is_running():
		tool_tween.kill()
	tool_rig.position = tool_rest_position
	tool_rig.rotation = tool_rest_rotation
	tool_tween = create_tween()
	tool_tween.set_parallel(true)
	tool_tween.tween_property(tool_rig, "position", tool_rest_position + position_offset, duration * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tool_tween.tween_property(tool_rig, "rotation", tool_rest_rotation + rotation_offset, duration * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tool_tween.set_parallel(false)
	tool_tween.tween_property(tool_rig, "position", tool_rest_position, duration * 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tool_tween.parallel().tween_property(tool_rig, "rotation", tool_rest_rotation, duration * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func play_pickup_action() -> void:
	_play_tool_action(Vector3(-0.09, -0.12, 0.08), Vector3(deg_to_rad(8.0), 0.0, deg_to_rad(-10.0)), 0.24)


func play_place_action() -> void:
	_play_tool_action(Vector3(0.08, -0.07, -0.02), Vector3(deg_to_rad(-7.0), 0.0, deg_to_rad(9.0)), 0.22)


func play_give_action() -> void:
	_play_tool_action(Vector3(0.06, 0.10, -0.16), Vector3(deg_to_rad(-6.0), 0.0, deg_to_rad(7.0)), 0.28)


func play_crochet_action() -> void:
	if tool_rig == null:
		return
	if tool_tween != null and tool_tween.is_running():
		tool_tween.kill()
	tool_rig.position = tool_rest_position
	tool_rig.rotation = tool_rest_rotation
	tool_tween = create_tween()
	tool_tween.tween_property(tool_rig, "rotation:z", deg_to_rad(-12.0), 0.11)
	tool_tween.tween_property(tool_rig, "rotation:z", deg_to_rad(6.0), 0.10)
	tool_tween.tween_property(tool_rig, "rotation:z", 0.0, 0.12)
