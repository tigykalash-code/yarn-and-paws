extends StaticBody3D

signal door_state_changed

@onready var door_collision: CollisionShape3D = $CollisionShape3D

var is_open: bool = false
var is_moving: bool = false


func get_interaction_text() -> String:
	if is_open:
		return "Дверь в ангар уже открыта"
	return "ПКМ — открыть дверь в ангар"


func interact() -> String:
	if is_open:
		return "Дверь уже открыта. За ней — гора пряжи!"
	if is_moving:
		return "Дверь открывается..."

	is_open = true
	is_moving = true
	door_state_changed.emit()
	door_collision.set_deferred("disabled", true)

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "rotation:y", deg_to_rad(-105.0), 0.7)
	tween.finished.connect(_on_open_finished)

	return "Дверь открывается. Добро пожаловать в ангар!"


func _on_open_finished() -> void:
	is_moving = false


func restore_open() -> void:
	is_open = true
	is_moving = false
	rotation.y = deg_to_rad(-105.0)
	door_collision.disabled = true


func restore_closed() -> void:
	is_open = false
	is_moving = false
	rotation.y = 0.0
	door_collision.disabled = false
