extends StaticBody3D

var workshop: Node
var visual_id: String = ""
var recipe_id: String = ""
var toy_name: String = "Игрушка"
var quality: String = "Простое"


func configure(owner: Node, item_visual_id: String, item_recipe_id: String, item_name: String, item_quality: String) -> void:
	workshop = owner
	visual_id = item_visual_id
	recipe_id = item_recipe_id
	toy_name = item_name
	quality = item_quality


func get_interaction_text() -> String:
	if workshop == null or not is_instance_valid(workshop):
		return "Готовая вязаная игрушка"
	if str(workshop.get("held_toy_visual_id")) == visual_id:
		return "Игрушка уже у тебя в руках"
	return "ПКМ — взять «%s» (%s)" % [toy_name, quality]


func interact() -> String:
	if workshop == null or not is_instance_valid(workshop):
		return "Эту игрушку сейчас нельзя поднять."
	return str(workshop.call("pick_up_crafted_toy", visual_id))
