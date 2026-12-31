extends SceneTree

var game: Node3D
var manager: Node
var player: CharacterBody3D
var role := ""
var port := 24567


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("Usage: network_integration_test.gd -- host|client [address] [port]")
		quit(2)
		return
	role = str(args[0])
	if role == "host":
		port = int(args[1])
	elif role == "client" and args.size() >= 3:
		port = int(args[2])
	else:
		push_error("Invalid network integration test arguments.")
		quit(2)
		return
	call_deferred("_run")


func _run() -> void:
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	if main_scene == null:
		_fail("The main game scene could not be loaded after the project initialized.")
		return
	game = main_scene.instantiate() as Node3D
	game.set("skip_ending_cutscene_for_tests", true)
	root.add_child(game)
	await process_frame
	await process_frame
	manager = root.get_node_or_null("NetworkManager")
	player = game.get_node_or_null("Player") as CharacterBody3D
	if manager == null or player == null:
		_fail("The game scene or NetworkManager did not initialize.")
		return
	if role == "host":
		await _run_host()
	else:
		await _run_client()


func _run_host() -> void:
	var error := int(manager.call("host_game", port))
	if error != OK:
		_fail("Host could not open ENet port %d (error %d)." % [port, error])
		return
	print("NETWORK_TEST_HOST: listening on UDP %d" % port)
	manager.call("initialize_shared_story_state", {
		"story_step": 3,
		"story_notes_found": [],
		"story_rumors_heard": [{
			"personality": "Мечтатель",
			"customer": "Луна",
			"line": "Тестовая запись о золотой нити."
		}]
	})
	game.set("in_main_menu", false)
	game.set("day_cycle_phase", 10.0 / 24.0)
	game.set("daytime_active", true)
	game.set("orders_resolved", 0)
	game.set("customers_served", 0)
	game.set("pending_order_queue", [])
	game.set("customer_spawn_cooldown", 0.0)
	game.call("_ensure_order_queue")
	var sale_order: Dictionary = game.call("_make_customer_order", 0)
	sale_order["order_number"] = 101
	sale_order["recipe_id"] = "plush_cat"
	sale_order["recipe_name"] = "Вязаный котик"
	sale_order["required_quality"] = "Простое"
	sale_order["personality_name"] = "Мечтатель"
	game.set("pending_order_queue", [sale_order])
	game.set("customer_time_left", 60.0)
	game.call("_spawn_customer")
	game.set("customer_time_left", 150.0)
	game.call("_publish_network_customer_order_state")
	if game.get("active_customer") == null:
		_fail("Host could not spawn the shared test customer.")
		return

	var has_guest := await _wait_for_peer_count(2, 30.0)
	if not has_guest:
		_fail("Client did not connect to the host within 30 seconds.")
		return
	var connected_peer_ids: Array[int] = manager.call("get_connected_peer_ids")
	var client_peer_id := 0
	for connected_peer_id in connected_peer_ids:
		if connected_peer_id != 1:
			client_peer_id = connected_peer_id
	if client_peer_id <= 1:
		_fail("Host did not receive a valid non-server ENet peer ID.")
		return
	var shared_story_note := game.get_node_or_null("StoryNote_workshop_letter") as Node3D
	if shared_story_note == null:
		_fail("The workshop's shared story note fixture is missing.")
		return
	var host_position_before_story_test := player.global_position
	player.global_position = Vector3(shared_story_note.global_position.x, 0.04, shared_story_note.global_position.z + 1.8)
	var note_request_result := str(manager.call("request_story_note_read", "workshop_letter"))
	var recorded_story_state: Dictionary = manager.call("get_shared_story_state")
	if not note_request_result.contains("добавлена") or not recorded_story_state.get("story_notes_found", []).has("workshop_letter"):
		_fail("The host could not record a nearby story note in the shared journal.")
		return
	player.global_position = host_position_before_story_test
	print("NETWORK_TEST_HOST: shared story note accepted and broadcast")
	var remote_client := await _wait_for_node("NetworkPlayers/RemotePlayer_%d" % client_peer_id, 15.0)
	if remote_client == null:
		_fail("Host did not spawn the connected client's character proxy.")
		return

	player.global_position = Vector3(1.25, 0.04, 4.7)
	player.rotation.y = 0.42
	player.head.rotation.x = 0.14
	player.velocity = Vector3(1.1, 0.0, 0.0)
	var got_guest_position := await _wait_for_remote_position(remote_client, 2.35, 20.0)
	if not got_guest_position:
		_fail("Host did not receive the client's validated movement state.")
		return
	if int(remote_client.get_multiplayer_authority()) != 1:
		_fail("The server must own the replicated player proxy.")
		return
	if absf(float(remote_client.get("network_yaw")) - 0.68) > 0.12:
		_fail("Client yaw did not reach the authoritative host proxy.")
		return
	var received_speed := float(remote_client.get("network_move_speed"))
	print("NETWORK_TEST_HOST: guest state position=", remote_client.get("network_position"), " yaw=", remote_client.get("network_yaw"), " speed=", received_speed, " crouch=", remote_client.get("network_is_crouching"))
	if not bool(remote_client.get("network_is_crouching")) or received_speed < 0.1 or received_speed > 8.0:
		_fail("Client crouch or bounded movement speed did not reach the host proxy.")
		return
	var accepted_position: Vector3 = remote_client.get("network_position")
	if absf(accepted_position.x) > 10.0 or accepted_position.y < -4.0 or accepted_position.y > 50.0:
		_fail("Host proxy contains an out-of-bounds player position.")
		return
	print("NETWORK_TEST_HOST: validated guest movement and host state relay")
	var pile := game.get_tree().get_first_node_in_group("yarn_pile_surface")
	if pile == null:
		_fail("Host did not create the authoritative yarn pile.")
		return
	var collected_ok := await _wait_for_pile_ball(pile, 0, 15.0)
	if not collected_ok:
		_fail("Host did not receive the client's yarn pickup.")
		return
	if int(game.call("_get_inventory_total")) != 0:
		_fail("A guest pickup was incorrectly added to the host's personal inventory.")
		return
	if bool(pile.call("is_ball_available", 0)):
		_fail("The collected ball is still available on the host.")
		return
	if not bool(pile.call("is_ball_available", 1)):
		_fail("An out-of-range pickup removed a yarn ball on the host.")
		return
	var guest_note_synced := await _wait_for_shared_story_note(manager, "warehouse_log", 6.0)
	if not guest_note_synced:
		_fail("The host did not receive the warehouse note read by the guest.")
		return
	var host_story_state: Dictionary = manager.call("get_shared_story_state")
	if host_story_state.get("story_notes_found", []).size() != 2:
		_fail("The host and guest do not share the same two-note journal state.")
		return
	print("NETWORK_TEST_HOST: guest story note synchronized into the shared journal")
	print("NETWORK_TEST_HOST: shared pile updated once; guest inventory remains separate")
	var test_toy := {
		"visual_id": "network_test_toy",
		"recipe_id": "plush_cat",
		"name": "Тестовый котик",
		"quality": "Отличное",
		"color": "e88da8",
		"display_slot": 0
	}
	var host_toys: Array = game.get("crafted_toys")
	host_toys.append(test_toy)
	var host_toy_record: Dictionary = game.call("get_network_toy_record", "network_test_toy")
	var host_toy_position: Vector3 = game.call("get_network_toy_world_position", "network_test_toy")
	print("NETWORK_TEST_HOST: fixture record=", host_toy_record, " world_position=", host_toy_position)
	if host_toy_record.is_empty():
		_fail("Host test fixture was not registered in crafted_toys.")
		return
	var toy_visual: Node = game.call("_spawn_crafted_toy", "e88da8", "Отличное", "Тестовый котик", "plush_cat", "network_test_toy")
	if toy_visual == null:
		_fail("Host could not create the network test toy.")
		return
	var toy_owner_ready := await _wait_for_remote_toy_owner(remote_client, "network_test_toy", 15.0)
	if not toy_owner_ready:
		_fail("The host did not see the client's confirmed toy ownership.")
		return
	if toy_visual.visible:
		_fail("The shared workbench toy remained visible while held by a guest.")
		return
	print("NETWORK_TEST_HOST: toy ownership and workbench visibility synchronized")
	var guest_seated := await _wait_for_remote_seated(remote_client, true, 15.0)
	if not guest_seated:
		_fail("Host did not receive the client's validated seat pose.")
		return
	var guest_stood_up := await _wait_for_remote_seated(remote_client, false, 10.0)
	if not guest_stood_up:
		_fail("Host did not receive the client's stand-up pose.")
		return
	print("NETWORK_TEST_HOST: registered furniture interaction and stand-up synchronized")
	var crafted_shared := await _wait_for_crafted_toy_count(game, 2, 15.0)
	if not crafted_shared:
		_fail("The guest's completed toy did not appear in the host's shared workbench.")
		return
	var shared_toys: Array = game.get("crafted_toys")
	var completed_record: Dictionary = shared_toys[shared_toys.size() - 1]
	if str(completed_record.get("recipe_id", "")) != "plush_cat" or str(completed_record.get("quality", "")) != "Идеальное":
		_fail("The host received an unexpected recipe or quality for the network-crafted toy.")
		return
	print("NETWORK_TEST_HOST: guest crafting result and quality synchronized")
	var delivered_visual_id := str(completed_record.get("visual_id", ""))
	var host_sale_confirmed := await _wait_for_customer_sale(game, 1, 60.0)
	if not host_sale_confirmed:
		_fail("Host did not receive the guest's completed customer sale.")
		return
	if not game.call("get_network_toy_record", delivered_visual_id).is_empty():
		_fail("The sold toy remained in the shared workshop inventory on the host.")
		return
	var guest_held_after_sale: Dictionary = manager.call("get_held_toy_record", client_peer_id)
	if not guest_held_after_sale.is_empty():
		_fail("The server did not clear the guest's held-toy ownership after sale.")
		return
	print("NETWORK_TEST_HOST: guest sale confirmed once; shared inventory and ownership cleared")
	manager.call("set_shared_story_step", 4)
	var host_hatch_open := await _wait_for_shared_golden_hatch(manager, 30.0)
	if not host_hatch_open:
		_fail("The guest did not open the shared golden hideout hatch.")
		return
	var host_golden_count := await _wait_for_shared_golden_count(manager, 5, 45.0)
	if not host_golden_count:
		_fail("The host did not receive all five shared golden skeins.")
		return
	if bool(game.get("golden_pattern_open")):
		game.call("_close_golden_pattern_panel")
	var host_sweater_knitted := await _wait_for_shared_golden_sweater(manager, 60.0)
	if not host_sweater_knitted:
		_fail("The host did not receive the team's completed golden sweater.")
		return
	if not bool(game.get("golden_yarn_used")) or int(game.get("golden_yarn_count")) != 0:
		_fail("The five golden skeins were not consumed after the successful team attempt.")
		return
	var host_avatar := game.get_node_or_null("Player/CharacterAvatar") as Node3D
	if host_avatar == null or host_avatar.get_node_or_null("GoldenSweaterOnAvatar") == null:
		_fail("The host avatar did not automatically equip the shared golden sweater.")
		return
	print("NETWORK_TEST_HOST: hatch, five golden skeins, failed retry preservation and team sweater synchronized")
	await create_timer(1.0).timeout
	manager.call("disconnect_session", "Network integration test complete.")
	print("NETWORK_TEST_HOST: PASS")
	quit(0)


func _run_client() -> void:
	var args := OS.get_cmdline_user_args()
	var address := str(args[1])
	var error := int(manager.call("join_game", address, port))
	if error != OK:
		_fail("Client could not start ENet connection (error %d)." % error)
		return
	print("NETWORK_TEST_CLIENT: connecting to %s:%d" % [address, port])

	var connected := await _wait_for_client_state(25.0)
	if not connected:
		_fail("Client did not complete ENet connection within 25 seconds.")
		return
	var local_peer_id := int(manager.call("get_local_peer_id"))
	var initial_story_received := await _wait_for_shared_story_note(manager, "workshop_letter", 10.0)
	if not initial_story_received:
		_fail("Client did not receive the host's shared story note and chapter progress.")
		return
	var shared_story_state: Dictionary = manager.call("get_shared_story_state")
	if int(shared_story_state.get("story_step", 0)) != 3 or shared_story_state.get("story_rumors_heard", []).size() != 1:
		_fail("Client did not receive the complete shared story snapshot.")
		return
	print("NETWORK_TEST_CLIENT: shared story journal snapshot and live note update received")
	var remote_host := await _wait_for_node("NetworkPlayers/RemotePlayer_1", 15.0)
	var local_proxy := await _wait_for_node("NetworkPlayers/RemotePlayer_%d" % local_peer_id, 15.0)
	if remote_host == null or local_proxy == null:
		_fail("Client did not receive both host and local player proxies from MultiplayerSpawner.")
		return

	player.global_position = Vector3(2.35, 0.04, 4.7)
	player.rotation.y = 0.68
	player.head.rotation.x = 0.20
	player.velocity = Vector3(1.4, 0.0, 0.0)
	player.set("is_crouching", true)
	# Keep the snapshot stable while the workshop sends it to the server.
	player.set_physics_process(false)
	var got_host_position := await _wait_for_remote_position(remote_host, 1.25, 15.0)
	if not got_host_position:
		_fail("Client did not receive the host's server-owned movement snapshot.")
		return
	var got_local_position := await _wait_for_remote_position(local_proxy, 2.35, 15.0)
	if not got_local_position:
		_fail("Client did not receive its movement after host validation and relay.")
		return
	if int(local_proxy.get_multiplayer_authority()) != 1:
		_fail("Client-side player proxy does not report server authority.")
		return
	if absf(float(remote_host.get("network_yaw")) - 0.42) > 0.12:
		_fail("The host's body rotation was not replicated to the client.")
		return

	await create_timer(0.15).timeout
	manager.call("submit_local_motion", {
		"position": Vector3(999.0, 0.04, 999.0),
		"yaw": 0.0,
		"head_pitch": 0.0,
		"move_speed": 99.0,
		"is_crouching": false,
		"is_seated": false,
		"is_sleeping": false,
		"is_grounded": true
	})
	await create_timer(0.25).timeout
	var relayed_position: Vector3 = local_proxy.get("network_position")
	if absf(relayed_position.x) > 10.0 or absf(relayed_position.z) > 30.0:
		_fail("Server validation did not reject the invalid client movement packet.")
		return

	# A guest can read the second note; the host validates distance and broadcasts it to everyone.
	var warehouse_note := game.get_node_or_null("StoryNote_warehouse_log") as Node3D
	if warehouse_note == null:
		_fail("The warehouse story note fixture is missing on the guest.")
		return
	var note_target := warehouse_note.global_position + Vector3(0.0, 0.0, 1.8)
	var note_start := player.global_position
	for step in range(1, 31):
		player.global_position = note_start.lerp(note_target, float(step) / 30.0)
		await create_timer(0.06).timeout
	var near_note := await _wait_for_remote_node_position(local_proxy, note_target, 6.0)
	if not near_note:
		_fail("Host did not accept the guest's approach to the warehouse story note.")
		return
	var note_reply := str(manager.call("request_story_note_read", "warehouse_log"))
	var note_synced := await _wait_for_shared_story_note(manager, "warehouse_log", 6.0)
	if not note_synced:
		_fail("The guest's story-note request was not accepted and broadcast by the host. Reply: " + note_reply)
		return
	var guest_story_state: Dictionary = manager.call("get_shared_story_state")
	if int(guest_story_state.get("story_step", 0)) != 3 or guest_story_state.get("story_notes_found", []).size() != 2:
		_fail("The guest's note did not update the shared journal without prematurely advancing the chapter.")
		return
	print("NETWORK_TEST_CLIENT: guest note accepted by host and shared journal updated")

	var pile := game.get_tree().get_first_node_in_group("yarn_pile_surface")
	if pile == null:
		_fail("Client did not create its local yarn pile.")
		return
	var ball_position: Vector3 = pile.call("get_ball_global_position", 0)
	var start_position := player.global_position
	var pickup_position := ball_position + Vector3(0.0, 0.0, 3.0)
	# Walk in accepted, small snapshots instead of teleporting past the host's motion validator.
	for step in range(1, 37):
		player.global_position = start_position.lerp(pickup_position, float(step) / 36.0)
		await create_timer(0.06).timeout
	var reached_pile := await _wait_for_remote_node_position(local_proxy, pickup_position, 5.0)
	if not reached_pile:
		_fail("Host did not accept the client's approach to the yarn pile.")
		return
	var initial_yarn_count := int(game.call("_get_inventory_total"))
	manager.call("request_yarn_pile_collection", 0)
	var collected_ok := await _wait_for_pile_ball(pile, 0, 5.0)
	if not collected_ok:
		_fail("Client did not receive the server-confirmed yarn pickup.")
		return
	if int(game.call("_get_inventory_total")) != initial_yarn_count + 1:
		_fail("The collected yarn was not added exactly once to the requesting player's inventory.")
		return
	manager.call("request_yarn_pile_collection", 0)
	await create_timer(0.35).timeout
	if int(game.call("_get_inventory_total")) != initial_yarn_count + 1:
		_fail("A duplicate pickup request added yarn to the inventory twice.")
		return

	# Move just beyond the server's pickup radius using valid small movement snapshots.
	var far_position := ball_position + Vector3(0.0, 0.0, 8.0)
	for step in range(1, 9):
		player.global_position = pickup_position.lerp(far_position, float(step) / 8.0)
		await create_timer(0.06).timeout
	var moved_away := await _wait_for_remote_node_position(local_proxy, far_position, 5.0)
	if not moved_away:
		_fail("Host did not accept the client's movement away from the yarn pile.")
		return
	manager.call("request_yarn_pile_collection", 1)
	await create_timer(0.35).timeout
	if not bool(pile.call("is_ball_available", 1)):
		_fail("Server accepted a yarn pickup request from outside the interaction range.")
		return
	if int(game.call("_get_inventory_total")) != initial_yarn_count + 1:
		_fail("Out-of-range pickup changed the client's inventory.")
		return

	var toy_display_position: Vector3 = game.call("_get_toy_display_position", "network_test_toy")
	var toy_approach_position := Vector3(toy_display_position.x, 0.04, toy_display_position.z + 2.0)
	var toy_approach_start := player.global_position
	for step in range(1, 41):
		player.global_position = toy_approach_start.lerp(toy_approach_position, float(step) / 40.0)
		await create_timer(0.06).timeout
	var near_toy := await _wait_for_remote_node_position(local_proxy, toy_approach_position, 6.0)
	if not near_toy:
		_fail("Client could not approach the shared workbench toy.")
		return
	var pickup_result := str(manager.call("request_toy_pickup", "network_test_toy"))
	print("NETWORK_TEST_CLIENT: toy pickup request result=", pickup_result, " player=", player.global_position, " expected_toy_position=", toy_display_position)
	var local_toy_held := await _wait_for_local_toy_hold(game, "network_test_toy", 5.0)
	if not local_toy_held:
		_fail("Client did not receive the server-confirmed toy pickup. Request result: " + pickup_result)
		return
	var local_proxy_record: Dictionary = local_proxy.get("network_held_toy_record")
	if str(local_proxy_record.get("visual_id", "")) != "network_test_toy":
		_fail("The client's server proxy did not receive its held-toy state.")
		return
	manager.call("request_toy_drop")
	var local_toy_released := await _wait_for_local_toy_release(game, 5.0)
	if not local_toy_released:
		_fail("Client did not receive the server-confirmed toy placement.")
		return
	var released_visual := game.call("_find_crafted_toy_visual", "network_test_toy") as Node3D
	if released_visual == null or not released_visual.visible:
		_fail("The toy did not return to the workbench after placement.")
		return

	var seats := game.get_tree().get_nodes_in_group("seat_interactables")
	var seat := seats[0] if not seats.is_empty() else null
	if seat == null:
		_fail("No registered seat was available for the furniture integration test.")
		return
	var seat_position: Vector3 = seat.get("sitting_position")
	var seat_exit: Vector3 = seat.get("exit_position")
	var seat_yaw := float(seat.get("sitting_yaw"))
	var seat_approach := seat_position + Vector3(0.0, 0.0, 3.0)
	var seat_start := player.global_position
	for step in range(1, 31):
		player.global_position = seat_start.lerp(seat_approach, float(step) / 30.0)
		await create_timer(0.06).timeout
	var near_seat := await _wait_for_remote_node_position(local_proxy, seat_approach, 6.0)
	if not near_seat:
		_fail("Client could not approach the registered workshop seat.")
		return
	game.call("request_player_seat", player, seat_position, seat_exit, seat_yaw)
	var seated_ok := await _wait_for_remote_seated(local_proxy, true, 5.0)
	if not seated_ok:
		_fail("Host did not accept and replicate the client's registered seat interaction.")
		return
	# Keep the replicated seated state visible long enough for the host test process
	# to observe it before the client immediately sends its stand-up snapshot.
	await create_timer(0.65).timeout
	player.call("leave_resting_place")
	var stood_up := await _wait_for_remote_seated(local_proxy, false, 5.0)
	if not stood_up:
		_fail("Host did not replicate the client's stand-up interaction.")
		return

	var local_inventory: Array = game.get("yarn_inventory")
	local_inventory.clear()
	game.call("_store_yarn_color", "e88da8", 1)
	game.call("_store_yarn_color", "f2b7c7", 1)
	game.call("_update_inventory_ui")
	manager.call("register_local_yarn_inventory", game.call("_get_flat_yarn_inventory"))
	await create_timer(0.35).timeout

	var stations := game.get_tree().get_nodes_in_group("crafting_stations")
	var workbench: Node = stations[0] if not stations.is_empty() else null
	if workbench == null:
		_fail("No crafting station was registered for the multiplayer crafting test.")
		return
	var crafting_position := Vector3(0.2, 0.04, 0.5)
	var crafting_start := player.global_position
	for step in range(1, 41):
		player.global_position = crafting_start.lerp(crafting_position, float(step) / 40.0)
		await create_timer(0.06).timeout
	var near_workbench := await _wait_for_remote_node_position(local_proxy, crafting_position, 6.0)
	if not near_workbench:
		_fail("Client could not approach the shared crafting station.")
		return
	game.call("_enter_game")
	game.call("_on_crafting_requested")
	game.call("_on_craft_recipe_selected", 0)
	game.call("_on_craft_color_selected", 0)
	var craft_inventory_before := int(game.call("_get_inventory_total"))
	if craft_inventory_before != 2:
		_fail("Multiplayer crafting fixture did not provide the expected two yarn balls.")
		return
	var workbench_item_count_before: int = game.get("crafted_toys").size()
	for stitch_index in range(10):
		var meter: ProgressBar = game.get("craft_meter")
		meter.value = 0.78
		game.call("_craft_stitch")
		await create_timer(0.12).timeout
	var craft_completed := await _wait_for_crafted_toy_count(game, workbench_item_count_before + 1, 8.0)
	if not craft_completed:
		_fail("The client did not receive the host-confirmed completed crochet toy.")
		return
	if int(game.call("_get_inventory_total")) != 0:
		_fail("The server-confirmed crafting result did not consume the required two yarn balls.")
		return
	var client_toys: Array = game.get("crafted_toys")
	var crafted_record: Dictionary = client_toys[client_toys.size() - 1]
	if str(crafted_record.get("recipe_id", "")) != "plush_cat" or str(crafted_record.get("quality", "")) != "Идеальное":
		_fail("The client received an unexpected recipe or stitch quality.")
		return
	game.call("_close_crafting")

	var sale_toy_id := str(crafted_record.get("visual_id", ""))
	if sale_toy_id.is_empty():
		_fail("The guest's crafted toy has no stable network ID for delivery.")
		return
	var sale_toy_position: Vector3 = game.call("get_network_toy_world_position", sale_toy_id)
	var sale_toy_approach := sale_toy_position + Vector3(0.0, 0.0, 2.0)
	var sale_toy_start := player.global_position
	for step in range(1, 31):
		player.global_position = sale_toy_start.lerp(sale_toy_approach, float(step) / 30.0)
		await create_timer(0.06).timeout
	# The local avatar echo is removed when the player enters the live workshop.
	# Allow the normal 20 Hz motion sender to relay the final position to the host.
	await create_timer(0.4).timeout
	var sale_pickup_reply := str(manager.call("request_toy_pickup", sale_toy_id))
	var sale_toy_held := await _wait_for_local_toy_hold(game, sale_toy_id, 5.0)
	if not sale_toy_held:
		_fail("Guest could not obtain the newly crafted toy for the customer sale. Reply: " + sale_pickup_reply)
		return
	var sale_customer := await _wait_for_customer_instance(game, 12.0)
	if sale_customer == null:
		_fail("Guest did not receive the host's active customer order.")
		return
	var customer_position := sale_customer.global_position
	var customer_approach := customer_position + Vector3(0.0, 0.0, 3.0)
	var customer_approach_start := player.global_position
	for step in range(1, 51):
		player.global_position = customer_approach_start.lerp(customer_approach, float(step) / 50.0)
		await create_timer(0.06).timeout
	await create_timer(0.4).timeout
	var sale_order_number := int(sale_customer.get_meta("order_number", 0))
	if sale_order_number <= 0:
		_fail("The synchronized customer did not have a stable order ID.")
		return
	if not bool(manager.call("is_session_active")):
		_fail("The guest lost the host connection before requesting the customer sale.")
		return
	var sale_request_reply := str(manager.call("request_customer_sale", sale_order_number))
	var customer_sale_accepted := await _wait_for_customer_sale(game, 1, 10.0)
	if not customer_sale_accepted:
		_fail("Host did not approve the guest's sale. Request: " + sale_request_reply)
		return
	if not game.call("get_network_toy_record", sale_toy_id).is_empty():
		_fail("The sold toy was not removed from the guest's shared workbench.")
		return
	if not str(game.get("held_toy_visual_id")).is_empty():
		_fail("The guest still held a toy after the customer accepted it.")
		return

	print("NETWORK_TEST_CLIENT: shared yarn pickup, toy hold/drop, furniture, crafting and customer sale passed")

	var story_unlocked_for_golden := await _wait_for_shared_story_step(manager, 4, 8.0)
	if not story_unlocked_for_golden:
		_fail("The host did not unlock the golden hideout chapter for the team.")
		return
	var hatch_position: Vector3 = game.call("get_network_golden_hatch_position")
	var hatch_approach := hatch_position + Vector3(0.0, 0.0, 1.8)
	var hatch_start := player.global_position
	for step in range(1, 81):
		player.global_position = hatch_start.lerp(hatch_approach, float(step) / 80.0)
		await create_timer(0.06).timeout
	await create_timer(0.35).timeout
	var hatch_request_reply := str(manager.call("request_golden_hatch_open"))
	var hatch_open_synced := await _wait_for_shared_golden_hatch(manager, 8.0)
	if not hatch_open_synced or not bool(game.get("golden_hatch_open")) or not bool(game.get("golden_vault_root").visible):
		_fail("The guest could not open and synchronize the shared golden hideout. Reply: " + hatch_request_reply)
		return
	for golden_id in range(5):
		var golden_position: Vector3 = game.call("get_network_golden_yarn_position", golden_id)
		if not (is_finite(golden_position.x) and is_finite(golden_position.y) and is_finite(golden_position.z)):
			_fail("The guest could not locate golden skein %d inside the hideout." % (golden_id + 1))
			return
		var current_position := player.global_position
		var yarn_approach := Vector3(golden_position.x, -3.92, golden_position.z + 0.8)
		for step in range(1, 15):
			player.global_position = current_position.lerp(yarn_approach, float(step) / 14.0)
			await create_timer(0.06).timeout
		await create_timer(0.25).timeout
		var pickup_reply := str(manager.call("request_golden_yarn_collection", golden_id))
		var expected_count := golden_id + 1
		var golden_count_synced := await _wait_for_shared_golden_count(manager, expected_count, 8.0)
		if not golden_count_synced:
			_fail("Golden skein %d was not added to the shared team collection. Reply: %s" % [golden_id + 1, pickup_reply])
			return
	if int(game.get("golden_yarn_count")) != 5 or not bool(game.get("golden_yarn_found")):
		_fail("The guest did not see all five golden skeins in the shared story inventory.")
		return
	if bool(game.get("golden_pattern_open")):
		game.call("_close_golden_pattern_panel")

	var hideout_position := player.global_position
	var workbench_position := Vector3(0.2, 0.04, 0.5)
	for step in range(1, 51):
		player.global_position = hideout_position.lerp(workbench_position, float(step) / 50.0)
		await create_timer(0.06).timeout
	await create_timer(0.45).timeout
	game.call("_on_crafting_requested")
	var recipe_option := game.get("craft_recipe_option") as OptionButton
	var golden_recipe_index := -1
	if recipe_option != null:
		for option_index in range(recipe_option.item_count):
			if str(recipe_option.get_item_metadata(option_index)) == "golden_sweater":
				golden_recipe_index = option_index
				break
	if golden_recipe_index < 0:
		_fail("The shared golden sweater recipe did not unlock for the guest.")
		return
	game.call("_on_craft_recipe_selected", golden_recipe_index)
	var meter := game.get("craft_meter") as ProgressBar
	if meter == null:
		_fail("The golden sweater stitch meter is missing.")
		return
	for stitch_index in range(100):
		meter.value = 0.78 if stitch_index < 49 else 0.10
		game.call("_craft_stitch")
		await create_timer(0.085).timeout
	var failed_attempt_shared := await _wait_for_golden_attempt(manager, 1, 10.0)
	if not failed_attempt_shared:
		_fail("The team's first 100-loop golden sweater attempt did not finish.")
		return
	var failed_state: Dictionary = manager.call("get_shared_golden_state")
	if bool(failed_state.get("last_attempt_success", true)) or failed_state.get("collected_ids", []).size() != 5 or bool(failed_state.get("yarn_used", true)):
		_fail("A failed sweater attempt consumed the five shared golden skeins instead of returning them.")
		return
	for stitch_index in range(100):
		meter.value = 0.78 if stitch_index < 50 else 0.10
		game.call("_craft_stitch")
		await create_timer(0.085).timeout
	var successful_attempt_shared := await _wait_for_shared_golden_sweater(manager, 12.0)
	if not successful_attempt_shared:
		_fail("The team's second 100-loop golden sweater attempt did not succeed with 50 accurate stitches.")
		return
	if not bool(game.get("golden_sweater_knitted")) or not bool(game.get("golden_yarn_used")):
		_fail("The guest did not receive the completed shared sweater state.")
		return
	var guest_avatar := game.get_node_or_null("Player/CharacterAvatar") as Node3D
	if guest_avatar == null or guest_avatar.get_node_or_null("GoldenSweaterOnAvatar") == null:
		_fail("The guest avatar did not automatically equip the golden sweater.")
		return
	print("NETWORK_TEST_CLIENT: shared hatch and five skeins, failed attempt preserved yarn, 50/100 team knitting completed and sweater equipped")
	manager.call("disconnect_session", "Network integration test complete.")
	print("NETWORK_TEST_CLIENT: PASS")
	quit(0)


func _wait_for_shared_story_step(network_manager: Node, expected_step: int, timeout_seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		var state: Dictionary = network_manager.call("get_shared_story_state")
		if int(state.get("story_step", 0)) >= expected_step:
			return true
		await create_timer(0.05).timeout
		elapsed += 0.05
	return false


func _wait_for_shared_golden_hatch(network_manager: Node, timeout_seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		var state: Dictionary = network_manager.call("get_shared_golden_state")
		if bool(state.get("hatch_open", false)):
			return true
		await create_timer(0.05).timeout
		elapsed += 0.05
	return false


func _wait_for_shared_golden_count(network_manager: Node, expected_count: int, timeout_seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		var state: Dictionary = network_manager.call("get_shared_golden_state")
		var collected: Array = state.get("collected_ids", [])
		if collected.size() >= expected_count:
			return true
		await create_timer(0.05).timeout
		elapsed += 0.05
	return false


func _wait_for_golden_attempt(network_manager: Node, expected_serial: int, timeout_seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		var state: Dictionary = network_manager.call("get_shared_golden_state")
		if int(state.get("attempt_serial", 0)) >= expected_serial:
			return true
		await create_timer(0.05).timeout
		elapsed += 0.05
	return false


func _wait_for_shared_golden_sweater(network_manager: Node, timeout_seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		var state: Dictionary = network_manager.call("get_shared_golden_state")
		if bool(state.get("sweater_knitted", false)) and bool(state.get("yarn_used", false)):
			return true
		await create_timer(0.05).timeout
		elapsed += 0.05
	return false


func _wait_for_customer_instance(workshop: Node, timeout_seconds: float) -> Node3D:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		var customer := workshop.get("active_customer") as Node3D
		if customer != null and is_instance_valid(customer):
			return customer
		await create_timer(0.05).timeout
		elapsed += 0.05
	return null


func _wait_for_customer_sale(workshop: Node, expected_served: int, timeout_seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		if int(workshop.get("customers_served")) >= expected_served:
			return true
		await create_timer(0.05).timeout
		elapsed += 0.05
	return false


func _wait_for_shared_story_note(network_manager: Node, note_id: String, timeout_seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		var state: Dictionary = network_manager.call("get_shared_story_state")
		var notes: Array = state.get("story_notes_found", [])
		if notes.has(note_id):
			return true
		await create_timer(0.05).timeout
		elapsed += 0.05
	return false


func _wait_for_peer_count(required_count: int, timeout_seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		if int(manager.call("get_connected_peer_count")) >= required_count:
			return true
		await create_timer(0.05).timeout
		elapsed += 0.05
	return false


func _wait_for_client_state(timeout_seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		if bool(manager.call("is_client")):
			return true
		await create_timer(0.05).timeout
		elapsed += 0.05
	return false


func _wait_for_node(node_path: String, timeout_seconds: float) -> Node:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		var found := game.get_node_or_null(node_path)
		if found != null:
			return found
		await create_timer(0.05).timeout
		elapsed += 0.05
	return null


func _wait_for_remote_position(remote_player: Node, expected_x: float, timeout_seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		if not is_instance_valid(remote_player):
			return false
		var network_position: Vector3 = remote_player.get("network_position")
		if absf(network_position.x - expected_x) <= 0.18:
			return true
		await create_timer(0.05).timeout
		elapsed += 0.05
	return false


func _wait_for_remote_node_position(remote_player: Node, expected: Vector3, timeout_seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		if not is_instance_valid(remote_player):
			return false
		var actual: Vector3 = remote_player.get("network_position")
		if actual.distance_to(expected) <= 0.35:
			return true
		await create_timer(0.05).timeout
		elapsed += 0.05
	return false


func _wait_for_pile_ball(pile: Node, ball_id: int, timeout_seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		if not bool(pile.call("is_ball_available", ball_id)):
			return true
		await create_timer(0.05).timeout
		elapsed += 0.05
	return false


func _wait_for_crafted_toy_count(game_node: Node, expected_count: int, timeout_seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		var toys: Array = game_node.get("crafted_toys")
		if toys.size() >= expected_count:
			return true
		await create_timer(0.05).timeout
		elapsed += 0.05
	return false


func _wait_for_remote_toy_owner(remote_player: Node, visual_id: String, timeout_seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		if not is_instance_valid(remote_player):
			return false
		var record: Dictionary = remote_player.get("network_held_toy_record")
		if str(record.get("visual_id", "")) == visual_id:
			return true
		await create_timer(0.05).timeout
		elapsed += 0.05
	return false


func _wait_for_local_toy_hold(game_node: Node, visual_id: String, timeout_seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		if str(game_node.get("held_toy_visual_id")) == visual_id and game_node.get("held_toy_visual") != null:
			return true
		await create_timer(0.05).timeout
		elapsed += 0.05
	return false


func _wait_for_local_toy_release(game_node: Node, timeout_seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		if str(game_node.get("held_toy_visual_id")).is_empty():
			return true
		await create_timer(0.05).timeout
		elapsed += 0.05
	return false


func _wait_for_remote_seated(remote_player: Node, expected: bool, timeout_seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < timeout_seconds:
		if not is_instance_valid(remote_player):
			return false
		if bool(remote_player.get("network_is_seated")) == expected:
			return true
		await create_timer(0.05).timeout
		elapsed += 0.05
	return false


func _fail(message: String) -> void:
	push_error("Yarn & Paws network integration test failed: " + message)
	quit(1)
