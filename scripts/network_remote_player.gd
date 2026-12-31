extends Node3D

const CHARACTER_APPEARANCE_SCRIPT: Script = preload("res://scripts/character_appearance.gd")

const REMOTE_INTERPOLATION_SPEED: float = 15.0
const TELEPORT_SNAP_DISTANCE: float = 6.0

var network_peer_id: int = 1
var player_profile: Dictionary = {}
var network_position: Vector3 = Vector3.ZERO
var network_yaw: float = 0.0
var network_head_pitch: float = 0.0
var network_move_speed: float = 0.0
var network_is_crouching: bool = false
var network_is_seated: bool = false
var network_is_sleeping: bool = false
var network_is_crafting: bool = false
var network_is_grounded: bool = true
var network_held_toy_record: Dictionary = {}
var _network_held_toy_signature: String = ""
var _network_held_toy_visual: Node3D
var avatar_root: Node3D
var name_tag: Label3D
var _applied_crafting_pose: bool = false


func configure(data: Dictionary) -> void:
	network_peer_id = maxi(1, int(data.get("peer_id", 1)))
	player_profile = _sanitize_profile(data.get("appearance", {}))

	var spawn_position: Variant = data.get("position", Vector3.ZERO)
	if spawn_position is Vector3:
		network_position = spawn_position
		position = spawn_position
	network_yaw = float(data.get("yaw", 0.0))
	rotation.y = network_yaw
	network_head_pitch = clampf(float(data.get("head_pitch", 0.0)), deg_to_rad(-86.0), deg_to_rad(86.0))
	network_move_speed = clampf(float(data.get("move_speed", 0.0)), 0.0, 12.0)
	network_is_crouching = bool(data.get("is_crouching", false))
	network_is_seated = bool(data.get("is_seated", false))
	network_is_sleeping = bool(data.get("is_sleeping", false))
	network_is_crafting = bool(data.get("is_crafting", false))
	network_is_grounded = bool(data.get("is_grounded", true))
	var initial_craft_state: Variant = data.get("crafting_state", {})
	if initial_craft_state is Dictionary:
		network_is_crafting = bool(initial_craft_state.get("active", network_is_crafting))
	var held_record: Variant = data.get("held_toy_record", {})
	network_held_toy_record = held_record.duplicate(true) if held_record is Dictionary else {}

	name = "RemotePlayer_%d" % network_peer_id
	add_to_group("network_remote_players")
	set_multiplayer_authority(1, true)
	_setup_synchronizer()
	_rebuild_avatar()


func _ready() -> void:
	visible = network_peer_id != multiplayer.get_unique_id()
	_apply_avatar_state()


func _process(delta: float) -> void:
	# The server is authoritative for every proxy. Both the server and clients
	# interpolate the server-approved snapshots for smooth visual movement.
	var distance_to_target := position.distance_to(network_position)
	if distance_to_target > TELEPORT_SNAP_DISTANCE:
		position = network_position
	else:
		var blend := 1.0 - exp(-REMOTE_INTERPOLATION_SPEED * delta)
		position = position.lerp(network_position, blend)
	rotation.y = lerp_angle(rotation.y, network_yaw, 1.0 - exp(-REMOTE_INTERPOLATION_SPEED * delta))

	_apply_avatar_state()


func set_player_profile(profile: Dictionary) -> void:
	player_profile = _sanitize_profile(profile)
	_rebuild_avatar()
	_apply_avatar_state()


func _setup_synchronizer() -> void:
	var synchronizer := get_node_or_null("MultiplayerSynchronizer") as MultiplayerSynchronizer
	if synchronizer == null:
		return
	synchronizer.root_path = NodePath("..")
	synchronizer.replication_interval = 0.05

	var config := SceneReplicationConfig.new()
	var replicated_properties: Array[NodePath] = [
		NodePath(".:network_position"),
		NodePath(".:network_yaw"),
		NodePath(".:network_head_pitch"),
		NodePath(".:network_move_speed"),
		NodePath(".:network_is_crouching"),
		NodePath(".:network_is_seated"),
		NodePath(".:network_is_sleeping"),
		NodePath(".:network_is_crafting"),
		NodePath(".:network_is_grounded"),
		NodePath(".:network_held_toy_record")
	]
	for property_path in replicated_properties:
		config.add_property(property_path)
		config.property_set_replication_mode(property_path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
		config.property_set_spawn(property_path, true)
	synchronizer.replication_config = config


func _rebuild_avatar() -> void:
	if avatar_root != null and is_instance_valid(avatar_root):
		avatar_root.queue_free()

	var avatar_holder := Node3D.new()
	avatar_holder.name = "Avatar"
	add_child(avatar_holder)
	avatar_root = CHARACTER_APPEARANCE_SCRIPT.create_character(avatar_holder, player_profile, "CharacterAvatar")
	_applied_crafting_pose = false
	_set_avatar_layers(avatar_root, 3)

	if name_tag != null and is_instance_valid(name_tag):
		name_tag.queue_free()
	name_tag = Label3D.new()
	name_tag.name = "PlayerNameTag"
	name_tag.text = "Игрок %d" % network_peer_id
	name_tag.position = Vector3(0.0, 2.08, 0.0)
	name_tag.font_size = 28
	name_tag.outline_size = 5
	name_tag.modulate = Color(1.0, 0.91, 0.72)
	name_tag.outline_modulate = Color(0.18, 0.13, 0.12)
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(name_tag)


func _apply_avatar_state() -> void:
	if avatar_root == null or not is_instance_valid(avatar_root):
		return

	_update_network_held_toy_visual()

	# avatar_idle.gd reads this speed to animate the legs, paws, and body sway.
	avatar_root.set_meta("network_move_speed", network_move_speed)
	avatar_root.set_meta("network_is_grounded", network_is_grounded)
	avatar_root.set_meta("network_is_sleeping", network_is_sleeping)
	avatar_root.position.y = -0.12 if network_is_crouching else 0.0

	# Toggle the crafting/sitting pose only when the state changes, so its
	# built-in animation timer is not reset on every rendered frame.
	var wants_crafting_pose := network_is_seated or network_is_crafting
	if avatar_root.has_method("set_crafting_pose") and _applied_crafting_pose != wants_crafting_pose:
		avatar_root.call("set_crafting_pose", wants_crafting_pose)
		_applied_crafting_pose = wants_crafting_pose

	var head_mesh := avatar_root.get_node_or_null("Body/Head") as Node3D
	if head_mesh != null:
		head_mesh.rotation.x = network_head_pitch * 0.42


func _update_network_held_toy_visual() -> void:
	var visual_id := str(network_held_toy_record.get("visual_id", ""))
	if visual_id == _network_held_toy_signature:
		return
	_network_held_toy_signature = visual_id
	if _network_held_toy_visual != null and is_instance_valid(_network_held_toy_visual):
		_network_held_toy_visual.queue_free()
	_network_held_toy_visual = null
	if visual_id.is_empty():
		return
	var workshop := get_tree().get_first_node_in_group("game_workshop")
	if workshop == null or not workshop.has_method("create_network_held_toy_visual"):
		return
	var visual: Variant = workshop.call("create_network_held_toy_visual", network_held_toy_record, network_peer_id)
	if visual is Node3D:
		_network_held_toy_visual = visual
		_network_held_toy_visual.reparent(self, false)
		_network_held_toy_visual.position = Vector3(0.34, 1.05, -0.42)
		_network_held_toy_visual.rotation = Vector3(deg_to_rad(4.0), deg_to_rad(-12.0), deg_to_rad(-10.0))
		_network_held_toy_visual.scale = Vector3.ONE * 0.38


func set_network_held_toy(record: Dictionary) -> void:
	network_held_toy_record = record.duplicate(true)
	_update_network_held_toy_visual()


func set_network_crafting_state(state: Dictionary) -> void:
	network_is_crafting = bool(state.get("active", false))
	_apply_avatar_state()


func _set_avatar_layers(node: Node, layer_mask: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = layer_mask
	for child in node.get_children():
		_set_avatar_layers(child, layer_mask)


func _sanitize_profile(profile: Variant) -> Dictionary:
	var defaults: Dictionary = CHARACTER_APPEARANCE_SCRIPT.get_default_appearance()
	var clean: Dictionary = defaults.duplicate(true)
	if not (profile is Dictionary):
		return clean
	var incoming: Dictionary = profile
	for key in defaults.keys():
		if incoming.has(key) and typeof(incoming[key]) == typeof(defaults[key]):
			clean[key] = incoming[key]
	return clean
