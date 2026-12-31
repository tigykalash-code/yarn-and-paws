extends SceneTree

const YARN_APPEARANCE_SCRIPT: Script = preload("res://scripts/yarn_appearance.gd")
const CHARACTER_APPEARANCE_SCRIPT: Script = preload("res://scripts/character_appearance.gd")


func _initialize() -> void:
	call_deferred("_run_smoke_tests")


func _run_smoke_tests() -> void:
	print("SMOKE_STAGE: start")
	var packed_scene := load("res://scenes/main.tscn") as PackedScene
	if packed_scene == null:
		_fail("Main scene could not be loaded.")
		return

	var game := packed_scene.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	print("SMOKE_STAGE: initial_scene_ready")
	var network_manager := root.get_node_or_null("NetworkManager")
	if network_manager == null or not network_manager.has_method("host_game") or not network_manager.has_method("join_game") or not network_manager.has_method("disconnect_session") or not network_manager.has_method("submit_local_motion") or int(network_manager.get("session_state")) != 0:
		_fail("The offline network session manager is missing or is not in its clean initial state.")
		return
	if int(network_manager.call("get_connected_peer_count")) != 1 or int(network_manager.call("get_local_peer_id")) != 1:
		_fail("The offline multiplayer identity should begin as a single local player.")
		return
	var offline_peer_ids: Array = network_manager.call("get_connected_peer_ids")
	if offline_peer_ids.size() != 1 or int(offline_peer_ids[0]) != 1:
		_fail("The offline room roster should contain only the local player.")
		return
	var lobby_panel := game.get_node_or_null("HUD/MainMenuPanel/MultiplayerPanel") as PanelContainer
	var lobby_status := game.get_node_or_null("HUD/MainMenuPanel/MultiplayerPanel/MultiplayerContent/RoomStatus") as Label
	var lobby_players := game.get_node_or_null("HUD/MainMenuPanel/MultiplayerPanel/MultiplayerContent/RoomPlayers") as Label
	var lobby_address := game.get_node_or_null("HUD/MainMenuPanel/MultiplayerPanel/MultiplayerContent/RoomAddressInput") as LineEdit
	var host_button := game.get_node_or_null("HUD/MainMenuPanel/MultiplayerPanel/MultiplayerContent/HostRoomButton") as Button
	var join_button := game.get_node_or_null("HUD/MainMenuPanel/MultiplayerPanel/MultiplayerContent/JoinRoomButton") as Button
	var enter_button := game.get_node_or_null("HUD/MainMenuPanel/MultiplayerPanel/MultiplayerContent/EnterWorkshopButton") as Button
	if lobby_panel == null or lobby_status == null or lobby_players == null or lobby_address == null or host_button == null or join_button == null or enter_button == null:
		_fail("The multiplayer lobby is missing its room status, address field, player list, or main actions.")
		return
	if host_button.disabled or join_button.disabled or not enter_button.disabled or lobby_players.text.find("Игрок 1") < 0:
		_fail("The offline lobby should allow hosting/joining, list the local player, and require a connection before entering.")
		return
	game.call("_open_multiplayer_lobby")
	if not lobby_panel.visible or bool(game.get_node("HUD/MainMenuPanel/MenuCard").visible):
		_fail("The multiplayer lobby does not open over the main menu correctly.")
		return
	game.call("_close_multiplayer_lobby")
	if lobby_panel.visible or not bool(game.get_node("HUD/MainMenuPanel/MenuCard").visible):
		_fail("The multiplayer lobby back button does not return to the main menu.")
		return
	var network_root := game.get_node_or_null("NetworkPlayers") as Node3D
	var network_spawner := game.get_node_or_null("NetworkPlayerSpawner") as MultiplayerSpawner
	if network_root == null or network_spawner == null or network_spawner.spawn_path != NodePath("../NetworkPlayers") or not network_spawner.spawn_function.is_valid():
		_fail("The remote player container or custom MultiplayerSpawner is not configured.")
		return
	var local_player := game.get_node_or_null("Player") as CharacterBody3D
	if local_player == null or int(local_player.get("network_peer_id")) != 1 or not bool(local_player.get("is_local_controlled")) or local_player.get_multiplayer_authority() != 1:
		_fail("The local player does not have a distinct multiplayer identity and input authority.")
		return
	var remote_scene := load("res://scenes/network_remote_player.tscn") as PackedScene
	if remote_scene == null:
		_fail("The new remote-player scene could not be loaded.")
		return
	var remote_test := remote_scene.instantiate() as Node3D
	remote_test.call("configure", {
		"peer_id": 2,
		"appearance": CHARACTER_APPEARANCE_SCRIPT.get_default_appearance(),
		"position": Vector3(2.0, 0.04, 3.0),
		"yaw": 0.35
	})
	root.add_child(remote_test)
	await process_frame
	var remote_sync := remote_test.get_node_or_null("MultiplayerSynchronizer") as MultiplayerSynchronizer
	var remote_config: SceneReplicationConfig = remote_sync.replication_config if remote_sync != null else null
	var required_remote_properties: Array[NodePath] = [
		NodePath(".:network_position"),
		NodePath(".:network_yaw"),
		NodePath(".:network_head_pitch"),
		NodePath(".:network_move_speed"),
		NodePath(".:network_is_crouching"),
		NodePath(".:network_is_seated"),
		NodePath(".:network_is_sleeping"),
		NodePath(".:network_is_grounded")
	]
	var has_all_remote_properties := remote_config != null
	if remote_config != null:
		for property_path in required_remote_properties:
			if not remote_config.has_property(property_path):
				has_all_remote_properties = false
	if remote_test.name != "RemotePlayer_2" or remote_test.get_node_or_null("Avatar/CharacterAvatar") == null or remote_sync == null or remote_test.get_multiplayer_authority() != 1 or not has_all_remote_properties:
		_fail("The remote player avatar is missing one or more movement-state replication properties.")
		return

	# Simulate received network snapshots and ensure the remote avatar smooths
	# movement while applying head direction, gait speed, and the sitting pose.
	remote_test.set("network_position", Vector3(3.0, 0.04, 3.0))
	remote_test.set("network_yaw", 0.70)
	remote_test.set("network_head_pitch", 0.20)
	remote_test.set("network_move_speed", 4.8)
	remote_test.set("network_is_crouching", true)
	remote_test.set("network_is_seated", true)
	remote_test.set("network_is_sleeping", false)
	remote_test.set("network_is_grounded", true)
	remote_test.call("_process", 0.05)
	var remote_avatar := remote_test.get_node("Avatar/CharacterAvatar") as Node3D
	var remote_head := remote_avatar.get_node("Body/Head") as Node3D
	if remote_test.position.x <= 2.0 or remote_test.position.x >= 3.0 or remote_test.rotation.y <= 0.35 or remote_test.rotation.y >= 0.70:
		_fail("Remote movement and turning are not smoothly interpolated toward received snapshots.")
		return
	if not is_equal_approx(float(remote_avatar.get_meta("network_move_speed", -1.0)), 4.8) or remote_avatar.position.y >= 0.0 or not bool(remote_avatar.call("is_crafting_pose_enabled")) or absf(remote_head.rotation.x - 0.084) > 0.01:
		_fail("Remote gait speed, crouch, seated pose, or head pitch was not applied to the character model.")
		return
	remote_test.queue_free()
	await process_frame
	var clean_profile: Dictionary = network_manager.call("_sanitize_profile", {"fur_color": 999, "accessory": "invalid"})
	if int(clean_profile.get("fur_color", -1)) != CHARACTER_APPEARANCE_SCRIPT.get_fur_names().size() - 1 or str(clean_profile.get("accessory", "")) != "none":
		_fail("Remote cosmetic profile validation did not clamp invalid values.")
		return
	var audio_manager := root.get_node_or_null("AudioManager")
	if audio_manager == null or not audio_manager.call("has_sound", "yarn_pickup") or not audio_manager.call("has_sound", "cat_meow") or not audio_manager.call("has_music", "garden") or not audio_manager.call("has_music", "golden"):
		_fail("The synthesized audio library or location music is missing.")
		return
	var wall_clock := game.get_node_or_null("WallClock") as Node3D
	if wall_clock == null or wall_clock.get_node_or_null("SecondHandPivot") == null or wall_clock.get_node_or_null("MinuteHandPivot") == null or wall_clock.get_node_or_null("HourHandPivot") == null:
		_fail("The wall clock beside the workshop mirror is missing its hands.")
		return
	var sun_light := game.get_node_or_null("SunAndMoonLight") as DirectionalLight3D
	var moon := game.get_node_or_null("SkyMoon") as MeshInstance3D
	var cottage := game.get_node_or_null("GardenCraftCottage") as Node3D
	var chair := game.get_node_or_null("KnittingChair") as StaticBody3D
	var bed := game.get_node_or_null("GardenCraftCottage/CottageBed") as StaticBody3D
	if sun_light == null or moon == null or cottage == null or chair == null or bed == null:
		_fail("The sun, moon, knitting chair, garden cottage, or cottage bed is missing.")
		return
	var sun := game.get_node_or_null("SkySun") as MeshInstance3D
	var cottage_floor := game.get_node_or_null("GardenCraftCottage/Cottage floor") as StaticBody3D
	var cottage_step := game.get_node_or_null("GardenCraftCottage/CottagePorchStep") as StaticBody3D
	var cottage_sign := game.get_node_or_null("GardenCraftCottage/CottageNameSign") as Label3D
	var cottage_table := game.get_node_or_null("GardenCraftCottage/Cottage craft table top") as StaticBody3D
	if sun == null or cottage_floor == null or cottage_step == null or cottage_sign == null or cottage_table == null:
		_fail("The sun or the repaired cottage floor, step, name sign, or craft table is missing.")
		return
	var floor_shape := _get_body_box_shape(cottage_floor)
	var step_shape := _get_body_box_shape(cottage_step)
	if floor_shape == null or step_shape == null:
		_fail("The cottage floor and porch step must both have physical collision shapes.")
		return
	var floor_top := cottage.position.y + cottage_floor.position.y + floor_shape.size.y * 0.5
	var step_top := cottage.position.y + cottage_step.position.y + step_shape.size.y * 0.5
	if absf(cottage.position.y - 0.25) > 0.001 or absf(floor_top - step_top) > 0.01 or absf(cottage_sign.rotation.y - PI) > 0.01 or cottage.get_node_or_null("Label3D") != null or absf(cottage_table.position.z - float(bed.position.z)) < 1.0:
		_fail("The cottage floor and porch step are not aligned, its title is not mirrored, or the table/sign layout is incorrect.")
		return
	if (sun.mesh as SphereMesh).radius <= 2.5 or (moon.mesh as SphereMesh).radius <= 2.2:
		_fail("The sun and moon should be larger and more readable in the sky.")
		return
	if not (game.get_node_or_null("players") == null):
		_fail("The players group should be a scene group, not a separate root node.")
		return
	for visual_name in ["Wooden floor", "Left wall", "Warehouse floor", "Street ground", "Street walking path"]:
		var surface_body := game.get_node_or_null(NodePath(String(visual_name))) as StaticBody3D
		if surface_body == null:
			_fail("A room surface is missing: %s." % visual_name)
			return
		var surface_mesh: MeshInstance3D
		for surface_child in surface_body.get_children():
			if surface_child is MeshInstance3D:
				surface_mesh = surface_child
				break
		if surface_mesh == null or not (surface_mesh.material_override is ShaderMaterial):
			_fail("A room surface is missing its stylized material: %s." % visual_name)
			return
		var room_material := surface_mesh.material_override as ShaderMaterial
		if room_material.shader == null or room_material.shader.code.find("room_world_position") < 0:
			_fail("A room surface shader did not load correctly: %s." % visual_name)
			return

	var yarn_pile_nodes := get_nodes_in_group("yarn_pile")
	if yarn_pile_nodes.size() != 1:
		_fail("The yarn mountain should be represented by one optimized cluster.")
		return
	var yarn_pile := yarn_pile_nodes[0] as Area3D
	if yarn_pile == null:
		_fail("The optimized yarn pile Area3D is missing.")
		return
	var yarn_positions: Array = yarn_pile.get("ball_positions")
	if yarn_positions.size() != 1611:
		_fail("Expected 1611 yarn balls arranged as one raised-edged irregular heap, found %d." % yarn_positions.size())
		return
	var highest_yarn_y := -100.0
	var min_x := 100.0
	var max_x := -100.0
	var min_z := 100.0
	var max_z := -100.0
	for yarn_position in yarn_positions:
		var point := yarn_position as Vector3
		highest_yarn_y = maxf(highest_yarn_y, point.y)
		min_x = minf(min_x, point.x)
		max_x = maxf(max_x, point.x)
		var relative_z := point.z + 20.2
		min_z = minf(min_z, relative_z)
		max_z = maxf(max_z, relative_z)
	var ball_radius := float(yarn_pile.get("ball_radius"))
	if highest_yarn_y < 5.6 or highest_yarn_y > 5.9 or max_x > 7.6 or min_x < -7.6 or max_z > 5.8 or min_z < -5.8 or not is_equal_approx(ball_radius, 0.37):
		_fail("The yarn heap should contain identical full-size balls and have an irregular walkable profile.")
		return
	# New outer edge balls must belong to a stacked column, never a single-ball floor carpet.
	for yarn_index in range(619, yarn_positions.size()):
		var added_point: Vector3 = yarn_positions[yarn_index]
		if added_point.y > 0.40:
			continue
		var has_ball_above := false
		for support_index in range(yarn_positions.size()):
			var support_point: Vector3 = yarn_positions[support_index]
			if absf(support_point.x - added_point.x) < 0.01 and absf(support_point.z - added_point.z) < 0.01 and support_point.y > 0.8:
				has_ball_above = true
				break
		if not has_ball_above:
			_fail("An added yarn ball is lying alone on the floor instead of being part of a stacked pile.")
			return
	# All 237 new interstitial balls must sit above the floor and fill the slope.
	var interstitial_count := 0
	for yarn_index in range(949, 1186):
		var interstitial_point: Vector3 = yarn_positions[yarn_index]
		if interstitial_point.y <= 0.8:
			_fail("A new smoothing ball was left at floor level instead of filling a raised gap.")
			return
		interstitial_count += 1
	if interstitial_count != 237:
		_fail("The yarn mound did not create all 237 interstitial smoothing balls.")
		return
	# New edge balls are appended after the shipped 1186 IDs, preserving old saves.
	if yarn_positions.size() - 1186 != 425:
		_fail("The raised perimeter should append 247 balls without changing existing IDs.")
		return
	var highest_outer_edge_y := -INF
	for yarn_index in range(1186, yarn_positions.size()):
		var edge_point: Vector3 = yarn_positions[yarn_index]
		if absf(edge_point.x) >= 5.5:
			highest_outer_edge_y = maxf(highest_outer_edge_y, edge_point.y)
	if highest_outer_edge_y < 1.4:
		_fail("The outside edge of the yarn mountain was not raised into a taller shoulder.")
		return
	var rendered_instances := 0
	var yarn_surface_material: ShaderMaterial
	var yarn_multimesh: MultiMesh
	for pile_child in yarn_pile.get_children():
		if pile_child is MultiMeshInstance3D:
			yarn_multimesh = pile_child.multimesh
			rendered_instances += yarn_multimesh.instance_count
			if yarn_multimesh.mesh is SphereMesh:
				yarn_surface_material = pile_child.material_override as ShaderMaterial
	if yarn_multimesh == null:
		_fail("The yarn mountain MultiMesh is missing.")
		return
	var first_yarn_basis := yarn_multimesh.get_instance_transform(0).basis
	for yarn_index in range(1, rendered_instances):
		if not yarn_multimesh.get_instance_transform(yarn_index).basis.is_equal_approx(first_yarn_basis):
			_fail("Every yarn ball in the mountain must have the same size and orientation.")
			return
	if first_yarn_basis != Basis.IDENTITY:
		_fail("The yarn balls must keep the same unscaled sphere shape.")
	if rendered_instances != 1611:
		_fail("The new yarn mountain should render exactly 1611 uniformly shaped yarn balls.")
		return
	if yarn_surface_material == null or yarn_surface_material.shader == null or not bool(yarn_surface_material.get_shader_parameter("use_instance_color")):
		_fail("The yarn mountain is missing its reusable cartoon yarn shader or per-instance color tint.")
		return
	var yarn_shader_code: String = yarn_surface_material.shader.code
	if not yarn_shader_code.contains("diffuse_toon") or yarn_shader_code.contains("NORMAL_MAP"):
		_fail("The yarn shader should use lightweight toon shading without a normal map.")
		return
	if not yarn_shader_code.contains("wrap_a") or not yarn_shader_code.contains("wrap_b") or not yarn_shader_code.contains("wrap_c") or not yarn_shader_code.contains("fiber_glint"):
		_fail("The cartoon yarn surface should have three crossed winding paths and fine fiber highlights.")
		return
	if not yarn_multimesh.use_custom_data or not yarn_shader_code.contains("INSTANCE_CUSTOM.r") or not yarn_shader_code.contains("yarn_instance_visibility < 0.5") or not yarn_shader_code.contains("discard;"):
		_fail("The yarn shader must hide collected MultiMesh instances through their custom per-instance alpha.")
		return
	var upgrade_spool := game.get_node("WorkshopLevel1Visual/WorkshopToolSpool") as MeshInstance3D
	if upgrade_spool == null or not (upgrade_spool.material_override is ShaderMaterial) or (upgrade_spool.material_override as ShaderMaterial).shader != yarn_surface_material.shader:
		_fail("Workshop yarn spools must use the same cartoon yarn shader as the mountain.")
		return
	var round_shape: Vector3 = YARN_APPEARANCE_SCRIPT.get_shape_scale(0)
	var oval_shape: Vector3 = YARN_APPEARANCE_SCRIPT.get_shape_scale(1)
	if round_shape.is_equal_approx(oval_shape) or minf(oval_shape.x, minf(oval_shape.y, oval_shape.z)) < 0.78 or maxf(oval_shape.x, maxf(oval_shape.y, oval_shape.z)) > 1.22:
		_fail("Yarn balls should use several stable, varied shapes without extreme stretching.")
		return

	if int(ProjectSettings.get_setting("display/window/size/mode", 0)) != 3:
		_fail("The game should launch in standard fullscreen mode.")
		return
	if game.get_node_or_null("HUD/DeveloperPanel") == null or (game.get_node("HUD/DeveloperPanel") as Control).visible or not InputMap.has_action("developer_mode"):
		_fail("The F3 developer panel should exist inside the HUD, start hidden, and have a key binding.")
		return
	if float((game.get_node("Warehouse front wall left") as Node3D).position.z) > -7.3:
		_fail("The hangar entrance wall still protrudes into the workshop.")
		return
	var hangar_left_wall := game.get_node("Warehouse front wall left") as StaticBody3D
	var hangar_left_shape: BoxShape3D
	for wall_child in hangar_left_wall.get_children():
		if wall_child is CollisionShape3D and wall_child.shape is BoxShape3D:
			hangar_left_shape = wall_child.shape as BoxShape3D
	if hangar_left_shape == null:
		_fail("The hangar entrance wall is missing its box collision.")
		return
	if not is_equal_approx(hangar_left_shape.size.x, 8.55) or not is_equal_approx(absf(hangar_left_wall.position.x), 6.225):
		_fail("The hangar wall does not leave enough clearance around the door leaf.")
		return
	var hangar_door := game.get_node("WarehouseDoor") as StaticBody3D
	if not is_equal_approx(hangar_door.position.z, -7.35) or not is_equal_approx((hangar_door.get_node("CollisionShape3D").shape as BoxShape3D).size.x, 3.4):
		_fail("The hangar door leaf is not aligned with the widened opening.")
		return
	var warehouse_floor := game.get_node("Warehouse floor") as StaticBody3D
	var workshop_floor := game.get_node("Wooden floor") as StaticBody3D
	var warehouse_floor_shape: BoxShape3D
	var workshop_floor_shape: BoxShape3D
	for floor_child in warehouse_floor.get_children():
		if floor_child is CollisionShape3D and floor_child.shape is BoxShape3D:
			warehouse_floor_shape = floor_child.shape as BoxShape3D
	for floor_child in workshop_floor.get_children():
		if floor_child is CollisionShape3D and floor_child.shape is BoxShape3D:
			workshop_floor_shape = floor_child.shape as BoxShape3D
	if warehouse_floor_shape == null or workshop_floor_shape == null:
		_fail("The workshop and hangar floors are missing their collision shapes.")
		return
	var warehouse_front_edge := warehouse_floor.position.z + warehouse_floor_shape.size.z * 0.5
	var workshop_back_edge := workshop_floor.position.z - workshop_floor_shape.size.z * 0.5
	if absf(warehouse_front_edge - workshop_back_edge) > 0.01:
		_fail("The hangar and workshop floor slabs must meet edge-to-edge without overlapping.")
		return
	var player := game.get_node("Player") as CharacterBody3D
	if player == null:
		_fail("Player node was not created.")
		return
	var player_tool_rig := player.get_node_or_null("Head/Camera3D/FirstPersonCrochetHook") as Node3D
	if player_tool_rig == null or player_tool_rig.get_node_or_null("WoodenCrochetHook") == null or player_tool_rig.get_node_or_null("CrochetHookTip") == null or player_tool_rig.get_node_or_null("Hand") != null or player_tool_rig.get_node_or_null("Sleeve") != null:
		_fail("The first-person crochet hook should remain visible without a floating hand or sleeve.")
		return
	if (player.collision_mask & 4) == 0:
		_fail("The player collision mask must include the individual yarn ball collision layer.")
		return
	var drop_buttons: Array = game.get("inventory_drop_buttons")
	if drop_buttons.size() != 16:
		_fail("Every inventory slot should have its own drop button.")
		return
	for drop_button in drop_buttons:
		if (drop_button as Button).text != "Выбросить" or not (drop_button as Button).disabled:
			_fail("Empty inventory slots should have disabled buttons labelled exactly 'Выбросить'.")
			return
	var inventory_labels: Array = game.get("inventory_slot_labels")
	var inventory_icons: Array = game.get("inventory_slot_swatches")
	if inventory_icons.size() != 16:
		_fail("Each inventory slot should have a dedicated yarn-ball icon.")
		return
	for icon in inventory_icons:
		if not (icon is Control) or not icon.has_method("set_yarn_colors"):
			_fail("Inventory slots must show yarn-ball illustrations instead of flat color rectangles.")
			return
	for slot_label in inventory_labels:
		if (slot_label as Label).text.contains("выбросить"):
			_fail("Yarn slot labels should show only yarn counts, not duplicate drop instructions.")
			return
	if game.get_node_or_null("FinishedToyDisplayTable") == null or game.get_node_or_null("FinishedToyDisplaySign") == null:
		_fail("The dedicated finished-toy display table is missing.")
		return
	var toy_table := game.get_node("FinishedToyDisplayTable") as Node3D
	var toy_sign := game.get_node("FinishedToyDisplaySign") as Label3D
	if toy_table.position.x < 3.0 or absf(toy_table.position.z - 5.75) > 0.01 or absf(toy_sign.rotation.y - PI) > 0.01:
		_fail("Finished toys table was not moved beside the garden door with its sign mirrored.")
		return
	var table_shape: BoxShape3D
	for table_child in toy_table.get_children():
		if table_child is CollisionShape3D and table_child.shape is BoxShape3D:
			table_shape = table_child.shape as BoxShape3D
	if table_shape == null or table_shape.size.z > 2.05:
		_fail("The finished-toy table is too deep and clips into the garden window.")
		return
	var display_case := game.get_node("ShowcaseUpgradeVisual") as Node3D
	var garden_window := game.get_node("GardenShowcaseWindow") as MeshInstance3D
	var garden_window_mesh := garden_window.mesh as BoxMesh
	if absf(display_case.position.z - toy_table.position.z) > 0.01 or absf(display_case.position.y - 1.02) > 0.01 or garden_window_mesh == null or garden_window_mesh.size.x < 3.7 or garden_window_mesh.size.y < 2.1 or absf(garden_window.position.y - 1.90) > 0.01:
		_fail("The showcase is not resting on the table or aligned behind the garden-facing display window.")
		return
	if game.get_node_or_null("WorkshopAchievementBoard") == null or game.get_node_or_null("WorkshopAchievementStats") == null:
		_fail("The collection shelf and achievements board are missing.")
		return
	var achievement_text := game.get_node("WorkshopAchievementStats") as Label3D
	if achievement_text.billboard != BaseMaterial3D.BILLBOARD_DISABLED or absf(achievement_text.rotation.y - PI * 0.5) > 0.01:
		_fail("Achievement statistics must be fixed to the wooden board, not billboarded in the air.")
		return
	if game.get_node_or_null("FinishedToyDisplaySignPlaque") != null or game.get_node_or_null("GardenDoorSignPlaque") == null or game.get_node_or_null("WarehouseDoorSignPlaque") == null:
		_fail("The finished-toy sign still has its wooden backing, or another required sign plate is missing.")
		return
	if game.get_node_or_null("WorkbenchYarnBasket") == null or game.get_node_or_null("WorkbenchScissorPivot") != null or game.get_node_or_null("WorkbenchScissorBlade") != null:
		_fail("The workbench should keep the yarn basket and remove misplaced scissors.")
		return
	if game.get_node_or_null("GardenPawPrint") == null or game.get_node_or_null("GardenFlowerPot") == null or game.get_node_or_null("GardenSkyCloud_0") == null:
		_fail("The garden atmosphere details are missing.")
		return
	var garden_door_sign := game.get_node_or_null("GardenDoorSign") as Label3D
	if garden_door_sign == null or garden_door_sign.text != "САД" or absf(garden_door_sign.rotation.y - PI) > 0.01 or garden_door_sign.billboard != BaseMaterial3D.BILLBOARD_DISABLED:
		_fail("The sign above the garden door is missing or not fixed to its plaque.")
		return
	var ceiling_fixture := game.get_node_or_null("WorkshopCeilingLamp") as Node3D
	if ceiling_fixture == null or ceiling_fixture.get_node_or_null("WorkshopCeilingGlow") == null:
		_fail("The fixed ceiling light above the workbench is missing.")
		return
	if game.get_node_or_null("WorkshopLevel3Visual/WorkshopPendantLight") != null or game.get_node_or_null("WorkshopLevel3Visual/WorkshopPendantGlow") != null:
		_fail("The third workshop upgrade still contains the unwanted pendant light or glow.")
		return
	if ceiling_fixture.position.distance_to(Vector3(0.2, 4.43, -1.0)) > 0.01:
		_fail("The workshop ceiling light was moved away from its original position over the table.")
		return
	var hud := game.get_node("HUD") as CanvasLayer
	for hud_child in hud.get_children():
		if hud_child is Label and (str(hud_child.text).contains("YARN & PAWS") or str(hud_child.text).contains("WASD — ходьба")):
			_fail("The game title or keyboard instructions are still visible in the HUD.")
			return
	if int(game.call("_get_inventory_capacity")) != 3 or int(game.call("_get_inventory_slot_capacity")) != 1:
		_fail("A new backpack should start with one cell holding three balls.")
		return
	var inventory_panel := game.get("inventory_panel") as Control
	if inventory_panel == null or inventory_panel.custom_minimum_size.y < 600.0:
		_fail("The backpack and all four inventory rows must fit in the inventory window.")
		return
	var original_inventory: Array[Dictionary] = game.get("yarn_inventory")
	var test_inventory: Array[Dictionary] = []
	game.set("yarn_inventory", test_inventory)
	for test_color in ["f16699", "64aa77", "6c88dd"]:
		if int(game.call("_store_yarn_color", test_color, 1)) != 1:
			_fail("The starter inventory could not collect three yarn balls.")
			return
	game.call("_update_inventory_ui")
	var one_mixed_cell: Array = game.get("yarn_inventory")
	var mixed_cell_colors: Array = game.call("_get_stack_colors", one_mixed_cell[0])
	var drawn_yarn_colors: Array = inventory_icons[0].get("yarn_colors")
	if drawn_yarn_colors.size() != 3:
		_fail("A mixed-color inventory stack should display three individual colored yarn balls.")
		return
	if one_mixed_cell.size() != 1 or int(one_mixed_cell[0].get("count", 0)) != 3 or mixed_cell_colors.size() != 3:
		_fail("Three yarn balls of different colours should fit in the single starter cell.")
		return
	if int(game.call("_store_yarn_color", "f1c45a", 1)) != 0:
		_fail("A fourth yarn ball should not fit before the first backpack upgrade.")
		return
	game.set("yarn_inventory", original_inventory)
	game.call("_update_inventory_ui")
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
	var hangar_window_frame := game.get_node("Warehouse window frame left") as StaticBody3D
	var hangar_window_frame_shape: BoxShape3D
	for frame_child in hangar_window_frame.get_children():
		if frame_child is CollisionShape3D and frame_child.shape is BoxShape3D:
			hangar_window_frame_shape = frame_child.shape as BoxShape3D
	if hangar_window_frame_shape == null or hangar_window_frame.position.z + hangar_window_frame_shape.size.z * 0.5 >= -7.525:
		_fail("The hangar upper-window frame is still intersecting the shared workshop/hangar wall.")
		return
	if get_nodes_in_group("world_bounds").size() < 6:
		_fail("Garden boundary collision group is incomplete.")
		return

	var menu_viewport := game.get_node_or_null("HUD/MainMenuPanel/MenuScene3D/MenuViewport") as SubViewport
	if menu_viewport == null:
		_fail("High-resolution 3D main menu viewport was not created.")
		return
	var editor_model := game.get("character_preview_model") as Node3D
	var editor_camera := game.get_node_or_null("HUD/CharacterEditorPanel/CharacterEditorContent/CharacterPreview/CharacterPreviewViewport/CharacterPreviewCamera") as Camera3D
	if editor_model == null or not editor_model.visible or editor_model.get_node_or_null("Body") == null or editor_model.get_node_or_null("Face") == null or editor_camera == null or not editor_camera.current:
		_fail("The character editor preview must render the player model in its dedicated 3D viewport.")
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
	if game.get_node_or_null("HUD/MainMenuPanel/MenuCard/MenuButtons/ПЕРСОНАЖ") == null:
		_fail("The main menu is missing the Character Editor button.")
		return
	var character_editor := game.get_node_or_null("HUD/CharacterEditorPanel") as PanelContainer
	if character_editor == null or character_editor.visible:
		_fail("The character editor panel is missing or should start hidden.")
		return
	var settings_panel := game.get_node_or_null("HUD/SettingsPanel") as PanelContainer
	if settings_panel == null or settings_panel.visible or settings_panel.get_node_or_null("SettingsScroll/SettingsContent/MouseSensitivitySlider") == null or settings_panel.get_node_or_null("SettingsScroll/SettingsContent/MasterVolumeSlider") == null:
		_fail("The shared settings panel should exist, start hidden, and expose mouse sensitivity and master volume.")
		return
	if game.get_node_or_null("HUD/PausePanel/PauseContent/PauseSettingsButton") == null:
		_fail("The pause menu is missing its settings button.")
		return
	game.call("_open_settings", "menu")
	if not settings_panel.visible or (game.get_node("HUD/MainMenuPanel/MenuCard") as Control).visible:
		_fail("Settings opened from the main menu without replacing the menu card.")
		return
	game.call("_close_settings")
	if settings_panel.visible or not (game.get_node("HUD/MainMenuPanel/MenuCard") as Control).visible:
		_fail("Returning from menu settings did not restore the main menu.")
		return
	for option_name in ["CharacterGenderOption", "CharacterFurOption", "CharacterHairOption", "CharacterAccessoryOption", "CharacterOutfitOption", "CharacterFurPatternOption", "CharacterEyeColorOption", "CharacterEyeShapeOption", "CharacterPupilShapeOption", "CharacterTailStyleOption"]:
		var character_option := game.get_node_or_null("HUD/CharacterEditorPanel/CharacterEditorContent/CharacterControlsScroll/CharacterControls/" + option_name + "Row/" + option_name) as OptionButton
		if character_option == null or character_option.item_count < 2:
			_fail("Character editor option is missing or has too few choices: " + option_name)
			return
	var fur_names: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_fur_names()
	if fur_names.size() != 12:
		_fail("The character editor should offer twelve coat colors.")
		return
	var fur_pattern_ids: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_fur_pattern_ids()
	if fur_pattern_ids.size() != 5 or CHARACTER_APPEARANCE_SCRIPT.get_fur_pattern_names().size() != 5:
		_fail("The character editor should offer five coat patterns.")
		return
	var pattern_test_root := Node3D.new()
	root.add_child(pattern_test_root)
	for pattern_id in fur_pattern_ids:
		var pattern_model: Node3D = CHARACTER_APPEARANCE_SCRIPT.create_character(pattern_test_root, {"gender":"male","fur_color":0,"hairstyle":"none","accessory":"none","outfit":"none","fur_pattern":pattern_id}, "PatternTest_" + pattern_id)
		if pattern_id == "none" and pattern_model.get_node_or_null("FurPattern") != null:
			_fail("The plain coat option should not add pattern geometry.")
			return
		if pattern_id != "none" and pattern_model.get_node_or_null("FurPattern") == null:
			_fail("A selectable coat pattern did not create visible markings: " + pattern_id)
			return
	pattern_test_root.queue_free()
	var eye_color_names: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_eye_color_names()
	var eye_shape_ids: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_eye_shape_ids()
	var pupil_shape_ids: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_pupil_shape_ids()
	var tail_style_ids: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_tail_style_ids()
	if eye_color_names.size() != 6 or eye_shape_ids.size() != 3 or pupil_shape_ids.size() != 3 or tail_style_ids.size() != 3:
		_fail("The character editor should offer eye colors, eye/pupil shapes and three tail styles.")
		return
	var feature_test_root := Node3D.new()
	root.add_child(feature_test_root)
	for eye_shape_id in eye_shape_ids:
		var eye_model: Node3D = CHARACTER_APPEARANCE_SCRIPT.create_character(feature_test_root, {"eye_shape":eye_shape_id,"eye_color":5,"pupil_shape":"star","tail_style":"fluffy"}, "EyeTest_" + eye_shape_id)
		var eye_face := eye_model.get_node("Face") as Node3D
		var eye_tail := eye_model.get_node("Tail") as Node3D
		var has_eye := false
		var has_pupil := false
		var has_star_ray := false
		var has_tail_fluff := false
		for face_part in eye_face.get_children():
			var part_name := str(face_part.name)
			has_eye = has_eye or part_name.begins_with("Eye_")
			has_pupil = has_pupil or part_name.begins_with("Pupil_")
			has_star_ray = has_star_ray or part_name.begins_with("PupilRay_")
		for tail_part in eye_tail.get_children():
			has_tail_fluff = has_tail_fluff or str(tail_part.name).begins_with("TailFluff_")
		if not has_eye or not has_pupil or not has_star_ray or not has_tail_fluff:
			_fail("An eye shape, eye color, star pupil or fluffy tail did not produce its model parts.")
			return
	for tail_style_id in tail_style_ids:
		var tail_model: Node3D = CHARACTER_APPEARANCE_SCRIPT.create_character(feature_test_root, {"tail_style":tail_style_id}, "TailTest_" + tail_style_id)
		if tail_model.get_node_or_null("Tail") == null or tail_model.get_node_or_null("Tail/TailSegment_0") == null:
			_fail("A selectable tail style did not create the avatar tail.")
			return
	feature_test_root.queue_free()
	var outfit_ids: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_outfit_ids()
	if outfit_ids.size() != 4 or CHARACTER_APPEARANCE_SCRIPT.get_outfit_names().size() != 4:
		_fail("The character editor should offer four clothing styles.")
		return
	var outfit_test_root := Node3D.new()
	root.add_child(outfit_test_root)
	for outfit_id in outfit_ids:
		var outfit_model: Node3D = CHARACTER_APPEARANCE_SCRIPT.create_character(outfit_test_root, {"gender":"male","fur_color":0,"hairstyle":"none","accessory":"none","outfit":outfit_id}, "OutfitTest_" + outfit_id)
		if outfit_id == "none" and outfit_model.get_node_or_null("Outfit") != null:
			_fail("The default outfit should not add clothing geometry.")
			return
		if outfit_id != "none" and outfit_model.get_node_or_null("Outfit") == null:
			_fail("A selectable clothing style did not create visible clothing geometry: " + outfit_id)
			return
	outfit_test_root.queue_free()
	var avatar := game.get_node_or_null("Player/CharacterAvatar") as Node3D
	var first_person_camera := game.get_node_or_null("Player/Head/Camera3D") as Camera3D
	if avatar == null or not avatar.visible or avatar.get_node_or_null("Body") == null or avatar.get_node_or_null("Face") == null:
		_fail("The player's full cat avatar model is missing or hidden in the playable scene.")
		return
	var avatar_hook := avatar.get_node_or_null("MouthCrochetHook")
	var avatar_tail := avatar.get_node_or_null("Tail") as Node3D
	if avatar_hook != null or avatar_tail == null or avatar.get_script() == null or not avatar.has_method("play_action"):
		_fail("The avatar should not have a hook in its mouth and should support its interaction animations.")
		return
	for limb_path in ["Body/FrontLeg_Left", "Body/FrontLeg_Right", "Body/RearLeg_Left", "Body/RearLeg_Right"]:
		if avatar.get_node_or_null(limb_path) == null:
			_fail("The avatar locomotion rig is missing a leg: " + limb_path)
			return
	var front_leg := avatar.get_node("Body/FrontLeg_Left") as Node3D
	var front_paw := avatar.get_node("Body/FrontPaw_Left") as Node3D
	var leg_home := front_leg.position
	player.velocity = Vector3(3.2, 0.0, 0.0)
	avatar.call("_process", 0.25)
	if front_leg.position.is_equal_approx(leg_home):
		_fail("The avatar walk animation did not move its front paw and leg.")
		return
	player.velocity = Vector3(6.0, 0.0, 0.0)
	avatar.call("_process", 0.18)
	if is_zero_approx(front_leg.rotation.x):
		_fail("The avatar run animation did not animate its limbs.")
		return
	player.velocity = Vector3.ZERO
	avatar.call("_process", 0.10)
	var paw_home := front_paw.position
	avatar.call("play_action", "pickup")
	avatar.call("_process", 0.12)
	if front_paw.position.is_equal_approx(paw_home):
		_fail("The avatar pickup animation did not lift and reach with its front paws.")
		return
	if first_person_camera == null or first_person_camera.cull_mask != 5:
		_fail("The first-person camera must keep the avatar hidden while rendering the room walls and first-person world layer.")
		return
	var avatar_body := avatar.get_node("Body") as Node3D
	var avatar_torso := avatar_body.get_node("Torso") as MeshInstance3D
	if avatar_torso == null or avatar_torso.layers != 2:
		_fail("The player avatar is not assigned to the dedicated third-person render layer.")
		return
	var avatar_body_home := avatar_body.position
	avatar.call("set_crafting_pose", true)
	avatar.call("_process", 0.18)
	if not bool(avatar.call("is_crafting_pose_enabled")) or avatar_body.position.y >= avatar_body_home.y - 0.025:
		_fail("The avatar did not lower its body into the sustained workbench crafting pose.")
		return
	avatar.call("set_crafting_pose", false)
	avatar.call("_process", 0.30)
	if avatar_body.position.y < avatar_body_home.y - 0.02:
		_fail("The avatar did not smoothly return from the crafting pose.")
		return
	var mirror_editor := game.get_node_or_null("Workshop mirror")
	if mirror_editor == null or not mirror_editor.has_method("interact") or not mirror_editor.call("is_reflection_active"):
		_fail("The workshop mirror is not rendering a live reflection.")
		return
	var mirror_viewport := mirror_editor.get_node_or_null("MirrorReflectionViewport") as SubViewport
	var mirror_camera := mirror_editor.get_node_or_null("MirrorReflectionViewport/MirrorReflectionCamera") as Camera3D
	var mirror_surface := mirror_editor.get_node_or_null("MirrorReflectiveSurface") as MeshInstance3D
	if mirror_viewport == null or mirror_camera == null or mirror_surface == null or mirror_viewport.world_3d != game.get_viewport().world_3d or mirror_viewport.size != Vector2i(780, 1440) or mirror_camera.keep_aspect != Camera3D.KEEP_HEIGHT:
		_fail("The mirror reflection viewport is not connected to the active workshop world.")
		return
	var mirror_material := mirror_surface.material_override as StandardMaterial3D if mirror_surface != null else null
	if mirror_camera.cull_mask != 3 or mirror_surface.layers != 4 or mirror_material == null or mirror_material.albedo_texture != mirror_viewport.get_texture():
		_fail("The mirror camera, reflective panel, or live viewport texture is not configured correctly.")
		return
	var main_camera := game.get_node("Player/Head/Camera3D") as Camera3D
	var original_camera_transform := main_camera.global_transform
	var test_camera_transform := original_camera_transform
	test_camera_transform.origin += Vector3(0.23, 0.08, -0.17)
	test_camera_transform.basis = (Basis(Vector3.UP, 0.21) * original_camera_transform.basis).orthonormalized()
	main_camera.global_transform = test_camera_transform
	mirror_editor.call("_sync_reflection_camera")
	var mirror_plane_normal := mirror_surface.global_transform.basis.z.normalized()
	var mirror_plane_point := mirror_surface.global_position
	var signed_mirror_distance := (main_camera.global_position - mirror_plane_point).dot(mirror_plane_normal)
	var expected_mirror_position := main_camera.global_position - 2.0 * signed_mirror_distance * mirror_plane_normal
	var source_basis := main_camera.global_transform.basis.orthonormalized()
	var expected_mirror_forward := -source_basis.z.normalized()
	expected_mirror_forward -= 2.0 * mirror_plane_normal * expected_mirror_forward.dot(mirror_plane_normal)
	expected_mirror_forward = expected_mirror_forward.normalized()
	var expected_mirror_up := source_basis.y.normalized()
	expected_mirror_up -= 2.0 * mirror_plane_normal * expected_mirror_up.dot(mirror_plane_normal)
	expected_mirror_up = (expected_mirror_up - expected_mirror_forward * expected_mirror_up.dot(expected_mirror_forward)).normalized()
	var actual_mirror_forward := -mirror_camera.global_transform.basis.z.normalized()
	var actual_mirror_up := mirror_camera.global_transform.basis.y.normalized()
	var mirror_material_for_orientation := mirror_surface.material_override as StandardMaterial3D
	if not mirror_camera.global_position.is_equal_approx(expected_mirror_position) or actual_mirror_forward.dot(expected_mirror_forward) < 0.999 or actual_mirror_up.dot(expected_mirror_up) < 0.999 or mirror_camera.global_transform.basis.determinant() < 0.999:
		_fail("The mirror camera did not reproduce the true reflected position and orientation.")
		return
	if mirror_material_for_orientation.uv1_scale != Vector3.ONE or mirror_material_for_orientation.uv1_offset != Vector3.ZERO:
		_fail("The mirror image must be reflected by the camera transform, not by a second texture flip.")
		return
	for frame_name in ["Mirror frame top", "Mirror frame bottom", "Mirror frame side A", "Mirror frame side B"]:
		var frame_body := game.get_node(frame_name) as StaticBody3D
		var frame_mesh := frame_body.get_child(1) as MeshInstance3D
		if frame_mesh.layers != 4:
			_fail("The wooden frame must not obstruct the virtual mirror camera.")
			return
	if (mirror_surface.layers & main_camera.cull_mask) == 0 or mirror_camera.cull_mask != 3 or (mirror_camera.cull_mask & 4) != 0 or not bool(mirror_editor.call("is_tracking_camera")) or int(mirror_editor.call("get_tracked_camera_instance_id")) != main_camera.get_instance_id():
		_fail("The mirror glass is hidden from the player or the reflection camera is not tracking the active camera.")
		return
	main_camera.global_transform = original_camera_transform
	mirror_editor.call("_sync_reflection_camera")
	var workshop_left_wall := game.get_node("Left wall") as StaticBody3D
	var warehouse_left_wall := game.get_node("Warehouse left wall") as StaticBody3D
	if (workshop_left_wall.get_child(1) as MeshInstance3D).layers != 4 or (warehouse_left_wall.get_child(1) as MeshInstance3D).layers != 4:
		_fail("The side walls must stay visible to the player but be omitted from the mirror camera.")
		return
	if mirror_editor.get_interaction_text().find("изменить внешность") < 0:
		_fail("Workshop mirror interaction prompt does not offer character customization.")
		return
	var accessory_test_root := Node3D.new()
	root.add_child(accessory_test_root)
	var bow_test: Node3D = CHARACTER_APPEARANCE_SCRIPT.create_character(accessory_test_root, {"gender":"male","fur_color":0,"hairstyle":"none","accessory":"bow"}, "BowPlacementTest")
	var bow_knot := bow_test.get_node("Accessory/BowKnot") as MeshInstance3D
	var bow_left := bow_test.get_node("Accessory/BowLeft") as MeshInstance3D
	var bow_right := bow_test.get_node("Accessory/BowRight") as MeshInstance3D
	if bow_knot == null or bow_left == null or bow_right == null or bow_knot.position.y < 1.82 or bow_knot.position.z > -0.33:
		_fail("The bow is not centered on the upper front of the left ear.")
		return
	var scarf_test: Node3D = CHARACTER_APPEARANCE_SCRIPT.create_character(accessory_test_root, {"gender":"male","fur_color":0,"hairstyle":"none","accessory":"scarf"}, "ScarfPlacementTest")
	var scarf_collar := scarf_test.get_node("Accessory/ScarfCollar") as MeshInstance3D
	var scarf_left := scarf_test.get_node("Accessory/ScarfEndLeft") as MeshInstance3D
	var scarf_right := scarf_test.get_node("Accessory/ScarfEndRight") as MeshInstance3D
	if scarf_collar == null or scarf_left == null or scarf_right == null or (scarf_collar.mesh as TorusMesh).outer_radius < 0.38 or not is_equal_approx(scarf_collar.rotation.x, PI * 0.5) or scarf_left.position.z > -0.40 or scarf_right.position.z > -0.40:
		_fail("The scarf must wrap horizontally around the neck and have two short, separate ends on the chest.")
		return
	accessory_test_root.queue_free()
	if game.get_node_or_null("CrochetWorkbench") == null:
		_fail("Crochet workbench is missing.")
		return

	var garden_entry_door := game.get_node("StreetDoor") as StaticBody3D
	var street_door_panel := garden_entry_door.get_node("DoorPanel") as MeshInstance3D
	if not is_equal_approx(garden_entry_door.position.z, 7.0) or not is_equal_approx((street_door_panel.mesh as BoxMesh).size.x, 3.4):
		_fail("The garden door is not aligned inside its front wall opening.")
		return
	var garden_sign := game.get_node_or_null("GardenSign") as Label3D
	if garden_sign == null or garden_sign.text != "МУР-МОТОК":
		_fail("Garden shop name sign is missing or has incorrect text.")
		return
	if absf(garden_sign.rotation.y) > 0.001:
		_fail("Garden sign is not facing the garden path.")
		return
	var ground_mesh := game.get_node("Street ground").get_child(1) as MeshInstance3D
	var garden_ground_material := ground_mesh.material_override as ShaderMaterial
	var garden_path_mesh := game.get_node("Street walking path").get_child(1) as MeshInstance3D
	var garden_path_material := garden_path_mesh.material_override as ShaderMaterial
	if garden_ground_material == null or garden_path_material == null:
		_fail("The garden lawn and walkway must use the stylized room surface shader.")
		return
	var garden_ground_color := garden_ground_material.get_shader_parameter("base_color") as Color
	var garden_path_color := garden_path_material.get_shader_parameter("base_color") as Color
	if garden_ground_color.g <= garden_ground_color.r or absf(garden_path_color.r - 0.61) > 0.02 or absf(garden_path_color.g - 0.62) > 0.02:
		_fail("The garden lawn and restored gray walkway colours are incorrect.")
		return
	var waiting_sign := game.get_node("WaitingAreaUpgradeVisual/WaitingAreaSign") as Label3D
	if waiting_sign == null or waiting_sign.text != "ЗОНА ОЖИДАНИЯ" or absf(waiting_sign.rotation.y - PI) > 0.01:
		_fail("The waiting-area sign is missing or has not been mirrored.")
		return
	var warehouse_sign := game.get_node_or_null("WarehouseShopSign") as Label3D
	if warehouse_sign == null or warehouse_sign.text != "МУР-МОТОК":
		_fail("Hangar shop name sign is missing or has incorrect text.")
		return
	if absf(warehouse_sign.rotation.y) > 0.001:
		_fail("Hangar sign is not facing into the yarn storage room.")
		return
	var street_lamp_arms := get_nodes_in_group("street_lamp_arms")
	if street_lamp_arms.size() != 6:
		_fail("The garden must contain six street lamp arms.")
		return
	var mirrored_lamp_count := 0
	var normal_lamp_count := 0
	var left_lamp_zs: Dictionary = {}
	var right_lamp_zs: Dictionary = {}
	for lamp_arm in street_lamp_arms:
		var pole_x := float(lamp_arm.get_meta("lamp_center_x", 0.0))
		var pole_z := float(lamp_arm.get_meta("lamp_center_z", 0.0))
		var arm_direction := float(lamp_arm.get_meta("arm_direction", 0.0))
		var is_mirrored := bool(lamp_arm.get_meta("mirrored", false))
		var z_key := "%.3f" % pole_z
		if pole_x < 0.0:
			normal_lamp_count += 1
			left_lamp_zs[z_key] = true
			if is_mirrored or arm_direction != 1.0 or lamp_arm.position.x <= pole_x:
				_fail("A left-side garden lamp must point inward toward the walkway.")
				return
		else:
			mirrored_lamp_count += 1
			right_lamp_zs[z_key] = true
			if not is_mirrored or arm_direction != -1.0 or lamp_arm.position.x >= pole_x:
				_fail("A right-side garden lamp must point inward as the mirror of the left lamp.")
				return
	if mirrored_lamp_count != 3 or normal_lamp_count != 3 or left_lamp_zs.size() != 3 or right_lamp_zs.size() != 3:
		_fail("The three lamp pairs are missing or duplicated.")
		return
	for z_key in left_lamp_zs:
		if not right_lamp_zs.has(z_key):
			_fail("Left and right garden lamps are not positioned symmetrically along the walkway.")
			return
	if game.get_node_or_null("HUD/EconomyLabel") == null:
		_fail("Shop economy HUD is missing.")
		return
	if game.get_node_or_null("HUD/CustomerTimerLabel") == null:
		_fail("Customer countdown HUD is missing.")
		return
	var timer_hud := game.get("customer_timer_hud_label") as Label
	if timer_hud == null or timer_hud.visible:
		_fail("The top timer should remain hidden until a customer arrives.")
		return
	if game.get_node_or_null("HUD/OrderQueueLabel") != null or game.get("order_queue_label") != null:
		_fail("An extra upcoming-orders panel is still overlapping the active order.")
		return
	if game.get("shop_upgrades_panel") == null or game.get_node_or_null("UpgradeShelfInteractable") == null or game.get_node_or_null("UpgradeShelfSign") == null or game.get("upgrade_detail_panel") == null:
		_fail("The upgrade shelf, sign or detail panel is missing.")
		return
	var shelf_sign := game.get_node("UpgradeShelfSign") as Label3D
	if not is_equal_approx(shelf_sign.rotation.y, -PI * 0.5):
		_fail("The upgrade shelf sign is still facing the wrong direction.")
		return
	var hangar_door_sign := game.get_node_or_null("WarehouseDoorSign") as Label3D
	if hangar_door_sign == null or hangar_door_sign.text != "АНГАР":
		_fail("The sign above the workshop door should read АНГАР.")
		return
	if game.get_node_or_null("WarehouseDoorUpperWindow") == null or game.get_node_or_null("WarehouseDoorWallInfill") == null:
		_fail("The wall strip and high window above the hangar door are missing.")
		return
	var warehouse_stools := get_nodes_in_group("warehouse_physical_stools")
	if not warehouse_stools.is_empty():
		_fail("The hangar should no longer contain the physical stools.")
		return
	var warehouse_crates := get_nodes_in_group("warehouse_crates")
	if warehouse_crates.size() != 4:
		_fail("Both hangar crates and their lids should have physical collision bodies.")
		return
	for crate_node in warehouse_crates:
		var crate_body := crate_node as StaticBody3D
		if crate_body == null or crate_body.collision_layer == 0:
			_fail("A hangar crate is missing its solid collision body.")
			return
		var crate_collision_count := 0
		for crate_child in crate_body.get_children():
			if crate_child is CollisionShape3D and not (crate_child as CollisionShape3D).disabled:
				crate_collision_count += 1
		if crate_collision_count != 1:
			_fail("A hangar crate or lid is missing its collision shape.")
			return
	for window_frame_name in ["Warehouse window frame left", "Warehouse window frame right", "Warehouse window frame top", "Warehouse window frame bottom", "Warehouse window mullion vertical", "Warehouse window mullion horizontal"]:
		if game.get_node_or_null(window_frame_name) == null:
			_fail("The hangar window is missing its frame component: " + window_frame_name)
			return
	var hangar_lintel := game.get_node("Warehouse front lintel") as StaticBody3D
	var hangar_header := game.get_node("Warehouse upper window header") as StaticBody3D
	var lintel_shape := hangar_lintel.get_child(0).shape as BoxShape3D
	var header_shape := hangar_header.get_child(0).shape as BoxShape3D
	var lintel_bottom := hangar_lintel.position.y - lintel_shape.size.y * 0.5
	var header_top := hangar_header.position.y + header_shape.size.y * 0.5
	if header_top < lintel_bottom + 0.01 or header_shape.size.y < 0.45:
		_fail("The hangar upper window header leaves a bright slit above the frame.")
		return
	var left_window_side := game.get_node("Warehouse upper window side left") as StaticBody3D
	var right_window_side := game.get_node("Warehouse upper window side right") as StaticBody3D
	var left_side_shape := left_window_side.get_child(0).shape as BoxShape3D
	var right_side_shape := right_window_side.get_child(0).shape as BoxShape3D
	var hangar_sill := game.get_node("Warehouse upper window sill") as StaticBody3D
	var sill_shape := hangar_sill.get_child(0).shape as BoxShape3D
	var sill_bottom := hangar_sill.position.y - sill_shape.size.y * 0.5
	if left_window_side.position.y + left_side_shape.size.y * 0.5 < lintel_bottom + 0.01 or right_window_side.position.y + right_side_shape.size.y * 0.5 < lintel_bottom + 0.01 or left_window_side.position.y - left_side_shape.size.y * 0.5 > sill_bottom - 0.01 or right_window_side.position.y - right_side_shape.size.y * 0.5 > sill_bottom - 0.01:
		_fail("The hangar upper-window side walls leave a bright horizontal slit around the frame.")
		return
	if sill_shape.size.x > 2.51 or header_shape.size.x > 2.51:
		_fail("The upper window sill/header overlap the side wall sections.")
		return
	var hangar_door_top_frame := game.get_node("Door frame top").get_child(0).shape as BoxShape3D
	if hangar_door_top_frame.size.y < 0.45:
		_fail("The hangar door top frame does not meet the wall infill above it.")
		return
	if game.get_node_or_null("CrochetHook") != null:
		_fail("A spare crochet hook is still lying on the knitting table.")
		return

	game.call("_start_new_game")
	print("SMOKE_STAGE: new_game_started")
	if int(game.get("story_step")) != 0 or game.get_node_or_null("HUD/StoryTracker") == null:
		_fail("A new game did not start the story prologue or build its objective tracker.")
		return
	if not bool(game.get("daytime_active")) or not is_equal_approx(float(game.call("_get_day_cycle_duration")), 1440.0) or not is_equal_approx(float(game.get("day_cycle_phase")), 10.0 / 24.0):
		_fail("A new game should start at 10:00, with one real second equal to one in-game minute.")
		return
	if not bool(game.call("_is_daytime_phase", 10.0 / 24.0)) or not bool(game.call("_is_daytime_phase", 21.99 / 24.0)) or bool(game.call("_is_daytime_phase", 22.0 / 24.0)) or bool(game.call("_is_daytime_phase", 9.99 / 24.0)):
		_fail("The day/night boundaries should be exactly 10:00 and 22:00.")
		return
	game.set("day_cycle_phase", 23.0 / 24.0)
	game.call("_update_day_night_visuals")
	if bool(game.get("daytime_active")) or not moon.visible or sun_light.light_energy >= 0.2:
		_fail("The night cycle did not show the moon and reduce daylight.")
		return
	game.call("_close_customer_visits_for_night")
	game.call("_spawn_customer")
	if game.get("active_customer") != null:
		_fail("A new customer appeared during the night.")
		return
	game.set("day_cycle_phase", 10.0 / 24.0)
	game.call("_update_day_night_visuals")
	if not bool(game.get("daytime_active")) or moon.visible or not sun.visible:
		_fail("The moon should disappear and the sun should be visible from 10:00.")
		return
	var player_for_rest := game.get_node("Player")
	player_for_rest.call("sit_down", Vector3(0.2, 0.04, 0.75), 0.0, Vector3(0.2, 0.04, 1.78))
	if not bool(player_for_rest.get("is_seated")):
		_fail("The player could not sit on the workbench chair.")
		return
	player_for_rest.call("leave_resting_place")
	if bool(player_for_rest.get("is_seated")):
		_fail("The player could not stand up from the workbench chair.")
		return
	game.set("day_cycle_phase", 23.0 / 24.0)
	game.call("_update_day_night_visuals")
	var sleep_reply: String = game.call("request_player_sleep", player_for_rest, bed)
	if bool(player_for_rest.get("is_sleeping")) or not bool(game.get("daytime_active")) or sleep_reply.find("утро") < 0 or not is_equal_approx(float(game.get("day_cycle_phase")), 10.0 / 24.0) or not str((game.get("day_status_label") as Label).text).contains("10:00"):
		_fail("The single-player bed interaction did not skip the night and wake the player.")
		return
	game.call("_toggle_pause")
	var pause_settings_panel := game.get_node("HUD/SettingsPanel") as PanelContainer
	if not (game.get_tree().paused) or not (game.get_node("HUD/PausePanel") as Control).visible:
		_fail("The pause menu did not open before settings were tested.")
		return
	game.call("_open_settings", "pause")
	if not pause_settings_panel.visible or (game.get_node("HUD/PausePanel") as Control).visible:
		_fail("Opening settings from the pause menu did not replace the pause panel.")
		return
	var sensitivity_slider := game.get_node("HUD/SettingsPanel/SettingsScroll/SettingsContent/MouseSensitivitySlider") as HSlider
	var volume_slider := game.get_node("HUD/SettingsPanel/SettingsScroll/SettingsContent/MasterVolumeSlider") as HSlider
	var music_slider := game.get_node("HUD/SettingsPanel/SettingsScroll/SettingsContent/MusicVolumeSlider") as HSlider
	var effects_slider := game.get_node("HUD/SettingsPanel/SettingsScroll/SettingsContent/EffectsVolumeSlider") as HSlider
	var cats_slider := game.get_node("HUD/SettingsPanel/SettingsScroll/SettingsContent/CatsVolumeSlider") as HSlider
	sensitivity_slider.value = 150.0
	volume_slider.value = 65.0
	music_slider.value = 46.0
	effects_slider.value = 72.0
	cats_slider.value = 64.0
	if not is_equal_approx(player.mouse_sensitivity, 0.0027) or int(game.get("mouse_sensitivity_percent")) != 150 or int(game.get("master_volume_percent")) != 65 or int(game.get("music_volume_percent")) != 46 or int(game.get("effects_volume_percent")) != 72 or int(game.get("cats_volume_percent")) != 64 or int(audio_manager.call("get_category_volume", "Music")) != 46 or int(audio_manager.call("get_category_volume", "Effects")) != 72 or int(audio_manager.call("get_category_volume", "Cats")) != 64:
		_fail("The independent master, music, effects, or cat volume sliders failed.")
		return
	game.call("_close_settings")
	if pause_settings_panel.visible or not (game.get_node("HUD/PausePanel") as Control).visible or not game.get_tree().paused:
		_fail("Returning from pause settings did not restore the paused game.")
		return
	game.call("_toggle_pause")
	if game.get_tree().paused:
		_fail("The game did not resume after closing pause settings.")
		return
	# New Game replaces the initial cluster; all pickup/save checks use the active pile.
	if int(game.call("_map_previous_dense_yarn_index", 23549)) != 618:
		_fail("The newest old-format yarn index did not map to the last new mountain ball.")
		return
	for legacy_index: int in [0, 5, 6, 11]:
		var migrated_index: int = int(game.call("_map_legacy_yarn_index", legacy_index))
		var previous_index: int = int(legacy_index / 6) * 30 + legacy_index % 6
		var expected_index: int = int(floor(float(previous_index) * 619.0 / 23550.0))
		if migrated_index != expected_index:
			_fail("Legacy sixfold yarn collection indices were not compacted into the new mountain.")
			return
	var active_piles := get_nodes_in_group("yarn_pile")
	if active_piles.size() != 1:
		_fail("New Game did not create exactly one active MultiMesh yarn pile.")
		return
	yarn_pile = active_piles[0] as Area3D
	# New Game replaces the original yarn pile, so all visual assertions below
	# must inspect the MultiMesh belonging to the new active pile.
	yarn_multimesh = yarn_pile.get("yarn_multimesh") as MultiMesh
	var ball_collision_body := yarn_pile.get_node_or_null("YarnPileBallCollisions") as StaticBody3D
	var ball_collision_shapes: Array = yarn_pile.get("ball_collision_shapes")
	var initial_save_state: Dictionary = yarn_pile.call("get_save_record")
	if ball_collision_body == null or ball_collision_body.collision_layer != 4 or ball_collision_shapes.size() != 1611:
		_fail("Each visible yarn ball must have an individual walking collision.")
		return
	for ball_id in range(ball_collision_shapes.size()):
		var ball_collision := ball_collision_shapes[ball_id] as CollisionShape3D
		if ball_collision == null or not (ball_collision.shape is SphereShape3D) or not is_equal_approx((ball_collision.shape as SphereShape3D).radius, 0.37) or ball_collision.disabled:
			_fail("An existing yarn ball is missing its correctly sized spherical collision.")
			return
		if ball_collision.position.distance_to(yarn_pile.get("current_ball_positions")[ball_id]) > 0.001:
			_fail("Yarn ball collision does not follow its visible ball position.")
			return
	if get_nodes_in_group("yarn_physics_balls").size() != 0:
		_fail("Yarn balls should not use active rigid-body simulation in the new pile design.")
		return
	if str(initial_save_state.get("format", "")) != "pile_yarn_v4" or initial_save_state.get("slot_occupants", []).size() != 1611:
		_fail("The yarn pile did not save its current ball-to-slot layout.")
		return
	var first_slot_for_ball_one := int(yarn_pile.call("_find_slot_for_ball", 1))
	if first_slot_for_ball_one < 0 or int(yarn_pile.call("_find_slot_for_ball", 2)) < 0:
		_fail("The initial yarn slot mapping is incomplete.")
		return

	if game.get("active_customer") == null or get_nodes_in_group("customers").size() != 1:
		_fail("A first cat customer did not arrive in the garden.")
		return
	game.call("_toggle_developer_mode")
	if not bool(game.get("developer_mode_open")) or not (game.get("developer_panel") as Control).visible or not game.get_tree().paused:
		_fail("F3 developer mode did not open as a pausing test panel.")
		return
	game.call("_developer_grant", 1000, 100)
	if int(game.get("coins")) != 1000 or int(game.get("shop_reputation")) != 100:
		_fail("Developer mode did not grant test money and reputation.")
		return
	game.call("_developer_unlock_all_recipes")
	if int(game.get("workshop_level")) != 4 or (game.get("craft_recipe_option") as OptionButton).item_count != 10:
		_fail("Developer mode did not unlock the full recipe list for testing.")
		return
	game.set("workshop_level", 0)
	game.call("_refresh_recipe_options")
	game.call("_toggle_developer_mode")
	if bool(game.get("developer_mode_open")) or game.get_tree().paused:
		_fail("The developer panel did not close and resume the game.")
		return
	game.set("coins", 0)
	game.set("shop_reputation", 0)
	game.call("_update_economy_ui")
	var first_customer := game.get("active_customer") as Node
	var customer_tail := first_customer.get_node_or_null("CatTail") as Node3D
	if customer_tail == null or first_customer.get_node_or_null("CatHead") == null or customer_tail.get_node_or_null("CatTailTip") == null:
		_fail("Cat customer is missing its head or curved tail model.")
		return
	for segment_index in range(5):
		if customer_tail.get_node_or_null("CatTailSegment_%d" % segment_index) == null:
			_fail("Cat customer tail is missing a smooth curved section.")
			return
	if absf(customer_tail.rotation.z) > deg_to_rad(12.0):
		_fail("Cat tail idle animation has an excessive swing.")
		return
	for required_cat_part in ["CatChestPatch", "CatInnerEar", "CatEye", "CatEyeGlint", "CatWhisker", "CatMuzzleLeft", "CatMuzzleRight", "CatCollarBell", "CatFrontLegLeft", "CatFrontLegRight", "CatBackLegLeft", "CatBackLegRight", "CatFrontPawLeft", "CatFrontPawRight", "CatBackPawLeft", "CatBackPawRight"]:
		if first_customer.get_node_or_null(required_cat_part) == null:
			_fail("Customer cat model is missing a detail: " + required_cat_part)
			return
	for emotional_part in ["CatBrowLeft", "CatBrowRight", "CatOpenMouth", "CatCheekLeft", "CatCheekRight", "CatEmotionMark", "CatMouthRight"]:
		if first_customer.get_node_or_null(emotional_part) == null:
			_fail("Customer emotional face rig is missing a part: " + emotional_part)
			return
	first_customer.call("set_emotion", "curious", 2.8)
	if str(first_customer.call("get_emotion")) != "curious" or not str(first_customer.call("get_emotion_mark_text")).contains("?"):
		_fail("A newly arrived cat did not show its curious arrival expression.")
		return
	var greeting_label := first_customer.get_node_or_null("CustomerGreeting") as Label3D
	if greeting_label == null or not greeting_label.visible or greeting_label.text != str(first_customer.call("get_greeting_line")):
		_fail("A customer did not display its own short arrival greeting.")
		return
	first_customer.call("say_dialogue_line", "Проверка реплики", 1.0, "curious")
	if greeting_label.text != "Проверка реплики" or not greeting_label.visible:
		_fail("A customer could not display a short dialogue line to the player.")
		return
	first_customer.call("dismiss_dialogue_line")
	if greeting_label.visible:
		_fail("The customer dialogue bubble did not hide when dismissed.")
		return

	var saved_personality := str(first_customer.get("personality_name"))
	var personality_cases: Array[Dictionary] = [
		{"name": "Мечтатель", "action": "daydream"},
		{"name": "Коллекционер", "action": "scan_surroundings"},
		{"name": "Практик", "action": "check_order"},
		{"name": "Перфекционист", "action": "inspect_paws"},
		{"name": "Весельчак", "action": "playful_hop"},
		{"name": "Модница", "action": "pose"}
	]
	var seen_personality_actions: Dictionary = {}
	var seen_greetings: Dictionary = {}
	var seen_dialogues: Dictionary = {}
	var seen_delivery_lines: Dictionary = {}
	var seen_story_rumors: Dictionary = {}
	for personality_case in personality_cases:
		var personality_to_check := str(personality_case.get("name", ""))
		first_customer.set("personality_name", personality_to_check)
		var expected_action := str(personality_case.get("action", ""))
		if str(first_customer.call("get_personality_idle_action")) != expected_action or str(first_customer.call("get_personality_behavior_name")).is_empty():
			_fail("One of the six cat personalities does not have its own behavior profile.")
			return
		var greeting := str(first_customer.call("get_greeting_line"))
		var empty_hands_line := str(first_customer.call("get_conversation_line", "empty_hands"))
		var wrong_item_line := str(first_customer.call("get_conversation_line", "wrong_item", "Мини-шарфик"))
		var low_quality_line := str(first_customer.call("get_conversation_line", "low_quality", "", "Хорошее", "Отличное"))
		var delivery_line := str(first_customer.call("get_delivery_line", "Идеальное", "Вязаный котик"))
		var story_rumor_line := str(first_customer.call("get_story_rumor_line"))
		if greeting.is_empty() or not empty_hands_line.contains("возьми") or not wrong_item_line.contains("но у тебя в руках") or not low_quality_line.contains("не ниже") or delivery_line.is_empty() or story_rumor_line.is_empty():
			_fail("A customer personality is missing one of its player-facing dialogue situations.")
			return
		seen_personality_actions[expected_action] = true
		seen_greetings[greeting] = true
		seen_dialogues[empty_hands_line] = true
		seen_delivery_lines[delivery_line] = true
		seen_story_rumors[story_rumor_line] = true
	if seen_personality_actions.size() != 6 or seen_greetings.size() != 6 or seen_dialogues.size() != 6 or seen_delivery_lines.size() != 6 or seen_story_rumors.size() != 6:
		_fail("Customer personalities do not have six distinct greetings, replies, and ideal-quality delivery lines.")
		return
	first_customer.set("personality_name", saved_personality)
	first_customer.set("_current_speed", 0.0)
	first_customer.call("_start_personality_action", "daydream", 1.0, false)
	if str(first_customer.call("get_personality_action_name")) != "daydream":
		_fail("The dreamer did not enter its characteristic daydream action.")
		return
	first_customer.call("_process", 0.25)
	var dreamer_head := first_customer.get_node("CatHead") as Node3D
	if dreamer_head.rotation.x >= 0.0:
		_fail("The dreamer did not tilt its head upward while daydreaming.")
		return
	first_customer.call("_clear_personality_action")

	var customer_front_leg := first_customer.get_node("CatFrontLegLeft") as Node3D
	first_customer.set("_current_speed", float(first_customer.get("walk_speed")))
	first_customer.set("_gait_phase", 0.0)
	first_customer.set("wander_pause", 0.0)
	first_customer.set("wander_target", first_customer.global_position + Vector3(2.0, 0.0, -2.0))
	first_customer.call("_process", 0.12)
	if not bool(first_customer.call("is_walking")) or float(first_customer.call("get_gait_weight")) <= 0.9 or customer_front_leg.position.y <= 0.205:
		_fail("The customer gait does not lift its paws while walking.")
		return
	if first_customer.get_node_or_null("CatEarLeft") == null or first_customer.get_node_or_null("CatEarRight") == null:
		_fail("The customer model is missing named animated ears.")
		return
	if is_equal_approx(float(game.get("customer_time_left")), 0.0) or first_customer.get_node_or_null("CustomerTimer") == null:
		_fail("Customer timer did not start or its 3D display is missing.")
		return
	var customer_timer_3d := first_customer.get_node("CustomerTimer") as Label3D
	if customer_timer_3d.position.y < 2.65 or customer_timer_3d.position.y > 2.9 or absf(customer_timer_3d.position.x) > 0.01:
		_fail("The customer timer was not placed above the order over the cat.")
		return
	var buyer_name_label := first_customer.get_node("CustomerName") as Label3D
	var buyer_order_label := first_customer.get_node("CustomerOrder") as Label3D
	if absf(buyer_order_label.position.x) > 0.01 or buyer_order_label.position.y >= customer_timer_3d.position.y:
		_fail("The customer timer must sit directly above the item request.")
		return
	if buyer_name_label.billboard != BaseMaterial3D.BILLBOARD_ENABLED or buyer_order_label.billboard != BaseMaterial3D.BILLBOARD_ENABLED or customer_timer_3d.billboard != BaseMaterial3D.BILLBOARD_ENABLED:
		_fail("Customer name, order, and timer text must face the player using billboards.")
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
	if not is_equal_approx(float(game.get("customer_time_left")), 60.0):
		_fail("A new customer should receive the shorter one-minute deadline.")
		return
	if timer_hud == null or not timer_hud.visible or not timer_hud.text.contains("До ухода котика"):
		_fail("The top-of-screen customer countdown should return when a cat arrives.")
		return
	# Keep the real-time countdown from expiring during long headless scene tests.
	game.set("customer_time_left", 3600.0)
	game.call("_update_customer_timer_display")
	if game.get("pending_order_queue").size() != 3:
		_fail("The shop did not prepare a three-order customer queue.")
		return
	if game.get_node_or_null("CrochetLamp") == null or (game.get_node("CrochetLamp") as Node3D).visible:
		_fail("The floor lamp should be placed in the workshop and remain off until purchased.")
		return
	var initial_ceiling_glow := game.get_node("WorkshopCeilingLamp/WorkshopCeilingGlow") as OmniLight3D
	if initial_ceiling_glow == null or not game.get_node("WorkshopCeilingLamp").visible:
		_fail("The ceiling fixture above the workbench should be present independently of upgrades.")
		return
	var floor_lamp := game.get_node("CrochetLamp") as Node3D
	if absf(floor_lamp.position.y) > 0.01 or absf(floor_lamp.position.x + 2.15) > 0.01 or absf(floor_lamp.position.z + 1.18) > 0.01:
		_fail("The floor lamp must stand on the floor, closer to the crochet workbench.")
		return
	for lamp_part in ["LampBase", "LampBaseTrim", "LampStem", "LampStemCollar", "LampShade", "LampShadeCap", "LampBulb", "WorkLight"]:
		if floor_lamp.get_node_or_null(lamp_part) == null:
			_fail("The simple floor lamp is missing a model component: " + lamp_part)
			return
	var lamp_base_mesh := (floor_lamp.get_node("LampBase") as MeshInstance3D).mesh as CylinderMesh
	var lamp_stem := floor_lamp.get_node("LampStem") as MeshInstance3D
	var lamp_stem_mesh := lamp_stem.mesh as CylinderMesh
	var lamp_shade_mesh := (floor_lamp.get_node("LampShade") as MeshInstance3D).mesh as CylinderMesh
	if lamp_base_mesh == null or lamp_base_mesh.bottom_radius < 0.23 or lamp_stem_mesh == null or lamp_stem_mesh.height < 1.6 or lamp_shade_mesh == null or lamp_shade_mesh.bottom_radius <= lamp_shade_mesh.top_radius:
		_fail("The floor lamp needs a stable round base, a full-height straight pole, and a flared shade.")
		return
	if floor_lamp.get_node_or_null("LampLowerArm") != null or floor_lamp.get_node_or_null("LampUpperArm") != null:
		_fail("The old articulated desk-lamp arms should not remain on the floor lamp.")
		return
	var returning_order: Dictionary = game.call("_make_customer_order", 6)
	if str(returning_order.get("customer_name")) != "Луна" or int(returning_order.get("visit_number")) != 2 or str(returning_order.get("recipe_id")) != "plush_cat":
		_fail("Returning customers do not receive a new visit and a changed request.")
		return
	var order_label := first_customer.get_node_or_null("CustomerOrder") as Label3D
	if order_label == null or not order_label.text.contains("Вязаный котик") or not order_label.text.contains("Отличное") or not order_label.text.contains("Мечтатель"):
		_fail("The customer speech bubble does not show the full item and quality requirement.")
		return
	print("SMOKE_STAGE: before_yarn_collection")
	var first_collect_result := str(yarn_pile.call("collect_yarn_index", 1))
	if not first_collect_result.contains("добавлен"):
		_fail("The optimized yarn pile did not allow individual yarn pickup.")
		return
	var removed_collision := ball_collision_shapes[1] as CollisionShape3D
	var first_pickup_visibility := yarn_multimesh.get_instance_custom_data(1).r
	if not removed_collision.disabled or first_pickup_visibility > 0.01:
		_fail("Picking a yarn ball did not hide its visual instance and remove its collision.")
		return
	var first_moved_ball_id := int((yarn_pile.get("slot_occupants") as Array)[first_slot_for_ball_one])
	if first_moved_ball_id < 0 or first_moved_ball_id == 1:
		_fail("Picking one yarn ball did not move a neighbouring ball into the freed slot.")
		return
	if (yarn_pile.get("target_ball_positions") as Array)[first_moved_ball_id] != (yarn_pile.get("ball_positions") as Array)[first_slot_for_ball_one]:
		_fail("The moved yarn ball did not target the newly opened slot.")
		return
	if not (yarn_pile.get("active_shifts") as Dictionary).has(first_moved_ball_id):
		_fail("The neighbouring yarn ball did not enter its expected compaction animation.")
		return

	# Reproduce the reported bug: pick up a ball while its compaction animation is active,
	# then advance frames and make sure its visual instance and collision stay removed.
	yarn_pile.call("_process", 0.08)
	var moving_ball_pickup := str(yarn_pile.call("collect_yarn_index", first_moved_ball_id))
	if not moving_ball_pickup.contains("добавлен"):
		_fail("A yarn ball could not be collected while it was moving into a vacancy.")
		return
	yarn_pile.call("_process", 0.25)
	await process_frame
	var moving_ball_is_collected := bool(yarn_pile.call("is_collected", first_moved_ball_id))
	var moving_ball_collision_disabled := (ball_collision_shapes[first_moved_ball_id] as CollisionShape3D).disabled
	var moving_ball_shift_active := (yarn_pile.get("active_shifts") as Dictionary).has(first_moved_ball_id)
	var moving_ball_is_transparent := yarn_multimesh.get_instance_custom_data(first_moved_ball_id).r < 0.01
	if not moving_ball_is_collected or not moving_ball_collision_disabled or moving_ball_shift_active or not moving_ball_is_transparent:
		_fail("A collected yarn ball reappeared or regained collision after its compaction animation advanced.")
		return
	var third_ball_id := 0 if first_moved_ball_id != 0 else 4
	var third_collect_result := str(yarn_pile.call("collect_yarn_index", third_ball_id))
	if not third_collect_result.contains("добавлен"):
		_fail("The yarn pile stopped accepting other visible balls after a moving ball was collected.")
		return
	if int(game.get("yarn_total")) != 3 or bool(game.call("_can_collect_yarn")):
		_fail("The starter backpack must stop collecting after exactly three yarn balls.")
		return
	if int(game.get("story_step")) != 1:
		_fail("Collecting the second yarn ball did not advance the prologue to the first crafting objective.")
		return
	if (drop_buttons[0] as Button).disabled:
		_fail("A filled inventory slot did not enable its own drop button.")
		return
	(drop_buttons[0] as Button).emit_signal("pressed")
	if int(game.get("yarn_total")) != 2:
		_fail("The per-slot drop button did not remove one yarn ball.")
		return
	if (drop_buttons[0] as Button).disabled:
		_fail("The slot drop button was disabled even though its yarn stack still contains items.")
		return
	var loose_yarn := get_nodes_in_group("dropped_yarn")
	if loose_yarn.size() != 1 or not (loose_yarn[0] is RigidBody3D):
		_fail("A dropped yarn ball did not appear as a physical object on the floor.")
		return
	var pickup_dropped_message := str(loose_yarn[0].call("interact"))
	if not pickup_dropped_message.contains("добавлен") or int(game.get("yarn_total")) != 3:
		_fail("The player could not pick the dropped yarn ball back into the backpack.")
		return
	var blocked_test_ball_id := -1
	for candidate_ball_id in range(3, yarn_pile.get("ball_positions").size()):
		if not bool(yarn_pile.call("is_collected", candidate_ball_id)):
			blocked_test_ball_id = candidate_ball_id
			break
	var blocked_ball_message := str(yarn_pile.call("collect_yarn_index", blocked_test_ball_id))
	if blocked_test_ball_id < 0 or not blocked_ball_message.contains("Инвентарь заполнен") or bool(yarn_pile.call("is_collected", blocked_test_ball_id)):
		_fail("A fourth yarn instance was consumed despite the full backpack.")
		return

	# Run all ten stitches from a three-ball mixed-color inventory.
	print("SMOKE_STAGE: before_crafting")
	game.call("_on_crafting_requested")
	if not bool(game.get("crafting_open")):
		_fail("Crafting panel did not open.")
		return
	if not bool(avatar.call("is_crafting_pose_enabled")):
		_fail("Opening the crafting panel did not put the avatar into its sustained workbench pose.")
		return
	var recipe_picker: OptionButton = game.get("craft_recipe_option")
	if recipe_picker == null or recipe_picker.item_count != 1 or int(game.get("craft_loop_target")) != 10:
		_fail("A new workshop should begin with only the knitted-kitten pattern unlocked.")
		return
	if str(game.get("selected_craft_recipe").get("id", "")) != "plush_cat":
		_fail("The classic plush cat recipe is not selected by default.")
		return
	var kitten_recipe: Dictionary = game.call("get_recipe_balance", "plush_cat")
	var star_recipe: Dictionary = game.call("get_recipe_balance", "star_charm")
	var scarf_recipe: Dictionary = game.call("get_recipe_balance", "warm_scarf")
	var cost_by_id := {
		"plush_cat": int(kitten_recipe.get("yarn_cost", 0)),
		"star_charm": int(star_recipe.get("yarn_cost", 0)),
		"warm_scarf": int(scarf_recipe.get("yarn_cost", 0))
	}
	var price_by_id := {
		"plush_cat": int(kitten_recipe.get("base_price", 0)),
		"star_charm": int(star_recipe.get("base_price", 0)),
		"warm_scarf": int(scarf_recipe.get("base_price", 0))
	}
	if cost_by_id.get("plush_cat") != 2 or cost_by_id.get("star_charm") != 1 or cost_by_id.get("warm_scarf") != 3:
		_fail("Starter recipes must cost 2 yarn for a kitten, 1 for a star, and 3 for a scarf.")
		return
	if price_by_id.get("star_charm") >= price_by_id.get("plush_cat") or price_by_id.get("warm_scarf") <= price_by_id.get("plush_cat"):
		_fail("The star should sell for less than the kitten, and the scarf for more.")
		return
	var quality_expectations := {
		0: "Плохое", 1: "Плохое", 2: "Простое", 3: "Простое",
		4: "Хорошее", 5: "Хорошее", 6: "Отличное", 7: "Отличное",
		8: "Отличное", 9: "Отличное", 10: "Идеальное"
	}
	for accurate_count in quality_expectations:
		if str(game.call("_get_craft_quality", accurate_count)) != str(quality_expectations[accurate_count]):
			_fail("Knitting quality thresholds do not match the requested 0/2/4/6/10 stitch balance.")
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
	for _stitch in range(10):
		meter.value = 0.8
		game.call("_craft_stitch")

	if game.get("crafted_toys").size() != 1:
		_fail("The ten-stitch loop did not create a plush toy.")
		return
	if int(game.get("story_step")) != 2:
		_fail("Crafting the first plush cat did not advance the prologue to the first customer objective.")
		return
	if int(game.get("yarn_total")) != 1:
		_fail("Knitting a kitten should consume exactly two of the three starter yarn balls.")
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
	if str(game.get("crafted_toys")[0].get("quality", "")) != "Идеальное":
		_fail("Ten perfectly timed stitches should produce an ideal-quality toy.")
		return
	var knitted_tail := plush_visual.get_node("ToyCatTail") as MeshInstance3D
	var knitted_tail_mesh := knitted_tail.mesh as CapsuleMesh
	if knitted_tail_mesh == null or knitted_tail_mesh.height > 0.19 or knitted_tail.rotation.z > -1.2:
		_fail("Knitted kitten tail should curl sideways and connect to the rounded tip.")
		return
	var knitted_tail_tip := plush_visual.get_node("ToyCatTailTip") as MeshInstance3D
	if knitted_tail_tip.position.x < 0.40 or absf(knitted_tail_tip.position.y - knitted_tail.position.y) > 0.04:
		_fail("Knitted kitten tail tip is not aligned with the short sideways tail.")
		return
	game.call("_close_crafting")
	if bool(avatar.call("is_crafting_pose_enabled")):
		_fail("Closing the crafting panel did not release the avatar's workbench pose.")
		return
	print("SMOKE_STAGE: crafting_complete")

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
	var saved_yarn_slot_layout: Array = (get_nodes_in_group("yarn_pile")[0] as Area3D).get("slot_occupants").duplicate()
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

	var pile_identity_before_load := (get_nodes_in_group("yarn_pile")[0] as Node).get_instance_id()
	var loaded_ok: bool = bool(game.call("_load_game"))
	if not loaded_ok:
		_fail("Save file could not be loaded.")
		return
	var pile_identity_after_load := (get_nodes_in_group("yarn_pile")[0] as Node).get_instance_id()
	if pile_identity_after_load != pile_identity_before_load:
		_fail("Loading a save rebuilt the entire yarn pile instead of restoring only changed balls.")
		return
	if game.get("pending_order_queue").size() != 3 or str(game.get("pending_order_queue")[0].get("customer_name")) != "Луна":
		_fail("The customer order queue did not persist through save/load.")
		return
	if int(game.get("yarn_total")) != 1:
		_fail("Remaining yarn count did not restore correctly.")
		return
	var restored_pile := get_nodes_in_group("yarn_pile")[0] as Area3D
	var restored_collisions: Array = restored_pile.get("ball_collision_shapes") if restored_pile != null else []
	if restored_pile == null or int(restored_pile.call("get_remaining_count")) != 1608 or restored_pile.get("slot_occupants") != saved_yarn_slot_layout or restored_collisions.size() != 1611:
		_fail("The yarn mound did not preserve the three collected balls and compacted layout through save/load.")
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
	# Selling requires the player to physically hold the requested knitted item.
	var saved_recipe_id := str(game.get("crafted_toys")[0].get("recipe_id", ""))
	var saved_quality := str(game.get("crafted_toys")[0].get("quality", ""))
	var saved_visual_id := str(game.get("crafted_toys")[0].get("visual_id", ""))
	var empty_hand_message := str(game.call("sell_toy_to_customer", buyer))
	if not empty_hand_message.contains("возьми") or not empty_hand_message.contains(str(buyer.get("customer_name"))) or game.get("crafted_toys").size() != 1:
		_fail("A customer sale was accepted while the player's hands were empty.")
		return
	var pickup_message := str(game.call("pick_up_crafted_toy", saved_visual_id))
	if not pickup_message.contains("Игрушка в руках") or str(game.get("held_toy_visual_id")) != saved_visual_id:
		_fail("The player could not pick up the knitted toy from the display table.")
		return
	var held_visual := get_nodes_in_group("crafted_toys")[0] as StaticBody3D
	var held_collider := held_visual.get_node("PickupCollider") as CollisionShape3D
	if held_visual.get_parent() != player.get_node("Head/Camera3D") or not held_collider.disabled:
		_fail("The toy did not attach to the player's hand with its pickup collider disabled.")
		return
	game.get("crafted_toys")[0]["recipe_id"] = "star_charm"
	var rejected_message := str(game.call("sell_toy_to_customer", buyer))
	if not rejected_message.contains("но у тебя в руках") or game.get("crafted_toys").size() != 1:
		_fail("Customer accepted the wrong toy held in the player's hand.")
		return
	game.get("crafted_toys")[0]["recipe_id"] = saved_recipe_id
	game.get("crafted_toys")[0]["quality"] = "Хорошее"
	var quality_rejected_message := str(game.call("sell_toy_to_customer", buyer))
	if not quality_rejected_message.contains("не ниже") or game.get("crafted_toys").size() != 1:
		_fail("Customer accepted a held item below the requested quality.")
		return
	game.get("crafted_toys")[0]["quality"] = saved_quality
	game.set("held_toy_visual_id", "")
	game.call("_restore_crafted_toys")
	var scarf_visual_id := "smoke_scarf_visual"
	game.get("crafted_toys").insert(0, {
		"name": "Мини-шарфик",
		"recipe_id": "warm_scarf",
		"color": "55aacc",
		"quality": "Простое",
		"visual_id": scarf_visual_id
	})
	game.call("_restore_crafted_toys")
	var display_visuals := get_nodes_in_group("crafted_toys")
	if display_visuals.size() != 2 or (display_visuals[0] as Node3D).position.distance_to((display_visuals[1] as Node3D).position) < 0.5:
		_fail("The finished scarf and kitten overlap instead of occupying separate display slots.")
		return
	var repick_message := str(game.call("pick_up_crafted_toy", saved_visual_id))
	if not repick_message.contains("Игрушка в руках"):
		_fail("The player could not pick up the correct kitten after the display was rebuilt.")
		return
	var sale_message := str(game.call("sell_toy_to_customer", buyer))
	if not sale_message.contains("30 монет"):
		_fail("Ideal-quality cat toy did not sell for 28 coins, including its quality bonus.")
		return
	if int(game.get("coins")) != 30 or int(game.get("customers_served")) != 1 or not str(game.get("held_toy_visual_id")).is_empty():
		_fail("Coins or customers served did not update after the ideal-quality sale, or the sold item remained in hand.")
		return
	if int(game.get("story_step")) != 3 or not str(game.get("story_body_label").text).contains("золотом клубке"):
		_fail("Selling the first plush cat did not reveal the golden-yarn legend and complete the prologue.")
		return
	var story_note_nodes := get_nodes_in_group("story_notes")
	if story_note_nodes.size() != 2:
		_fail("The workshop and hangar should each contain one readable story note.")
		return
	var first_note := story_note_nodes[0] as Node
	var first_note_id := str(first_note.get("note_id"))
	var first_note_reply := str(first_note.call("interact_by", player))
	if not first_note_reply.contains("добавлена") or not game.get("story_notes_found").has(first_note_id) or not bool(game.get("story_journal_panel").visible):
		_fail("Reading the first story note did not add it to the journal and open the journal panel.")
		return
	if not str(game.get("story_journal_label").text).contains("золотую нить"):
		_fail("The story journal did not display the contents of the first discovered note.")
		return
	game.call("_toggle_story_journal")
	var duplicate_note_reply := str(first_note.call("interact_by", player))
	if not duplicate_note_reply.contains("уже переписана") or game.get("story_notes_found").size() != 1:
		_fail("Reading the same story note twice duplicated its journal entry.")
		return
	var second_note: Node = story_note_nodes[1]
	var second_note_id := str(second_note.get("note_id"))
	second_note.call("interact_by", player)
	game.call("_toggle_story_journal")
	if game.get("story_notes_found").size() != 2 or not str(game.get("story_journal_label").text).contains("самой старой партией"):
		_fail("The hangar note was not added to the journal with its clue about the oldest yarn stock.")
		return
	game.call("_toggle_story_journal")
	if game.get("active_customer") == null:
		game.call("_spawn_customer")
	var rumor_customer := game.get("active_customer") as Node
	if rumor_customer == null:
		_fail("A customer was not available for the golden-yarn rumor dialogue.")
		return
	var original_rumor_personality := str(rumor_customer.get("personality_name"))
	rumor_customer.set("personality_name", "Мечтатель")
	var first_rumor_reply := str(game.call("sell_toy_to_customer", rumor_customer))
	rumor_customer.set("personality_name", "Коллекционер")
	var second_rumor_reply := str(game.call("sell_toy_to_customer", rumor_customer))
	rumor_customer.set("personality_name", original_rumor_personality)
	if not first_rumor_reply.contains("звезда") or not second_rumor_reply.contains("каталоге") or game.get("story_rumors_heard").size() != 2:
		_fail("Two different customer personalities did not share distinct golden-yarn rumors.")
		return
	if int(game.get("story_step")) != 4 or not str(game.get("story_body_label").text).contains("звёздную метку"):
		_fail("Finding both notes and hearing two rumors did not complete the second story chapter.")
		return
	var hatch := game.get_node_or_null("GoldenHatch") as StaticBody3D
	if hatch == null or not bool(hatch.get("story_unlocked")) or not hatch.visible:
		_fail("Completing the golden-yarn clues did not reveal and unlock the secret hatch.")
		return
	var player_start_position := player.global_position
	var player_start_yaw := player.rotation.y
	var player_start_pitch := (player.get_node("Head") as Node3D).rotation.x
	player.global_position = Vector3(0.0, 0.04, -18.65)
	player.rotation.y = 0.0
	(player.get_node("Head") as Node3D).rotation.x = 0.0
	var nearby_hatch_debug: Variant = player.call("_get_nearby_golden_hatch")
	var hatch_target_debug: Object = player.call("get_interaction_target")
	print("HATCH_INTERACTION_DEBUG: local=%s nearby=%s target=%s/%s position=%s" % [str(player.get("is_local_controlled")), str(nearby_hatch_debug), str(hatch_target_debug), str(hatch_target_debug.get_class() if hatch_target_debug != null else "null"), str(player.global_position)])
	var hatch_open_reply := str(player.call("try_interact"))
	print("HATCH_INTERACTION_REPLY: %s | opened=%s | hatch_open=%s | vault_visible=%s" % [hatch_open_reply, str(game.get("golden_hatch_open")), str(hatch.get("is_open")), str(game.get("golden_vault_root").visible)])
	if not bool(game.get("golden_hatch_open")) or not bool(hatch.get("is_open")) or game.get("golden_vault_root").visible == false or not hatch_open_reply.contains("открыл"):
		_fail("The player could not open the revealed hatch with right-click while standing beside it.")
		return
	player.global_position = player_start_position
	player.rotation.y = player_start_yaw
	(player.get_node("Head") as Node3D).rotation.x = player_start_pitch
	if not str(game.get("story_journal_label").text).contains("Мечтатель") or not str(game.get("story_journal_label").text).contains("Коллекционер"):
		_fail("The journal did not preserve the two distinct customer rumors.")
		return
	game.call("_toggle_story_journal")
	if buyer.is_in_group("customers") or buyer.is_in_group("interactable") or int(buyer.get("collision_layer")) != 0 or not bool(buyer.call("is_delivery_reaction_active")):
		_fail("A successfully served cat remained interactable instead of entering its short farewell reaction.")
		return
	if str(buyer.call("get_emotion")) != "amazed" or str(buyer.call("get_emotion_mark_text")) != "★":
		_fail("An ideal-quality toy did not trigger the special amazed customer reaction.")
	var goodbye_bubble := buyer.get_node_or_null("CustomerGreeting") as Label3D
	var expected_goodbye := str(buyer.call("get_delivery_line", saved_quality, "Вязаный котик"))
	if goodbye_bubble == null or goodbye_bubble.text != expected_goodbye or not goodbye_bubble.visible:
		_fail("The customer did not say its own ideal-quality thank-you line before leaving.")
		return
	var buyer_reaction_body := buyer.get_node("CatBody") as Node3D
	buyer.call("_process", 0.12)
	if buyer_reaction_body.position.y <= 0.36:
		_fail("The customer did not perform its happy bounce after receiving the knitted toy.")
		return
	buyer.call("_process", 0.12)
	if not (buyer.get_node("CatOpenMouth") as Node3D).visible or not (buyer.get_node("CatCheekLeft") as Node3D).visible:
		_fail("The amazed reaction did not animate the customer's open mouth and rosy cheeks.")
		return
	buyer.call("_process", 1.40)
	if not buyer.is_queued_for_deletion():
		_fail("The happy customer did not leave after its reaction animation.")
		return
	if game.get("pending_order_queue").size() != 3:
		_fail("The customer queue was not replenished after a completed sale.")
		return
	var next_order: Dictionary = game.get("pending_order_queue")[0]
	if str(next_order.get("customer_name")) != "Плюш" or str(next_order.get("recipe_id")) != "plush_cat":
		_fail("The next queued customer does not have the expected order.")
		return
	if int(game.get("shop_reputation")) != 2:
		_fail("Ideal-quality fulfilled order should award two reputation points.")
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
	print("SMOKE_STAGE: before_economy_save_load")
	game.call("_save_game")
	game.set("coins", 0)
	game.set("customers_served", 0)
	var economy_loaded: bool = bool(game.call("_load_game"))
	if not economy_loaded or int(game.get("coins")) != 30 or int(game.get("customers_served")) != 1 or int(game.get("shop_reputation")) != 2:
		_fail("Shop coins, reputation, and customer progress did not persist in the save.")
		return
	if int(game.get("story_step")) != 4 or game.get("story_notes_found").size() != 2 or game.get("story_rumors_heard").size() != 2 or not bool(game.get("golden_hatch_open")) or not bool((game.get_node("GoldenHatch") as Node).get("is_open")):
		_fail("The golden-yarn clue journal or opened secret hatch did not persist through save/load.")
		return
	if game.get("recent_orders").size() != 1:
		_fail("Recent order history did not persist in the save.")
		return
	var restored_buyer := game.get("active_customer") as Node
	if restored_buyer == null or str(restored_buyer.get("customer_name")) != "Плюш" or str(restored_buyer.get("preferred_recipe_id")) != "plush_cat":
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
	game.set("customer_time_left", 19.0)
	game.call("_update_customer_timer_display")
	if str(waiting_customer.call("get_emotion")) != "impatient":
		_fail("A waiting customer did not become impatient as the deadline approached.")
		return
	game.set("customer_time_left", 1.0)
	game.call("_process", 2.0)
	if game.get("active_customer") != null:
		_fail("A customer stayed in the garden after their timer expired.")
		return
	if not bool(waiting_customer.call("is_timeout_reaction_active")) or str(waiting_customer.call("get_emotion")) != "disappointed":
		_fail("An unserved customer did not play a disappointed leaving reaction.")
		return
	if waiting_customer.is_in_group("customers") or waiting_customer.is_in_group("interactable") or int(waiting_customer.get("collision_layer")) != 0:
		_fail("A disappointed customer remained interactable during the leaving animation.")
		return
	waiting_customer.call("_process", 0.20)
	if (waiting_customer.get_node("CatBody") as Node3D).position.y >= 0.36:
		_fail("The disappointed customer did not lower its body during the timeout reaction.")
		return
	waiting_customer.call("_process", 1.20)
	if not waiting_customer.is_queued_for_deletion():
		_fail("The disappointed customer did not leave after the timeout reaction.")
		return
	if int(game.get("bad_reviews")) != 1 or int(game.get("shop_rating_count")) != 2 or int(game.get("shop_rating_total")) != 5:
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

	print("SMOKE_STAGE: economy_loaded")
	# Every purchase now costs a little more in both currency and reputation.
	var waiting_offer: Dictionary = game.call("_get_upgrade_offer", "waiting_area")
	var showcase_offer: Dictionary = game.call("_get_upgrade_offer", "showcase")
	var lamp_offer: Dictionary = game.call("_get_upgrade_offer", "crochet_lamp")
	var inventory_offer: Dictionary = game.call("_get_upgrade_offer", "inventory")
	var hook_offer: Dictionary = game.call("_get_upgrade_offer", "hook")
	var workshop_offer: Dictionary = game.call("_get_upgrade_offer", "workshop")
	if int(waiting_offer.get("cost", 0)) != 50 or int(waiting_offer.get("reputation", 0)) != 3 or int(showcase_offer.get("cost", 0)) != 50 or int(showcase_offer.get("reputation", 0)) != 5:
		_fail("The garden upgrade prices were not increased consistently.")
		return
	if int(lamp_offer.get("cost", 0)) != 90 or int(lamp_offer.get("reputation", 0)) != 9 or int(inventory_offer.get("cost", 0)) != 30 or int(inventory_offer.get("reputation", 0)) != 3:
		_fail("The lamp or backpack upgrade prices were not increased consistently.")
		return
	if int(hook_offer.get("cost", 0)) != 90 or int(hook_offer.get("reputation", 0)) != 7 or int(workshop_offer.get("cost", 0)) != 96 or int(workshop_offer.get("reputation", 0)) != 6:
		_fail("The hook or workshop upgrade prices were not increased consistently.")
		return
	# Upgrades require both coins and reputation, then persist across saves.
	game.set("coins", 50)
	game.set("shop_reputation", 3)
	game.call("_purchase_shop_upgrade", "waiting_area")
	if not bool(game.get("has_waiting_area")) or int(game.get("coins")) != 0 or int(game.get("shop_reputation")) != 0:
		_fail("The waiting area upgrade did not charge the correct price or unlock.")
		return
	var waiting_visual := game.get_node_or_null("WaitingAreaUpgradeVisual") as Node3D
	var waiting_swing := game.get_node_or_null("WaitingAreaUpgradeVisual/WaitingSwing") as Node3D
	if waiting_visual == null or not waiting_visual.visible or absf(waiting_visual.position.z - 9.5) > 0.01 or absf(waiting_visual.rotation.y - PI) > 0.01 or waiting_swing == null or absf(waiting_swing.rotation.y) > 0.01 or waiting_swing.get_node_or_null("WaitingSwingRope") == null:
		_fail("The waiting area was not moved a little closer to the workshop wall in the garden.")
		return
	if not is_equal_approx(float(game.call("_get_customer_wait_time")), 90.0):
		_fail("The waiting area upgrade did not extend the customer timer to 90 seconds.")
		return
	game.set("coins", 50)
	game.set("shop_reputation", 5)
	game.call("_purchase_shop_upgrade", "showcase")
	if not bool(game.get("has_showcase")) or int(game.get("coins")) != 0 or int(game.get("shop_reputation")) != 0:
		_fail("The showcase upgrade did not charge the correct price or unlock.")
		return
	var showcase_visual := game.get_node_or_null("ShowcaseUpgradeVisual") as Node3D
	if showcase_visual == null or not showcase_visual.visible or showcase_visual.get_node_or_null("ShowcaseGlassFront") == null:
		_fail("The showcase purchase did not add its wooden glass cabinet.")
		return
	game.set("shop_upgrades_open", true)
	game.call("_show_upgrade_details", "hook")
	var detail_panel := game.get("upgrade_detail_panel") as Control
	var detail_buy_button := game.get("upgrade_detail_buy_button") as Button
	var detail_title := game.get("upgrade_detail_title") as Label
	var detail_price := game.get("upgrade_detail_price") as Label
	if not detail_panel.visible or detail_buy_button.text != "Улучшить" or not detail_title.text.contains("Железный") or not detail_price.text.contains("90 монет"):
		_fail("Selecting the hook category did not show its description and iron-hook price before purchase.")
		return
	game.call("_close_upgrade_details")
	game.set("shop_upgrades_open", false)
	game.set("coins", 90)
	game.set("shop_reputation", 7)
	game.call("_purchase_shop_upgrade", "hook")
	if int(game.get("hook_upgrade_level")) != 1 or not bool(game.get("has_precision_hook")) or int(game.get("coins")) != 0 or int(game.get("shop_reputation")) != 0:
		_fail("The iron hook upgrade did not charge its price or unlock the first hook tier.")
		return
	if not bool(game.call("_is_precise_stitch", 0.67)) or not bool(game.call("_is_precise_stitch", 0.89)) or bool(game.call("_is_precise_stitch", 0.63)):
		_fail("The iron hook did not widen the accurate stitch timing window correctly.")
		return
	var held_iron_hook := player.get_node("Head/Camera3D/FirstPersonCrochetHook/WoodenCrochetHook") as MeshInstance3D
	var iron_hook_material := held_iron_hook.material_override as StandardMaterial3D
	if iron_hook_material == null or iron_hook_material.metallic < 0.7 or iron_hook_material.albedo_color.r > 0.8:
		_fail("The held crochet stick did not change from wood to iron after the first upgrade.")
		return
	var iron_hook_tip := player.get_node("Head/Camera3D/FirstPersonCrochetHook/CrochetHookTip") as MeshInstance3D
	if not (iron_hook_tip.mesh is SphereMesh):
		_fail("The upgraded hook no longer has its round ball at the end.")
		return

	# The next queued customer still requests the starter kitten pattern; the showcase adds two coins.
	game.get("crafted_toys").append({"color": "f16699", "name": "Вязаный котик", "quality": "Простое", "recipe_id": "plush_cat", "visual_id": "smoke_sale_cat"})
	game.call("_spawn_crafted_toy", "f16699", "Простое", "Вязаный котик", "plush_cat", "smoke_sale_cat")
	game.call("_spawn_customer")
	var showcase_buyer := game.get("active_customer") as Node
	if showcase_buyer == null or str(showcase_buyer.get("preferred_recipe_id")) != "plush_cat":
		_fail("The next customer did not receive the unlocked starter kitten order.")
		return

	showcase_buyer.global_position = Vector3(5.0, 0.0, 7.82)
	var displayed_toys_for_emotion: Array = game.get("crafted_toys")
	var premium_displayed_toy: Dictionary = displayed_toys_for_emotion[0]
	premium_displayed_toy["quality"] = "Отличное"
	displayed_toys_for_emotion[0] = premium_displayed_toy
	showcase_buyer.set("personality_name", "Перфекционист")
	showcase_buyer.set("walking_to_showcase", true)
	showcase_buyer.call("_choose_wander_target")
	if str(showcase_buyer.call("get_emotion")) != "surprised" or str(showcase_buyer.call("get_emotion_mark_text")) != "!":
		_fail("A customer did not show surprise when noticing an excellent-quality display toy.")
		return
	if not bool(showcase_buyer.call("is_showcase_inspecting")) or not bool(showcase_buyer.call("is_showcase_focused_on_toy")):
		_fail("A cat arriving at the showcase did not begin inspecting the crafted toy.")
		return
	if not bool(showcase_buyer.call("is_inspecting_details")) or str(showcase_buyer.call("get_personality_action_name")) != "inspect_details":
		_fail("The perfectionist did not switch to its detailed stitch-inspection behavior at the showcase.")
		return
	var displayed_toys: Array = game.get("crafted_toys")
	if displayed_toys.is_empty():
		_fail("The showcase test has no displayed toy to inspect.")
		return
	var first_displayed_toy: Dictionary = displayed_toys[0]
	var first_displayed_visual_id := str(first_displayed_toy.get("visual_id", ""))
	var expected_toy_focus: Vector3 = game.call("_get_toy_display_position", first_displayed_visual_id)
	var actual_toy_focus: Vector3 = showcase_buyer.call("get_showcase_look_target")
	if actual_toy_focus.distance_to(expected_toy_focus + Vector3(0.0, 0.20, 0.0)) > 0.01:
		_fail("The customer's showcase gaze did not target the actual displayed toy.")
		return
	var showcase_head := showcase_buyer.get_node("CatHead") as Node3D
	showcase_buyer.call("_process", 0.20)
	if absf(showcase_head.rotation.y) < 0.05:
		_fail("The customer did not turn its head toward the toy on display.")
		return
	var restored_displayed_toy: Dictionary = displayed_toys_for_emotion[0]
	restored_displayed_toy["quality"] = "Простое"
	displayed_toys_for_emotion[0] = restored_displayed_toy
	showcase_buyer.set("_showcase_inspecting", false)
	showcase_buyer.set("_showcase_focus_is_toy", false)
	showcase_buyer.set("_showcase_look_target", Vector3.ZERO)
	showcase_buyer.set("wander_pause", 0.0)
	var kitten_pickup_message := str(game.call("pick_up_crafted_toy", "smoke_sale_cat"))
	if not kitten_pickup_message.contains("Игрушка в руках"):
		_fail("The knitted kitten could not be picked up before the customer sale.")
		return
	var showcase_sale := str(game.call("sell_toy_to_customer", showcase_buyer))
	if not showcase_sale.contains("12 монет") or int(game.get("coins")) != 12:
		_fail("The showcase did not add its two-coin bonus to a completed starter-pattern sale.")
		return
	game.set("coins", 90)
	game.set("shop_reputation", 9)
	game.call("_purchase_shop_upgrade", "crochet_lamp")
	var work_lamp := game.get_node("CrochetLamp") as Node3D
	if not bool(game.get("has_crochet_lamp")) or int(game.get("coins")) != 0 or int(game.get("shop_reputation")) != 0 or not work_lamp.visible or not (work_lamp.get_node_or_null("WorkLight") is SpotLight3D):
		_fail("The floor lamp did not unlock or illuminate the workbench with its warm spotlight.")
		return
	if (work_lamp.get_node("LampShade") as MeshInstance3D).position.y <= (work_lamp.get_node("LampBulb") as MeshInstance3D).position.y:
		_fail("The work lamp shade and bulb should be aligned above the light source.")
		return
	if not bool(game.call("_is_precise_stitch", 0.61)) or not bool(game.call("_is_precise_stitch", 0.93)) or bool(game.call("_is_precise_stitch", 0.59)):
		_fail("The crochet lamp did not widen the timing window together with the iron hook.")
		return

	print("SMOKE_STAGE: upgrades_started")
	# Backpack and workshop upgrades both spend coins and reputation.
	game.set("coins", 30)
	game.set("shop_reputation", 3)
	game.call("_purchase_shop_upgrade", "inventory")
	if int(game.get("inventory_upgrade_level")) != 1 or int(game.call("_get_inventory_capacity")) != 6 or int(game.call("_get_inventory_slot_capacity")) != 2 or int(game.get("shop_reputation")) != 0:
		_fail("The first backpack upgrade did not unlock a second three-ball cell or spend its reputation cost.")
		return
	for progression in [
		{"level": 1, "coins": 96, "reputation": 6, "recipes": 5},
		{"level": 2, "coins": 168, "reputation": 11, "recipes": 6},
		{"level": 3, "coins": 275, "reputation": 18, "recipes": 8},
		{"level": 4, "coins": 437, "reputation": 27, "recipes": 10}
	]:
		game.set("coins", int(progression.coins))
		game.set("shop_reputation", int(progression.reputation))
		game.call("_purchase_shop_upgrade", "workshop")
		game.call("_refresh_recipe_options")
		if int(game.get("workshop_level")) != int(progression.level) or (game.get("craft_recipe_option") as OptionButton).item_count != int(progression.recipes) or int(game.get("shop_reputation")) != 0:
			_fail("Workshop progression did not unlock the expected recipe tier or spend reputation.")
			return
		var stage_visual := game.get_node_or_null("WorkshopLevel%dVisual" % int(progression.level)) as Node3D
		if stage_visual == null or not stage_visual.visible:
			_fail("Workshop upgrade level %d did not add its new visible equipment and decoration." % int(progression.level))
			return
		if int(progression.level) == 2:
			var workshop_stool := game.get_node("WorkshopLevel2Visual/WorkshopStoolPhysicsBody") as StaticBody3D
			var stool_seat := game.get_node("WorkshopLevel2Visual/WorkshopStoolPhysicsBody/WorkshopStoolSeat") as MeshInstance3D
			if workshop_stool == null or workshop_stool.collision_layer == 0 or stool_seat == null or absf(workshop_stool.position.x - 2.45) > 0.01 or workshop_stool.get_child_count() < 10 or not workshop_stool.has_method("interact_by"):
				_fail("The workshop stool is not a physical, interactable seat beside the crochet workbench.")
				return
			var stool_reply := str(workshop_stool.call("interact_by", player_for_rest))
			if not bool(player_for_rest.get("is_seated")) or not stool_reply.contains("сел"):
				_fail("The purchased workshop stool did not let the player sit down.")
				return
			player_for_rest.call("leave_resting_place")
			if bool(player_for_rest.get("is_seated")):
				_fail("The player could not stand up from the purchased workshop stool.")
				return
			var storage_cabinet := game.get_node("WorkshopLevel2Visual/WorkshopStorageCabinet") as MeshInstance3D
			var storage_top := game.get_node("WorkshopLevel2Visual/WorkshopStorageTop") as MeshInstance3D
			var storage_top_mesh: BoxMesh
			if storage_top != null:
				storage_top_mesh = storage_top.mesh as BoxMesh
			if storage_cabinet == null or absf(storage_cabinet.position.z + 6.43) > 0.01 or storage_top == null or absf(storage_top.position.z - storage_cabinet.position.z) > 0.01 or storage_top_mesh == null or storage_top.position.z - storage_top_mesh.size.z * 0.5 <= -6.825:
				_fail("The second-level storage cabinet was not placed neatly against the hangar-side back wall without clipping.")
				return
		if int(progression.level) == 3 and (stage_visual.get_node_or_null("WorkshopPendantLight") != null or stage_visual.get_node_or_null("WorkshopPendantGlow") != null):
			_fail("The third workshop upgrade should no longer add a hanging light.")
			return
		if int(progression.level) == 4:
			var master_label := stage_visual.get_node_or_null("WorkshopMasterLabel") as Label3D
			if master_label == null or master_label.text != "МАСТЕРСКАЯ МАСТЕРА" or stage_visual.get_node_or_null("WorkshopMasterPatternBoard") == null or stage_visual.get_node_or_null("WorkshopMasterStitchSwatch") == null:
				_fail("The fourth workshop upgrade did not add the master pattern gallery.")
				return

	# Newly unlocked patterns have distinct models.
	var new_pattern_parts := {
		"bunny_plush": "BunnyEar",
		"flower_brooch": "FlowerPetal",
		"paw_cushion": "PawCushionBody",
		"rainbow_beanie": "BeanieStripe",
		"yarn_basket": "YarnBasketHandle",
		"cozy_bear": "BearBody",
		"heart_cushion": "HeartCushionBody"
	}
	for recipe_id in new_pattern_parts:
		game.call("_spawn_crafted_toy", "f16699", "Простое", recipe_id, recipe_id)
		var pattern_visual: Node3D
		for visual in get_nodes_in_group("crafted_toys"):
			if str(visual.get_meta("recipe_id", "")) == recipe_id:
				pattern_visual = visual
				break
		if pattern_visual == null or pattern_visual.get_node_or_null(str(new_pattern_parts[recipe_id])) == null:
			_fail("Unlocked knitting pattern is missing its distinct visual: " + recipe_id)
			return
		pattern_visual.remove_from_group("crafted_toys")
		pattern_visual.queue_free()

	# Below-three-star reputation should make simple requests the common case.
	var saved_rating_total := int(game.get("shop_rating_total"))
	var saved_rating_count := int(game.get("shop_rating_count"))
	game.set("shop_rating_total", 4)
	game.set("shop_rating_count", 2)
	var simple_orders := 0
	for order_index in range(30):
		var easy_order: Dictionary = game.call("_make_customer_order", order_index)
		if str(easy_order.get("required_quality")) == "Простое":
			simple_orders += 1
	game.set("shop_rating_total", saved_rating_total)
	game.set("shop_rating_count", saved_rating_count)
	if simple_orders < 20:
		_fail("Low customer ratings did not make simple quality requirements more common.")
		return

	# The same hook upgrade progresses through gold, diamond and enchanted tiers.
	game.set("coins", 150)
	game.set("shop_reputation", 12)
	game.call("_purchase_shop_upgrade", "hook")
	var held_hook := player.get_node("Head/Camera3D/FirstPersonCrochetHook/WoodenCrochetHook") as MeshInstance3D
	var gold_material := held_hook.material_override as StandardMaterial3D
	if int(game.get("hook_upgrade_level")) != 2 or not bool(game.get("has_gold_hook")) or int(game.get("shop_reputation")) != 0 or gold_material == null or gold_material.metallic < 0.9 or gold_material.albedo_color.r < 0.9:
		_fail("The second hook upgrade did not turn the held hook gold or charge its price.")
		return
	if not bool(game.call("_is_precise_stitch", 0.53)) or not bool(game.call("_is_precise_stitch", 0.97)) or bool(game.call("_is_precise_stitch", 0.50)):
		_fail("The gold hook and work lamp did not combine their accuracy windows.")
		return
	game.set("coins", 250)
	game.set("shop_reputation", 19)
	game.call("_purchase_shop_upgrade", "hook")
	var diamond_material := held_hook.material_override as StandardMaterial3D
	if int(game.get("hook_upgrade_level")) != 3 or diamond_material.albedo_color.b < 0.9 or diamond_material.emission_energy_multiplier <= 0.0:
		_fail("The third hook upgrade did not produce the glowing diamond tier.")
		return
	game.set("coins", 400)
	game.set("shop_reputation", 28)
	game.call("_purchase_shop_upgrade", "hook")
	var enchanted_material := held_hook.material_override as StandardMaterial3D
	if int(game.get("hook_upgrade_level")) != 4 or enchanted_material.albedo_color.r < 0.65 or enchanted_material.albedo_color.b < 0.9 or not enchanted_material.emission_enabled:
		_fail("The fourth hook upgrade did not produce the enchanted tier.")
		return
	if not bool(game.call("_get_upgrade_offer", "hook").get("maxed")):
		_fail("The enchanted hook should be the maximum upgrade tier.")
		return

	game.call("_save_game")
	game.set("has_waiting_area", false)
	game.set("has_showcase", false)
	game.set("has_crochet_lamp", false)
	game.set("has_gold_hook", false)
	game.set("hook_upgrade_level", 0)
	game.set("inventory_upgrade_level", 0)
	game.set("workshop_level", 0)
	game.get_node("CrochetLamp").visible = false
	game.set("bad_reviews", 0)
	game.set("shop_rating_total", 0)
	var upgrade_save_loaded: bool = bool(game.call("_load_game"))
	if not upgrade_save_loaded or not bool(game.get("has_waiting_area")) or not bool(game.get("has_showcase")) or not bool(game.get("has_precision_hook")) or not bool(game.get("has_crochet_lamp")) or not bool(game.get("has_gold_hook")) or int(game.get("inventory_upgrade_level")) != 1 or int(game.get("workshop_level")) != 4 or int(game.get("hook_upgrade_level")) != 4 or not bool((game.get_node("CrochetLamp") as Node3D).visible) or (game.get("craft_recipe_option") as OptionButton).item_count != 10 or not bool((game.get_node("WorkshopLevel4Visual") as Node3D).visible):
		_fail("Shop upgrades, inventory capacity, and all ten pattern unlocks did not persist through save/load.")
		return
	if int(game.get("bad_reviews")) != 1 or int(game.get("shop_rating_total")) != 10 or int(game.get("shop_rating_count")) != 3:
		_fail("Customer ratings and bad reviews did not persist through save/load.")
		return
	if get_nodes_in_group("yarn_pile").size() != 1 or int((get_nodes_in_group("yarn_pile")[0] as Area3D).get("ball_positions").size()) != 1611:
		_fail("The 1611-ball raised-edged yarn mountain did not restore correctly.")
		return

	# Infinite inventory expands the backpack while keeping yarn consumption unchanged.
	var inventory_to_clear_before_test: Variant = game.get("yarn_inventory")
	inventory_to_clear_before_test.clear()
	game.call("_update_inventory_ui")
	var inventory_before_infinite_test := int(game.call("_get_inventory_total"))
	game.set("infinite_inventory_enabled", true)
	var infinite_collected: int = int(game.call("_store_yarn_color", "e88da8", 57))
	game.call("_update_inventory_ui")
	var expected_infinite_total := inventory_before_infinite_test + 57
	if infinite_collected != 57 or int(game.call("_get_inventory_total")) != expected_infinite_total or int(game.call("_get_inventory_slot_capacity")) < 19 or (game.get("inventory_slot_labels") as Array).size() < 19 or not bool(game.call("_can_collect_yarn")):
		_fail("Infinite inventory did not expand the backpack and keep collecting beyond the regular capacity.")
		return
	if not bool(game.call("_remove_yarn", "e88da8", 2)) or int(game.call("_get_inventory_total")) != expected_infinite_total - 2:
		_fail("Infinite inventory incorrectly disabled normal yarn consumption during crafting.")
		return
	game.set("infinite_inventory_enabled", false)
	game.call("_update_inventory_ui")
	if int(game.call("_get_inventory_capacity")) != 6 or int(game.call("_get_inventory_total")) != expected_infinite_total - 2:
		_fail("Turning off infinite inventory lost stored yarn or changed the regular backpack capacity.")
		return
	var inventory_to_clear_after_test: Variant = game.get("yarn_inventory")
	inventory_to_clear_after_test.clear()
	game.call("_update_inventory_ui")
	game.call("_developer_refill_yarn")
	print("DEV_REFILL_DEBUG: total=%d capacity=%d" % [int(game.call("_get_inventory_total")), int(game.call("_get_inventory_capacity"))])
	if int(game.call("_get_inventory_total")) != int(game.call("_get_inventory_capacity")):
		_fail("Developer mode did not fill the backpack for crafting tests.")
		return
	if game.get("active_customer") == null:
		game.call("_developer_spawn_customer")
	game.call("_developer_test_customer_timeout")
	if not is_equal_approx(float(game.get("customer_time_left")), 5.0):
		_fail("Developer mode did not set the customer countdown to five seconds.")
		return
	var save_path := ProjectSettings.globalize_path("user://yarn_and_paws_save.json")
	if FileAccess.file_exists("user://yarn_and_paws_save.json"):
		DirAccess.remove_absolute(save_path)
	print("SMOKE_STAGE: complete")
	print("Yarn & Paws smoke tests passed: 1611 raised-edged yarn balls, individual spherical walk collisions, cleared-space collision removal, visual compaction, legacy save migration, pickup/save of yarn, crafting, sales, upgrades, doors, and save/load.")
	quit(0)


func _fail(message: String) -> void:
	push_error("Yarn & Paws smoke test failed: " + message)
	quit(1)


func _get_body_box_shape(body: Node) -> BoxShape3D:
	if body == null:
		return null
	for child in body.get_children():
		var collision := child as CollisionShape3D
		if collision != null and collision.shape is BoxShape3D:
			return collision.shape as BoxShape3D
	return null
