extends StaticBody3D

var shop_owner: Node
var customer_name: String = "Луна"
var fur_color: Color = Color(0.88, 0.73, 0.56)


func configure(owner: Node, display_name: String, color: Color) -> void:
	shop_owner = owner
	customer_name = display_name
	fur_color = color


func get_interaction_text() -> String:
	if shop_owner == null:
		return "Котик осматривает мастерскую."
	return "ПКМ — предложить игрушку котику %s" % customer_name


func interact() -> String:
	if shop_owner == null or not is_instance_valid(shop_owner):
		return "Котик пока просто осматривается."
	if shop_owner.has_method("sell_toy_to_customer"):
		return str(shop_owner.call("sell_toy_to_customer", self))
	return "Покупатель пока не готов к покупке."

var idle_time: float = 0.0


func _process(delta: float) -> void:
	idle_time += delta

	var body := get_node_or_null("CatBody") as Node3D
	if body != null:
		body.position.y = 0.36 + sin(idle_time * 2.2) * 0.025

	var head := get_node_or_null("CatHead") as Node3D
	if head != null:
		head.rotation.x = sin(idle_time * 1.4) * 0.035

	var tail := get_node_or_null("CatTail") as Node3D
	if tail != null:
		tail.rotation.z = deg_to_rad(-38.0) + sin(idle_time * 2.8) * 0.24
