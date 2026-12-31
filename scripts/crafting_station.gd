extends StaticBody3D

signal crafting_requested


func _ready() -> void:
	add_to_group("crafting_stations")


func get_interaction_text() -> String:
	return "ПКМ — сесть за вязание"


func interact() -> String:
	crafting_requested.emit()
	return "Подготовь пряжу и свяжи своего первого котика!"
