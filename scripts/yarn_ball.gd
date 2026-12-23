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

	was_collected = true
	collected.emit(yarn_color)
	queue_free()
	return "Моток пряжи добавлен в инвентарь!"
