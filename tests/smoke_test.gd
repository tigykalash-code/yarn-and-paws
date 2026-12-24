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

	var menu_viewport := game.get_node_or_null("HUD/MainMenuPanel/MenuScene3D/MenuViewport") as SubViewport
	if menu_viewport == null:
		_fail("High-resolution 3D main menu viewport was not created.")
		return
	if menu_viewport.size.x < 1500 or menu_viewport.size.y < 850:
		_fail("Main menu viewport resolution is too small.")
		return
	if menu_viewport.msaa_3d != Viewport.MSAA_4X:
		_fail("Main menu 3D anti-aliasing is not set to 4x MSAA.")
		return
	if not menu_viewport.own_world_3d:
		_fail("Main menu scene is sharing the playable world instead of using an isolated 3D world.")
		return
	if game.get_node_or_null("ShopBody") != null:
		_fail("Decorative menu shop leaked into the playable workshop as a duplicate model.")
		return
	if game.get_node_or_null("HUD/MainMenuPanel/MenuCard/MenuButtons/НОВАЯИГРА") == null:
		_fail("Main menu does not contain a real New Game button.")
		return
	if game.get_node_or_null("CrochetWorkbench") == null:
		_fail("Crochet workbench is missing.")
		return

	var garden_sign := game.get_node_or_null("GardenSign") as Label3D
	if garden_sign == null or garden_sign.text != "МУР-МОТОК":
		_fail("Garden shop name sign is missing or has incorrect text.")
		return
	if absf(garden_sign.rotation.y) > 0.001:
		_fail("Garden sign is not facing the garden path.")
		return
	var warehouse_sign := game.get_node_or_null("WarehouseShopSign") as Label3D
	if warehouse_sign == null or warehouse_sign.text != "МУР-МОТОК":
		_fail("Hangar shop name sign is missing or has incorrect text.")
		return
	if absf(warehouse_sign.rotation.y) > 0.001:
		_fail("Hangar sign is not facing into the yarn storage room.")
		return
	if game.get_node_or_null("HUD/EconomyLabel") == null:
		_fail("Shop economy HUD is missing.")
		return
	if game.get_node_or_null("HUD/CustomerTimerLabel") == null:
		_fail("Customer countdown HUD is missing.")
		return
	var timer_hud := game.get("customer_timer_hud_label") as Label
	if timer_hud == null or timer_hud.offset_top >= 54:
		_fail("The order countdown label was not raised above its previous HUD position.")
		return
	if game.get_node_or_null("HUD/OrderQueueLabel") != null or game.get("order_queue_label") != null:
		_fail("An extra upcoming-orders panel is still overlapping the active order.")
		return
	if game.get("shop_upgrades_panel") == null:
		_fail("Shop upgrades panel is missing.")
		return

	game.call("_start_new_game")
	if game.get("active_customer") == null or get_nodes_in_group("customers").size() != 1:
		_fail("A first cat customer did not arrive in the garden.")
		return
	var first_customer := game.get("active_customer") as Node
	if first_customer.get_node_or_null("CatTail") == null or first_customer.get_node_or_null("CatHead") == null or first_customer.get_node_or_null("CatTail/CatTailTip") == null:
		_fail("Cat customer is missing its head or shortened tail model.")
		return
	var customer_tail := first_customer.get_node("CatTail") as MeshInstance3D
	var customer_tail_mesh := customer_tail.mesh as CapsuleMesh
	if customer_tail_mesh == null or customer_tail_mesh.height > 0.38 or customer_tail.rotation.z > deg_to_rad(-50.0):
		_fail("Customer cat tail is too long or too vertical.")
		return
	for required_cat_part in ["CatChestPatch", "CatInnerEar", "CatEyeGlint", "CatWhisker", "CatFrontPawLeft", "CatFrontPawRight", "CatBackPawLeft", "CatBackPawRight"]:
		if first_customer.get_node_or_null(required_cat_part) == null:
			_fail("Customer cat model is missing a detail: " + required_cat_part)
			return
	if is_equal_approx(float(game.get("customer_time_left")), 0.0) or first_customer.get_node_or_null("CustomerTimer") == null:
		_fail("Customer timer did not start or its 3D display is missing.")
		return
	var customer_timer_3d := first_customer.get_node("CustomerTimer") as Label3D
	if customer_timer_3d.position.y < 3.18:
		_fail("The customer timer label is not positioned high enough above the cat.")
		return
	var economy_hud := game.get("economy_label") as Label
	if economy_hud == null or economy_hud.autowrap_mode == TextServer.AUTOWRAP_OFF or economy_hud.offset_left > -300:
		_fail("The compact rating HUD does not have a bounded wrapping layout.")
		return
	if str(first_customer.get("preferred_recipe_name")) != "Вязаный котик" or str(first_customer.get("required_quality")) != "Отличное" or str(first_customer.get("personality_name")) != "Мечтатель":
		_fail("The first customer order does not clearly specify the exact item and required quality.")
		return
	if int(first_customer.get("visit_number")) != 1:
		_fail("The first customer visit counter is incorrect.")
		return
	if game.get("pending_order_queue").size() != 3:
		_fail("The shop did not prepare a three-order customer queue.")
		return
	if game.get_node_or_null("CrochetLamp") == null or (game.get_node("CrochetLamp") as Node3D).visible:
		_fail("The new crochet lamp should exist on the bench and remain unlit until purchased.")
		return
	var returning_order: Dictionary = game.call("_make_customer_order", 6)
	if str(returning_order.get("customer_name")) != "Луна" or int(returning_order.get("visit_number")) != 2 or str(returning_order.get("recipe_id")) != "star_charm":
		_fail("Returning customers do not receive a new visit and a changed request.")
		return
	var order_label := first_customer.get_node_or_null("CustomerOrder") as Label3D
	if order_label == null or not order_label.text.contains("Вязаный котик") or not order_label.text.contains("Отличное") or not order_label.text.contains("Мечтатель"):
		_fail("The customer speech bubble does not show the full item and quality requirement.")
		return
	var sample_yarn_color := Color.from_string("#f16699", Color.WHITE)
	for _index in range(5):
		game.call("_on_yarn_collected", sample_yarn_color)

	# Run the complete five-stitch crafting loop from the same color stack.
	game.call("_on_crafting_requested")
	if not bool(game.get("crafting_open")):
		_fail("Crafting panel did not open.")
		return
	var recipe_picker: OptionButton = game.get("craft_recipe_option")
	if recipe_picker == null or recipe_picker.item_count != 3:
		_fail("Crafting station does not offer all three recipes.")
		return
	if str(game.get("selected_craft_recipe").get("id", "")) != "plush_cat":
		_fail("The classic plush cat recipe is not selected by default.")
		return
	game.set("craft_meter_phase", 0.0)
	var meter: ProgressBar = game.get("craft_meter")
	meter.value = 0.2
	game.call("_update_craft_meter_feedback")
	var meter_fill := meter.get_theme_stylebox("fill") as StyleBoxFlat
	if meter_fill == null or meter_fill.bg_color != Color(0.91, 0.53, 0.40):
		_fail("Crafting meter does not show an off-target state.")
		return
	meter.value = 0.8
	game.call("_update_craft_meter_feedback")
	meter_fill = meter.get_theme_stylebox("fill") as StyleBoxFlat
	if meter_fill == null or meter_fill.bg_color != Color(0.35, 0.78, 0.49):
		_fail("Crafting meter does not highlight the precise timing zone.")
		return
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
	var plush_visual := get_nodes_in_group("crafted_toys")[0] as Node3D
	var first_eye := plush_visual.get_node_or_null("ToyCatEye") as MeshInstance3D
	if first_eye == null or not (first_eye.mesh is SphereMesh):
		_fail("Knitted kitten eyes are missing or use the wrong mesh.")
		return
	var eye_sphere := first_eye.mesh as SphereMesh
	if not is_equal_approx(eye_sphere.height, eye_sphere.radius * 2.0):
		_fail("Knitted kitten eyes are vertically stretched instead of round.")
		return
	for required_part in ["ToyCatBody", "ToyCatHead", "ToyCatBelly", "ToyCatNose", "ToyCatTail", "ToyCatTailTip"]:
		if plush_visual.get_node_or_null(required_part) == null:
			_fail("Knitted kitten visual is missing part: " + required_part)
			return
	if plush_visual.get_children().size() < 25:
		_fail("Knitted kitten model is still too simple and lacks handmade details.")
		return
	var knitted_tail := plush_visual.get_node("ToyCatTail") as MeshInstance3D
	var knitted_tail_mesh := knitted_tail.mesh as CapsuleMesh
	if knitted_tail_mesh == null or knitted_tail_mesh.height > 0.22 or knitted_tail.rotation.z < 1.3:
		_fail("Knitted kitten tail is still long and vertical instead of short and sideways.")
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
	if game.get("pending_order_queue").size() != 3 or str(game.get("pending_order_queue")[0].get("customer_name")) != "Луна":
		_fail("The customer order queue did not persist through save/load.")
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
	var buyer := game.get("active_customer") as Node
	if buyer == null:
		_fail("The buyer did not return after loading the save.")
		return
	# The customer must reject a wrong item and an item below the requested quality.
	var saved_recipe_id := str(game.get("crafted_toys")[0].get("recipe_id", ""))
	var saved_quality := str(game.get("crafted_toys")[0].get("quality", ""))
	game.get("crafted_toys")[0]["recipe_id"] = "star_charm"
	var rejected_message := str(game.call("sell_toy_to_customer", buyer))
	if not rejected_message.contains("заказывает") or game.get("crafted_toys").size() != 1:
		_fail("Customer accepted an item that does not match their order.")
		return
	game.get("crafted_toys")[0]["recipe_id"] = saved_recipe_id
	game.get("crafted_toys")[0]["quality"] = "Хорошее"
	var quality_rejected_message := str(game.call("sell_toy_to_customer", buyer))
	if not quality_rejected_message.contains("не ниже") or game.get("crafted_toys").size() != 1:
		_fail("Customer accepted an item below the requested quality.")
		return
	game.get("crafted_toys")[0]["quality"] = saved_quality
	game.get("crafted_toys").insert(0, {
		"name": "Мини-шарфик",
		"recipe_id": "warm_scarf",
		"color": "55aacc",
		"quality": "Простое"
	})
	game.call("_restore_crafted_toys")
	var sale_message := str(game.call("sell_toy_to_customer", buyer))
	if not sale_message.contains("18 монет"):
		_fail("Excellent-quality cat toy did not sell for 18 coins.")
		return
	if int(game.get("coins")) != 18 or int(game.get("customers_served")) != 1:
		_fail("Coins or customers served did not update after the sale.")
		return
	if game.get("pending_order_queue").size() != 3:
		_fail("The customer queue was not replenished after a completed sale.")
		return
	var next_order: Dictionary = game.get("pending_order_queue")[0]
	if str(next_order.get("customer_name")) != "Плюш" or str(next_order.get("recipe_id")) != "star_charm":
		_fail("The next queued customer does not have the expected order.")
		return
	if int(game.get("shop_reputation")) != 1:
		_fail("Shop reputation did not increase after a fulfilled order.")
		return
	if int(game.get("shop_rating_total")) != 5 or int(game.get("shop_rating_count")) != 1 or int(game.get("bad_reviews")) != 0:
		_fail("A fulfilled order did not add a five-star customer rating.")
		return
	if game.get("recent_orders").size() != 1:
		_fail("Completed order was not added to recent order history.")
		return
	var history_entry: Dictionary = game.get("recent_orders")[0]
	if str(history_entry.get("item")) != "Вязаный котик" or str(history_entry.get("required_quality")) != "Отличное":
		_fail("Order history did not record the exact item and quality requirement.")
		return
	if game.get("crafted_toys").size() != 1 or str(game.get("crafted_toys")[0].get("recipe_id", "")) != "warm_scarf":
		_fail("The sale did not remove the matching kitten while preserving the unrelated scarf.")
		return
	var remaining_visuals := get_nodes_in_group("crafted_toys")
	if remaining_visuals.size() != 1 or str(remaining_visuals[0].get_meta("recipe_id", "")) != "warm_scarf":
		_fail("The workbench removed the wrong visual model after a non-first item sale.")
		return
	game.call("_save_game")
	game.set("coins", 0)
	game.set("customers_served", 0)
	var economy_loaded: bool = bool(game.call("_load_game"))
	if not economy_loaded or int(game.get("coins")) != 18 or int(game.get("customers_served")) != 1 or int(game.get("shop_reputation")) != 1:
		_fail("Shop coins, reputation, and customer progress did not persist in the save.")
		return
	if game.get("recent_orders").size() != 1:
		_fail("Recent order history did not persist in the save.")
		return
	var restored_buyer := game.get("active_customer") as Node
	if restored_buyer == null or str(restored_buyer.get("customer_name")) != "Плюш" or str(restored_buyer.get("preferred_recipe_id")) != "star_charm":
		_fail("The current buyer was not restored from the saved queue.")
		return
	if player.global_position.distance_to(Vector3(3.0, 0.04, 12.0)) > 0.05:
		_fail("Player position did not restore correctly.")
		return
	if not bool(warehouse_door.get("is_open")) or not bool(street_door.get("is_open")):
		_fail("Door states did not restore correctly.")
		return

	# A customer who is not served before the deadline leaves a one-star review.
	var waiting_customer := game.get("active_customer") as Node
	if waiting_customer == null:
		_fail("The next customer was not spawned for timeout testing.")
		return
	game.set("customer_time_left", 1.0)
	game.call("_process", 2.0)
	if game.get("active_customer") != null:
		_fail("A customer stayed in the garden after their timer expired.")
		return
	if int(game.get("bad_reviews")) != 1 or int(game.get("shop_rating_count")) != 2 or int(game.get("shop_rating_total")) != 6:
		_fail("An unserved customer did not leave a one-star review.")
		return
	if game.get("recent_orders").is_empty() or bool(game.get("recent_orders")[0].get("fulfilled", true)):
		_fail("The missed order was not recorded in the order history.")
		return
	if not str(game.get("order_history_label").text).contains("не дождался"):
		_fail("The order history does not show the missed order and bad review.")
		return
	if int(game.get("orders_resolved")) != 2:
		_fail("Resolved order count was not advanced after the timeout.")
		return

	# Upgrades require both coins and reputation, then persist across saves.
	game.set("coins", 65)
	game.set("shop_reputation", 4)
	game.call("_purchase_shop_upgrade", "waiting_area")
	if not bool(game.get("has_waiting_area")) or int(game.get("coins")) != 40:
		_fail("The waiting area upgrade did not charge the correct price or unlock.")
		return
	if not is_equal_approx(float(game.call("_get_customer_wait_time")), 120.0):
		_fail("The waiting area upgrade did not extend the customer timer to 120 seconds.")
		return
	game.call("_purchase_shop_upgrade", "showcase")
	if not bool(game.get("has_showcase")) or int(game.get("coins")) != 0:
		_fail("The showcase upgrade did not charge the correct price or unlock.")
		return
	game.set("coins", 60)
	game.set("shop_reputation", 6)
	game.call("_purchase_shop_upgrade", "precision_hook")
	if not bool(game.get("has_precision_hook")) or int(game.get("coins")) != 0:
		_fail("The precision hook upgrade did not charge the correct price or unlock.")
		return
	if not bool(game.call("_is_precise_stitch", 0.67)) or not bool(game.call("_is_precise_stitch", 0.89)) or bool(game.call("_is_precise_stitch", 0.63)):
		_fail("The precision hook did not widen the accurate stitch timing window correctly.")
		return

	# The second queued cat wants a simple scarf; the showcase adds two coins.
	game.get("crafted_toys").append({"color": "f16699", "name": "Мини-шарфик", "quality": "Простое", "recipe_id": "warm_scarf"})
	game.call("_spawn_crafted_toy", "f16699", "Простое", "Мини-шарфик", "warm_scarf")
	game.call("_spawn_customer")
	var showcase_buyer := game.get("active_customer") as Node
	if showcase_buyer == null or str(showcase_buyer.get("preferred_recipe_id")) != "warm_scarf":
		_fail("The next customer did not receive the queued scarf order.")
		return
	var showcase_sale := str(game.call("sell_toy_to_customer", showcase_buyer))
	if not showcase_sale.contains("14 монет") or int(game.get("coins")) != 14:
		_fail("The showcase did not add its two-coin bonus to a completed sale.")
		return
	game.set("coins", 85)
	game.set("shop_reputation", 8)
	game.call("_purchase_shop_upgrade", "crochet_lamp")
	var work_lamp := game.get_node("CrochetLamp") as Node3D
	if not bool(game.get("has_crochet_lamp")) or int(game.get("coins")) != 0 or not work_lamp.visible or work_lamp.get_node_or_null("WorkLight") == null:
		_fail("The crochet lamp upgrade did not charge correctly or illuminate the workbench.")
		return
	if not bool(game.call("_is_precise_stitch", 0.61)) or not bool(game.call("_is_precise_stitch", 0.93)) or bool(game.call("_is_precise_stitch", 0.59)):
		_fail("The crochet lamp did not widen the timing window together with the precision hook.")
		return
	game.call("_save_game")
	game.set("has_waiting_area", false)
	game.set("has_showcase", false)
	game.set("has_crochet_lamp", false)
	game.get_node("CrochetLamp").visible = false
	game.set("bad_reviews", 0)
	game.set("shop_rating_total", 0)
	var upgrade_save_loaded: bool = bool(game.call("_load_game"))
	if not upgrade_save_loaded or not bool(game.get("has_waiting_area")) or not bool(game.get("has_showcase")) or not bool(game.get("has_precision_hook")) or not bool(game.get("has_crochet_lamp")) or not bool((game.get_node("CrochetLamp") as Node3D).visible):
		_fail("Shop upgrades did not persist through save/load.")
		return
	if int(game.get("bad_reviews")) != 1 or int(game.get("shop_rating_total")) != 11 or int(game.get("shop_rating_count")) != 3:
		_fail("Customer ratings and bad reviews did not persist through save/load.")
		return
	if get_nodes_in_group("yarn_pile").size() != 140:
		_fail("Remaining yarn balls did not restore correctly.")
		return

	var save_path := ProjectSettings.globalize_path("user://yarn_and_paws_save.json")
	if FileAccess.file_exists("user://yarn_and_paws_save.json"):
		DirAccess.remove_absolute(save_path)
	print("Yarn & Paws smoke tests passed: correct non-first item sales, kitten eye geometry, countdown and HUD layout, reviews, precision-hook upgrade, order queue, crochet mini-game, sales, doors, and save/load.")
	quit(0)


func _fail(message: String) -> void:
	push_error("Yarn & Paws smoke test failed: " + message)
	quit(1)
