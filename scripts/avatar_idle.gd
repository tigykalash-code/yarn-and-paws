extends Node3D

var _elapsed: float = 0.0
var _body: Node3D
var _tail: Node3D
var _body_home: Vector3
var _tail_home_rotation: Vector3
var _limbs: Array[Dictionary] = []


func _ready() -> void:
	_body = get_node_or_null("Body") as Node3D
	_tail = get_node_or_null("Tail") as Node3D
	if _body != null:
		_body_home = _body.position
	if _tail != null:
		_tail_home_rotation = _tail.rotation

	for side in [-1.0, 1.0]:
		var side_name := "Left" if side < 0.0 else "Right"
		var front_phase := 0.0 if side < 0.0 else PI
		var rear_phase := PI if side < 0.0 else 0.0
		_remember_limb("Body/FrontLeg_%s" % side_name, front_phase, 0.105)
		_remember_limb("Body/FrontPaw_%s" % side_name, front_phase, 0.060)
		_remember_limb("Body/RearLeg_%s" % side_name, rear_phase, 0.090)
		_remember_limb("Body/RearPaw_%s" % side_name, rear_phase, 0.052)


func _remember_limb(node_path: String, phase: float, stride: float) -> void:
	var limb := get_node_or_null(node_path) as Node3D
	if limb == null:
		return
	_limbs.append({
		"node": limb,
		"home_position": limb.position,
		"home_rotation": limb.rotation,
		"phase": phase,
		"stride": stride
	})


func _process(delta: float) -> void:
	_elapsed += delta
	var movement_speed := 0.0
	var actor := get_parent() as CharacterBody3D
	if actor != null:
		movement_speed = Vector2(actor.velocity.x, actor.velocity.z).length()

	var movement_weight := clampf(movement_speed / 4.4, 0.0, 1.0)
	var running_weight := clampf((movement_speed - 4.8) / 1.8, 0.0, 1.0)
	var step_rate := lerpf(6.8, 10.5, running_weight)
	var step_phase := _elapsed * step_rate
	var stride_angle := deg_to_rad(13.0 + 7.0 * running_weight) * movement_weight

	for limb_data in _limbs:
		var limb := limb_data.get("node") as Node3D
		if limb == null or not is_instance_valid(limb):
			continue
		var phase := step_phase + float(limb_data.get("phase", 0.0))
		var swing := sin(phase) * movement_weight
		var home_position: Vector3 = limb_data.get("home_position", limb.position)
		var home_rotation: Vector3 = limb_data.get("home_rotation", limb.rotation)
		limb.position = home_position + Vector3(0.0, absf(swing) * 0.018, swing * float(limb_data.get("stride", 0.06)))
		limb.rotation = home_rotation + Vector3(swing * stride_angle, 0.0, 0.0)

	if _body != null and is_instance_valid(_body):
		var idle_bob := sin(_elapsed * 1.65) * 0.012 * (1.0 - movement_weight)
		var walk_bob := absf(sin(step_phase * 2.0)) * 0.025 * movement_weight
		_body.position.y = _body_home.y + idle_bob + walk_bob
		_body.rotation.z = sin(step_phase) * deg_to_rad(2.0) * movement_weight

	if _tail != null and is_instance_valid(_tail):
		_tail.rotation = _tail_home_rotation
		var tail_rate := 2.45 + running_weight * 2.0
		_tail.rotation.z += sin(_elapsed * tail_rate) * (0.095 + movement_weight * 0.10)
		_tail.rotation.x += cos(_elapsed * 1.65) * 0.035
