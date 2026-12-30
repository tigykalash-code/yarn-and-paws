extends Node3D

var _elapsed: float = 0.0
var _body: Node3D
var _tail: Node3D
var _body_home: Vector3
var _body_home_rotation: Vector3
var _tail_home_rotation: Vector3
var _limbs: Array[Dictionary] = []
var _action_name: String = ""
var _action_elapsed: float = 0.0
var _action_duration: float = 0.42
var _crafting_pose_enabled: bool = false
var _crafting_pose_weight: float = 0.0
var _crafting_pose_elapsed: float = 0.0


func _ready() -> void:
	_body = get_node_or_null("Body") as Node3D
	_tail = get_node_or_null("Tail") as Node3D
	if _body != null:
		_body_home = _body.position
		_body_home_rotation = _body.rotation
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


func set_crafting_pose(enabled: bool) -> void:
	_crafting_pose_enabled = enabled
	if enabled:
		_crafting_pose_elapsed = 0.0


func is_crafting_pose_enabled() -> bool:
	return _crafting_pose_enabled


func play_action(action_name: String) -> void:
	if not ["pickup", "place", "give", "craft"].has(action_name):
		return
	_action_name = action_name
	_action_elapsed = 0.0
	_action_duration = 0.30 if action_name == "craft" else 0.42


func _process(delta: float) -> void:
	_elapsed += delta
	var pose_target := 1.0 if _crafting_pose_enabled else 0.0
	_crafting_pose_weight = move_toward(_crafting_pose_weight, pose_target, delta * (4.0 if _crafting_pose_enabled else 5.5))
	if _crafting_pose_weight > 0.001:
		_crafting_pose_elapsed += delta

	if not _action_name.is_empty():
		_action_elapsed += delta
		if _action_elapsed >= _action_duration:
			_action_name = ""
			_action_elapsed = 0.0
	var movement_speed := 0.0
	var is_grounded := bool(get_meta("network_is_grounded", true))
	var actor := get_parent() as CharacterBody3D
	if actor != null:
		movement_speed = Vector2(actor.velocity.x, actor.velocity.z).length()
		is_grounded = actor.is_on_floor()
	else:
		# Remote multiplayer avatars receive their owner's horizontal movement speed.
		movement_speed = maxf(0.0, float(get_meta("network_move_speed", 0.0)))

	var movement_weight := clampf(movement_speed / 4.4, 0.0, 1.0)
	var running_weight := clampf((movement_speed - 4.8) / 1.8, 0.0, 1.0)
	movement_weight *= 1.0 - _crafting_pose_weight * 0.94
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
		var limb_name := str(limb.name)
		var action_lift := 0.0
		var action_reach := 0.0
		var action_pitch := 0.0
		var crafting_adjustment := Vector3.ZERO
		if limb_name.begins_with("Front") and not _action_name.is_empty():
			var action_progress := clampf(_action_elapsed / _action_duration, 0.0, 1.0)
			var action_curve := sin(action_progress * PI)
			match _action_name:
				"pickup":
					action_lift = 0.16 * action_curve
					action_reach = -0.10 * action_curve
					action_pitch = -0.46 * action_curve
				"place":
					action_lift = 0.08 * action_curve
					action_reach = -0.17 * action_curve
					action_pitch = -0.30 * action_curve
				"give":
					action_lift = 0.12 * action_curve
					action_reach = -0.20 * action_curve
					action_pitch = -0.38 * action_curve
				"craft":
					var paw_phase := _action_elapsed * 26.0 + float(limb_data.get("phase", 0.0))
					action_lift = 0.07 * maxf(0.0, sin(paw_phase))
					action_reach = -0.055 * (0.5 + 0.5 * cos(paw_phase))
					action_pitch = -0.20 * sin(paw_phase)

		if _crafting_pose_weight > 0.001:
			if limb_name.begins_with("Front"):
				if limb_name.contains("Paw"):
					var tap_phase := _crafting_pose_elapsed * 11.5 + float(limb_data.get("phase", 0.0))
					action_lift += _crafting_pose_weight * (0.018 + 0.048 * maxf(0.0, sin(tap_phase)))
					action_reach -= _crafting_pose_weight * (0.065 + 0.025 * (0.5 + 0.5 * cos(tap_phase)))
					action_pitch -= _crafting_pose_weight * 0.12 * sin(tap_phase)
				else:
					action_reach -= 0.045 * _crafting_pose_weight
					action_pitch -= 0.075 * _crafting_pose_weight
			elif limb_name.begins_with("Rear"):
				crafting_adjustment = Vector3(0.0, -0.012 * _crafting_pose_weight, -0.055 * _crafting_pose_weight)
				action_pitch += 0.16 * _crafting_pose_weight

		limb.position = home_position + Vector3(0.0, absf(swing) * 0.018 + action_lift, swing * float(limb_data.get("stride", 0.06)) + action_reach) + crafting_adjustment
		limb.rotation = home_rotation + Vector3(swing * stride_angle + action_pitch, 0.0, 0.0)

	if _body != null and is_instance_valid(_body):
		var idle_bob := sin(_elapsed * 1.65) * 0.012 * (1.0 - movement_weight)
		var walk_bob := absf(sin(step_phase * 2.0)) * 0.025 * movement_weight
		_body.position = _body_home + Vector3(0.0, idle_bob + walk_bob - 0.06 * _crafting_pose_weight, 0.0)
		var airborne_tilt := -deg_to_rad(5.0) if not is_grounded else 0.0
		_body.rotation = _body_home_rotation + Vector3(-deg_to_rad(3.5) * _crafting_pose_weight + airborne_tilt, 0.0, sin(step_phase) * deg_to_rad(2.0) * movement_weight)

	if _tail != null and is_instance_valid(_tail):
		_tail.rotation = _tail_home_rotation
		var tail_rate := 2.45 + running_weight * 2.0 + _crafting_pose_weight * 1.25
		var tail_sway := 0.095 + movement_weight * 0.10 + _crafting_pose_weight * 0.10
		_tail.rotation.z += sin(_elapsed * tail_rate) * tail_sway
		_tail.rotation.x += cos(_elapsed * 1.65) * 0.035
