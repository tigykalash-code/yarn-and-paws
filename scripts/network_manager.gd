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
signal crafting_state_changed(peer_id: int, state: Dictionary)
signal crafting_action_rejected(peer_id: int, reason: String)
signal connection_error(message: String)
signal shared_story_state_changed(state: Dictionary)
signal shared_story_action_rejected(peer_id: int, reason: String)
signal customer_order_state_changed(state: Dictionary)
signal customer_sale_completed(peer_id: int, toy_record: Dictionary, result: Dictionary)
signal customer_sale_rejected(peer_id: int, reason: String)
signal shared_golden_state_changed(state: Dictionary)
signal golden_action_rejected(peer_id: int, reason: String)

const STORY_NOTE_IDS: Array[String] = ["workshop_letter", "warehouse_log"]
const STORY_RUMOR_PERSONALITIES: Array[String] = ["Мечтатель", "Коллекционер", "Практик", "Перфекционист", "Весельчак", "Модница"]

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
var _player_yarn_colors: Dictionary = {}
var _craft_sessions_by_peer: Dictionary = {}
var _last_craft_stitch_msec: Dictionary = {}
var _shared_story_state: Dictionary = {
	"story_step": 0,
	"story_notes_found": [],
	"story_rumors_heard": []
}
var _shared_customer_order_state: Dictionary = {
	"orders_resolved": 0,
	"pending_order_queue": [],
	"active_order": {},
	"active_order_position": Vector3.ZERO,
	"customer_time_left": 0.0,
	"customer_spawn_cooldown": 0.0,
	"day_cycle_phase": 10.0 / 24.0,
	"daytime_active": true,
	"coins": 0,
	"customers_served": 0,
	"shop_reputation": 0,
	"shop_rating_total": 0,
	"shop_rating_count": 0,
	"bad_reviews": 0,
	"recent_orders": []
}
var _shared_golden_state: Dictionary = {
	"hatch_open": false,
	"collected_ids": [],
	"yarn_used": false,
	"sweater_knitted": false,
	"stitch_count": 0,
	"accurate_stitch_count": 0,
	"attempt_serial": 0,
	"last_attempt_accuracy": 0,
	"last_attempt_success": false
}
var _last_golden_stitch_msec: Dictionary = {}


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
	_player_yarn_colors.clear()
	_craft_sessions_by_peer.clear()
	_last_craft_stitch_msec.clear()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_enet_peer = null
	session_state = SessionState.OFFLINE
	status_changed.emit(session_state, "Одиночная игра.")
	session_ended.emit(reason)
	_shared_story_state = {"story_step": 0, "story_notes_found": [], "story_rumors_heard": []}
	_shared_golden_state = _sanitize_shared_golden_state({})
	_last_golden_stitch_msec.clear()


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




func get_shared_story_state() -> Dictionary:
	return _shared_story_state.duplicate(true)


func initialize_shared_story_state(state: Dictionary) -> void:
	if not is_host():
		return
	_shared_story_state = _sanitize_shared_story_state(state)
	_broadcast_shared_story_state.rpc(_shared_story_state)


func request_shared_story_state() -> void:
	if is_client():
		_request_shared_story_state.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _request_shared_story_state() -> void:
	if not is_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id > 1 and multiplayer.get_peers().has(sender_id):
		_send_shared_story_state_to_peer(sender_id)


func _send_shared_story_state_to_peer(peer_id: int) -> void:
	if not is_host() or peer_id <= 1 or not multiplayer.get_peers().has(peer_id):
		return
	_receive_shared_story_state.rpc_id(peer_id, _shared_story_state)


@rpc("authority", "call_remote", "reliable")
func _receive_shared_story_state(state: Dictionary) -> void:
	_shared_story_state = _sanitize_shared_story_state(state)
	shared_story_state_changed.emit(get_shared_story_state())


@rpc("authority", "call_local", "reliable")
func _broadcast_shared_story_state(state: Dictionary) -> void:
	_shared_story_state = _sanitize_shared_story_state(state)
	shared_story_state_changed.emit(get_shared_story_state())


func _sanitize_shared_story_state(state: Dictionary) -> Dictionary:
	var clean: Dictionary = {
		"story_step": clampi(int(state.get("story_step", 0)), 0, 7),
		"story_notes_found": [],
		"story_rumors_heard": []
	}
	var raw_notes: Variant = state.get("story_notes_found", [])
	if raw_notes is Array:
		for raw_note in raw_notes:
			var note_id := str(raw_note)
			if STORY_NOTE_IDS.has(note_id) and not clean["story_notes_found"].has(note_id):
				clean["story_notes_found"].append(note_id)
	var raw_rumors: Variant = state.get("story_rumors_heard", [])
	if raw_rumors is Array:
		for raw_rumor in raw_rumors:
			if not (raw_rumor is Dictionary):
				continue
			var personality := str(raw_rumor.get("personality", ""))
			var customer_name := str(raw_rumor.get("customer", "Котик")).strip_edges()
			var rumor_line := str(raw_rumor.get("line", "")).strip_edges()
			if not STORY_RUMOR_PERSONALITIES.has(personality) or rumor_line.is_empty() or rumor_line.length() > 360:
				continue
			if customer_name.is_empty() or customer_name.length() > 48:
				customer_name = "Котик"
			var already_heard := false
			for existing_rumor in clean["story_rumors_heard"]:
				if str(existing_rumor.get("personality", "")) == personality:
					already_heard = true
					break
			if not already_heard:
				clean["story_rumors_heard"].append({
					"personality": personality,
					"customer": customer_name,
					"line": rumor_line
				})
	if int(clean["story_step"]) == 3 and clean["story_notes_found"].size() >= STORY_NOTE_IDS.size() and clean["story_rumors_heard"].size() >= 2:
		clean["story_step"] = 4
	return clean


func set_shared_story_step(next_step: int) -> void:
	if not is_host():
		return
	var requested_step := clampi(next_step, 0, 7)
	if requested_step <= int(_shared_story_state.get("story_step", 0)):
		return
	_shared_story_state["story_step"] = requested_step
	_broadcast_shared_story_state.rpc(_shared_story_state)


func request_story_note_read(note_id: String) -> String:
	if not is_session_active():
		return "Сетевая комната не активна."
	if not STORY_NOTE_IDS.has(note_id):
		return "На бумаге не осталось понятных слов."
	if is_host():
		return "Записка добавлена в общий дневник." if _server_record_story_note(get_local_peer_id(), note_id) else "Не удалось прочитать эту записку."
	if is_client():
		_submit_story_note_read.rpc_id(1, note_id)
		return "Запрос на чтение отправлен хосту."
	return "Сейчас нельзя прочитать записку."


@rpc("any_peer", "call_remote", "reliable")
func _submit_story_note_read(note_id: String) -> void:
	if not is_host():
		return
	_server_record_story_note(multiplayer.get_remote_sender_id(), note_id)


func _server_record_story_note(peer_id: int, note_id: String) -> bool:
	if not is_host() or not STORY_NOTE_IDS.has(note_id):
		return false
	if peer_id != 1 and not multiplayer.get_peers().has(peer_id):
		return false
	if int(_shared_story_state.get("story_step", 0)) < 3:
		_reject_story_action(peer_id, "Сначала нужно узнать легенду о золотом клубке.")
		return false
	if _shared_story_state["story_notes_found"].has(note_id):
		_reject_story_action(peer_id, "Эта записка уже переписана в общий дневник.")
		return false
	var note_node: Node3D
	for candidate in get_tree().get_nodes_in_group("story_notes"):
		if candidate is Node3D and str(candidate.get("note_id")) == note_id:
			note_node = candidate as Node3D
			break
	if note_node == null:
		_reject_story_action(peer_id, "Записка сейчас недоступна.")
		return false
	var player_position: Variant = _get_authoritative_player_position(peer_id)
	if not (player_position is Vector3) or (player_position as Vector3).distance_to(note_node.global_position) > 5.5:
		_reject_story_action(peer_id, "Подойди ближе к записке, чтобы прочитать её.")
		return false
	_shared_story_state["story_notes_found"].append(note_id)
	_publish_shared_story_clues()
	return true


func request_story_rumor() -> String:
	if not is_session_active():
		return "Сетевая комната не активна."
	if is_host():
		return "Слух добавлен в общий дневник." if _server_record_story_rumor(get_local_peer_id()) else "Пока не удалось услышать новый слух."
	if is_client():
		_submit_story_rumor_request.rpc_id(1)
		return "Просьба поговорить с котиком отправлена хосту."
	return "Сейчас нельзя поговорить с котиком."


@rpc("any_peer", "call_remote", "reliable")
func _submit_story_rumor_request() -> void:
	if not is_host():
		return
	_server_record_story_rumor(multiplayer.get_remote_sender_id())


func _server_record_story_rumor(peer_id: int) -> bool:
	if not is_host() or (peer_id != 1 and not multiplayer.get_peers().has(peer_id)):
		return false
	if int(_shared_story_state.get("story_step", 0)) < 3:
		_reject_story_action(peer_id, "Сначала нужно узнать легенду о золотом клубке.")
		return false
	var player_position: Variant = _get_authoritative_player_position(peer_id)
	if not (player_position is Vector3):
		_reject_story_action(peer_id, "Не удалось определить твоё положение.")
		return false
	var closest_customer: Node
	var closest_distance := 7.5
	for candidate in get_tree().get_nodes_in_group("customers"):
		if candidate == null or not is_instance_valid(candidate) or not candidate.has_method("get_story_rumor_line"):
			continue
		var personality := str(candidate.get("personality_name"))
		if not STORY_RUMOR_PERSONALITIES.has(personality):
			continue
		var already_heard := false
		for rumor in _shared_story_state["story_rumors_heard"]:
			if str(rumor.get("personality", "")) == personality:
				already_heard = true
				break
		if already_heard:
			continue
		var distance := (candidate as Node3D).global_position.distance_to(player_position as Vector3)
		if distance <= closest_distance:
			closest_distance = distance
			closest_customer = candidate
	if closest_customer == null:
		_reject_story_action(peer_id, "Подойди к котику, с которым ещё не обсуждали легенду.")
		return false
	var rumor_line := str(closest_customer.call("get_story_rumor_line"))
	if rumor_line.is_empty():
		_reject_story_action(peer_id, "Котик пока не вспомнил ничего о золотой нити.")
		return false
	_shared_story_state["story_rumors_heard"].append({
		"personality": str(closest_customer.get("personality_name")),
		"customer": str(closest_customer.get("customer_name")),
		"line": rumor_line
	})
	if closest_customer.has_method("say_dialogue_line"):
		closest_customer.call("say_dialogue_line", rumor_line, 7.0, "surprised")
	_publish_shared_story_clues()
	return true


func _publish_shared_story_clues() -> void:
	if not is_host():
		return
	if int(_shared_story_state.get("story_step", 0)) == 3:
		if _shared_story_state["story_notes_found"].size() >= STORY_NOTE_IDS.size() and _shared_story_state["story_rumors_heard"].size() >= 2:
			_shared_story_state["story_step"] = 4
	_broadcast_shared_story_state.rpc(_shared_story_state)


func _reject_story_action(peer_id: int, reason: String) -> void:
	if peer_id == 1:
		shared_story_action_rejected.emit(peer_id, reason)
	elif multiplayer.get_peers().has(peer_id):
		_notify_story_action_rejected.rpc_id(peer_id, reason)


@rpc("authority", "call_remote", "reliable")
func _notify_story_action_rejected(reason: String) -> void:
	shared_story_action_rejected.emit(get_local_peer_id(), reason)


func get_shared_golden_state() -> Dictionary:
	return _shared_golden_state.duplicate(true)


func initialize_shared_golden_state(state: Dictionary) -> void:
	if not is_host():
		return
	_shared_golden_state = _sanitize_shared_golden_state(state)
	_broadcast_shared_golden_state.rpc(_shared_golden_state)


func request_shared_golden_state() -> void:
	if is_client():
		_request_shared_golden_state.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _request_shared_golden_state() -> void:
	if not is_host():
		return
	_send_shared_golden_state_to_peer(multiplayer.get_remote_sender_id())


func _send_shared_golden_state_to_peer(peer_id: int) -> void:
	if not is_host() or peer_id <= 1 or not multiplayer.get_peers().has(peer_id):
		return
	_receive_shared_golden_state.rpc_id(peer_id, _shared_golden_state)


@rpc("authority", "call_remote", "reliable")
func _receive_shared_golden_state(state: Dictionary) -> void:
	_shared_golden_state = _sanitize_shared_golden_state(state)
	shared_golden_state_changed.emit(get_shared_golden_state())


@rpc("authority", "call_local", "reliable")
func _broadcast_shared_golden_state(state: Dictionary) -> void:
	_shared_golden_state = _sanitize_shared_golden_state(state)
	shared_golden_state_changed.emit(get_shared_golden_state())


func _sanitize_shared_golden_state(state: Dictionary) -> Dictionary:
	var clean: Dictionary = {
		"hatch_open": bool(state.get("hatch_open", false)),
		"collected_ids": [],
		"yarn_used": bool(state.get("yarn_used", false)),
		"sweater_knitted": bool(state.get("sweater_knitted", false)),
		"stitch_count": clampi(int(state.get("stitch_count", 0)), 0, 100),
		"accurate_stitch_count": clampi(int(state.get("accurate_stitch_count", 0)), 0, 100),
		"attempt_serial": clampi(int(state.get("attempt_serial", 0)), 0, 1000000),
		"last_attempt_accuracy": clampi(int(state.get("last_attempt_accuracy", 0)), 0, 100),
		"last_attempt_success": bool(state.get("last_attempt_success", false))
	}
	var raw_ids: Variant = state.get("collected_ids", [])
	if raw_ids is Array:
		for raw_id in raw_ids:
			var yarn_id := int(raw_id)
			if yarn_id >= 0 and yarn_id < 5 and not clean["collected_ids"].has(yarn_id):
				clean["collected_ids"].append(yarn_id)
	clean["collected_ids"].sort()
	if bool(clean["sweater_knitted"]):
		clean["yarn_used"] = true
		clean["collected_ids"].clear()
		clean["stitch_count"] = 100
		clean["last_attempt_success"] = true
	elif bool(clean["yarn_used"]):
		clean["collected_ids"].clear()
	return clean


func request_golden_hatch_open() -> String:
	if not is_session_active():
		return "Сетевая комната не активна."
	if is_host():
		return "Люк открыт!" if _server_try_open_golden_hatch(get_local_peer_id()) else "Не удалось открыть люк."
	if is_client():
		_submit_golden_hatch_open.rpc_id(1)
		return "Запрос на открытие люка отправлен хосту."
	return "Сейчас нельзя открыть люк."


@rpc("any_peer", "call_remote", "reliable")
func _submit_golden_hatch_open() -> void:
	if is_host():
		_server_try_open_golden_hatch(multiplayer.get_remote_sender_id())


func _server_try_open_golden_hatch(peer_id: int) -> bool:
	if not is_host() or (peer_id != 1 and not multiplayer.get_peers().has(peer_id)):
		return false
	if int(_shared_story_state.get("story_step", 0)) < 4:
		_reject_golden_action(peer_id, "Сначала собери все подсказки о золотой нити.")
		return false
	var workshop := get_tree().get_first_node_in_group("game_workshop")
	if workshop == null or not workshop.has_method("get_network_golden_hatch_position"):
		_reject_golden_action(peer_id, "Тайный люк пока недоступен.")
		return false
	var hatch_position: Variant = workshop.call("get_network_golden_hatch_position")
	var player_position: Variant = _get_authoritative_player_position(peer_id)
	if not (hatch_position is Vector3) or not (player_position is Vector3) or (player_position as Vector3).distance_to(hatch_position as Vector3) > 5.0:
		_reject_golden_action(peer_id, "Подойди ближе к тайному люку.")
		return false
	if bool(_shared_golden_state.get("hatch_open", false)):
		return true
	_shared_golden_state["hatch_open"] = true
	_broadcast_shared_golden_state.rpc(_shared_golden_state)
	return true


func request_golden_yarn_collection(yarn_index: int) -> String:
	if not is_session_active() or yarn_index < 0 or yarn_index >= 5:
		return "Золотой моток сейчас недоступен."
	if is_host():
		return "Золотой моток подобран!" if _server_try_collect_golden_yarn(get_local_peer_id(), yarn_index) else "Не удалось подобрать золотой моток."
	if is_client():
		_submit_golden_yarn_collection.rpc_id(1, yarn_index)
		return "Запрос на подбор золотого мотка отправлен хосту."
	return "Сейчас нельзя подобрать золотой моток."


@rpc("any_peer", "call_remote", "reliable")
func _submit_golden_yarn_collection(yarn_index: int) -> void:
	if is_host():
		_server_try_collect_golden_yarn(multiplayer.get_remote_sender_id(), yarn_index)


func _server_try_collect_golden_yarn(peer_id: int, yarn_index: int) -> bool:
	if not is_host() or yarn_index < 0 or yarn_index >= 5:
		return false
	if peer_id != 1 and not multiplayer.get_peers().has(peer_id):
		return false
	if not bool(_shared_golden_state.get("hatch_open", false)) or bool(_shared_golden_state.get("yarn_used", false)):
		_reject_golden_action(peer_id, "Золотые мотки пока недоступны.")
		return false
	var collected_ids: Array = _shared_golden_state.get("collected_ids", [])
	if collected_ids.has(yarn_index):
		_reject_golden_action(peer_id, "Этот золотой моток уже подобрал другой игрок.")
		return false
	var workshop := get_tree().get_first_node_in_group("game_workshop")
	if workshop == null or not workshop.has_method("get_network_golden_yarn_position"):
		_reject_golden_action(peer_id, "Золотой моток сейчас недоступен.")
		return false
	var item_position: Variant = workshop.call("get_network_golden_yarn_position", yarn_index)
	var player_position: Variant = _get_authoritative_player_position(peer_id)
	if not (item_position is Vector3) or not (player_position is Vector3) or (player_position as Vector3).distance_to(item_position as Vector3) > 4.0:
		_reject_golden_action(peer_id, "Подойди ближе к золотому мотку, чтобы поднять его.")
		return false
	collected_ids.append(yarn_index)
	collected_ids.sort()
	_shared_golden_state["collected_ids"] = collected_ids
	_broadcast_shared_golden_state.rpc(_shared_golden_state)
	if collected_ids.size() >= 5:
		set_shared_story_step(5)
	return true


func request_golden_sweater_stitch(precise_stitch: bool) -> String:
	if not is_session_active():
		return "Сетевая комната не активна."
	if is_host():
		return "Петля связана!" if _server_apply_golden_sweater_stitch(get_local_peer_id(), precise_stitch) else "Не удалось связать петлю."
	if is_client():
		_submit_golden_sweater_stitch.rpc_id(1, precise_stitch)
		return "Запрос на петлю отправлен хосту."
	return "Сейчас нельзя вязать золотой свитер."


@rpc("any_peer", "call_remote", "reliable")
func _submit_golden_sweater_stitch(precise_stitch: bool) -> void:
	if is_host():
		_server_apply_golden_sweater_stitch(multiplayer.get_remote_sender_id(), precise_stitch)


func _server_apply_golden_sweater_stitch(peer_id: int, precise_stitch: bool) -> bool:
	if not is_host() or (peer_id != 1 and not multiplayer.get_peers().has(peer_id)):
		return false
	if bool(_shared_golden_state.get("yarn_used", false)) or bool(_shared_golden_state.get("sweater_knitted", false)):
		_reject_golden_action(peer_id, "Золотой свитер уже связан.")
		return false
	if _shared_golden_state.get("collected_ids", []).size() < 5:
		_reject_golden_action(peer_id, "Для золотого свитера нужно собрать все пять золотых мотков.")
		return false
	var player_position: Variant = _get_authoritative_player_position(peer_id)
	if not (player_position is Vector3) or not _is_near_crafting_station(player_position as Vector3):
		_reject_golden_action(peer_id, "Подойди к вязальному столу, чтобы вязать золотой свитер.")
		return false
	var now_msec := Time.get_ticks_msec()
	var previous_stitch_msec := int(_last_golden_stitch_msec.get(peer_id, 0))
	if previous_stitch_msec > 0 and now_msec - previous_stitch_msec < 70:
		return false
	_last_golden_stitch_msec[peer_id] = now_msec
	_shared_golden_state["stitch_count"] = int(_shared_golden_state.get("stitch_count", 0)) + 1
	if precise_stitch:
		_shared_golden_state["accurate_stitch_count"] = int(_shared_golden_state.get("accurate_stitch_count", 0)) + 1
	if int(_shared_golden_state["stitch_count"]) >= 100:
		var accurate_count := int(_shared_golden_state["accurate_stitch_count"])
		_shared_golden_state["attempt_serial"] = int(_shared_golden_state.get("attempt_serial", 0)) + 1
		_shared_golden_state["last_attempt_accuracy"] = accurate_count
		if accurate_count >= 50:
			_shared_golden_state["yarn_used"] = true
			_shared_golden_state["sweater_knitted"] = true
			_shared_golden_state["collected_ids"] = []
			_shared_golden_state["stitch_count"] = 100
			_shared_golden_state["last_attempt_success"] = true
		else:
			_shared_golden_state["stitch_count"] = 0
			_shared_golden_state["accurate_stitch_count"] = 0
			_shared_golden_state["last_attempt_success"] = false
	_broadcast_shared_golden_state.rpc(_shared_golden_state)
	if bool(_shared_golden_state.get("sweater_knitted", false)):
		set_shared_story_step(6)
	return true


func _reject_golden_action(peer_id: int, reason: String) -> void:
	if peer_id == 1:
		golden_action_rejected.emit(peer_id, reason)
	elif multiplayer.get_peers().has(peer_id):
		_notify_golden_action_rejected.rpc_id(peer_id, reason)


@rpc("authority", "call_remote", "reliable")
func _notify_golden_action_rejected(reason: String) -> void:
	golden_action_rejected.emit(get_local_peer_id(), reason)
func get_shared_customer_order_state() -> Dictionary:

func get_shared_customer_order_state() -> Dictionary:
	return _shared_customer_order_state.duplicate(true)


func publish_customer_order_state(state: Dictionary) -> void:
	if not is_host():
		return
	_shared_customer_order_state = _sanitize_customer_order_state(state)
	_broadcast_customer_order_state.rpc(_shared_customer_order_state)


func request_customer_order_state() -> void:
	if is_client():
		_request_customer_order_state.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _request_customer_order_state() -> void:
	if not is_host():
		return
	_send_customer_order_state_to_peer(multiplayer.get_remote_sender_id())


func _send_customer_order_state_to_peer(peer_id: int) -> void:
	if not is_host() or peer_id <= 1 or not multiplayer.get_peers().has(peer_id):
		return
	_receive_customer_order_state.rpc_id(peer_id, _shared_customer_order_state)


@rpc("authority", "call_remote", "reliable")
func _receive_customer_order_state(state: Dictionary) -> void:
	_shared_customer_order_state = _sanitize_customer_order_state(state)
	customer_order_state_changed.emit(get_shared_customer_order_state())


@rpc("authority", "call_local", "reliable")
func _broadcast_customer_order_state(state: Dictionary) -> void:
	_shared_customer_order_state = _sanitize_customer_order_state(state)
	customer_order_state_changed.emit(get_shared_customer_order_state())


func _sanitize_customer_order_state(state: Dictionary) -> Dictionary:
	var clean: Dictionary = {
		"orders_resolved": clampi(int(state.get("orders_resolved", 0)), 0, 1000000),
		"pending_order_queue": [],
		"active_order": {},
		"active_order_position": state.get("active_order_position", Vector3.ZERO) if state.get("active_order_position", Vector3.ZERO) is Vector3 else Vector3.ZERO,
		"customer_time_left": clampf(float(state.get("customer_time_left", 0.0)), 0.0, 180.0),
		"customer_spawn_cooldown": clampf(float(state.get("customer_spawn_cooldown", 0.0)), 0.0, 180.0),
		"day_cycle_phase": clampf(float(state.get("day_cycle_phase", 10.0 / 24.0)), 0.0, 0.999999),
		"daytime_active": bool(state.get("daytime_active", true)),
		"coins": clampi(int(state.get("coins", 0)), 0, 2000000000),
		"customers_served": clampi(int(state.get("customers_served", 0)), 0, 1000000),
		"shop_reputation": clampi(int(state.get("shop_reputation", 0)), 0, 1000000),
		"shop_rating_total": clampi(int(state.get("shop_rating_total", 0)), 0, 5000000),
		"shop_rating_count": clampi(int(state.get("shop_rating_count", 0)), 0, 1000000),
		"bad_reviews": clampi(int(state.get("bad_reviews", 0)), 0, 1000000),
		"recent_orders": []
	}
	var raw_queue: Variant = state.get("pending_order_queue", [])
	if raw_queue is Array:
		for raw_order in raw_queue:
			if clean["pending_order_queue"].size() >= 3:
				break
			var safe_order := _sanitize_customer_order(raw_order)
			if not safe_order.is_empty():
				clean["pending_order_queue"].append(safe_order)
	var active_order := _sanitize_customer_order(state.get("active_order", {}))
	if not active_order.is_empty():
		clean["active_order"] = active_order
	var raw_history: Variant = state.get("recent_orders", [])
	if raw_history is Array:
		for raw_entry in raw_history:
			if clean["recent_orders"].size() >= 5 or not (raw_entry is Dictionary):
				continue
			var history_entry: Dictionary = {}
			for key in ["customer", "personality", "item", "recipe_id", "quality", "required_quality"]:
				history_entry[key] = str(raw_entry.get(key, "")).substr(0, 64)
			history_entry["price"] = clampi(int(raw_entry.get("price", 0)), 0, 1000000)
			history_entry["tip"] = clampi(int(raw_entry.get("tip", 0)), 0, 1000000)
			history_entry["fulfilled"] = bool(raw_entry.get("fulfilled", false))
			history_entry["rating"] = clampi(int(raw_entry.get("rating", 0)), 0, 5)
			clean["recent_orders"].append(history_entry)
	return clean


func _sanitize_customer_order(raw_order: Variant) -> Dictionary:
	if not (raw_order is Dictionary):
		return {}
	var order: Dictionary = {
		"order_number": clampi(int(raw_order.get("order_number", 0)), 0, 1000000),
		"customer_name": str(raw_order.get("customer_name", "Котик")).substr(0, 48),
		"customer_index": clampi(int(raw_order.get("customer_index", 0)), 0, 5),
		"fur_color": str(raw_order.get("fur_color", "e0bb90")).substr(0, 16),
		"recipe_id": str(raw_order.get("recipe_id", "plush_cat")).substr(0, 48),
		"recipe_name": str(raw_order.get("recipe_name", "Вязаный котик")).substr(0, 64),
		"required_quality": str(raw_order.get("required_quality", "Простое")).substr(0, 24),
		"personality_name": str(raw_order.get("personality_name", "Мечтатель")).substr(0, 32),
		"visit_number": clampi(int(raw_order.get("visit_number", 1)), 1, 1000000)
	}
	return order if int(order["order_number"]) > 0 else {}


func request_customer_sale(order_number: int) -> String:
	if not is_session_active() or order_number <= 0:
		return "Покупатель сейчас недоступен."
	if is_host():
		return "Игрушка продана!" if _server_try_customer_sale(get_local_peer_id(), order_number) else "Продажа не состоялась."
	if is_client():
		_submit_customer_sale.rpc_id(1, order_number)
		return "Запрос на продажу отправлен хосту."
	return "Сейчас нельзя продать игрушку."


@rpc("any_peer", "call_remote", "reliable")
func _submit_customer_sale(order_number: int) -> void:
	if not is_host():
		return
	_server_try_customer_sale(multiplayer.get_remote_sender_id(), order_number)


func _server_try_customer_sale(peer_id: int, order_number: int) -> bool:
	if not is_host() or order_number <= 0:
		return false
	if peer_id != 1 and not multiplayer.get_peers().has(peer_id):
		return false
	var held_record: Variant = _held_toy_records_by_peer.get(peer_id, {})
	if not (held_record is Dictionary) or held_record.is_empty():
		_reject_customer_sale(peer_id, "Сначала возьми готовую игрушку со стола.")
		return false
	var visual_id := str(held_record.get("visual_id", ""))
	if visual_id.is_empty() or int(_toy_owner_by_id.get(visual_id, -1)) != peer_id:
		_reject_customer_sale(peer_id, "Не удалось подтвердить, кто держит эту игрушку.")
		return false
	var workshop := get_tree().get_first_node_in_group("game_workshop")
	if workshop == null or not workshop.has_method("get_network_active_customer_order_id") or not workshop.has_method("get_network_active_customer_position") or not workshop.has_method("resolve_network_customer_sale") or not workshop.has_method("get_network_customer_order_state"):
		_reject_customer_sale(peer_id, "Покупатель сейчас недоступен.")
		return false
	if int(workshop.call("get_network_active_customer_order_id")) != order_number:
		_reject_customer_sale(peer_id, "Этот заказ уже завершён или котик ушёл.")
		return false
	var player_position: Variant = _get_authoritative_player_position(peer_id)
	var customer_position: Variant = workshop.call("get_network_active_customer_position")
	if not (player_position is Vector3) or not (customer_position is Vector3):
		_reject_customer_sale(peer_id, "Не удалось проверить твоё положение рядом с покупателем.")
		return false
	if (player_position as Vector3).distance_to(customer_position as Vector3) > 8.0:
		_reject_customer_sale(peer_id, "Подойди ближе к котику, чтобы передать игрушку.")
		return false
	var result: Variant = workshop.call("resolve_network_customer_sale", peer_id, order_number, held_record.duplicate(true))
	if not (result is Dictionary) or not bool(result.get("success", false)):
		var reason := str(result.get("message", "Котик пока не может принять эту игрушку.")) if result is Dictionary else "Котик пока не может принять эту игрушку."
		_reject_customer_sale(peer_id, reason)
		return false
	_held_toy_records_by_peer.erase(peer_id)
	_toy_owner_by_id.erase(visual_id)
	_shared_customer_order_state = _sanitize_customer_order_state(workshop.call("get_network_customer_order_state"))
	_broadcast_customer_sale.rpc(peer_id, held_record, result)
	_broadcast_customer_order_state.rpc(_shared_customer_order_state)
	return true


func _reject_customer_sale(peer_id: int, reason: String) -> void:
	if peer_id == 1:
		customer_sale_rejected.emit(peer_id, reason)
	elif multiplayer.get_peers().has(peer_id):
		_notify_customer_sale_rejected.rpc_id(peer_id, reason)


@rpc("authority", "call_local", "reliable")
func _broadcast_customer_sale(peer_id: int, toy_record: Dictionary, result: Dictionary) -> void:
	if peer_id > 0 and toy_record is Dictionary and result is Dictionary:
		customer_sale_completed.emit(peer_id, toy_record.duplicate(true), result.duplicate(true))


@rpc("authority", "call_remote", "reliable")
func _notify_customer_sale_rejected(reason: String) -> void:
	customer_sale_rejected.emit(get_local_peer_id(), reason)


func _count_shared_yarn() -> int:
	var total := 0
	for raw_inventory in _player_yarn_colors.values():
		if raw_inventory is Array:
			total += raw_inventory.size()
	return total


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
		_reject_toy_action(peer_id, "Игрушка сейчас недоступна.")
		return false
	var record: Variant = workshop.call("get_network_toy_record", visual_id)
	var toy_position: Variant = workshop.call("get_network_toy_world_position", visual_id)
	if not (record is Dictionary) or record.is_empty():
		_reject_toy_action(peer_id, "Игрушка не найдена на общем столе.")
		return false
	if not (toy_position is Vector3):
		_reject_toy_action(peer_id, "Не удалось определить положение игрушки.")
		return false
	var player_position: Variant = _get_authoritative_player_position(peer_id)
	if not (player_position is Vector3):
		_reject_toy_action(peer_id, "Сначала подойди к игрушке.")
		return false
	var distance := (player_position as Vector3).distance_to(toy_position)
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


func register_local_yarn_inventory(colors: Array) -> void:
	var sanitized := _sanitize_yarn_color_list(colors, _get_authoritative_inventory_capacity())
	if is_host():
		_player_yarn_colors[get_local_peer_id()] = sanitized
	elif is_client():
		_submit_yarn_inventory_snapshot.rpc_id(1, sanitized)


@rpc("any_peer", "call_remote", "reliable")
func _submit_yarn_inventory_snapshot(colors: Array) -> void:
	if not is_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 1 or not multiplayer.get_peers().has(sender_id):
		return
	if _craft_sessions_by_peer.has(sender_id):
		return
	_player_yarn_colors[sender_id] = _sanitize_yarn_color_list(colors, _get_authoritative_inventory_capacity())


func _get_authoritative_inventory_capacity() -> int:
	var workshop := get_tree().get_first_node_in_group("game_workshop")
	if workshop != null and workshop.has_method("_get_inventory_capacity"):
		return clampi(int(workshop.call("_get_inventory_capacity")), 3, 48)
	return 48


func _sanitize_yarn_color_list(colors: Array, maximum: int) -> Array[String]:
	var sanitized: Array[String] = []
	for raw_color in colors:
		if sanitized.size() >= maximum:
			break
		var color_key := str(raw_color).trim_prefix("#").to_lower()
		if color_key.length() != 6:
			continue
		var valid := true
		for character in color_key:
			if not "0123456789abcdef".contains(character):
				valid = false
				break
		if valid:
			sanitized.append(color_key)
	return sanitized


func get_crafting_state(peer_id: int) -> Dictionary:
	var raw_state: Variant = _craft_sessions_by_peer.get(peer_id, {})
	return raw_state.duplicate(true) if raw_state is Dictionary else {}


func request_craft_stitch(recipe_id: String, color_key: String, precise_stitch: bool) -> String:
	if not is_session_active():
		return "Сетевая комната не активна."
	var clean_recipe := recipe_id.strip_edges()
	var clean_color := color_key.trim_prefix("#").to_lower()
	if clean_recipe.is_empty() or clean_recipe.length() > 48 or clean_color.length() != 6:
		return "Не удалось определить схему или цвет пряжи."
	if is_host():
		return "Петля связана." if _server_apply_craft_stitch(get_local_peer_id(), clean_recipe, clean_color, precise_stitch) else "Не удалось связать петлю."
	if is_client():
		_submit_craft_stitch.rpc_id(1, clean_recipe, clean_color, precise_stitch)
		return "Запрос на петлю отправлен хосту."
	return "Сейчас нельзя вязать."


func request_cancel_crafting() -> void:
	if not is_session_active():
		return
	if is_host():
		_server_cancel_crafting(get_local_peer_id())
	elif is_client():
		_submit_cancel_crafting.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _submit_craft_stitch(recipe_id: String, color_key: String, precise_stitch: bool) -> void:
	if not is_host():
		return
	_server_apply_craft_stitch(multiplayer.get_remote_sender_id(), recipe_id, color_key, precise_stitch)


func _server_apply_craft_stitch(peer_id: int, recipe_id: String, color_key: String, precise_stitch: bool) -> bool:
	if not is_host() or recipe_id.is_empty() or recipe_id.length() > 48:
		return false
	if peer_id != 1 and not multiplayer.get_peers().has(peer_id):
		return false
	var workshop := get_tree().get_first_node_in_group("game_workshop")
	if workshop == null or not workshop.has_method("get_recipe_balance") or not workshop.has_method("create_network_crafted_toy_record"):
		_reject_crafting(peer_id, "Вязальный стол сейчас недоступен.")
		return false
	var player_position: Variant = _get_authoritative_player_position(peer_id)
	if not (player_position is Vector3) or not _is_near_crafting_station(player_position):
		_reject_crafting(peer_id, "Подойди к вязальному столу, чтобы продолжить.")
		return false

	var session: Dictionary = _craft_sessions_by_peer.get(peer_id, {})
	if session.is_empty():
		var recipe: Variant = workshop.call("get_recipe_balance", recipe_id)
		if not (recipe is Dictionary) or recipe.is_empty():
			_reject_crafting(peer_id, "Эта схема ещё не открыта.")
			return false
		if int(recipe.get("unlock_level", 99)) > int(workshop.get("workshop_level")):
			_reject_crafting(peer_id, "Сначала улучши мастерскую, чтобы открыть эту схему.")
			return false
		if int(workshop.call("get_next_available_display_slot")) < 0:
			_reject_crafting(peer_id, "Стол готовых изделий заполнен.")
			return false
		var inventory: Array[String] = _player_yarn_colors.get(peer_id, [])
		var yarn_cost := int(recipe.get("yarn_cost", 1))
		if inventory.size() < yarn_cost:
			_reject_crafting(peer_id, "На сервере не хватает пряжи для этой игрушки.")
			return false
		if not inventory.has(color_key):
			_reject_crafting(peer_id, "Выбранного цвета больше нет в инвентаре.")
			return false
		session = {
			"recipe_id": recipe_id,
			"color": color_key,
			"loop_target": int(recipe.get("loops", 10)),
			"loop_count": 0,
			"accuracy_score": 0,
			"started_msec": Time.get_ticks_msec()
		}
	else:
		if str(session.get("recipe_id", "")) != recipe_id or str(session.get("color", "")) != color_key:
			_reject_crafting(peer_id, "Сначала закончи текущую игрушку или выйди из вязания.")
			return false
	session["active"] = true

	var now_msec := Time.get_ticks_msec()
	var previous_stitch_msec := int(_last_craft_stitch_msec.get(peer_id, 0))
	if previous_stitch_msec > 0 and now_msec - previous_stitch_msec < 70:
		return false
	_last_craft_stitch_msec[peer_id] = now_msec
	session["loop_count"] = int(session.get("loop_count", 0)) + 1
	if precise_stitch:
		session["accuracy_score"] = int(session.get("accuracy_score", 0)) + 1

	var loop_count := int(session["loop_count"])
	var loop_target := maxi(1, int(session["loop_target"]))
	if loop_count < loop_target:
		_craft_sessions_by_peer[peer_id] = session
		_broadcast_crafting_state.rpc(peer_id, {
			"active": true,
			"recipe_id": recipe_id,
			"color": color_key,
			"loop_count": loop_count,
			"loop_target": loop_target,
			"accuracy_score": int(session["accuracy_score"])
		})
		return true

	if int(workshop.call("get_next_available_display_slot")) < 0:
		_craft_sessions_by_peer.erase(peer_id)
		_broadcast_crafting_state.rpc(peer_id, {"active": false, "cancelled": true})
		_reject_crafting(peer_id, "Стол готовых изделий заполнился. Забери одну игрушку и попробуй снова.")
		return false

	var inventory_before: Array[String] = _player_yarn_colors.get(peer_id, [])
	var remaining_inventory := _remove_craft_yarn(inventory_before, color_key, int(workshop.call("get_recipe_balance", recipe_id).get("yarn_cost", 1)))
	if remaining_inventory.size() != inventory_before.size() - int(workshop.call("get_recipe_balance", recipe_id).get("yarn_cost", 1)):
		_craft_sessions_by_peer.erase(peer_id)
		_broadcast_crafting_state.rpc(peer_id, {"active": false, "cancelled": true})
		_reject_crafting(peer_id, "Не хватает пряжи, чтобы закончить игрушку.")
		return false
	var quality := str(workshop.call("get_craft_quality", int(session["accuracy_score"])))
	var toy_record: Dictionary = workshop.call("create_network_crafted_toy_record", recipe_id, color_key, quality)
	if toy_record.is_empty():
		_craft_sessions_by_peer.erase(peer_id)
		_broadcast_crafting_state.rpc(peer_id, {"active": false, "cancelled": true})
		_reject_crafting(peer_id, "Не удалось освободить место на столе для готовой игрушки.")
		return false
	_player_yarn_colors[peer_id] = remaining_inventory
	_craft_sessions_by_peer.erase(peer_id)
	_broadcast_crafting_state.rpc(peer_id, {
		"active": false,
		"completed": true,
		"recipe_id": recipe_id,
		"color": color_key,
		"loop_count": loop_count,
		"loop_target": loop_target,
		"accuracy_score": int(session["accuracy_score"]),
		"toy_record": toy_record,
		"inventory_colors": remaining_inventory
	})
	_last_craft_stitch_msec.erase(peer_id)
	if int(_shared_story_state.get("story_step", 0)) == 1:
		set_shared_story_step(2)
	return true


func _remove_craft_yarn(source_colors: Array[String], selected_color: String, amount: int) -> Array[String]:
	var remaining: Array[String] = source_colors.duplicate()
	var to_remove := maxi(0, amount)
	for pass_index in range(2):
		for color_index in range(remaining.size() - 1, -1, -1):
			if to_remove <= 0:
				break
			var matches_selected := remaining[color_index] == selected_color
			if (pass_index == 0 and not matches_selected) or (pass_index == 1 and matches_selected):
				continue
			remaining.remove_at(color_index)
			to_remove -= 1
		if to_remove <= 0:
			break
	return remaining if to_remove == 0 else source_colors.duplicate()


func _is_near_crafting_station(player_position: Vector3) -> bool:
	for station in get_tree().get_nodes_in_group("crafting_stations"):
		if station is Node3D and (station as Node3D).global_position.distance_to(player_position) <= 4.5:
			return true
	return false


func _server_cancel_crafting(peer_id: int) -> void:
	if not _craft_sessions_by_peer.has(peer_id):
		return
	_craft_sessions_by_peer.erase(peer_id)
	_last_craft_stitch_msec.erase(peer_id)
	_broadcast_crafting_state.rpc(peer_id, {"active": false, "cancelled": true})


@rpc("any_peer", "call_remote", "reliable")
func _submit_cancel_crafting() -> void:
	if is_host():
		_server_cancel_crafting(multiplayer.get_remote_sender_id())


func _reject_crafting(peer_id: int, reason: String) -> void:
	if peer_id == 1:
		crafting_action_rejected.emit(peer_id, reason)
	elif multiplayer.get_peers().has(peer_id):
		_notify_crafting_rejected.rpc_id(peer_id, reason)


@rpc("authority", "call_local", "reliable")
func _broadcast_crafting_state(peer_id: int, state: Dictionary) -> void:
	if peer_id > 0 and state is Dictionary:
		crafting_state_changed.emit(peer_id, state.duplicate(true))


@rpc("authority", "call_remote", "reliable")
func _notify_crafting_rejected(reason: String) -> void:
	crafting_action_rejected.emit(get_local_peer_id(), reason)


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
	var peer_inventory: Array[String] = _player_yarn_colors.get(peer_id, [])
	if peer_inventory.size() >= _get_authoritative_inventory_capacity():
		_reject_yarn_pile_pickup(peer_id, ball_id, "Инвентарь заполнен. Освободи ячейку или улучши рюкзак.")
		return false
	peer_inventory.append(yarn_color.to_html(false))
	_player_yarn_colors[peer_id] = peer_inventory
	_collected_yarn_pile_ids[ball_id] = true
	_broadcast_yarn_pile_ball_collected.rpc(peer_id, ball_id, yarn_color)
	if int(_shared_story_state.get("story_step", 0)) == 0 and _count_shared_yarn() >= 2:
		set_shared_story_step(1)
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
	var wants_crafting := bool(state.get("is_crafting", false))
	if wants_crafting and not _is_near_crafting_station(requested_position):
		_notify_crafting_rejected.rpc_id(sender_id, "Подойди к вязальному столу, чтобы продолжить.")
		return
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
		"is_crafting": wants_crafting,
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
	_send_shared_story_state_to_peer(peer_id)
	_send_customer_order_state_to_peer(peer_id)
	_send_shared_golden_state_to_peer(peer_id)
	status_changed.emit(session_state, "Игрок подключился. Игроков: %d/%d." % [get_connected_peer_count(), MAX_TOTAL_PLAYERS])


func _on_peer_disconnected(peer_id: int) -> void:
	_release_peer_toy(peer_id)
	_craft_sessions_by_peer.erase(peer_id)
	_player_yarn_colors.erase(peer_id)
	_last_craft_stitch_msec.erase(peer_id)
	_last_golden_stitch_msec.erase(peer_id)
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
	_shared_story_state = {"story_step": 0, "story_notes_found": [], "story_rumors_heard": []}
	_shared_golden_state = _sanitize_shared_golden_state({})
	_last_golden_stitch_msec.clear()


func _on_server_disconnected() -> void:
	_enet_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	session_state = SessionState.OFFLINE
	status_changed.emit(session_state, "Соединение с комнатой потеряно.")
	session_ended.emit("Хост отключился.")
	_shared_story_state = {"story_step": 0, "story_notes_found": [], "story_rumors_heard": []}
	_shared_golden_state = _sanitize_shared_golden_state({})
	_last_golden_stitch_msec.clear()
