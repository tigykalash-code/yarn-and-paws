extends Node

const CHARACTER_APPEARANCE_SCRIPT: Script = preload("res://scripts/character_appearance.gd")

signal status_changed(state: int, message: String)
signal session_started(role: String)
signal session_ended(reason: String)
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)
signal player_profile_updated(peer_id: int, profile: Dictionary)
signal player_motion_received(peer_id: int, state: Dictionary)
signal yarn_pile_ball_collected(peer_id: int, ball_id: int, yarn_color: Color)
signal yarn_pile_state_received(collected_ids: Array)
signal yarn_pile_pickup_rejected(peer_id: int, ball_id: int, reason: String)
signal toy_ownership_changed(peer_id: int, toy_record: Dictionary, is_held: bool)
signal toy_action_rejected(peer_id: int, reason: String)
signal player_rest_action_rejected(reason: String)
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
var _last_motion_received_msec: Dictionary = {}
var _last_authoritative_positions: Dictionary = {}
var _last_authoritative_msec: Dictionary = {}
var _collected_yarn_pile_ids: Dictionary = {}
var _last_authoritative_states: Dictionary = {}
var _held_toy_records_by_peer: Dictionary = {}
var _toy_owner_by_id: Dictionary = {}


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
	for raw_peer_id in _held_toy_records_by_peer.keys():
		var peer_id := int(raw_peer_id)
		_broadcast_toy_ownership.rpc(peer_id, _held_toy_records_by_peer[raw_peer_id], false)
	_held_toy_records_by_peer.clear()
	_toy_owner_by_id.clear()
	_collected_yarn_pile_ids.clear()
	_last_authoritative_states.clear()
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


func submit_local_motion(state: Dictionary) -> void:
	if session_state != SessionState.CLIENT:
		return
	_submit_motion_to_host.rpc_id(1, state)


func request_toy_pickup(visual_id: String) -> String:
	var clean_id := visual_id.strip_edges()
	if clean_id.is_empty() or clean_id.length() > 96:
		return "Не удалось определить игрушку."
	if not is_session_active():
		return "Сетевая комната не активна."
	if is_host():
		return "Игрушка взята." if _server_try_pickup_toy(get_local_peer_id(), clean_id) else "Эту игрушку сейчас нельзя взять."
	if is_client():
		_submit_toy_pickup.rpc_id(1, clean_id)
		return "Запрос на игрушку отправлен хосту."
	return "Сейчас нельзя взять игрушку."


func request_toy_drop() -> String:
	if not is_session_active():
		return "Сетевая комната не активна."
	if is_host():
		return "Игрушка положена на стол." if _server_try_drop_toy(get_local_peer_id()) else "В руках сейчас ничего нет."
	if is_client():
		_submit_toy_drop.rpc_id(1)
		return "Запрос на размещение игрушки отправлен хосту."
	return "Сейчас нельзя положить игрушку."


func get_held_toy_record(peer_id: int) -> Dictionary:
	var record: Variant = _held_toy_records_by_peer.get(peer_id, {})
	return record.duplicate(true) if record is Dictionary else {}


func _get_authoritative_player_position(peer_id: int) -> Variant:
	if peer_id == 1:
		var local_player := get_tree().get_first_node_in_group("players") as Node3D
		return local_player.global_position if local_player != null else null
	var position_value: Variant = _last_authoritative_positions.get(peer_id)
	var last_msec := int(_last_authoritative_msec.get(peer_id, 0))
	if position_value is Vector3 and Time.get_ticks_msec() - last_msec <= 2500:
		return position_value
	return null


@rpc("any_peer", "call_remote", "reliable")
func _submit_toy_pickup(visual_id: String) -> void:
	if not is_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	print("NETWORK_TOY: pickup RPC sender=", sender_id, " id=", visual_id)
	_server_try_pickup_toy(sender_id, visual_id)


func _server_try_pickup_toy(peer_id: int, visual_id: String) -> bool:
	if not is_host() or visual_id.is_empty() or visual_id.length() > 96:
		return false
	if peer_id != 1 and not multiplayer.get_peers().has(peer_id):
		return false
	if _held_toy_records_by_peer.has(peer_id):
		_reject_toy_action(peer_id, "Сначала положи игрушку, которая уже у тебя в руках.")
		return false
	if _toy_owner_by_id.has(visual_id):
		_reject_toy_action(peer_id, "Эту игрушку уже взял другой игрок.")
		return false
	var workshop := get_tree().get_first_node_in_group("game_workshop")
	if workshop == null or not workshop.has_method("get_network_toy_record") or not workshop.has_method("get_network_toy_world_position"):
		print("NETWORK_TOY: reject missing workshop/group")
		_reject_toy_action(peer_id, "Игрушка сейчас недоступна.")
		return false
	var record: Variant = workshop.call("get_network_toy_record", visual_id)
	var toy_position: Variant = workshop.call("get_network_toy_world_position", visual_id)
	if not (record is Dictionary) or record.is_empty():
		print("NETWORK_TOY: reject missing record id=", visual_id, " toys=", workshop.get("crafted_toys"))
		_reject_toy_action(peer_id, "Игрушка не найдена на общем столе.")
		return false
	if not (toy_position is Vector3):
		print("NETWORK_TOY: reject bad toy position id=", visual_id, " value=", toy_position)
		_reject_toy_action(peer_id, "Не удалось определить положение игрушки.")
		return false
	var player_position: Variant = _get_authoritative_player_position(peer_id)
	if not (player_position is Vector3):
		print("NETWORK_TOY: reject missing player position peer=", peer_id, " last=", _last_authoritative_positions.get(peer_id), " age=", Time.get_ticks_msec() - int(_last_authoritative_msec.get(peer_id, 0)))
		_reject_toy_action(peer_id, "Сначала подойди к игрушке.")
		return false
	var distance := (player_position as Vector3).distance_to(toy_position)
	print("NETWORK_TOY: positions peer=", peer_id, " player=", player_position, " toy=", toy_position, " distance=", distance, " record=", record)
	if distance > 6.0:
		_reject_toy_action(peer_id, "Подойди ближе к игрушке, чтобы взять её.")
		return false
	var safe_record: Dictionary = record.duplicate(true)
	safe_record["visual_id"] = visual_id
	_held_toy_records_by_peer[peer_id] = safe_record
	_toy_owner_by_id[visual_id] = peer_id
	_broadcast_toy_ownership.rpc(peer_id, safe_record, true)
	return true


@rpc("any_peer", "call_remote", "reliable")
func _submit_toy_drop() -> void:
	if not is_host():
		return
	_server_try_drop_toy(multiplayer.get_remote_sender_id())


func _server_try_drop_toy(peer_id: int) -> bool:
	if not is_host():
		return false
	var record: Variant = _held_toy_records_by_peer.get(peer_id, {})
	if not (record is Dictionary) or record.is_empty():
		_reject_toy_action(peer_id, "В руках сейчас ничего нет.")
		return false
	_held_toy_records_by_peer.erase(peer_id)
	_toy_owner_by_id.erase(str(record.get("visual_id", "")))
	_broadcast_toy_ownership.rpc(peer_id, record, false)
	return true


func _reject_toy_action(peer_id: int, reason: String) -> void:
	if peer_id == 1:
		toy_action_rejected.emit(peer_id, reason)
	elif multiplayer.get_peers().has(peer_id):
		_notify_toy_action_rejected.rpc_id(peer_id, reason)


@rpc("authority", "call_local", "reliable")
func _broadcast_toy_ownership(peer_id: int, toy_record: Dictionary, is_held: bool) -> void:
	if peer_id > 0 and toy_record is Dictionary:
		toy_ownership_changed.emit(peer_id, toy_record.duplicate(true), is_held)


@rpc("authority", "call_remote", "reliable")
func _notify_toy_action_rejected(reason: String) -> void:
	toy_action_rejected.emit(get_local_peer_id(), reason)


func _release_peer_toy(peer_id: int) -> void:
	if not _held_toy_records_by_peer.has(peer_id):
		return
	var record: Dictionary = _held_toy_records_by_peer[peer_id]
	_held_toy_records_by_peer.erase(peer_id)
	_toy_owner_by_id.erase(str(record.get("visual_id", "")))
	_broadcast_toy_ownership.rpc(peer_id, record, false)


func can_use_seat_position(seat_position: Vector3, requester_peer_id: int = -1) -> bool:
	return not _is_seat_occupied(seat_position, requester_peer_id)


func _find_seat_for_position(position: Vector3) -> Node:
	for seat in get_tree().get_nodes_in_group("seat_interactables"):
		var seat_position: Variant = seat.get("sitting_position")
		if seat_position is Vector3 and position.distance_to(seat_position) <= 0.70:
			return seat
	return null


func _is_seat_occupied(seat_position: Vector3, requester_peer_id: int) -> bool:
	for candidate in get_tree().get_nodes_in_group("players"):
		if candidate == null or not is_instance_valid(candidate):
			continue
		var candidate_peer_id := int(candidate.get("network_peer_id")) if candidate.get("network_peer_id") != null else 1
		if candidate_peer_id == requester_peer_id:
			continue
		if bool(candidate.get("is_seated")) and (candidate as Node3D).global_position.distance_to(seat_position) <= 0.75:
			return true
	for candidate in get_tree().get_nodes_in_group("network_remote_players"):
		if candidate == null or not is_instance_valid(candidate) or int(candidate.get("network_peer_id")) == requester_peer_id:
			continue
		if bool(candidate.get("network_is_seated")):
			var candidate_position: Vector3 = candidate.get("network_position")
			if candidate_position.distance_to(seat_position) <= 0.75:
				return true
	return false


func _validate_rest_pose(peer_id: int, position: Vector3, wants_seat: bool, wants_sleep: bool) -> bool:
	if wants_seat and wants_sleep:
		return false
	if wants_seat:
		var seat := _find_seat_for_position(position)
		if seat == null:
			return false
		var exact_seat_position: Vector3 = seat.get("sitting_position")
		return not _is_seat_occupied(exact_seat_position, peer_id)
	if wants_sleep:
		var workshop := get_tree().get_first_node_in_group("game_workshop")
		if workshop != null and bool(workshop.get("daytime_active")):
			return false
		for bed in get_tree().get_nodes_in_group("sleep_beds"):
			if bed is Node3D and (bed as Node3D).global_position.distance_to(position) <= 1.55:
				return true
		return false
	return true


@rpc("authority", "call_remote", "reliable")
func _notify_rest_action_rejected(reason: String) -> void:
	player_rest_action_rejected.emit(reason)


func request_yarn_pile_collection(ball_id: int) -> String:
	if not is_session_active():
		return "Сетевая комната не активна."
	if ball_id < 0:
		return "Не удалось определить моток."
	if is_host():
		return "Моток подобран!" if _server_try_collect_yarn_pile_ball(get_local_peer_id(), ball_id) else "Не удалось подобрать этот моток."
	if is_client():
		_submit_yarn_pile_collection.rpc_id(1, ball_id)
		return "Запрос на подбор отправлен хосту."
	return "Сейчас нельзя подобрать пряжу."


@rpc("any_peer", "call_remote", "reliable")
func _submit_yarn_pile_collection(ball_id: int) -> void:
	if not is_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	_server_try_collect_yarn_pile_ball(sender_id, ball_id)


func _server_try_collect_yarn_pile_ball(peer_id: int, ball_id: int) -> bool:
	if not is_host() or ball_id < 0:
		return false
	if peer_id != 1 and not multiplayer.get_peers().has(peer_id):
		return false
	var pile := get_tree().get_first_node_in_group("yarn_pile_surface")
	if pile == null or not pile.has_method("is_ball_available") or not pile.has_method("get_ball_global_position") or not pile.has_method("get_ball_color"):
		return false
	if not bool(pile.call("is_ball_available", ball_id)):
		_reject_yarn_pile_pickup(peer_id, ball_id, "Этот моток уже подобрал другой игрок.")
		return false

	var player_position := Vector3.ZERO
	if peer_id == 1:
		var local_player := get_tree().get_first_node_in_group("player") as Node3D
		if local_player == null:
			return false
		player_position = local_player.global_position
	else:
		var last_position: Variant = _last_authoritative_positions.get(peer_id)
		var last_msec := int(_last_authoritative_msec.get(peer_id, 0))
		if not (last_position is Vector3) or Time.get_ticks_msec() - last_msec > 2500:
			_reject_yarn_pile_pickup(peer_id, ball_id, "Сначала подойди ближе к мотку.")
			return false
		player_position = last_position

	var ball_position: Vector3 = pile.call("get_ball_global_position", ball_id)
	# The server checks distance against the last accepted player position,
	# not a position supplied in the pickup request.
	if player_position.distance_to(ball_position) > 7.0:
		_reject_yarn_pile_pickup(peer_id, ball_id, "Подойди ближе к мотку, чтобы поднять его.")
		return false

	var yarn_color: Color = pile.call("get_ball_color", ball_id)
	_collected_yarn_pile_ids[ball_id] = true
	_broadcast_yarn_pile_ball_collected.rpc(peer_id, ball_id, yarn_color)
	return true


func _reject_yarn_pile_pickup(peer_id: int, ball_id: int, reason: String) -> void:
	if peer_id == 1:
		yarn_pile_pickup_rejected.emit(peer_id, ball_id, reason)
	elif multiplayer.get_peers().has(peer_id):
		_notify_yarn_pile_pickup_rejected.rpc_id(peer_id, ball_id, reason)


@rpc("authority", "call_local", "reliable")
func _broadcast_yarn_pile_ball_collected(peer_id: int, ball_id: int, yarn_color: Color) -> void:
	if peer_id <= 0 or ball_id < 0:
		return
	yarn_pile_ball_collected.emit(peer_id, ball_id, yarn_color)


@rpc("authority", "call_remote", "reliable")
func _notify_yarn_pile_pickup_rejected(ball_id: int, reason: String) -> void:
	yarn_pile_pickup_rejected.emit(get_local_peer_id(), ball_id, reason)


func send_yarn_pile_state_to_peer(peer_id: int) -> void:
	if not is_host() or peer_id <= 1 or not multiplayer.get_peers().has(peer_id):
		return
	var pile := get_tree().get_first_node_in_group("yarn_pile_surface")
	if pile == null or not pile.has_method("get_save_record"):
		return
	var record: Dictionary = pile.call("get_save_record")
	var collected_ids: Array = record.get("collected_indices", [])
	_receive_yarn_pile_state.rpc_id(peer_id, collected_ids)


@rpc("authority", "call_remote", "reliable")
func _receive_yarn_pile_state(collected_ids: Array) -> void:
	yarn_pile_state_received.emit(collected_ids.duplicate())


@rpc("any_peer", "call_remote", "unreliable")
func _submit_motion_to_host(state: Dictionary) -> void:
	if not is_host() or not (state is Dictionary):
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 1 or not multiplayer.get_peers().has(sender_id):
		return

	var now_msec := Time.get_ticks_msec()
	var previous_packet_msec := int(_last_motion_received_msec.get(sender_id, 0))
	if previous_packet_msec > 0 and now_msec - previous_packet_msec < 30:
		return

	var position_value: Variant = state.get("position")
	if not (position_value is Vector3):
		return
	var requested_position: Vector3 = position_value
	if not (is_finite(requested_position.x) and is_finite(requested_position.y) and is_finite(requested_position.z)):
		return
	if absf(requested_position.x) > 300.0 or absf(requested_position.z) > 300.0 or requested_position.y < -4.0 or requested_position.y > 50.0:
		return

	var requested_speed := float(state.get("move_speed", -1.0))
	if not is_finite(requested_speed) or requested_speed < 0.0 or requested_speed > 8.0:
		return

	var wants_seat := bool(state.get("is_seated", false))
	var wants_sleep := bool(state.get("is_sleeping", false))
	var previous_state: Dictionary = _last_authoritative_states.get(sender_id, {})
	var was_resting := bool(previous_state.get("is_seated", false)) or bool(previous_state.get("is_sleeping", false))
	var wants_resting := wants_seat or wants_sleep
	if wants_resting and not _validate_rest_pose(sender_id, requested_position, wants_seat, wants_sleep):
		_notify_rest_action_rejected.rpc_id(sender_id, "Это место уже занято или нельзя здесь отдыхать.")
		return

	var previous_position_value: Variant = _last_authoritative_positions.get(sender_id)
	if previous_position_value is Vector3:
		var previous_position: Vector3 = previous_position_value
		var previous_msec := int(_last_authoritative_msec.get(sender_id, now_msec))
		var elapsed := maxf(0.03, float(now_msec - previous_msec) / 1000.0)
		var max_distance := maxf(1.25, elapsed * 8.5 + 0.40)
		if not was_resting and wants_resting:
			max_distance = 6.0
		elif was_resting and not wants_resting:
			max_distance = 3.5
		if previous_position.distance_to(requested_position) > max_distance:
			return

	var yaw := float(state.get("yaw", 0.0))
	var head_pitch := float(state.get("head_pitch", 0.0))
	if not (is_finite(yaw) and is_finite(head_pitch)):
		return

	var safe_state := {
		"position": requested_position,
		"yaw": wrapf(yaw, -PI, PI),
		"head_pitch": clampf(head_pitch, deg_to_rad(-86.0), deg_to_rad(86.0)),
		"move_speed": requested_speed,
		"is_crouching": bool(state.get("is_crouching", false)),
		"is_seated": wants_seat,
		"is_sleeping": wants_sleep,
		"is_grounded": bool(state.get("is_grounded", true))
	}
	_last_motion_received_msec[sender_id] = now_msec
	_last_authoritative_positions[sender_id] = requested_position
	_last_authoritative_msec[sender_id] = now_msec
	_last_authoritative_states[sender_id] = safe_state.duplicate(true)
	player_motion_received.emit(sender_id, safe_state)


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
	_release_peer_toy(peer_id)
	_last_authoritative_states.erase(peer_id)
	_last_motion_received_msec.erase(peer_id)
	_last_authoritative_positions.erase(peer_id)
	_last_authoritative_msec.erase(peer_id)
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
