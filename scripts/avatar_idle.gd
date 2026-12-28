extends Node3D

var _elapsed: float = 0.0
var _body: Node3D
var _tail: Node3D
var _body_home: Vector3
var _tail_home_rotation: Vector3


func _ready() -> void:
	_body = get_node_or_null("Body") as Node3D
	_tail = get_node_or_null("Tail") as Node3D
	if _body != null:
		_body_home = _body.position
	if _tail != null:
		_tail_home_rotation = _tail.rotation


func _process(delta: float) -> void:
	_elapsed += delta
	if _body != null and is_instance_valid(_body):
		_body.position.y = _body_home.y + sin(_elapsed * 1.65) * 0.012
		_body.rotation.z = sin(_elapsed * 0.9) * 0.009
	if _tail != null and is_instance_valid(_tail):
		_tail.rotation = _tail_home_rotation
		_tail.rotation.z += sin(_elapsed * 2.45) * 0.095
		_tail.rotation.x += cos(_elapsed * 1.65) * 0.035
