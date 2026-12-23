extends SceneTree


func _initialize() -> void:
	call_deferred("_run_smoke_tests")


func _run_smoke_tests() -> void:
	var packed_scene := load("res://scenes/main.tscn") as PackedScene
	if packed_scene == null:
		_fail("Main scene could not be loaded.")
		return

	var game := packed_scene.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame

	var initial_yarn := get_nodes_in_group("yarn_pile").size()
	if initial_yarn != 140:
		_fail("Expected 140 yarn balls, found %d." % initial_yarn)
		return

	var player := game.get_node("Player") as CharacterBody3D
	if player == null:
		_fail("Player node was not created.")
		return

	game.call("_start_new_game")
	var sample_yarn_color := Color.from_string("#f16699", Color.WHITE)
	game.call("_on_yarn_collected", sample_yarn_color)
	game.call("_on_yarn_collected", sample_yarn_color)
	print("Smoke inventory before save: ", game.get("yarn_inventory"))
	player.global_position = Vector3(3.0, 0.04, 12.0)
	player.rotation.y = 0.65

	var warehouse_door := game.get_node("WarehouseDoor")
	var street_door := game.get_node("StreetDoor")
	warehouse_door.call("restore_open")
	street_door.call("restore_open")
	game.call("_save_game")

	player.global_position = Vector3.ZERO
	player.rotation.y = 0.0
	warehouse_door.call("restore_closed")
	street_door.call("restore_closed")
	var empty_inventory: Array[Dictionary] = []
	game.set("yarn_inventory", empty_inventory)
	game.call("_update_inventory_ui")

	var loaded_ok: bool = bool(game.call("_load_game"))
	print("Smoke inventory after load: ", game.get("yarn_inventory"), " total=", game.get("yarn_total"))
	if not loaded_ok:
		_fail("Save file could not be loaded.")
		return
	if int(game.get("yarn_total")) != 2:
		_fail("Inventory did not restore correctly.")
		return
	if player.global_position.distance_to(Vector3(3.0, 0.04, 12.0)) > 0.05:
		_fail("Player position did not restore correctly.")
		return
	if not bool(warehouse_door.get("is_open")) or not bool(street_door.get("is_open")):
		_fail("Door states did not restore correctly.")
		return
	if get_nodes_in_group("yarn_pile").size() != 140:
		_fail("Remaining yarn balls did not restore correctly.")
		return

	var save_path := ProjectSettings.globalize_path("user://yarn_and_paws_save.json")
	if FileAccess.file_exists("user://yarn_and_paws_save.json"):
		DirAccess.remove_absolute(save_path)
	print("Yarn & Paws smoke tests passed: scene, 140 yarn balls, inventory, player position, doors, save/load.")
	quit(0)


func _fail(message: String) -> void:
	push_error("Yarn & Paws smoke test failed: " + message)
	quit(1)
