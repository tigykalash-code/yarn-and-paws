extends StaticBody3D

var shop_owner: Node


func get_interaction_text() -> String:
	return "ПКМ — изменить внешность"


func interact() -> String:
	if shop_owner != null and is_instance_valid(shop_owner) and shop_owner.has_method("open_character_editor_from_mirror"):
		shop_owner.call("open_character_editor_from_mirror")
		return "Открылся редактор персонажа."
	return "Зеркало мастерской пока не настроено."
