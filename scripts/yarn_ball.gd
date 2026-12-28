extends RigidBody3D

signal collected(color: Color)

@export var yarn_color: Color = Color(0.9, 0.45, 0.52)
var was_collected: bool = false
var shop_owner: Node
var pile_owner: Node
var pile_index: int = -1


func get_interaction_text() -> String:
	if was_collected:
		return ""
	return "ПКМ — подобрать моток пряжи"


func interact() -> String:
	if was_collected:
		return "Этот моток уже подобран."
	if pile_owner != null and is_instance_valid(pile_owner):
		return str(pile_owner.call("collect_physics_ball", pile_index, self))
	var owner := shop_owner
	if owner == null or not is_instance_valid(owner):
		owner = get_parent()
	if owner != null and owner.has_method("_can_collect_yarn") and not bool(owner.call("_can_collect_yarn")):
		return "Инвентарь заполнен. Освободи место или улучши рюкзак."
	was_collected = true
	if shop_owner != null and is_instance_valid(shop_owner):
		shop_owner.call("_on_yarn_collected", yarn_color)
		shop_owner.call_deferred("_save_game")
	else:
		# Legacy loose-yarn saves are wired to this signal.
		collected.emit(yarn_color)
	queue_free()
	return "Моток пряжи добавлен в инвентарь!"
