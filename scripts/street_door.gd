extends StaticBody3D

signal door_state_changed

@onready var door_collision: CollisionShape3D = $CollisionShape3D

var is_open: bool = false
var is_moving: bool = false


func get_interaction_text() -> String:
	if is_moving:
		return "Дверь на улицу открывается..." if is_open else "Дверь на улицу закрывается..."
	if is_open:
		return "ПКМ — закрыть дверь на улицу"
	return "ПКМ — выйти в сад"


func interact() -> String:
	if is_moving:
		return "Подожди, дверь ещё движется."

	var opening := not is_open
	AudioManager.play_sound("door_open" if opening else "door_close", "Effects", -4.0)
	is_open = opening
	is_moving = true
	door_state_changed.emit()
	# Restore the door's collider after movement so it remains interactable from either side.
	door_collision.set_deferred("disabled", true)

	var target_angle := deg_to_rad(105.0) if opening else 0.0
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "rotation:y", target_angle, 0.7)
	tween.finished.connect(_on_motion_finished)

	if opening:
		return "Свежий воздух! Добро пожаловать в сад."
	return "Дверь в сад закрывается."


func _on_motion_finished() -> void:
	is_moving = false
	door_collision.set_deferred("disabled", false)


func restore_open() -> void:
	is_open = true
	is_moving = false
	rotation.y = deg_to_rad(105.0)
	door_collision.disabled = false


func restore_closed() -> void:
	is_open = false
	is_moving = false
	rotation.y = 0.0
	door_collision.disabled = false
