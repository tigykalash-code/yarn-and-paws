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


func _ready() -> void:
	interaction_ray.collide_with_areas = true
	interaction_ray.collision_mask = 3
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var capsule := collision_shape.shape as CapsuleShape3D
	if capsule != null:
		collision_shape.shape = capsule.duplicate()
	interaction_ray.add_exception(self)
	_create_first_person_crochet_hook()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-86.0), deg_to_rad(86.0))


func _physics_process(delta: float) -> void:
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


func _process(_delta: float) -> void:
	interaction_ray.force_raycast_update()
	var new_prompt := ""
	if interaction_ray.is_colliding():
		var target := interaction_ray.get_collider()
		if target != null and target.has_method("get_interaction_text"):
			new_prompt = str(target.get_interaction_text())

	if new_prompt != _prompt_cache:
		_prompt_cache = new_prompt
		prompt_changed.emit(_prompt_cache)


func _set_crouching(value: bool) -> void:
	is_crouching = value
	var capsule := collision_shape.shape as CapsuleShape3D
	if capsule != null:
		capsule.height = _crouching_capsule_height if is_crouching else _standing_capsule_height
		collision_shape.position.y = capsule.height * 0.5



func get_interaction_target() -> Object:
	interaction_ray.force_raycast_update()
	if not interaction_ray.is_colliding():
		return null
	return interaction_ray.get_collider()


func try_interact() -> String:
	interaction_ray.force_raycast_update()
	if not interaction_ray.is_colliding():
		return "Посмотри на предмет поближе."

	var target := interaction_ray.get_collider()
	if target != null and target.has_method("interact_at"):
		return str(target.call("interact_at", interaction_ray.global_position, -interaction_ray.global_transform.basis.z))
	if target != null and target.has_method("interact"):
		return str(target.interact())

	return "С этим предметом пока нельзя взаимодействовать."



func _create_first_person_crochet_hook() -> void:
	tool_rig = Node3D.new()
	tool_rig.name = "FirstPersonCrochetHook"
	tool_rig.position = Vector3(0.28, -0.34, -0.62)
	camera.add_child(tool_rig)

	var sleeve := MeshInstance3D.new()
	sleeve.name = "Sleeve"
	var sleeve_mesh := CapsuleMesh.new()
	sleeve_mesh.radius = 0.105
	sleeve_mesh.height = 0.46
	sleeve.mesh = sleeve_mesh
	sleeve.position = Vector3(-0.06, -0.16, 0.06)
	sleeve.rotation.z = deg_to_rad(-38.0)
	var sleeve_material := StandardMaterial3D.new()
	sleeve_material.albedo_color = Color(0.77, 0.52, 0.63)
	sleeve_material.roughness = 0.92
	sleeve.material_override = sleeve_material
	tool_rig.add_child(sleeve)

	var hand := MeshInstance3D.new()
	hand.name = "Hand"
	var hand_mesh := SphereMesh.new()
	hand_mesh.radius = 0.125
	hand_mesh.height = 0.25
	hand_mesh.radial_segments = 18
	hand_mesh.rings = 10
	hand.mesh = hand_mesh
	hand.position = Vector3(0.10, 0.025, -0.01)
	var hand_material := StandardMaterial3D.new()
	hand_material.albedo_color = Color(0.91, 0.68, 0.55)
	hand_material.roughness = 0.95
	hand.material_override = hand_material
	tool_rig.add_child(hand)

	var hook := MeshInstance3D.new()
	hook.name = "WoodenCrochetHook"
	var hook_mesh := CylinderMesh.new()
	hook_mesh.top_radius = 0.018
	hook_mesh.bottom_radius = 0.028
	hook_mesh.height = 0.48
	hook_mesh.radial_segments = 10
	hook.mesh = hook_mesh
	hook.position = Vector3(0.22, 0.10, -0.12)
	hook.rotation.z = deg_to_rad(-32.0)
	var hook_material := StandardMaterial3D.new()
	hook_material.albedo_color = Color(0.75, 0.43, 0.22)
	hook_material.roughness = 0.82
	hook.material_override = hook_material
	tool_rig.add_child(hook)

	var hook_tip := MeshInstance3D.new()
	hook_tip.name = "CrochetHookTip"
	var tip_mesh := SphereMesh.new()
	tip_mesh.radius = 0.035
	tip_mesh.height = 0.07
	tip_mesh.radial_segments = 12
	tip_mesh.rings = 8
	hook_tip.mesh = tip_mesh
	hook_tip.position = Vector3(0.345, 0.305, -0.12)
	hook_tip.scale = Vector3(0.75, 1.2, 0.75)
	hook_tip.material_override = hook_material
	tool_rig.add_child(hook_tip)
	var collar := MeshInstance3D.new()
	collar.name = "CrochetHookCollar"
	var collar_mesh := TorusMesh.new()
	collar_mesh.inner_radius = 0.022
	collar_mesh.outer_radius = 0.034
	collar_mesh.ring_segments = 8
	collar_mesh.rings = 6
	collar.mesh = collar_mesh
	collar.position = Vector3(0.255, 0.13, -0.12)
	collar.rotation.x = deg_to_rad(90.0)
	collar.material_override = hook_material
	tool_rig.add_child(collar)
	set_crochet_hook_upgrade(false, false)


func set_crochet_hook_upgrade(has_precision: bool, has_gold: bool) -> void:
	var hook := tool_rig.get_node_or_null("WoodenCrochetHook") as MeshInstance3D if tool_rig != null else null
	var hook_tip := tool_rig.get_node_or_null("CrochetHookTip") as MeshInstance3D if tool_rig != null else null
	var collar := tool_rig.get_node_or_null("CrochetHookCollar") as MeshInstance3D if tool_rig != null else null
	var material := StandardMaterial3D.new()
	if has_gold:
		material.albedo_color = Color(1.0, 0.72, 0.18)
		material.metallic = 0.95
		material.roughness = 0.2
	elif has_precision:
		material.albedo_color = Color(0.64, 0.70, 0.77)
		material.metallic = 0.86
		material.roughness = 0.26
	else:
		material.albedo_color = Color(0.75, 0.43, 0.22)
		material.metallic = 0.0
		material.roughness = 0.82
	if hook != null:
		hook.material_override = material
	if hook_tip != null:
		hook_tip.material_override = material
	if collar != null:
		collar.material_override = material


func play_crochet_action() -> void:
	if tool_rig == null:
		return
	if tool_tween != null and tool_tween.is_running():
		tool_tween.kill()
	tool_rig.rotation = Vector3.ZERO
	tool_tween = create_tween()
	tool_tween.tween_property(tool_rig, "rotation:z", deg_to_rad(-12.0), 0.11)
	tool_tween.tween_property(tool_rig, "rotation:z", deg_to_rad(6.0), 0.10)
	tool_tween.tween_property(tool_rig, "rotation:z", 0.0, 0.12)
