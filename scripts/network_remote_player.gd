extends Node3D

const CHARACTER_APPEARANCE_SCRIPT: Script = preload("res://scripts/character_appearance.gd")

var network_peer_id: int = 1
var player_profile: Dictionary = {}
var avatar_root: Node3D
var name_tag: Label3D


func configure(data: Dictionary) -> void:
	network_peer_id = maxi(1, int(data.get("peer_id", 1)))
	player_profile = _sanitize_profile(data.get("appearance", {}))
	var spawn_position: Variant = data.get("position", Vector3.ZERO)
	if spawn_position is Vector3:
		position = spawn_position
	rotation.y = float(data.get("yaw", 0.0))
	name = "RemotePlayer_%d" % network_peer_id
	set_multiplayer_authority(network_peer_id, true)
	_setup_synchronizer()
	_rebuild_avatar()


func _ready() -> void:
	# The local player's network proxy exists for other peers but stays hidden locally.
	visible = network_peer_id != multiplayer.get_unique_id()


func set_player_profile(profile: Dictionary) -> void:
	player_profile = _sanitize_profile(profile)
	_rebuild_avatar()


func _setup_synchronizer() -> void:
	var synchronizer := get_node_or_null("MultiplayerSynchronizer") as MultiplayerSynchronizer
	if synchronizer == null:
		return
	synchronizer.root_path = NodePath("..")
	synchronizer.replication_interval = 0.05
	var config := SceneReplicationConfig.new()
	for property_path in [NodePath(".:position"), NodePath(".:rotation")]:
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
