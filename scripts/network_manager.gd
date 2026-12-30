extends Node

const CHARACTER_APPEARANCE_SCRIPT: Script = preload("res://scripts/character_appearance.gd")

signal status_changed(state: int, message: String)
signal session_started(role: String)
signal session_ended(reason: String)
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)
signal player_profile_updated(peer_id: int, profile: Dictionary)
signal connection_error(message: String)

enum SessionState {
	OFFLINE,
	HOSTING,
	CONNECTING,
	CLIENT
}

const DEFAULT_PORT: int = 2456
const MAX_TOTAL_PLAYERS: int = 4
const MAX_REMOTE_CLIENTS: int = MAX_TOTAL_PLAYERS - 1

var session_state: int = SessionState.OFFLINE
var _enet_peer: ENetMultiplayerPeer
var _local_profile: Dictionary = CHARACTER_APPEARANCE_SCRIPT.get_default_appearance()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func host_game(port: int = DEFAULT_PORT, max_remote_clients: int = MAX_REMOTE_CLIENTS) -> int:
	if session_state != SessionState.OFFLINE:
		disconnect_session("Перезапуск сетевой сессии.")
	if port < 1024 or port > 65535:
		return ERR_INVALID_PARAMETER

	var new_peer := ENetMultiplayerPeer.new()
	var error := new_peer.create_server(port, clampi(max_remote_clients, 1, MAX_REMOTE_CLIENTS))
	if error != OK:
		connection_error.emit("Не удалось создать комнату. Код ошибки: %d." % error)
		return error

	_enet_peer = new_peer
	multiplayer.multiplayer_peer = _enet_peer
	session_state = SessionState.HOSTING
	status_changed.emit(session_state, "Комната создана. Ожидаем игроков.")
	session_started.emit("host")
	player_profile_updated.emit(multiplayer.get_unique_id(), _local_profile.duplicate(true))
	return OK


func join_game(address: String, port: int = DEFAULT_PORT) -> int:
	if session_state != SessionState.OFFLINE:
		disconnect_session("Подключение к другой комнате.")
	var clean_address := address.strip_edges()
	if clean_address.is_empty() or port < 1024 or port > 65535:
		return ERR_INVALID_PARAMETER

	var new_peer := ENetMultiplayerPeer.new()
	var error := new_peer.create_client(clean_address, port)
	if error != OK:
		connection_error.emit("Не удалось начать подключение. Код ошибки: %d." % error)
		return error

	_enet_peer = new_peer
	multiplayer.multiplayer_peer = _enet_peer
	session_state = SessionState.CONNECTING
	status_changed.emit(session_state, "Подключаемся к комнате...")
	return OK


func disconnect_session(reason: String = "Ты покинул комнату.") -> void:
	if session_state == SessionState.OFFLINE:
		return
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_enet_peer = null
	session_state = SessionState.OFFLINE
	status_changed.emit(session_state, "Одиночная игра.")
	session_ended.emit(reason)


func is_session_active() -> bool:
	return session_state == SessionState.HOSTING or session_state == SessionState.CLIENT


func is_host() -> bool:
	return session_state == SessionState.HOSTING


func is_client() -> bool:
	return session_state == SessionState.CLIENT


func get_local_peer_id() -> int:
	return multiplayer.get_unique_id()


func get_connected_peer_count() -> int:
	if not is_session_active():
		return 1
	return multiplayer.get_peers().size() + 1


func get_connected_peer_ids() -> Array[int]:
	var peer_ids: Array[int] = [get_local_peer_id()]
	if is_session_active():
		for peer_id in multiplayer.get_peers():
			if not peer_ids.has(int(peer_id)):
				peer_ids.append(int(peer_id))
	peer_ids.sort()
	return peer_ids


func get_local_ipv4_addresses() -> PackedStringArray:
	var addresses := PackedStringArray()
	for candidate in IP.get_local_addresses():
		var address := str(candidate)
		if address.contains(".") and not address.begins_with("127.") and not address.begins_with("169.254."):
			if not addresses.has(address):
				addresses.append(address)
	return addresses


func get_session_state_name() -> String:
	match session_state:
		SessionState.HOSTING:
			return "Хост"
		SessionState.CONNECTING:
			return "Подключение"
		SessionState.CLIENT:
			return "Клиент"
		_:
			return "Одиночная игра"


func set_local_profile(profile: Dictionary) -> void:
	_local_profile = _sanitize_profile(profile)
	if session_state == SessionState.CLIENT:
		_submit_profile_to_host.rpc_id(1, _local_profile)
	elif session_state == SessionState.HOSTING:
		_broadcast_player_profile.rpc(multiplayer.get_unique_id(), _local_profile)


func get_local_profile() -> Dictionary:
	return _local_profile.duplicate(true)


@rpc("any_peer", "call_remote", "reliable")
func _submit_profile_to_host(profile: Dictionary) -> void:
	if not is_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 1:
		return
	_broadcast_player_profile.rpc(sender_id, _sanitize_profile(profile))


@rpc("authority", "call_local", "reliable")
func _broadcast_player_profile(peer_id: int, profile: Dictionary) -> void:
	if peer_id <= 0:
		return
	player_profile_updated.emit(peer_id, _sanitize_profile(profile))


func _sanitize_profile(profile: Dictionary) -> Dictionary:
	var defaults: Dictionary = CHARACTER_APPEARANCE_SCRIPT.get_default_appearance()
	var clean: Dictionary = defaults.duplicate(true)
	for key in defaults.keys():
		if not profile.has(key):
			continue
		var value: Variant = profile[key]
		if typeof(value) != typeof(defaults[key]):
			continue
		if value is String and str(value).length() > 32:
			continue
		clean[key] = value
	clean["fur_color"] = clampi(int(clean.get("fur_color", 0)), 0, CHARACTER_APPEARANCE_SCRIPT.get_fur_names().size() - 1)
	clean["eye_color"] = clampi(int(clean.get("eye_color", 0)), 0, CHARACTER_APPEARANCE_SCRIPT.get_eye_color_names().size() - 1)
	if not ["male", "female"].has(str(clean["gender"])):
		clean["gender"] = "male"
	if not ["none", "tuft", "swept", "bun", "curls"].has(str(clean["hairstyle"])):
		clean["hairstyle"] = "tuft"
	if not ["none", "bow", "glasses", "scarf", "flower"].has(str(clean["accessory"])):
		clean["accessory"] = "none"
	if not CHARACTER_APPEARANCE_SCRIPT.get_outfit_ids().has(str(clean["outfit"])):
		clean["outfit"] = "none"
	if not CHARACTER_APPEARANCE_SCRIPT.get_fur_pattern_ids().has(str(clean["fur_pattern"])):
		clean["fur_pattern"] = "none"
	if not CHARACTER_APPEARANCE_SCRIPT.get_eye_shape_ids().has(str(clean["eye_shape"])):
		clean["eye_shape"] = "round"
	if not CHARACTER_APPEARANCE_SCRIPT.get_pupil_shape_ids().has(str(clean["pupil_shape"])):
		clean["pupil_shape"] = "vertical"
	if not CHARACTER_APPEARANCE_SCRIPT.get_tail_style_ids().has(str(clean["tail_style"])):
		clean["tail_style"] = "curved"
	return clean


func _on_peer_connected(peer_id: int) -> void:
	peer_joined.emit(peer_id)
	status_changed.emit(session_state, "Игрок подключился. Игроков: %d/%d." % [get_connected_peer_count(), MAX_TOTAL_PLAYERS])


func _on_peer_disconnected(peer_id: int) -> void:
	peer_left.emit(peer_id)
	status_changed.emit(session_state, "Игрок вышел. Игроков: %d/%d." % [get_connected_peer_count(), MAX_TOTAL_PLAYERS])


func _on_connected_to_server() -> void:
	session_state = SessionState.CLIENT
	status_changed.emit(session_state, "Подключение установлено.")
	session_started.emit("client")
	_submit_profile_to_host.rpc_id(1, _local_profile)


func _on_connection_failed() -> void:
	_enet_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	session_state = SessionState.OFFLINE
	status_changed.emit(session_state, "Не удалось подключиться.")
	connection_error.emit("Соединение не установлено. Проверь адрес и доступность комнаты.")
	session_ended.emit("Подключение не удалось.")


func _on_server_disconnected() -> void:
	_enet_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	session_state = SessionState.OFFLINE
	status_changed.emit(session_state, "Соединение с комнатой потеряно.")
	session_ended.emit("Хост отключился.")
