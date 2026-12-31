extends StaticBody3D

var workshop: Node
var sitting_position: Vector3
var exit_position: Vector3
var sitting_yaw: float = 0.0


func configure(owner: Node, seat_position: Vector3, stand_position: Vector3, seat_yaw: float = 0.0) -> void:
	workshop = owner
	sitting_position = seat_position
	exit_position = stand_position
	sitting_yaw = seat_yaw
	add_to_group("interactable")
	add_to_group("seat_interactables")


func get_interaction_text() -> String:
	return "ПКМ — сесть за вязальный стол"


func interact_by(player: Node) -> String:
	if workshop == null or not is_instance_valid(workshop):
		return "Стул сейчас недоступен."
	if not workshop.has_method("request_player_seat"):
		return "На этот стул пока нельзя сесть."
	return str(workshop.call("request_player_seat", player, sitting_position, exit_position, sitting_yaw))


func interact() -> String:
	var player := get_tree().get_first_node_in_group("players")
	return interact_by(player) if player != null else "Рядом никого нет."
