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

	# Verify both formerly open areas are now enclosed with collision-bearing wall segments.
	var required_walls := [
		"Warehouse front wall left",
		"Warehouse front wall right",
		"Warehouse front lintel",
		"Garden boundary left",
		"Garden boundary right",
		"Garden boundary back",
		"Garden entrance wall left",
		"Garden entrance wall right",
		"Garden entrance lintel"
	]
	for wall_name in required_walls:
		if game.get_node_or_null(NodePath(wall_name)) == null:
			_fail("Missing perimeter wall: " + wall_name)
			return
	if get_nodes_in_group("world_bounds").size() < 6:
		_fail("Garden boundary collision group is incomplete.")
		return

	if game.get_node_or_null("HUD/MainMenuPanel/MenuIllustration") == null:
		_fail("Illustrated main menu background was not loaded.")
		return
	if game.get_node_or_null("CrochetWorkbench") == null:
		_fail("Crochet workbench is missing.")
		return

	var garden_sign := game.get_node_or_null("GardenSign") as Label3D
	if garden_sign == null:
		_fail("Garden sign is missing.")
		return
	if absf(garden_sign.rotation.y) > 0.001:
		_fail("Garden sign is not facing the garden path.")
		return

	game.call("_start_new_game")
	var sample_yarn_color := Color.from_string("#f16699", Color.WHITE)
	for _index in range(5):
		game.call("_on_yarn_collected", sample_yarn_color)

	# Run the complete five-stitch crafting loop from the same color stack.
	game.call("_on_crafting_requested")
	if not bool(game.get("crafting_open")):
		_fail("Crafting panel did not open.")
		return
	game.set("craft_meter_phase", 0.0)
	var meter: ProgressBar = game.get("craft_meter")
	meter.value = 0.8
	for _stitch in range(5):
		meter.value = 0.8
		game.call("_craft_stitch")

	if game.get("crafted_toys").size() != 1:
		_fail("The five-stitch loop did not create a plush toy.")
		return
	if int(game.get("yarn_total")) != 2:
		_fail("Crafting did not consume exactly three yarn balls.")
		return
	if get_nodes_in_group("crafted_toys").size() != 1:
		_fail("Crafted plush toy visual was not placed on the workbench.")
		return
	game.call("_close_crafting")

	player.global_position = Vector3(3.0, 0.04, 12.0)
	player.rotation.y = 0.65
	var warehouse_door := game.get_node("WarehouseDoor")
	var street_door := game.get_node("StreetDoor")

	# Both doors must be openable and closable from their interaction collider.
	for door in [warehouse_door, street_door]:
		door.call("interact")
		if not bool(door.get("is_open")):
			_fail("Door did not enter the open state.")
			return
		await create_timer(0.85).timeout
		var collider := door.get_node("CollisionShape3D") as CollisionShape3D
		if collider.disabled:
			_fail("Open door collider was not restored for interaction.")
			return
		if not str(door.call("get_interaction_text")).contains("закрыть"):
			_fail("Open door does not offer a close interaction.")
			return

		door.call("interact")
		if bool(door.get("is_open")):
			_fail("Door did not enter the closed state.")
			return
		await create_timer(0.85).timeout
		if collider.disabled or absf(float(door.rotation.y)) > 0.001:
			_fail("Closed door did not restore its collider and closed rotation.")
			return

	warehouse_door.call("restore_open")
	street_door.call("restore_open")
	game.call("_save_game")

	player.global_position = Vector3.ZERO
	player.rotation.y = 0.0
	warehouse_door.call("restore_closed")
	street_door.call("restore_closed")
	var empty_inventory: Array[Dictionary] = []
	game.set("yarn_inventory", empty_inventory)
	game.set("crafted_toys", [])
	game.call("_restore_crafted_toys")
	game.call("_update_inventory_ui")

	var loaded_ok: bool = bool(game.call("_load_game"))
	if not loaded_ok:
		_fail("Save file could not be loaded.")
		return
	if int(game.get("yarn_total")) != 2:
		_fail("Remaining yarn count did not restore correctly.")
		return
	if game.get("crafted_toys").size() != 1:
		_fail("Crafted toy collection did not restore correctly.")
		return
	if get_nodes_in_group("crafted_toys").size() != 1:
		_fail("Crafted toy visual did not restore correctly.")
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
	print("Yarn & Paws smoke tests passed: enclosed walls, menu art, garden sign, yarn pickup, crochet mini-game, toy visual, open/close doors, inventory, and save/load.")
	quit(0)


func _fail(message: String) -> void:
	push_error("Yarn & Paws smoke test failed: " + message)
	quit(1)
