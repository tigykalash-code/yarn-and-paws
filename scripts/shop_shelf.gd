extends Area3D

var shop_owner: Node


func get_interaction_text() -> String:
	return "ПКМ — открыть покупки на полке"


func interact() -> String:
	if shop_owner == null or not is_instance_valid(shop_owner):
		return "Сейчас покупки недоступны."
	if shop_owner.has_method("_open_shop_shelf"):
		shop_owner.call("_open_shop_shelf")
		return "Ты подошёл к полке улучшений."
	return "Сейчас покупки недоступны."
