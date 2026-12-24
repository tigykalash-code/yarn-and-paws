extends RigidBody3D

signal collected(color: Color)

@export var yarn_color: Color = Color(0.9, 0.45, 0.52)
var was_collected: bool = false


func get_interaction_text() -> String:
	if was_collected:
		return ""
	return "ПКМ — взять моток пряжи"


func interact() -> String:
	if was_collected:
		return "Этот моток уже подобран."
	var workshop := get_parent()
	if workshop != null and workshop.has_method("_can_collect_yarn") and not bool(workshop.call("_can_collect_yarn")):
		return "Инвентарь заполнен. Освободи место или улучши рюкзак."

	was_collected = true
	collected.emit(yarn_color)
	queue_free()
	return "Моток пряжи добавлен в инвентарь!"
