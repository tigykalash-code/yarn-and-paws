extends StaticBody3D

var workshop: Node


func configure(owner: Node) -> void:
	workshop = owner
	add_to_group("interactable")
	add_to_group("sleep_beds")


func get_interaction_text() -> String:
	if workshop != null and is_instance_valid(workshop) and bool(workshop.get("daytime_active")):
		return "Кровать — ночью здесь можно пропустить время до утра"
	return "ПКМ — лечь спать и дождаться утра"


func interact_by(player: Node) -> String:
	if workshop == null or not is_instance_valid(workshop):
		return "Кровать сейчас недоступна."
	if not workshop.has_method("request_player_sleep"):
		return "Сейчас нельзя лечь спать."
	return str(workshop.call("request_player_sleep", player, self))


func interact() -> String:
	var player := get_tree().get_first_node_in_group("players")
	return interact_by(player) if player != null else "Рядом никого нет."
