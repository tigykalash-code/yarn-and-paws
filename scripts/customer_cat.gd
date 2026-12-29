extends StaticBody3D

var shop_owner: Node
var customer_name: String = "Луна"
var fur_color: Color = Color(0.88, 0.73, 0.56)
var preferred_recipe_id: String = "plush_cat"
var preferred_recipe_name: String = "Вязаный котик"
var required_quality: String = "Отличное"
var personality_name: String = "Мечтатель"
var visit_number: int = 1
var idle_time: float = 0.0
var wander_target: Vector3 = Vector3(-1.45, 0.0, 16.0)
var wander_pause: float = 0.0
var walk_speed: float = 0.72
var showcase_visit_cooldown: float = 12.0
var walking_to_showcase: bool = false
var _delivery_reaction_active: bool = false
var _delivery_reaction_elapsed: float = 0.0
var _showcase_inspecting: bool = false
var _showcase_inspection_time: float = 0.0
var _showcase_look_target: Vector3 = Vector3.ZERO
var _showcase_focus_is_toy: bool = false
var _current_speed: float = 0.0
var _gait_phase: float = 0.0
var _body_home_position: Vector3 = Vector3(0.0, 0.36, 0.04)
var _body_home_rotation: Vector3 = Vector3.ZERO
var _tail_home_rotation: Vector3 = Vector3.ZERO
var _ear_home_rotations: Dictionary = {}
var _eye_home_positions: Dictionary = {}
const DELIVERY_REACTION_DURATION: float = 1.15
const SHOWCASE_INSPECTION_MIN: float = 4.5
const SHOWCASE_INSPECTION_MAX: float = 7.0


func _ready() -> void:
	var body := get_node_or_null("CatBody") as Node3D
	if body != null:
		_body_home_position = body.position
		_body_home_rotation = body.rotation
	var tail := get_node_or_null("CatTail") as Node3D
	if tail != null:
		_tail_home_rotation = tail.rotation
	for ear_name in ["CatEarLeft", "CatEarRight"]:
		var ear := get_node_or_null(ear_name) as Node3D
		if ear != null:
			_ear_home_rotations[ear_name] = ear.rotation
	for eye_name in ["CatEye", "CatEyeRight", "CatEyeGlint", "CatEyeGlintRight"]:
		var eye := get_node_or_null(eye_name) as Node3D
		if eye != null:
			_eye_home_positions[eye_name] = eye.position


func configure(owner: Node, display_name: String, color: Color, recipe_id: String = "plush_cat", recipe_name: String = "Вязаный котик", quality: String = "Отличное", personality: String = "Мечтатель", visit: int = 1) -> void:
	shop_owner = owner
	customer_name = display_name
	fur_color = color
	preferred_recipe_id = recipe_id
	preferred_recipe_name = recipe_name
	required_quality = quality
	personality_name = personality
	visit_number = maxi(1, visit)
	wander_target = Vector3(randf_range(-7.0, 7.0), 0.0, randf_range(15.0, 36.0))
	showcase_visit_cooldown = randf_range(9.0, 16.0)
	walking_to_showcase = false
	_showcase_inspecting = false
	_current_speed = 0.0
	match personality_name:
		"Весельчак":
			walk_speed = 0.82
		"Практик":
			walk_speed = 0.68
		"Мечтатель":
			walk_speed = 0.70
		_:
			walk_speed = 0.75


func get_order_description() -> String:
	var return_note := ", повторный визит" if visit_number > 1 else ""
	return "%s — качество не ниже «%s» (%s%s)" % [preferred_recipe_name, required_quality, personality_name, return_note]


func get_interaction_text() -> String:
	if shop_owner != null and is_instance_valid(shop_owner) and shop_owner.has_method("get_customer_interaction_text"):
		return str(shop_owner.call("get_customer_interaction_text", self))
	return "ПКМ — заказ: %s" % get_order_description()


func interact() -> String:
	if shop_owner == null or not is_instance_valid(shop_owner):
		return "Котик пока просто осматривается."
	if shop_owner.has_method("sell_toy_to_customer"):
		return str(shop_owner.call("sell_toy_to_customer", self))
	return "Покупатель пока не готов к покупке."


func play_delivery_reaction() -> void:
	_delivery_reaction_active = true
	_delivery_reaction_elapsed = 0.0
	wander_pause = DELIVERY_REACTION_DURATION
	_showcase_inspecting = false


func is_delivery_reaction_active() -> bool:
	return _delivery_reaction_active


func is_showcase_inspecting() -> bool:
	return _showcase_inspecting


func is_walking() -> bool:
	return _current_speed > 0.06


func get_gait_weight() -> float:
	return clampf(_current_speed / maxf(walk_speed, 0.01), 0.0, 1.0)


func get_showcase_look_target() -> Vector3:
	return _showcase_look_target


func is_showcase_focused_on_toy() -> bool:
	return _showcase_focus_is_toy


func _has_showcase_toys() -> bool:
	if shop_owner == null or not is_instance_valid(shop_owner) or not bool(shop_owner.get("has_showcase")):
		return false
	var toys: Variant = shop_owner.get("crafted_toys")
	return toys is Array and not toys.is_empty()


func _find_showcase_look_target() -> Vector3:
	_showcase_focus_is_toy = false
	if shop_owner != null and is_instance_valid(shop_owner):
		var toys: Variant = shop_owner.get("crafted_toys")
		if toys is Array:
			for toy_data in toys:
				if not (toy_data is Dictionary):
					continue
				var visual_id := str(toy_data.get("visual_id", ""))
				if not visual_id.is_empty() and shop_owner.has_method("_get_toy_display_position"):
					var toy_position: Variant = shop_owner.call("_get_toy_display_position", visual_id)
					if toy_position is Vector3:
						_showcase_focus_is_toy = true
						return toy_position + Vector3(0.0, 0.20, 0.0)
	return Vector3(5.0, 1.35, 6.65)


func _start_showcase_inspection() -> void:
	_showcase_inspecting = true
	_showcase_inspection_time = randf_range(SHOWCASE_INSPECTION_MIN, SHOWCASE_INSPECTION_MAX)
	_showcase_look_target = _find_showcase_look_target()
	wander_pause = _showcase_inspection_time


func _choose_wander_target() -> void:
	if walking_to_showcase:
		walking_to_showcase = false
		_start_showcase_inspection()
		return
	if _has_showcase_toys() and showcase_visit_cooldown <= 0.0 and randf() < 0.48:
		wander_target = Vector3(randf_range(4.65, 5.35), 0.0, 7.82)
		walking_to_showcase = true
		wander_pause = 0.0
		return
	wander_target = Vector3(randf_range(-7.5, 7.5), 0.0, randf_range(8.6, 37.0))
	wander_pause = randf_range(1.2, 3.0)


func _process_delivery_reaction(delta: float) -> void:
	_delivery_reaction_elapsed += delta
	var progress := clampf(_delivery_reaction_elapsed / DELIVERY_REACTION_DURATION, 0.0, 1.0)
	var envelope := sin(progress * PI)
	var body := get_node_or_null("CatBody") as Node3D
	if body != null:
		body.position.y = _body_home_position.y + absf(sin(_delivery_reaction_elapsed * 11.5)) * 0.095 * envelope
	var head := get_node_or_null("CatHead") as Node3D
	if head != null:
		head.rotation.x = sin(_delivery_reaction_elapsed * 7.8) * 0.14 * envelope
		head.rotation.y = sin(_delivery_reaction_elapsed * 9.2) * 0.17 * envelope
	var tail := get_node_or_null("CatTail") as Node3D
	if tail != null:
		tail.rotation.z = _tail_home_rotation.z + sin(_delivery_reaction_elapsed * 18.0) * 0.30 * envelope
		tail.rotation.x = _tail_home_rotation.x + cos(_delivery_reaction_elapsed * 13.0) * 0.09 * envelope
	for leg_name in ["CatFrontLegLeft", "CatFrontLegRight"]:
		var leg := get_node_or_null(leg_name) as Node3D
		if leg != null:
			var offset := 0.0 if leg_name.ends_with("Left") else PI
			leg.position.y = 0.205 + maxf(0.0, sin(_delivery_reaction_elapsed * 12.5 + offset)) * 0.09 * envelope
			leg.rotation.x = -0.25 * envelope
	if _delivery_reaction_elapsed >= DELIVERY_REACTION_DURATION:
		queue_free()


func _animate_face_and_tail(delta: float, is_walking_now: bool) -> void:
	var head := get_node_or_null("CatHead") as Node3D
	var tail := get_node_or_null("CatTail") as Node3D
	var desired_yaw := sin(idle_time * 0.62) * 0.12
	var desired_pitch := sin(idle_time * 1.4) * 0.035
	var gaze_x := 0.0
	var gaze_y := 0.0
	if _showcase_inspecting:
		var local_target := to_local(_showcase_look_target)
		var horizontal_distance := maxf(0.15, Vector2(local_target.x, local_target.z).length())
		desired_yaw = clampf(atan2(-local_target.x, -local_target.z), -0.82, 0.82)
		desired_pitch = clampf(atan2(local_target.y - 0.91, horizontal_distance), -0.18, 0.22)
		gaze_x = clampf(local_target.x / horizontal_distance, -1.0, 1.0) * 0.018
		gaze_y = clampf((local_target.y - 0.91) / horizontal_distance, -1.0, 1.0) * 0.012
	elif not is_walking_now:
		desired_pitch += sin(idle_time * 1.75) * 0.025
	if head != null:
		head.rotation.y = lerp_angle(head.rotation.y, desired_yaw, minf(1.0, delta * (5.0 if _showcase_inspecting else 2.8)))
		head.rotation.x = lerpf(head.rotation.x, desired_pitch, minf(1.0, delta * 3.5))
		head.rotation.z = sin(idle_time * 1.15) * 0.018

	for eye_name in _eye_home_positions:
		var eye := get_node_or_null(str(eye_name)) as Node3D
		if eye != null:
			var home: Vector3 = _eye_home_positions[eye_name]
			eye.position = home + Vector3(gaze_x, gaze_y, 0.0)

	var blink_scale := 0.16 if fposmod(idle_time, 4.7) < 0.14 else 1.0
	for face_piece in get_children():
		if face_piece is MeshInstance3D and (str(face_piece.name) == "CatEye" or str(face_piece.name) == "CatEyeRight"):
			face_piece.scale.y = blink_scale

	for ear_name in _ear_home_rotations:
		var ear := get_node_or_null(str(ear_name)) as Node3D
		if ear != null:
			var home_rotation: Vector3 = _ear_home_rotations[ear_name]
			var side := -1.0 if str(ear_name).ends_with("Left") else 1.0
			var perk := 0.08 if _showcase_inspecting else 0.0
			var twitch := sin(idle_time * 5.1 + (0.0 if side < 0.0 else PI)) * 0.035
			ear.rotation = home_rotation + Vector3(-perk * 0.5, 0.0, twitch - side * perk)

	if tail != null:
		var tail_rate := 2.8 + (1.6 if _showcase_inspecting else 0.0) + (1.0 if is_walking_now else 0.0)
		var tail_sway := 0.10 + (0.07 if _showcase_inspecting else 0.0) + (0.04 if is_walking_now else 0.0)
		tail.rotation = _tail_home_rotation
		tail.rotation.z += sin(idle_time * tail_rate) * tail_sway
		tail.rotation.x += cos(idle_time * 1.7) * 0.035
		var tail_tip := tail.get_node_or_null("CatTailTip") as Node3D
		if tail_tip != null:
			tail_tip.rotation.y = sin(idle_time * (4.2 if _showcase_inspecting else 3.4)) * (0.24 if _showcase_inspecting else 0.18)


func _animate_body_and_legs(delta: float, gait_weight: float) -> void:
	var body := get_node_or_null("CatBody") as Node3D
	var gait := clampf(gait_weight, 0.0, 1.0)
	_gait_phase += delta * (7.8 + _current_speed * 2.7) * gait
	var breathing := sin(idle_time * 2.2) * 0.018 * (1.0 - gait)
	var bounce := absf(sin(_gait_phase * 2.0)) * 0.055 * gait
	if body != null:
		body.position = _body_home_position + Vector3(0.0, breathing + bounce, 0.0)
		body.rotation = _body_home_rotation + Vector3(0.035 * gait, 0.0, sin(_gait_phase) * 0.045 * gait)

	var leg_names := ["CatFrontLegLeft", "CatFrontLegRight", "CatBackLegLeft", "CatBackLegRight"]
	var paw_names := ["CatFrontPawLeft", "CatFrontPawRight", "CatBackPawLeft", "CatBackPawRight"]
	for leg_index in range(leg_names.size()):
		var front := leg_index < 2
		var left_or_back := leg_index == 0 or leg_index == 3
		var phase_offset := 0.0 if left_or_back else PI
		var phase := _gait_phase + phase_offset
		var swing := sin(phase) * gait
		var lift := maxf(0.0, sin(phase)) * 0.060 * gait
		var leg := get_node_or_null(leg_names[leg_index]) as Node3D
		var paw := get_node_or_null(paw_names[leg_index]) as Node3D
		var base_leg_y := 0.205
		var base_leg_z := -0.18 if front else 0.265
		var base_paw_y := 0.12
		var base_paw_z := -0.16 if front else 0.27
		if leg != null:
			leg.position = Vector3(-0.235 if leg_index == 0 or leg_index == 2 else 0.235, base_leg_y + lift, base_leg_z + swing * 0.075)
			leg.rotation.x = cos(phase) * 0.19 * gait
		if paw != null:
			paw.position = Vector3(-0.23 if leg_index == 0 or leg_index == 2 else 0.23, base_paw_y + lift, base_paw_z + swing * 0.075)
			paw.rotation.x = cos(phase) * 0.12 * gait


func _process(delta: float) -> void:
	idle_time += delta
	if _delivery_reaction_active:
		_process_delivery_reaction(delta)
		return

	showcase_visit_cooldown = maxf(0.0, showcase_visit_cooldown - delta)
	if _showcase_inspecting:
		_showcase_inspection_time = maxf(0.0, _showcase_inspection_time - delta)
		if _showcase_inspection_time <= 0.0:
			_showcase_inspecting = false
			_showcase_focus_is_toy = false
			_showcase_look_target = Vector3.ZERO
			showcase_visit_cooldown = randf_range(22.0, 36.0)

	var flat_target := Vector3(wander_target.x, global_position.y, wander_target.z)
	var offset := flat_target - global_position
	if wander_pause > 0.0:
		_current_speed = move_toward(_current_speed, 0.0, delta * 3.6)
		wander_pause = maxf(0.0, wander_pause - delta)
	elif offset.length() < 0.22:
		_current_speed = move_toward(_current_speed, 0.0, delta * 4.0)
		_choose_wander_target()
	else:
		var direction := offset.normalized()
		_current_speed = move_toward(_current_speed, walk_speed, delta * 2.4)
		global_position += direction * _current_speed * delta
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), minf(1.0, delta * 5.0))

	var gait_weight := get_gait_weight()
	_animate_body_and_legs(delta, gait_weight)
	_animate_face_and_tail(delta, gait_weight > 0.12)
