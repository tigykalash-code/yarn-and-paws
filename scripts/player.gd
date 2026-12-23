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


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var capsule := collision_shape.shape as CapsuleShape3D
	if capsule != null:
		collision_shape.shape = capsule.duplicate()
	interaction_ray.add_exception(self)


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


func try_interact() -> String:
	interaction_ray.force_raycast_update()
	if not interaction_ray.is_colliding():
		return "Посмотри на предмет поближе."

	var target := interaction_ray.get_collider()
	if target != null and target.has_method("interact"):
		return str(target.interact())

	return "С этим предметом пока нельзя взаимодействовать."
