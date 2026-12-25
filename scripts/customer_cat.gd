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
var showcase_visit_cooldown: float = 15.0
var walking_to_showcase: bool = false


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
	showcase_visit_cooldown = randf_range(12.0, 22.0)
	walking_to_showcase = false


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


func _choose_wander_target() -> void:
	if walking_to_showcase:
		walking_to_showcase = false
		showcase_visit_cooldown = randf_range(24.0, 42.0)
		wander_pause = randf_range(4.0, 7.0)
		return
	var showcase_available := shop_owner != null and is_instance_valid(shop_owner) and bool(shop_owner.get("has_showcase"))
	if showcase_available and showcase_visit_cooldown <= 0.0 and randf() < 0.34:
		wander_target = Vector3(randf_range(4.25, 5.75), 0.0, 7.9)
		walking_to_showcase = true
		wander_pause = 0.0
		return
	wander_target = Vector3(randf_range(-7.5, 7.5), 0.0, randf_range(8.6, 37.0))
	wander_pause = randf_range(1.2, 3.0)


func _process(delta: float) -> void:
	idle_time += delta
	showcase_visit_cooldown = maxf(0.0, showcase_visit_cooldown - delta)
	var body := get_node_or_null("CatBody") as Node3D
	if body != null:
		body.position.y = 0.36 + sin(idle_time * 2.2) * 0.025
	var head := get_node_or_null("CatHead") as Node3D
	if head != null:
		head.rotation.x = sin(idle_time * 1.4) * 0.035
	var tail := get_node_or_null("CatTail") as Node3D
	if tail != null:
		tail.rotation.z = deg_to_rad(-86.0) + sin(idle_time * 2.8) * 0.07

	if wander_pause > 0.0:
		wander_pause = maxf(0.0, wander_pause - delta)
		return
	var flat_target := Vector3(wander_target.x, global_position.y, wander_target.z)
	var offset := flat_target - global_position
	if offset.length() < 0.22:
		_choose_wander_target()
		return
	var direction := offset.normalized()
	global_position += direction * walk_speed * delta
	global_position.x = clampf(global_position.x, -8.0, 8.0)
	global_position.z = clampf(global_position.z, 7.55, 39.0)
	rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), minf(1.0, delta * 5.0))
