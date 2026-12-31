extends Node3D

const GAME_TITLE: String = "YarnAndPaws"

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const REMOTE_PLAYER_SCENE: PackedScene = preload("res://scenes/network_remote_player.tscn")
const WAREHOUSE_DOOR_SCRIPT: Script = preload("res://scripts/warehouse_door.gd")
const STREET_DOOR_SCRIPT: Script = preload("res://scripts/street_door.gd")
const MIRROR_SCRIPT: Script = preload("res://scripts/mirror.gd")
const SEAT_INTERACT_SCRIPT: Script = preload("res://scripts/seat_interactable.gd")
const SLEEP_BED_SCRIPT: Script = preload("res://scripts/sleep_bed.gd")
const CHARACTER_APPEARANCE_SCRIPT: Script = preload("res://scripts/character_appearance.gd")
const SAVE_PATH: String = "user://yarn_and_paws_save.json"
const YARN_BALL_SCRIPT: Script = preload("res://scripts/yarn_ball.gd")
const YARN_PILE_SCRIPT: Script = preload("res://scripts/yarn_pile.gd")
const YARN_APPEARANCE_SCRIPT: Script = preload("res://scripts/yarn_appearance.gd")
const CRAFTED_TOY_SCRIPT: Script = preload("res://scripts/crafted_toy.gd")
const CRAFTING_STATION_SCRIPT: Script = preload("res://scripts/crafting_station.gd")
const CUSTOMER_CAT_SCRIPT: Script = preload("res://scripts/customer_cat.gd")
const GOLDEN_HATCH_SCRIPT: Script = preload("res://scripts/golden_hatch.gd")
const GOLDEN_YARN_SCRIPT: Script = preload("res://scripts/golden_yarn.gd")
const STORY_NOTE_SCRIPT: Script = preload("res://scripts/story_note.gd")
const ROOM_SURFACE_SHADER: Shader = preload("res://shaders/room_surface.gdshader")
const ROOM_SURFACE_PLASTER: int = 0
const ROOM_SURFACE_WOOD: int = 1
const ROOM_SURFACE_CONCRETE: int = 2
const ROOM_SURFACE_GRASS: int = 3
const ROOM_SURFACE_STONE: int = 4

class YarnBallIcon extends Control:
	var yarn_colors: Array[Color] = []
	var unlocked: bool = true

	func set_yarn_colors(colors: Array, is_unlocked: bool = true) -> void:
		yarn_colors.clear()
		for raw_color in colors:
			if raw_color is Color:
				yarn_colors.append(raw_color)
		unlocked = is_unlocked
		queue_redraw()

	func _draw() -> void:
		var palette := yarn_colors.duplicate()
		if palette.is_empty():
			palette.append(Color(0.34, 0.31, 0.32) if unlocked else Color(0.22, 0.20, 0.22))
		var center_y := size.y * 0.5
		var centers: Array[Vector2] = []
		match mini(palette.size(), 3):
			1:
				centers.append(Vector2(size.x * 0.5, center_y))
			2:
				centers.append(Vector2(size.x * 0.5 - 13.0, center_y))
				centers.append(Vector2(size.x * 0.5 + 13.0, center_y))
			_:
				centers.append(Vector2(size.x * 0.5 - 25.0, center_y + 1.0))
				centers.append(Vector2(size.x * 0.5, center_y - 2.0))
				centers.append(Vector2(size.x * 0.5 + 25.0, center_y + 1.0))
		for index in range(mini(palette.size(), 3)):
			_draw_yarn_ball(centers[index], palette[index], float(index) * 1.1)

	func _draw_yarn_ball(center: Vector2, yarn_color: Color, angle: float) -> void:
		var radius := 11.0
		var outline := yarn_color.darkened(0.58)
		var thread_light := yarn_color.lightened(0.38)
		draw_circle(center + Vector2(0.0, 1.7), radius + 1.7, Color(0.12, 0.10, 0.12, 0.36))
		draw_circle(center, radius + 1.25, outline)
		draw_circle(center, radius - 0.1, yarn_color.darkened(0.13))
		draw_arc(center, 8.5, angle, angle + PI * 1.72, 30, thread_light, 2.7, true)
		draw_arc(center, 6.3, angle + PI * 0.72, angle + PI * 2.34, 26, outline.lightened(0.20), 2.35, true)
		draw_arc(center, 4.2, angle + PI * 1.35, angle + PI * 3.05, 24, yarn_color.lightened(0.30), 2.1, true)
		draw_arc(center, 2.15, angle + PI * 0.12, angle + PI * 1.86, 20, yarn_color.darkened(0.28), 1.65, true)
		draw_line(center + Vector2(-7.0, -1.8), center + Vector2(5.5, 2.8), thread_light, 2.0, true)
		draw_line(center + Vector2(-4.5, 5.0), center + Vector2(5.0, -4.0), yarn_color.darkened(0.24), 1.55, true)
		draw_circle(center + Vector2(-3.9, -5.0), 1.9, yarn_color.lightened(0.52))
		draw_line(center + Vector2(6.2, 5.5), center + Vector2(9.1, 8.4), outline, 1.7, true)
		draw_line(center + Vector2(9.1, 8.4), center + Vector2(11.0, 7.5), thread_light, 1.35, true)


var player: CharacterBody3D
var network_players_root: Node3D
var network_player_spawner: MultiplayerSpawner
var network_player_profiles: Dictionary = {}
var _network_motion_send_accumulator: float = 0.0
var prompt_label: Label
var message_label: Label
var inventory_panel: PanelContainer
var inventory_text_label: Label
var inventory_slots: GridContainer
var inventory_slot_swatches: Array[Control] = []
var inventory_slot_labels: Array[Label] = []
var inventory_slot_buttons: Array[Button] = []
var inventory_drop_buttons: Array[Button] = []
var selected_inventory_slot: int = -1
var pause_panel: PanelContainer
var craft_panel: PanelContainer
var craft_yarn_option: OptionButton
var craft_meter: ProgressBar
var craft_progress_label: Label
var craft_status_label: Label
var craft_button: Button
var craft_recipe_option: OptionButton
var selected_craft_recipe: Dictionary = {}
var craft_loop_target: int = 10
const YARN_PILE_BALL_COUNT: int = 1611
const YARN_PILE_MULTIPLIER: int = 30
const YARN_PILE_VISIBLE_COUNT: int = YARN_PILE_BALL_COUNT
const LEGACY_YARN_PILE_VISIBLE_COUNT: int = 619
const PREVIOUS_YARN_PILE_VISIBLE_COUNT: int = 23550
const PREVIOUS_COMPACT_YARN_PILE_VISIBLE_COUNT: int = 1470
const YARN_LAYER_WIDTHS: Array[int] = [15, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 1, 1]
const YARN_LAYER_DEPTHS: Array[int] = [9, 9, 8, 8, 7, 7, 6, 5, 4, 4, 3, 2, 1, 1, 1, 1, 1]
const MAX_DISPLAY_TOYS: int = 12
const STORY_NOTE_DATA: Dictionary = {
	"workshop_letter": {"title": "Письмо на полке", "body": "Если когда-нибудь захочешь найти золотую нить, не верь первому блеску. Старый клубок спрятан среди обычных. Бабушка говорила: ищи маленькую звезду на бумажной бирке."},
	"warehouse_log": {"title": "Запись кладовщика", "body": "Двадцать лет назад в ангар привезли особый моток. На бирке была звезда, а в журнале стояла пометка: рядом с самой старой партией у дальних стеллажей. После переезда его больше никто не видел."}
}
const BASE_INVENTORY_CAPACITY: int = 3
const MAX_INVENTORY_UPGRADE_LEVEL: int = 15
const GOLDEN_YARN_REQUIRED_COUNT: int = 5
const GOLDEN_SWEATER_LOOP_TARGET: int = 100
const GOLDEN_SWEATER_MIN_ACCURATE_STITCHES: int = 50
const CRAFT_RECIPES: Array[Dictionary] = [
	{"id": "plush_cat", "name": "Вязаный котик", "yarn_cost": 2, "loops": 10, "base_price": 10, "unlock_level": 0},
	{"id": "star_charm", "name": "Звёздочка-брелок", "yarn_cost": 1, "loops": 10, "base_price": 5, "unlock_level": 1},
	{"id": "warm_scarf", "name": "Мини-шарфик", "yarn_cost": 3, "loops": 10, "base_price": 13, "unlock_level": 1},
	{"id": "bunny_plush", "name": "Вязаный зайчик", "yarn_cost": 4, "loops": 10, "base_price": 16, "unlock_level": 1},
	{"id": "flower_brooch", "name": "Цветок-брошь", "yarn_cost": 2, "loops": 10, "base_price": 10, "unlock_level": 1},
	{"id": "paw_cushion", "name": "Подушечка-лапка", "yarn_cost": 5, "loops": 10, "base_price": 20, "unlock_level": 2},
	{"id": "rainbow_beanie", "name": "Радужная шапочка", "yarn_cost": 4, "loops": 10, "base_price": 18, "unlock_level": 3},
	{"id": "yarn_basket", "name": "Корзинка для пряжи", "yarn_cost": 6, "loops": 10, "base_price": 24, "unlock_level": 3},
	{"id": "cozy_bear", "name": "Плюшевый мишка", "yarn_cost": 5, "loops": 10, "base_price": 25, "unlock_level": 4},
	{"id": "heart_cushion", "name": "Подушка-сердечко", "yarn_cost": 4, "loops": 10, "base_price": 22, "unlock_level": 4},
	{"id": "golden_sweater", "name": "Золотой свитер", "yarn_cost": 5, "golden_yarn_cost": 5, "loops": 100, "minimum_accurate_stitches": 50, "base_price": 0, "unlock_level": 99}
]
const ORDER_QUEUE_CAPACITY: int = 3
const CUSTOMER_WAIT_TIME: float = 60.0
const CUSTOMER_WARNING_TIME: float = 20.0
const SHOP_SHELF_SCRIPT: Script = preload("res://scripts/shop_shelf.gd")
const SETTINGS_PATH: String = "user://yarn_and_paws_settings.cfg"
const INVENTORY_UPGRADE_COSTS: Array[int] = [30, 45, 67, 95, 123, 157, 196, 241, 291, 347, 409, 476, 549, 627, 711]
const INVENTORY_UPGRADE_REPUTATION_COSTS: Array[int] = [3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17]
const HOOK_UPGRADE_NAMES: Array[String] = ["Железный", "Золотой", "Алмазный", "Зачарованный"]
const HOOK_UPGRADE_COSTS: Array[int] = [90, 150, 250, 400]
const HOOK_UPGRADE_REPUTATION_COSTS: Array[int] = [7, 12, 19, 28]
const WORKSHOP_UPGRADE_COSTS: Array[int] = [96, 168, 275, 437]
const WORKSHOP_UPGRADE_REPUTATION_COSTS: Array[int] = [6, 11, 18, 27]
var main_menu_panel: Control
var continue_button: Button
var multiplayer_panel: PanelContainer
var multiplayer_status_label: Label
var multiplayer_players_label: Label
var multiplayer_address_hint_label: Label
var multiplayer_address_input: LineEdit
var multiplayer_host_button: Button
var multiplayer_join_button: Button
var multiplayer_enter_button: Button
var multiplayer_disconnect_button: Button
var multiplayer_last_status: String = "Одиночная игра."
var menu_notice_label: Label
var economy_label: Label
var active_customer: StaticBody3D
var customer_timer_hud_label: Label
var customer_spawn_cooldown: float = 0.0
var customer_time_left: float = 0.0
var orders_resolved: int = 0
var coins: int = 0
var customers_served: int = 0
var shop_reputation: int = 0
var shop_rating_total: int = 0
var shop_rating_count: int = 0
var bad_reviews: int = 0
var has_waiting_area: bool = false
var has_showcase: bool = false
var has_precision_hook: bool = false
var has_crochet_lamp: bool = false
var has_gold_hook: bool = false
var hook_upgrade_level: int = 0
var inventory_upgrade_level: int = 0
var workshop_level: int = 0
var shop_upgrades_open: bool = false
var shop_upgrades_panel: PanelContainer
var upgrade_detail_panel: PanelContainer
var upgrade_detail_title: Label
var upgrade_detail_description: Label
var upgrade_detail_price: Label
var upgrade_detail_status: Label
var upgrade_detail_buy_button: Button
var selected_upgrade_id: String = ""
var settings_panel: PanelContainer
var settings_mode_label: Label
var settings_volume_slider: HSlider
var settings_sensitivity_slider: HSlider
var settings_volume_label: Label
var settings_sensitivity_label: Label
var settings_music_label: Label
var settings_effects_label: Label
var settings_cats_label: Label
var settings_music_slider: HSlider
var settings_effects_slider: HSlider
var settings_cats_slider: HSlider
var settings_return_to: String = "menu"
var master_volume_percent: int = 80
var music_volume_percent: int = 58
var effects_volume_percent: int = 82
var cats_volume_percent: int = 88
var mouse_sensitivity_percent: int = 100
var window_style: String = "borderless"
var developer_panel: PanelContainer
var developer_panel_body: Label
var developer_infinite_inventory_toggle: CheckButton
var developer_mode_open: bool = false
var waiting_area_button: Button
var showcase_button: Button
var precision_hook_button: Button
var crochet_lamp_button: Button
var gold_hook_button: Button
var workshop_upgrade_button: Button
var inventory_upgrade_button: Button
var craft_timing_hint: Label
var toy_visual_serial: int = 0
var recent_orders: Array[Dictionary] = []
var pending_order_queue: Array[Dictionary] = []
var order_history_label: Label
var story_tracker_panel: PanelContainer
var story_heading_label: Label
var story_body_label: Label
var story_step: int = 0
var story_notes_found: Array[String] = []
var story_rumors_heard: Array[Dictionary] = []
var _network_story_backup: Dictionary = {}
var _network_story_backup_valid: bool = false
var _network_golden_backup: Dictionary = {}
var _network_golden_backup_valid: bool = false
var _network_golden_attempt_serial_seen: int = 0
var _network_golden_pattern_pending: bool = false
var _network_golden_pattern_shown: bool = false
var shared_golden_stitch_count: int = 0
var shared_golden_accuracy_count: int = 0
var story_journal_button: Button
var story_journal_panel: PanelContainer
var story_journal_label: Label
var story_journal_open: bool = false
var golden_hatch: StaticBody3D
var golden_yarn_items: Array[StaticBody3D] = []
var golden_yarn_held_visual: Node3D
var golden_vault_root: Node3D
var golden_hatch_open: bool = false
var golden_hatch_area_cleared: bool = false
var golden_yarn_found: bool = false
var golden_yarn_count: int = 0
var golden_yarn_collected_ids: Array[int] = []
var golden_yarn_used: bool = false
var golden_sweater_knitted: bool = false
var golden_pattern_panel: PanelContainer
var golden_pattern_canvas: CanvasLayer
var golden_victory_panel: PanelContainer
var golden_victory_canvas: CanvasLayer
var victory_time_label: Label
var golden_pattern_open: bool = false
var skip_ending_cutscene_for_tests: bool = false
var ending_in_progress: bool = false
var game_completed: bool = false
var game_elapsed_seconds: float = 0.0
var completion_time_seconds: float = 0.0
var ending_camera_rig: Node3D
var ending_camera: Camera3D
var ending_canvas: CanvasLayer
var ending_overlay: ColorRect
var ending_caption: Label
var ending_moon: Node3D
var ending_sweater_visual: Node3D
var order_queue_label: Label
var crafting_open: bool = false
var selected_craft_color: String = ""
var craft_loop_count: int = 0
var craft_accuracy_score: int = 0
var craft_meter_phase: float = 0.0
var craft_meter_in_zone: bool = false
var crafted_toys: Array[Dictionary] = []
var held_toy_visual_id: String = ""
var held_toy_visual: StaticBody3D
var inventory_open: bool = false
var in_main_menu: bool = true
var message_time_left: float = 0.0
var autosave_time: float = 0.0
var yarn_total: int = 0
var yarn_inventory: Array[Dictionary] = []
var infinite_inventory_enabled: bool = false
var collection_board_label: Label3D
var sky_clouds: Array[Node3D] = []
var character_appearance: Dictionary = {"gender": "male", "fur_color": 0, "hairstyle": "tuft", "accessory": "none", "outfit": "none", "fur_pattern": "none", "eye_color": 0, "eye_shape": "round", "pupil_shape": "vertical", "tail_style": "curved"}
var character_editor_panel: PanelContainer
var character_editor_open: bool = false
var character_editor_source: String = "menu"
var character_preview_root: Node3D
var character_preview_model: Node3D
var character_gender_option: OptionButton
var character_fur_option: OptionButton
var character_hair_option: OptionButton
var character_accessory_option: OptionButton
var character_outfit_option: OptionButton
var character_pattern_option: OptionButton
var character_eye_color_option: OptionButton
var character_eye_shape_option: OptionButton
var character_pupil_shape_option: OptionButton
var character_tail_style_option: OptionButton
var character_editor_status: Label
var character_preview_dragging: bool = false
var character_preview_rotation_y: float = 0.0
var wall_clock_second_hand: Node3D
var wall_clock_minute_hand: Node3D
var wall_clock_hour_hand: Node3D
var wall_clock_elapsed: float = 0.0
var wall_clock_last_tick: int = -1
var audio_zone_refresh_timer: float = 0.0
var customer_warning_sound_played: bool = false
var network_customer_sync_accumulator: float = 0.0
const DAY_CYCLE_DURATION: float = 1440.0
var day_cycle_phase: float = 10.0 / 24.0
var daytime_active: bool = true
var day_status_label: Label
var day_night_environment: Environment
var sun_light: DirectionalLight3D
var sky_sun: MeshInstance3D
var sky_sun_halo: MeshInstance3D
var sky_moon: MeshInstance3D
var sky_moon_halo: MeshInstance3D
var sleep_bed: StaticBody3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("game_workshop")
	_load_settings()
	_load_character_appearance()
	NetworkManager.set_local_profile(character_appearance)
	_setup_input_map()
	_build_environment()
	_build_workshop()
	_build_warehouse()
	_build_street()
	_build_upgrade_visuals()
	_setup_network_player_replication()
	_spawn_player()
	_spawn_yarn_mountain()
	_build_hud()
	_show_main_menu()


func _setup_input_map() -> void:
	_register_key_action("move_forward", KEY_W)
	_register_key_action("move_back", KEY_S)
	_register_key_action("move_left", KEY_A)
	_register_key_action("move_right", KEY_D)
	_register_key_action("jump", KEY_SPACE)
	_register_key_action("sprint", KEY_SHIFT)
	_register_key_action("crouch", KEY_CTRL)
	_register_key_action("inventory", KEY_E)
	_register_key_action("pause", KEY_ESCAPE)
	_register_key_action("developer_mode", KEY_F3)
	_register_key_action("story_journal", KEY_J)
	_register_mouse_action("interact_mouse", MOUSE_BUTTON_RIGHT)


func _register_key_action(action_name: String, key_code: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var event := InputEventKey.new()
	event.physical_keycode = key_code
	InputMap.action_add_event(action_name, event)


func _register_mouse_action(action_name: String, button: MouseButton) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var event := InputEventMouseButton.new()
	event.button_index = button
	InputMap.action_add_event(action_name, event)


func _build_environment() -> void:
	var world_environment := WorldEnvironment.new()
	day_night_environment = Environment.new()
	day_night_environment.background_mode = Environment.BG_COLOR
	day_night_environment.background_color = Color(0.73, 0.82, 0.88)
	day_night_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	day_night_environment.ambient_light_color = Color(1.0, 0.91, 0.79)
	day_night_environment.ambient_light_energy = 0.58
	world_environment.environment = day_night_environment
	add_child(world_environment)

	sun_light = DirectionalLight3D.new()
	sun_light.name = "SunAndMoonLight"
	sun_light.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sun_light.light_energy = 0.55
	sun_light.shadow_enabled = true
	add_child(sun_light)
	_build_sun_visual()
	_build_moon_visual()

	var warm_light := OmniLight3D.new()
	warm_light.position = Vector3(0.2, 3.95, -1.0)
	warm_light.light_color = Color(1.0, 0.79, 0.58)
	warm_light.light_energy = 1.3
	warm_light.omni_range = 11.0
	add_child(warm_light)
	_update_day_night_visuals()


func _build_sun_visual() -> void:
	# The decorative sun sits in the same general direction as the outdoor daylight.
	sky_sun = MeshInstance3D.new()
	var sun := sky_sun
	sun.name = "SkySun"
	sun.position = Vector3(-80.0, 105.0, 135.0)
	var sun_mesh := SphereMesh.new()
	sun_mesh.radius = 2.85
	sun_mesh.height = 5.7
	sun_mesh.radial_segments = 32
	sun_mesh.rings = 16
	sun.mesh = sun_mesh
	var sun_material := StandardMaterial3D.new()
	sun_material.albedo_color = Color(1.0, 0.78, 0.35)
	sun_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sun_material.emission_enabled = true
	sun_material.emission = Color(1.0, 0.66, 0.24)
	sun_material.emission_energy_multiplier = 1.15
	sun_material.roughness = 1.0
	sun.material_override = sun_material
	add_child(sun)

	sky_sun_halo = MeshInstance3D.new()
	var halo := sky_sun_halo
	halo.name = "SkySunHalo"
	halo.position = sun.position
	halo.scale = Vector3(1.35, 1.35, 1.0)
	var halo_mesh := SphereMesh.new()
	halo_mesh.radius = 2.85
	halo_mesh.height = 5.7
	halo.mesh = halo_mesh
	var halo_material := StandardMaterial3D.new()
	halo_material.albedo_color = Color(1.0, 0.78, 0.40, 0.16)
	halo_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	halo_material.emission_enabled = true
	halo_material.emission = Color(1.0, 0.72, 0.32)
	halo_material.emission_energy_multiplier = 0.38
	halo.material_override = halo_material
	add_child(halo)


func _build_moon_visual() -> void:
	sky_moon = MeshInstance3D.new()
	sky_moon.name = "SkyMoon"
	var moon_mesh := SphereMesh.new()
	moon_mesh.radius = 2.55
	moon_mesh.height = 5.1
	moon_mesh.radial_segments = 32
	moon_mesh.rings = 16
	sky_moon.mesh = moon_mesh
	var moon_material := StandardMaterial3D.new()
	moon_material.albedo_color = Color(0.80, 0.88, 1.0)
	moon_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moon_material.emission_enabled = true
	moon_material.emission = Color(0.58, 0.72, 1.0)
	moon_material.emission_energy_multiplier = 0.72
	sky_moon.material_override = moon_material
	add_child(sky_moon)

	sky_moon_halo = MeshInstance3D.new()
	sky_moon_halo.name = "SkyMoonHalo"
	var halo_mesh := SphereMesh.new()
	halo_mesh.radius = 3.25
	halo_mesh.height = 6.5
	sky_moon_halo.mesh = halo_mesh
	var halo_material := StandardMaterial3D.new()
	halo_material.albedo_color = Color(0.55, 0.70, 1.0, 0.14)
	halo_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	halo_material.emission_enabled = true
	halo_material.emission = Color(0.38, 0.56, 0.94)
	halo_material.emission_energy_multiplier = 0.34
	sky_moon_halo.material_override = halo_material
	add_child(sky_moon_halo)

	for crater_index in range(4):
		var crater := MeshInstance3D.new()
		crater.name = "MoonCrater_%d" % crater_index
		var crater_mesh := SphereMesh.new()
		crater_mesh.radius = [0.20, 0.13, 0.10, 0.075][crater_index]
		crater_mesh.height = crater_mesh.radius * 1.2
		crater.mesh = crater_mesh
		crater.position = Vector3([-0.55, 0.35, 0.66, -0.18][crater_index], [0.40, -0.38, 0.12, -0.68][crater_index], -1.69)
		var crater_material := StandardMaterial3D.new()
		crater_material.albedo_color = Color(0.65, 0.75, 0.88)
		crater_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		crater.material_override = crater_material
		sky_moon.add_child(crater)


func _get_day_cycle_duration() -> float:
	return DAY_CYCLE_DURATION


func _is_daytime_phase(phase: float) -> bool:
	var hour := fposmod(phase, 1.0) * 24.0
	return hour >= 10.0 and hour < 22.0


func _update_day_night_visuals() -> void:
	var total_minutes := posmod(int(floor(day_cycle_phase * 1440.0)), 1440)
	var hour := float(total_minutes) / 60.0
	daytime_active = _is_daytime_phase(day_cycle_phase)
	var day_progress := 0.0
	var night_progress := 0.0
	var daylight := 0.0
	var moonlight := 0.0
	if daytime_active:
		day_progress = clampf((hour - 10.0) / 12.0, 0.0, 1.0)
		daylight = sin(day_progress * PI)
	else:
		night_progress = fposmod(hour - 22.0, 24.0) / 12.0
		moonlight = sin(clampf(night_progress, 0.0, 1.0) * PI)
	var night_strength := 1.0 - daylight
	var sun_angle := day_progress * PI
	var moon_angle := night_progress * PI
	var sun_orbit_x := cos(sun_angle) * 112.0
	var sun_height := sin(sun_angle) * 94.0 + 7.0
	var moon_orbit_x := cos(moon_angle) * 112.0
	var moon_height := sin(moon_angle) * 94.0 + 7.0
	if sky_sun != null:
		sky_sun.position = Vector3(sun_orbit_x, sun_height, 138.0)
		sky_sun.visible = daytime_active
	if sky_sun_halo != null:
		sky_sun_halo.position = sky_sun.position
		sky_sun_halo.visible = daytime_active
	if sky_moon != null:
		sky_moon.position = Vector3(moon_orbit_x, moon_height, 138.0)
		sky_moon.visible = not daytime_active
	if sky_moon_halo != null:
		sky_moon_halo.position = sky_moon.position
		sky_moon_halo.visible = not daytime_active
	if sky_moon != null and sky_moon.material_override is StandardMaterial3D:
		(sky_moon.material_override as StandardMaterial3D).emission_energy_multiplier = lerpf(0.30, 0.82, moonlight)
	if sky_moon_halo != null and sky_moon_halo.material_override is StandardMaterial3D:
		(sky_moon_halo.material_override as StandardMaterial3D).emission_energy_multiplier = lerpf(0.10, 0.42, moonlight)
	if sun_light != null:
		sun_light.rotation_degrees = Vector3(lerpf(-48.0, -132.0, night_strength), -28.0 + day_cycle_phase * 360.0, 0.0)
		sun_light.light_color = Color(1.0, 0.91, 0.78).lerp(Color(0.42, 0.56, 0.88), night_strength)
		sun_light.light_energy = lerpf(0.55, 0.085, night_strength)
	if day_night_environment != null:
		day_night_environment.background_color = Color(0.73, 0.82, 0.88).lerp(Color(0.055, 0.075, 0.15), night_strength)
		day_night_environment.ambient_light_color = Color(1.0, 0.91, 0.79).lerp(Color(0.30, 0.39, 0.62), night_strength)
		day_night_environment.ambient_light_energy = lerpf(0.58, 0.20, night_strength)
	for lamp in get_tree().get_nodes_in_group("street_lamp_lights"):
		if lamp is OmniLight3D:
			(lamp as OmniLight3D).light_energy = lerpf(0.035, 0.78, night_strength)
	for globe in get_tree().get_nodes_in_group("street_lamp_globes"):
		var globe_mesh := globe as MeshInstance3D
		if globe_mesh != null and globe_mesh.material_override is StandardMaterial3D:
			var globe_material := globe_mesh.material_override as StandardMaterial3D
			globe_material.emission_energy_multiplier = lerpf(0.08, 0.86, night_strength)
	if day_status_label != null:
		var minute := total_minutes % 60
		day_status_label.text = "%s  %02d:%02d" % ["☀ ДЕНЬ" if daytime_active else "☾ НОЧЬ", int(hour), minute]
		day_status_label.add_theme_color_override("font_color", Color(1.0, 0.93, 0.76) if daytime_active else Color(0.72, 0.82, 1.0))
		day_status_label.visible = not in_main_menu


func _advance_day_cycle(delta: float) -> void:
	var was_daytime := daytime_active
	day_cycle_phase = fposmod(day_cycle_phase + delta / DAY_CYCLE_DURATION, 1.0)
	_update_day_night_visuals()
	if was_daytime != daytime_active:
		if daytime_active:
			customer_spawn_cooldown = 0.0
			_show_message("Наступило утро. Котики снова могут приходить в сад!")
			AudioManager.play_sound("wake_up", "Effects", -7.0)
		else:
			_close_customer_visits_for_night()
			_show_message("Наступила ночь. Новые посетители придут утром.")
			AudioManager.play_sound("night_bell", "Effects", -8.0)


func _close_customer_visits_for_night() -> void:
	if active_customer != null and is_instance_valid(active_customer):
		active_customer.remove_from_group("customers")
		active_customer.remove_from_group("interactable")
		active_customer.queue_free()
		active_customer = null
	customer_time_left = 0.0
	customer_spawn_cooldown = 0.0
	customer_warning_sound_played = false
	_update_customer_timer_display()
	_update_order_queue_ui()


func request_player_seat(sitter: Node, seat_position: Vector3, exit_position: Vector3, seat_yaw: float) -> String:
	if NetworkManager.is_host() and not NetworkManager.can_use_seat_position(seat_position, NetworkManager.get_local_peer_id()):
		return "Этот стул уже занят другим игроком."
	if sitter == null or not is_instance_valid(sitter) or not sitter.has_method("sit_down"):
		return "На этот стул сейчас нельзя сесть."
	if bool(sitter.get("is_sleeping")):
		return "Сначала проснись."
	if bool(sitter.get("is_seated")):
		sitter.call("leave_resting_place")
		return "Ты встал со стула."
	sitter.call("sit_down", seat_position, seat_yaw, exit_position)
	AudioManager.play_sound("seat_sit", "Effects", -8.0)
	return "Ты сел за вязальный стол. Пробел — встать."


func request_player_sleep(sleeper: Node, bed: Node3D) -> String:
	if daytime_active:
		return "Сейчас день. В кровати можно пропустить только ночь."
	if sleeper == null or not is_instance_valid(sleeper) or not sleeper.has_method("sleep_in_bed"):
		return "Сейчас нельзя лечь спать."
	if bool(sleeper.get("is_seated")):
		sleeper.call("leave_resting_place")
	if bool(sleeper.get("is_sleeping")):
		return "Ты уже отдыхаешь."
	var players := get_tree().get_nodes_in_group("players")
	var active_players: Array[Node] = []
	for candidate in players:
		if candidate != null and is_instance_valid(candidate) and candidate.has_method("sleep_in_bed"):
			active_players.append(candidate)
	if active_players.is_empty():
		active_players.append(sleeper)
	var sleeping_count := 0
	for candidate in active_players:
		if bool(candidate.get("is_sleeping")):
			sleeping_count += 1
	var slot_index := sleeping_count
	var slot_offset := (float(slot_index) - float(maxi(0, active_players.size() - 1)) * 0.5) * 0.62
	var bed_position := bed.global_position + Vector3(slot_offset, 0.46, 0.04)
	var exit_position := bed.global_position + Vector3(slot_offset, 0.04, -1.55)
	sleeper.call("sleep_in_bed", bed_position, 0.0, exit_position)
	AudioManager.play_sound("sleep_start", "Effects", -9.0)
	sleeping_count += 1
	if sleeping_count >= active_players.size():
		_skip_night_for_all_players(active_players)
		return "Все игроки легли спать. Наступило утро!"
	_show_message("В кровати: %d из %d игроков. Остальным тоже нужно лечь спать." % [sleeping_count, active_players.size()])
	return "Ты лёг спать. Ждём остальных игроков: %d/%d." % [sleeping_count, active_players.size()]


func _skip_night_for_all_players(active_players: Array[Node]) -> void:
	for sleeper in active_players:
		if bool(sleeper.get("is_sleeping")) and sleeper.has_method("leave_resting_place"):
			sleeper.call("leave_resting_place")
	day_cycle_phase = 10.0 / 24.0
	daytime_active = true
	_update_day_night_visuals()
	customer_spawn_cooldown = 0.0
	customer_time_left = 0.0
	_spawn_customer()
	AudioManager.play_sound("wake_up", "Effects", -5.0)
	_save_game()


func _add_wood_visual(parent: Node3D, part_name: String, part_position: Vector3, part_size: Vector3, color: Color, detail_scale: float = 1.0) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = part_name
	var mesh := BoxMesh.new()
	mesh.size = part_size
	visual.mesh = mesh
	visual.position = part_position
	var material := ShaderMaterial.new()
	material.shader = ROOM_SURFACE_SHADER
	material.set_shader_parameter("base_color", color)
	material.set_shader_parameter("surface_style", ROOM_SURFACE_WOOD)
	material.set_shader_parameter("detail_scale", detail_scale)
	material.set_shader_parameter("detail_strength", 0.30)
	visual.material_override = material
	parent.add_child(visual)
	return visual


func _build_exterior_facade() -> void:
	# Keep the lower timber trim on both sides of the garden doorway, never across it.
	_add_wood_visual(self, "Exterior timber baseboard left", Vector3(-5.3375, 0.22, 7.205), Vector3(6.775, 0.26, 0.10), Color(0.48, 0.29, 0.19), 1.15)
	_add_wood_visual(self, "Exterior timber baseboard right", Vector3(5.3375, 0.22, 7.205), Vector3(6.775, 0.26, 0.10), Color(0.48, 0.29, 0.19), 1.15)
	_add_wood_visual(self, "Exterior timber upper beam", Vector3(0.0, 4.32, 7.205), Vector3(17.45, 0.22, 0.10), Color(0.55, 0.34, 0.22), 0.95)
	# Move the entrance-side posts outside the clear 3.9 m doorway.
	for x in [-8.45, -2.12, 2.12, 3.15, 6.95, 8.85]:
		_add_wood_visual(self, "Exterior timber facade post", Vector3(x, 2.25, 7.205), Vector3(0.12, 4.0, 0.12), Color(0.52, 0.31, 0.20), 1.25)
	# The wooden lintel and slim side trims sit outside the usable doorway width.
	_add_wood_visual(self, "Garden door wooden lintel", Vector3(0.0, 3.55, 7.245), Vector3(3.82, 0.18, 0.12), Color(0.43, 0.25, 0.17), 1.0)
	_add_wood_visual(self, "Garden door wooden left trim", Vector3(-2.04, 1.72, 7.245), Vector3(0.12, 3.25, 0.12), Color(0.43, 0.25, 0.17), 1.0)
	_add_wood_visual(self, "Garden door wooden right trim", Vector3(2.04, 1.72, 7.245), Vector3(0.12, 3.25, 0.12), Color(0.43, 0.25, 0.17), 1.0)
	# A warm timber surround frames the large display window.
	_add_wood_visual(self, "Showcase wooden sill", Vector3(5.0, 0.72, 7.245), Vector3(4.12, 0.16, 0.16), Color(0.54, 0.34, 0.22), 1.0)
	_add_wood_visual(self, "Showcase wooden header", Vector3(5.0, 3.55, 7.245), Vector3(4.12, 0.16, 0.16), Color(0.54, 0.34, 0.22), 1.0)
	for x in [2.94, 7.06]:
		_add_wood_visual(self, "Showcase wooden side trim", Vector3(x, 2.15, 7.245), Vector3(0.16, 2.75, 0.16), Color(0.54, 0.34, 0.22), 1.0)


func _build_workshop() -> void:
	# The workshop remains the same size and keeps all milestone-1 props.
	_add_textured_room_box(self, "Wooden floor", Vector3(0, -0.2, 0), Vector3(18, 0.4, 14), Color(0.66, 0.48, 0.34), ROOM_SURFACE_WOOD, 0.48)
	_add_textured_room_box(self, "Ceiling", Vector3(0, 4.65, 0), Vector3(18, 0.3, 14), Color(0.92, 0.85, 0.75), ROOM_SURFACE_PLASTER, 0.72)
	var workshop_left_wall := _add_textured_room_box(self, "Left wall", Vector3(-9, 2.25, 0), Vector3(0.35, 4.5, 14), Color(0.91, 0.78, 0.72), ROOM_SURFACE_PLASTER, 0.72)
	_set_body_visual_layers(workshop_left_wall, 4)
	_add_textured_room_box(self, "Right wall", Vector3(9, 2.25, 0), Vector3(0.35, 4.5, 14), Color(0.91, 0.78, 0.72), ROOM_SURFACE_PLASTER, 0.72)
	_add_textured_room_box(self, "Front wall left", Vector3(-5.45, 2.25, 7), Vector3(7.1, 4.5, 0.35), Color(0.94, 0.84, 0.75), ROOM_SURFACE_PLASTER, 0.72)
	_add_textured_room_box(self, "Front wall right window-left", Vector3(2.475, 2.25, 7), Vector3(1.05, 4.5, 0.35), Color(0.94, 0.84, 0.75), ROOM_SURFACE_PLASTER, 0.72)
	_add_textured_room_box(self, "Front wall right window-right", Vector3(8.0, 2.25, 7), Vector3(2.0, 4.5, 0.35), Color(0.94, 0.84, 0.75), ROOM_SURFACE_PLASTER, 0.72)
	_add_textured_room_box(self, "Front wall right window-sill", Vector3(5.0, 0.35, 7), Vector3(4.0, 0.7, 0.35), Color(0.94, 0.84, 0.75), ROOM_SURFACE_PLASTER, 0.72)
	_add_textured_room_box(self, "Front wall right window-header", Vector3(5.0, 3.75, 7), Vector3(4.0, 1.5, 0.35), Color(0.94, 0.84, 0.75), ROOM_SURFACE_PLASTER, 0.72)
	_build_garden_showcase_window()
	_add_textured_room_box(self, "Front wall above street door", Vector3(0, 4.1, 7), Vector3(3.9, 0.8, 0.35), Color(0.94, 0.84, 0.75), ROOM_SURFACE_PLASTER, 0.72)
	_add_street_door()
	_add_box(self, "Street door frame left", Vector3(-1.82, 1.65, 7.0), Vector3(0.18, 3.35, 0.38), Color(0.36, 0.22, 0.18))
	_add_box(self, "Street door frame right", Vector3(1.82, 1.65, 7.0), Vector3(0.18, 3.35, 0.38), Color(0.36, 0.22, 0.18))
	_add_box(self, "Street door frame top", Vector3(0, 3.46, 7.0), Vector3(3.9, 0.48, 0.38), Color(0.36, 0.22, 0.18))
	_add_upgrade_visual_box(self, "GardenDoorSignPlaque", Vector3(0.0, 3.88, 6.82), Vector3(2.45, 0.58, 0.10), Color(0.40, 0.25, 0.18))
	var garden_door_sign := Label3D.new()
	garden_door_sign.name = "GardenDoorSign"
	garden_door_sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	garden_door_sign.text = "САД"
	garden_door_sign.position = Vector3(0.0, 3.88, 6.72)
	garden_door_sign.rotation.y = PI
	garden_door_sign.font_size = 48
	garden_door_sign.outline_size = 8
	garden_door_sign.modulate = Color(1.0, 0.86, 0.63)
	garden_door_sign.outline_modulate = Color(0.22, 0.13, 0.10)
	add_child(garden_door_sign)
	_build_exterior_facade()

	# Opening to the warehouse.
	_add_textured_room_box(self, "Back wall left", Vector3(-5.45, 2.25, -7), Vector3(7.1, 4.5, 0.35), Color(0.94, 0.84, 0.75), ROOM_SURFACE_PLASTER, 0.72)
	_add_textured_room_box(self, "Back wall right", Vector3(5.45, 2.25, -7), Vector3(7.1, 4.5, 0.35), Color(0.94, 0.84, 0.75), ROOM_SURFACE_PLASTER, 0.72)
	_add_textured_room_box(self, "Back wall above door", Vector3(0, 4.1, -7), Vector3(3.9, 0.8, 0.35), Color(0.94, 0.84, 0.75), ROOM_SURFACE_PLASTER, 0.72)
	_add_warehouse_door()
	_add_box(self, "Door frame left", Vector3(-1.82, 1.65, -7.35), Vector3(0.18, 3.35, 0.38), Color(0.36, 0.22, 0.18))
	_add_box(self, "Door frame right", Vector3(1.82, 1.65, -7.35), Vector3(0.18, 3.35, 0.38), Color(0.36, 0.22, 0.18))
	_add_box(self, "Door frame top", Vector3(0, 3.46, -7.35), Vector3(3.9, 0.48, 0.38), Color(0.36, 0.22, 0.18))

	_add_upgrade_visual_box(self, "WarehouseDoorSignPlaque", Vector3(0.0, 3.66, -6.86), Vector3(2.85, 0.68, 0.10), Color(0.40, 0.25, 0.18))
	var sign := Label3D.new()
	sign.name = "WarehouseDoorSign"
	sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sign.text = "АНГАР"
	sign.position = Vector3(0, 3.65, -6.72)
	sign.font_size = 64
	sign.outline_size = 10
	sign.modulate = Color(1.0, 0.84, 0.54)
	sign.outline_modulate = Color(0.27, 0.16, 0.13)
	add_child(sign)

	var workbench := _add_box(self, "Workbench top", Vector3(0.2, 1.0, -1.0), Vector3(3.8, 0.22, 1.35), Color(0.48, 0.29, 0.2))
	workbench.name = "CrochetWorkbench"
	workbench.set_script(CRAFTING_STATION_SCRIPT)
	workbench.add_to_group("interactable")
	workbench.add_to_group("crafting_stations")
	workbench.process_mode = Node.PROCESS_MODE_PAUSABLE
	workbench.connect("crafting_requested", _on_crafting_requested)
	for x in [-1.45, 1.85]:
		for z in [-1.48, -0.52]:
			_add_box(self, "Workbench leg", Vector3(x, 0.48, z), Vector3(0.22, 1.0, 0.22), Color(0.34, 0.21, 0.16))
	_add_box(self, "Pastel work mat", Vector3(0.2, 1.125, -1.0), Vector3(2.0, 0.035, 0.82), Color(0.89, 0.67, 0.66))
	_build_crochet_lamp()
	_build_workshop_ceiling_lamp()
	_build_toy_display_table()
	_build_workbench_details()
	_build_workshop_collection()
	_build_workbench_chair()

	# Storage shelf pushed against the wall; the front edge acts as the upgrade counter.
	_add_box(self, "Shelf support", Vector3(8.55, 1.85, -1.0), Vector3(0.45, 3.3, 3.8), Color(0.55, 0.35, 0.25))
	for shelf_y in [0.75, 1.85, 2.95]:
		_add_box(self, "Shelf board", Vector3(8.25, shelf_y, -1.0), Vector3(1.05, 0.13, 3.8), Color(0.69, 0.47, 0.32))
	_add_yarn_decoration(Vector3(7.95, 1.2, -2.25), 0.30, Color(0.92, 0.44, 0.47))
	_add_yarn_decoration(Vector3(7.95, 1.22, -1.35), 0.30, Color(0.95, 0.72, 0.38))
	_add_yarn_decoration(Vector3(7.95, 1.2, -0.45), 0.30, Color(0.45, 0.68, 0.69))
	_add_yarn_decoration(Vector3(7.95, 2.3, -1.95), 0.30, Color(0.68, 0.56, 0.77))
	_add_yarn_decoration(Vector3(7.95, 2.3, -0.95), 0.30, Color(0.94, 0.83, 0.72))
	_add_box(self, "UpgradeShelfSignBoard", Vector3(7.50, 3.72, -1.0), Vector3(0.14, 0.72, 2.6), Color(0.39, 0.25, 0.19))
	var upgrade_sign := Label3D.new()
	upgrade_sign.name = "UpgradeShelfSign"
	upgrade_sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	upgrade_sign.text = "УЛУЧШЕНИЯ"
	upgrade_sign.position = Vector3(7.39, 3.72, -1.0)
	upgrade_sign.rotation.y = -PI * 0.5
	upgrade_sign.font_size = 34
	upgrade_sign.outline_size = 6
	upgrade_sign.modulate = Color(1.0, 0.87, 0.62)
	upgrade_sign.outline_modulate = Color(0.22, 0.13, 0.10)
	add_child(upgrade_sign)
	var upgrade_shelf := Area3D.new()
	upgrade_shelf.name = "UpgradeShelfInteractable"
	upgrade_shelf.set_script(SHOP_SHELF_SCRIPT)
	upgrade_shelf.set("shop_owner", self)
	upgrade_shelf.position = Vector3(7.95, 1.55, -1.0)
	upgrade_shelf.collision_layer = 2
	upgrade_shelf.collision_mask = 0
	upgrade_shelf.monitoring = false
	upgrade_shelf.monitorable = true
	var upgrade_shape := CollisionShape3D.new()
	var upgrade_box := BoxShape3D.new()
	upgrade_box.size = Vector3(1.10, 2.6, 3.5)
	upgrade_shape.shape = upgrade_box
	upgrade_shelf.add_child(upgrade_shape)
	upgrade_shelf.add_to_group("interactable")
	add_child(upgrade_shelf)
	_build_story_note("workshop_letter", Vector3(-8.76, 1.92, 3.55), PI * 0.5)

	var mirror := _add_box(self, "Workshop mirror", Vector3(-8.72, 1.72, -1.6), Vector3(0.13, 2.55, 1.45), Color(0.48, 0.68, 0.73))
	mirror.set_script(MIRROR_SCRIPT)
	mirror.set("shop_owner", self)
	mirror.add_to_group("interactable")
	mirror.call("initialize_reflection")
	var mirror_frame_top := _add_box(self, "Mirror frame top", Vector3(-8.62, 3.08, -1.6), Vector3(0.26, 0.14, 1.65), Color(0.57, 0.34, 0.23))
	var mirror_frame_bottom := _add_box(self, "Mirror frame bottom", Vector3(-8.62, 0.36, -1.6), Vector3(0.26, 0.14, 1.65), Color(0.57, 0.34, 0.23))
	var mirror_frame_side_a := _add_box(self, "Mirror frame side A", Vector3(-8.62, 1.72, -2.39), Vector3(0.26, 2.8, 0.14), Color(0.57, 0.34, 0.23))
	var mirror_frame_side_b := _add_box(self, "Mirror frame side B", Vector3(-8.62, 1.72, -0.81), Vector3(0.26, 2.8, 0.14), Color(0.57, 0.34, 0.23))
	# The virtual mirror camera is behind the glass. Hide the frame from that camera
	# while keeping it visible to the first-person player.
	for mirror_frame in [mirror_frame_top, mirror_frame_bottom, mirror_frame_side_a, mirror_frame_side_b]:
		_set_body_visual_layers(mirror_frame, 4)
	_build_wall_clock()

	_add_box(self, "Storage cabinet", Vector3(-5.9, 0.72, 3.7), Vector3(2.1, 1.45, 0.8), Color(0.71, 0.52, 0.39))
	_add_box(self, "Cabinet top", Vector3(-5.9, 1.48, 3.7), Vector3(2.2, 0.12, 0.9), Color(0.83, 0.66, 0.49))
	_add_box(self, "Welcome rug", Vector3(0, 0.015, 4.6), Vector3(4.2, 0.04, 1.25), Color(0.78, 0.55, 0.58))
	_add_yarn_decoration(Vector3(-0.8, 1.335, -1.0), 0.19, Color(0.95, 0.74, 0.39))
	_add_yarn_decoration(Vector3(-0.35, 1.335, -1.0), 0.19, Color(0.47, 0.69, 0.68))
	_add_yarn_decoration(Vector3(0.1, 1.335, -1.0), 0.19, Color(0.86, 0.55, 0.63))


func _build_wall_clock() -> void:
	var clock := Node3D.new()
	clock.name = "WallClock"
	clock.position = Vector3(-8.82, 3.69, -1.60)
	add_child(clock)
	var frame := MeshInstance3D.new()
	frame.name = "ClockWoodFrame"
	var frame_mesh := CylinderMesh.new()
	frame_mesh.top_radius = 0.47
	frame_mesh.bottom_radius = 0.47
	frame_mesh.height = 0.12
	frame_mesh.radial_segments = 48
	frame.mesh = frame_mesh
	frame.rotation.z = -PI * 0.5
	frame.material_override = _make_clock_material(Color(0.40, 0.25, 0.18))
	clock.add_child(frame)
	var dial := MeshInstance3D.new()
	dial.name = "ClockDial"
	var dial_mesh := CylinderMesh.new()
	dial_mesh.top_radius = 0.405
	dial_mesh.bottom_radius = 0.405
	dial_mesh.height = 0.07
	dial_mesh.radial_segments = 48
	dial.mesh = dial_mesh
	dial.position.x = 0.075
	dial.rotation.z = -PI * 0.5
	dial.material_override = _make_clock_material(Color(0.98, 0.90, 0.75))
	clock.add_child(dial)
	for mark_index in range(12):
		var mark := MeshInstance3D.new()
		mark.name = "ClockMark_%02d" % mark_index
		var mark_mesh := BoxMesh.new()
		mark_mesh.size = Vector3(0.018, 0.075 if mark_index % 3 == 0 else 0.045, 0.018)
		mark.mesh = mark_mesh
		var angle := TAU * float(mark_index) / 12.0
		mark.position = Vector3(0.12, cos(angle) * 0.335, sin(angle) * 0.335)
		mark.rotation.x = -angle
		mark.material_override = _make_clock_material(Color(0.42, 0.29, 0.22))
		clock.add_child(mark)
	wall_clock_hour_hand = _create_clock_hand(clock, "HourHandPivot", 0.205, 0.045, Color(0.31, 0.22, 0.19), 0.14)
	wall_clock_minute_hand = _create_clock_hand(clock, "MinuteHandPivot", 0.285, 0.026, Color(0.25, 0.20, 0.18), 0.16)
	wall_clock_second_hand = _create_clock_hand(clock, "SecondHandPivot", 0.335, 0.012, Color(0.77, 0.25, 0.22), 0.18)
	var center := MeshInstance3D.new()
	center.name = "ClockCenterCap"
	var cap_mesh := SphereMesh.new()
	cap_mesh.radius = 0.035
	cap_mesh.height = 0.07
	center.mesh = cap_mesh
	center.position = Vector3(0.205, 0.0, 0.0)
	center.material_override = _make_clock_material(Color(0.75, 0.48, 0.25))
	clock.add_child(center)


func _make_clock_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.68
	return material


func _create_clock_hand(parent: Node3D, hand_name: String, hand_length: float, hand_width: float, hand_color: Color, front_offset: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = hand_name
	pivot.position.x = front_offset
	parent.add_child(pivot)
	var visual := MeshInstance3D.new()
	visual.name = "HandVisual"
	var hand_mesh := BoxMesh.new()
	hand_mesh.size = Vector3(0.018, hand_length, hand_width)
	visual.mesh = hand_mesh
	visual.position.y = hand_length * 0.36
	visual.material_override = _make_clock_material(hand_color)
	pivot.add_child(visual)
	return pivot


func _update_wall_clock(delta: float) -> void:
	if wall_clock_second_hand == null or not is_instance_valid(wall_clock_second_hand):
		return
	wall_clock_elapsed += delta
	wall_clock_second_hand.rotation.x = -TAU * fposmod(wall_clock_elapsed, 60.0) / 60.0
	wall_clock_minute_hand.rotation.x = -TAU * fposmod(wall_clock_elapsed, 3600.0) / 3600.0
	wall_clock_hour_hand.rotation.x = -TAU * fposmod(wall_clock_elapsed, 43200.0) / 43200.0
	var elapsed_second := int(floor(wall_clock_elapsed))
	if elapsed_second != wall_clock_last_tick:
		wall_clock_last_tick = elapsed_second
		if not in_main_menu and player != null and is_instance_valid(player) and absf(player.global_position.z) < 8.0 and player.global_position.distance_to($WallClock.global_position) < 12.0:
			AudioManager.play_3d("clock_tick", $WallClock.global_position, "Effects", -20.0)


func _get_audio_location() -> String:
	if in_main_menu:
		return "menu"
	if player == null or not is_instance_valid(player):
		return "workshop"
	if player.global_position.z > 8.0:
		return "garden"
	if player.global_position.z < -7.0:
		return "hangar"
	return "workshop"


func _add_upgrade_visual_box(parent: Node3D, part_name: String, part_position: Vector3, part_size: Vector3, color: Color, transparency: float = 0.0) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = part_name
	var box_mesh := BoxMesh.new()
	box_mesh.size = part_size
	visual.mesh = box_mesh
	visual.position = part_position
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color.r, color.g, color.b, 1.0 - transparency)
	material.roughness = 0.82
	if transparency > 0.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	visual.material_override = material
	parent.add_child(visual)
	return visual


func _build_upgrade_visuals() -> void:
	var waiting := Node3D.new()
	waiting.name = "WaitingAreaUpgradeVisual"
	waiting.position = Vector3(-5.6, 0.0, 9.5)
	waiting.rotation.y = PI
	add_child(waiting)
	for side in [-1.0, 1.0]:
		for depth in [-1.0, 1.0]:
			_add_upgrade_visual_box(waiting, "WaitingPergolaPost", Vector3(side * 1.55, 1.28, depth * 0.82), Vector3(0.13, 2.56, 0.13), Color(0.38, 0.24, 0.17))
	_add_upgrade_visual_box(waiting, "WaitingPergolaRoof", Vector3(0.0, 2.63, 0.0), Vector3(3.55, 0.18, 2.05), Color(0.48, 0.30, 0.20))
	_add_upgrade_visual_box(waiting, "WaitingRoofFrontTrim", Vector3(0.0, 2.51, 0.91), Vector3(3.6, 0.13, 0.12), Color(0.76, 0.55, 0.36))
	var swing := Node3D.new()
	swing.name = "WaitingSwing"
	swing.rotation.y = 0.0
	waiting.add_child(swing)
	_add_upgrade_visual_box(swing, "WaitingSwingSeat", Vector3(0.0, 0.58, 0.28), Vector3(2.25, 0.18, 0.62), Color(0.48, 0.30, 0.20))
	for rope_x in [-0.82, 0.82]:
		var swing_rope := MeshInstance3D.new()
		swing_rope.name = "WaitingSwingRope"
		var rope_mesh := CylinderMesh.new()
		rope_mesh.top_radius = 0.022
		rope_mesh.bottom_radius = 0.022
		rope_mesh.height = 1.72
		swing_rope.mesh = rope_mesh
		swing_rope.position = Vector3(rope_x, 1.62, 0.18)
		var rope_material := StandardMaterial3D.new()
		rope_material.albedo_color = Color(0.29, 0.24, 0.20)
		swing_rope.material_override = rope_material
		swing.add_child(swing_rope)
	_add_upgrade_visual_box(swing, "WaitingSwingBack", Vector3(0.0, 0.94, 0.56), Vector3(2.25, 0.64, 0.16), Color(0.43, 0.27, 0.19))
	_add_upgrade_visual_box(swing, "WaitingSwingCushion", Vector3(0.0, 0.70, 0.24), Vector3(1.95, 0.10, 0.48), Color(0.86, 0.58, 0.64))
	for cushion_x in [-0.58, 0.58]:
		var cushion := MeshInstance3D.new()
		cushion.name = "WaitingPillow"
		var cushion_mesh := SphereMesh.new()
		cushion_mesh.radius = 0.23
		cushion_mesh.height = 0.17
		cushion.mesh = cushion_mesh
		cushion.scale = Vector3(1.0, 0.65, 0.85)
		cushion.position = Vector3(cushion_x, 0.83, 0.28)
		var cushion_material := StandardMaterial3D.new()
		cushion_material.albedo_color = Color(0.98, 0.78, 0.59)
		cushion.material_override = cushion_material
		swing.add_child(cushion)
	for planter_x in [-2.05, 2.05]:
		_add_upgrade_visual_box(waiting, "WaitingFlowerPlanter", Vector3(planter_x, 0.25, 0.0), Vector3(0.48, 0.42, 0.48), Color(0.55, 0.34, 0.23))
		for flower_index in range(3):
			var flower := MeshInstance3D.new()
			flower.name = "WaitingFlower"
			var flower_mesh := SphereMesh.new()
			flower_mesh.radius = 0.12
			flower.mesh = flower_mesh
			flower.position = Vector3(planter_x + float(flower_index - 1) * 0.14, 0.58, -0.04)
			var flower_material := StandardMaterial3D.new()
			flower_material.albedo_color = [Color(0.91, 0.49, 0.62), Color(0.98, 0.78, 0.37), Color(0.62, 0.75, 0.51)][flower_index]
			flower.material_override = flower_material
			waiting.add_child(flower)
	_add_upgrade_visual_box(waiting, "WaitingAreaSignPlaque", Vector3(0.0, 2.26, 0.84), Vector3(3.00, 0.60, 0.10), Color(0.38, 0.24, 0.17))
	var waiting_sign := Label3D.new()
	waiting_sign.name = "WaitingAreaSign"
	waiting_sign.text = "ЗОНА ОЖИДАНИЯ"
	waiting_sign.position = Vector3(0.0, 2.26, 0.95)
	waiting_sign.rotation.y = PI
	waiting_sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	waiting_sign.font_size = 22
	waiting_sign.outline_size = 4
	waiting_sign.modulate = Color(1.0, 0.88, 0.68)
	waiting_sign.outline_modulate = Color(0.25, 0.15, 0.10)
	waiting.add_child(waiting_sign)

	var showcase := Node3D.new()
	showcase.name = "ShowcaseUpgradeVisual"
	showcase.position = Vector3(5.0, 1.02, 5.75)
	add_child(showcase)
	var frame_color := Color(0.40, 0.25, 0.17)
	for side in [-1.0, 1.0]:
		for depth in [-1.0, 1.0]:
			_add_upgrade_visual_box(showcase, "ShowcaseCornerPost", Vector3(side * 1.58, 0.78, depth * 1.06), Vector3(0.11, 1.56, 0.11), frame_color)
		_add_upgrade_visual_box(showcase, "ShowcaseGlassSide", Vector3(side * 1.58, 0.78, 0.0), Vector3(0.035, 1.40, 2.02), Color(0.72, 0.88, 0.91), 0.78)
	_add_upgrade_visual_box(showcase, "ShowcaseGlassFront", Vector3(0.0, 0.78, 1.06), Vector3(3.10, 1.40, 0.035), Color(0.72, 0.88, 0.91), 0.80)
	_add_upgrade_visual_box(showcase, "ShowcaseGlassBack", Vector3(0.0, 0.78, -1.06), Vector3(3.10, 1.40, 0.035), Color(0.72, 0.88, 0.91), 0.80)
	_add_upgrade_visual_box(showcase, "ShowcaseTopRailFront", Vector3(0.0, 1.58, 1.06), Vector3(3.25, 0.12, 0.14), frame_color)
	_add_upgrade_visual_box(showcase, "ShowcaseTopRailBack", Vector3(0.0, 1.58, -1.06), Vector3(3.25, 0.12, 0.14), frame_color)
	_add_upgrade_visual_box(showcase, "ShowcaseTopRailLeft", Vector3(-1.58, 1.58, 0.0), Vector3(0.14, 0.12, 2.12), frame_color)
	_add_upgrade_visual_box(showcase, "ShowcaseTopRailRight", Vector3(1.58, 1.58, 0.0), Vector3(0.14, 0.12, 2.12), frame_color)
	_add_upgrade_visual_box(showcase, "ShowcaseBaseTrim", Vector3(0.0, 0.08, 0.0), Vector3(3.16, 0.12, 2.12), Color(0.68, 0.46, 0.29))
	var showcase_light := OmniLight3D.new()
	showcase_light.name = "ShowcaseWarmLight"
	showcase_light.position = Vector3(0.0, 1.40, 0.0)
	showcase_light.light_color = Color(1.0, 0.77, 0.48)
	showcase_light.light_energy = 0.65
	showcase_light.omni_range = 3.4
	showcase.add_child(showcase_light)

	var level_one := Node3D.new()
	level_one.name = "WorkshopLevel1Visual"
	add_child(level_one)
	_add_upgrade_visual_box(level_one, "WorkshopToolBoard", Vector3(3.55, 2.75, -6.72), Vector3(2.55, 1.55, 0.11), Color(0.43, 0.29, 0.21))
	_add_upgrade_visual_box(level_one, "WorkshopToolBoardInset", Vector3(3.55, 2.75, -6.64), Vector3(2.35, 1.34, 0.035), Color(0.78, 0.64, 0.47))
	for spool_index in range(5):
		var spool := MeshInstance3D.new()
		spool.name = "WorkshopToolSpool"
		var spool_mesh := CylinderMesh.new()
		spool_mesh.top_radius = 0.13
		spool_mesh.bottom_radius = 0.13
		spool_mesh.height = 0.24
		spool_mesh.radial_segments = 16
		spool.mesh = spool_mesh
		spool.position = Vector3(2.72 + float(spool_index) * 0.41, 2.67 + float(spool_index % 2) * 0.24, -6.52)
		spool.rotation.x = PI * 0.5
		var spool_color: Color = [Color(0.88, 0.39, 0.52), Color(0.94, 0.68, 0.35), Color(0.43, 0.67, 0.69), Color(0.65, 0.52, 0.76), Color(0.58, 0.72, 0.47)][spool_index]
		spool.material_override = YARN_APPEARANCE_SCRIPT.create_material(spool_color)
		level_one.add_child(spool)
	var tools_label := Label3D.new()
	tools_label.name = "WorkshopToolsLabel"
	tools_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	tools_label.text = "ИНСТРУМЕНТЫ"
	tools_label.position = Vector3(3.55, 3.62, -6.62)
	tools_label.font_size = 22
	tools_label.outline_size = 4
	tools_label.modulate = Color(1.0, 0.86, 0.64)
	level_one.add_child(tools_label)

	var level_two := Node3D.new()
	level_two.name = "WorkshopLevel2Visual"
	add_child(level_two)
	_add_upgrade_visual_box(level_two, "WorkshopStorageCabinet", Vector3(5.85, 0.90, -6.43), Vector3(1.55, 1.75, 0.72), Color(0.54, 0.34, 0.23))
	_add_upgrade_visual_box(level_two, "WorkshopStorageTop", Vector3(5.85, 1.82, -6.43), Vector3(1.68, 0.12, 0.74), Color(0.72, 0.49, 0.31))
	for bin_index in range(3):
		_add_upgrade_visual_box(level_two, "WorkshopYarnBin", Vector3(5.35 + float(bin_index) * 0.50, 1.25, -5.96), Vector3(0.42, 0.48, 0.38), [Color(0.88, 0.49, 0.56), Color(0.94, 0.73, 0.42), Color(0.48, 0.70, 0.67)][bin_index]
		)
	var level_two_stool := _create_physical_stool(level_two, "WorkshopStoolPhysicsBody", Vector3(2.45, 0.0, -1.10), "workshop_physical_stools", false, "WorkshopStool")
	level_two_stool.set_script(SEAT_INTERACT_SCRIPT)
	level_two_stool.call("configure", self, Vector3(2.45, 0.04, -1.10), Vector3(3.35, 0.04, -1.10), -PI * 0.5)

	var level_three := Node3D.new()
	level_three.name = "WorkshopLevel3Visual"
	add_child(level_three)
	_add_upgrade_visual_box(level_three, "WorkshopPremiumRug", Vector3(0.2, 0.025, -1.0), Vector3(5.8, 0.045, 2.9), Color(0.73, 0.48, 0.49))
	_add_upgrade_visual_box(level_three, "WorkshopRugInset", Vector3(0.2, 0.052, -1.0), Vector3(5.45, 0.018, 2.55), Color(0.90, 0.72, 0.61))

	var level_four := Node3D.new()
	level_four.name = "WorkshopLevel4Visual"
	add_child(level_four)
	_add_upgrade_visual_box(level_four, "WorkshopMasterPatternBoard", Vector3(-5.65, 2.62, -6.72), Vector3(2.95, 1.75, 0.12), Color(0.39, 0.25, 0.19))
	_add_upgrade_visual_box(level_four, "WorkshopMasterPatternInset", Vector3(-5.65, 2.62, -6.63), Vector3(2.72, 1.52, 0.035), Color(0.83, 0.72, 0.56))
	for swatch_index in range(4):
		var swatch := MeshInstance3D.new()
		swatch.name = "WorkshopMasterStitchSwatch"
		var swatch_mesh := BoxMesh.new()
		swatch_mesh.size = Vector3(0.44, 0.56, 0.045)
		swatch.mesh = swatch_mesh
		swatch.position = Vector3(-6.58 + float(swatch_index) * 0.62, 2.55, -6.57)
		var swatch_material := StandardMaterial3D.new()
		swatch_material.albedo_color = [Color(0.89, 0.43, 0.52), Color(0.95, 0.72, 0.39), Color(0.45, 0.69, 0.68), Color(0.66, 0.55, 0.79)][swatch_index]
		swatch_material.roughness = 1.0
		swatch.material_override = swatch_material
		level_four.add_child(swatch)
	var master_label := Label3D.new()
	master_label.name = "WorkshopMasterLabel"
	master_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	master_label.text = "МАСТЕРСКАЯ МАСТЕРА"
	master_label.position = Vector3(-5.65, 3.78, -6.62)
	master_label.font_size = 22
	master_label.outline_size = 4
	master_label.modulate = Color(1.0, 0.87, 0.64)
	master_label.outline_modulate = Color(0.22, 0.13, 0.10)
	level_four.add_child(master_label)


func _build_workbench_details() -> void:
	var basket := MeshInstance3D.new()
	basket.name = "WorkbenchYarnBasket"
	var basket_mesh := CylinderMesh.new()
	basket_mesh.top_radius = 0.24
	basket_mesh.bottom_radius = 0.18
	basket_mesh.height = 0.28
	basket_mesh.radial_segments = 24
	basket.mesh = basket_mesh
	basket.position = Vector3(1.58, 1.28, -1.36)
	var basket_material := StandardMaterial3D.new()
	basket_material.albedo_color = Color(0.56, 0.35, 0.24)
	basket_material.roughness = 1.0
	basket.material_override = basket_material
	add_child(basket)
	var basket_rim := MeshInstance3D.new()
	basket_rim.name = "WorkbenchBasketRim"
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 0.20
	rim_mesh.outer_radius = 0.245
	basket_rim.mesh = rim_mesh
	basket_rim.position = Vector3(1.58, 1.43, -1.36)
	basket_rim.material_override = basket_material
	add_child(basket_rim)
	for ball_index in range(3):
		var ball_color: Color = [Color(0.92, 0.43, 0.53), Color(0.95, 0.72, 0.39), Color(0.48, 0.69, 0.70)][ball_index]
		_add_yarn_decoration(Vector3(1.46 + float(ball_index) * 0.12, 1.48, -1.36 + float(ball_index % 2) * 0.06), 0.14, ball_color)
	# Loose metal tools were removed so nothing floats or intersects the knitting surface.


func _build_workbench_chair() -> void:
	var chair := StaticBody3D.new()
	chair.name = "KnittingChair"
	chair.position = Vector3(0.2, 0.0, 0.75)
	chair.set_script(SEAT_INTERACT_SCRIPT)
	chair.collision_layer = 1
	chair.collision_mask = 1
	add_child(chair)
	chair.call("configure", self, Vector3(0.2, 0.04, 0.75), Vector3(0.2, 0.04, 1.78), 0.0)
	_add_stool_part(chair, "KnittingChairSeat", Vector3(0.0, 0.72, 0.0), Vector3(0.98, 0.16, 0.92), Color(0.78, 0.55, 0.43))
	for leg_x in [-0.36, 0.36]:
		for leg_z in [-0.34, 0.34]:
			_add_stool_part(chair, "KnittingChairLeg", Vector3(leg_x, 0.35, leg_z), Vector3(0.12, 0.70, 0.12), Color(0.34, 0.22, 0.17))
	_add_stool_part(chair, "KnittingChairBack", Vector3(0.0, 1.18, 0.37), Vector3(0.98, 0.86, 0.14), Color(0.63, 0.41, 0.30))
	_add_stool_part(chair, "KnittingChairBackCushion", Vector3(0.0, 1.20, 0.28), Vector3(0.78, 0.58, 0.08), Color(0.88, 0.67, 0.67))
	_add_upgrade_visual_box(chair, "KnittingChairBackButton", Vector3(0.0, 1.23, 0.225), Vector3(0.12, 0.12, 0.045), Color(0.96, 0.80, 0.55))


func _build_workshop_collection() -> void:
	for shelf_y in [0.82, 1.62]:
		_add_wood_visual(self, "Toy collection shelf", Vector3(-8.42, shelf_y, -4.45), Vector3(0.56, 0.13, 2.85), Color(0.54, 0.34, 0.23), 1.0)
	for support_z in [-5.78, -4.45, -3.12]:
		_add_wood_visual(self, "Toy collection shelf bracket", Vector3(-8.56, 1.20, support_z), Vector3(0.28, 0.82, 0.12), Color(0.39, 0.25, 0.18), 1.0)
	var keepsake_colors: Array[Color] = [Color(0.86, 0.58, 0.68), Color(0.62, 0.66, 0.82), Color(0.92, 0.72, 0.43)]
	for keepsake_index in range(3):
		var keepsake_z := -5.35 + float(keepsake_index) * 0.90
		var plush_material := StandardMaterial3D.new()
		plush_material.albedo_color = keepsake_colors[keepsake_index]
		plush_material.roughness = 1.0
		var body := MeshInstance3D.new()
		body.name = "CollectionPlushBody"
		var body_mesh := SphereMesh.new()
		body_mesh.radius = 0.19
		body_mesh.height = 0.28
		body.mesh = body_mesh
		body.position = Vector3(-8.12, 1.05, keepsake_z)
		body.scale = Vector3(0.72, 1.0, 1.0)
		body.material_override = plush_material
		add_child(body)
		var head := MeshInstance3D.new()
		head.name = "CollectionPlushHead"
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.16
		head_mesh.height = 0.26
		head.mesh = head_mesh
		head.position = Vector3(-8.08, 1.32, keepsake_z)
		head.material_override = plush_material
		add_child(head)
		for side in [-1.0, 1.0]:
			var ear := MeshInstance3D.new()
			ear.name = "CollectionPlushEar"
			var ear_mesh := SphereMesh.new()
			ear_mesh.radius = 0.065
			ear_mesh.height = 0.12
			ear.mesh = ear_mesh
			ear.position = Vector3(-8.06, 1.46, keepsake_z + side * 0.10)
			ear.scale = Vector3(0.75, 1.0, 0.8)
			ear.material_override = plush_material
			add_child(ear)
			var eye := MeshInstance3D.new()
			eye.name = "CollectionPlushEye"
			var eye_mesh := SphereMesh.new()
			eye_mesh.radius = 0.018
			eye_mesh.height = 0.03
			eye.mesh = eye_mesh
			eye.position = Vector3(-7.91, 1.34, keepsake_z + side * 0.055)
			var eye_material := StandardMaterial3D.new()
			eye_material.albedo_color = Color(0.18, 0.14, 0.16)
			eye.material_override = eye_material
			add_child(eye)
	_add_wood_visual(self, "WorkshopAchievementBoard", Vector3(-8.69, 3.05, -4.45), Vector3(0.14, 1.45, 2.85), Color(0.36, 0.22, 0.16), 0.9)
	_add_wood_visual(self, "WorkshopAchievementBoardFace", Vector3(-8.60, 3.05, -4.45), Vector3(0.035, 1.30, 2.68), Color(0.78, 0.63, 0.46), 0.7)
	collection_board_label = Label3D.new()
	collection_board_label.name = "WorkshopAchievementStats"
	collection_board_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	collection_board_label.rotation.y = PI * 0.5
	collection_board_label.position = Vector3(-8.535, 3.20, -4.45)
	collection_board_label.font_size = 22
	collection_board_label.outline_size = 4
	collection_board_label.modulate = Color(0.28, 0.17, 0.13)
	collection_board_label.outline_modulate = Color(1.0, 0.88, 0.68)
	add_child(collection_board_label)
	_add_wood_visual(self, "WorkshopWallPictureFrame", Vector3(8.70, 3.20, 3.45), Vector3(0.16, 1.35, 1.75), Color(0.43, 0.27, 0.19), 1.0)
	_add_wood_visual(self, "WorkshopWallPictureCanvas", Vector3(8.60, 3.20, 3.45), Vector3(0.035, 1.18, 1.58), Color(0.91, 0.79, 0.67), 0.65)
	var picture_caption := Label3D.new()
	picture_caption.name = "WorkshopWallPictureCaption"
	picture_caption.text = "ВЯЖЕМ С ЛЮБОВЬЮ"
	picture_caption.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	picture_caption.rotation.y = -PI * 0.5
	picture_caption.position = Vector3(8.535, 3.18, 3.45)
	picture_caption.font_size = 20
	picture_caption.outline_size = 4
	picture_caption.modulate = Color(0.40, 0.24, 0.20)
	picture_caption.outline_modulate = Color(1.0, 0.91, 0.77)
	add_child(picture_caption)
	_update_collection_board()


func _update_collection_board() -> void:
	if collection_board_label == null:
		return
	var recipe_count := _get_unlocked_recipes(false).size()
	collection_board_label.text = "УСПЕХИ МАГАЗИНА\nИгрушки: %d\nКотики: %d\nСхемы: %d / 10\nРепутация: %d" % [crafted_toys.size(), customers_served, recipe_count, shop_reputation]


func _build_garden_detailing() -> void:
	for print_index in range(7):
		var paw := Node3D.new()
		paw.name = "GardenPawPrint"
		var sign := -1.0 if print_index % 2 == 0 else 1.0
		paw.position = Vector3(sign * 1.55, 0.055, 12.5 + float(print_index) * 3.65)
		paw.rotation.y = deg_to_rad(12.0 * sign)
		add_child(paw)
		var paw_material := StandardMaterial3D.new()
		paw_material.albedo_color = Color(0.78, 0.70, 0.59, 0.72)
		paw_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paw_material.roughness = 1.0
		var pad := MeshInstance3D.new()
		var pad_mesh := SphereMesh.new()
		pad_mesh.radius = 0.17
		pad_mesh.height = 0.10
		pad.mesh = pad_mesh
		pad.scale = Vector3(1.0, 0.28, 0.88)
		pad.position = Vector3(0.0, 0.0, 0.04)
		pad.material_override = paw_material
		paw.add_child(pad)
		for toe_index in range(3):
			var toe := MeshInstance3D.new()
			var toe_mesh := SphereMesh.new()
			toe_mesh.radius = 0.075
			toe_mesh.height = 0.08
			toe.mesh = toe_mesh
			toe.scale = Vector3(1.0, 0.30, 0.85)
			toe.position = Vector3(-0.13 + float(toe_index) * 0.13, 0.01, -0.13)
			toe.material_override = paw_material
			paw.add_child(toe)
	for pot_position in [Vector3(-9.4, 0.0, 11.2), Vector3(9.4, 0.0, 14.0), Vector3(-9.4, 0.0, 34.0), Vector3(9.4, 0.0, 36.0)]:
		var pot := MeshInstance3D.new()
		pot.name = "GardenFlowerPot"
		var pot_mesh := CylinderMesh.new()
		pot_mesh.top_radius = 0.24
		pot_mesh.bottom_radius = 0.18
		pot_mesh.height = 0.42
		pot.mesh = pot_mesh
		pot.position = pot_position + Vector3(0.0, 0.21, 0.0)
		var pot_material := StandardMaterial3D.new()
		pot_material.albedo_color = Color(0.67, 0.41, 0.31)
		pot_material.roughness = 1.0
		pot.material_override = pot_material
		add_child(pot)
		for flower_index in range(3):
			var flower := MeshInstance3D.new()
			flower.name = "GardenFlowerPotBloom"
			var flower_mesh := SphereMesh.new()
			flower_mesh.radius = 0.105
			flower_mesh.height = 0.12
			flower.mesh = flower_mesh
			flower.position = pot_position + Vector3(-0.10 + float(flower_index) * 0.10, 0.53, 0.0)
			var bloom_material := StandardMaterial3D.new()
			bloom_material.albedo_color = [Color(0.93, 0.56, 0.66), Color(0.98, 0.78, 0.40), Color(0.72, 0.65, 0.84)][flower_index]
			bloom_material.roughness = 1.0
			flower.material_override = bloom_material
			add_child(flower)


func _build_sky_clouds() -> void:
	sky_clouds.clear()
	for cloud_index in range(4):
		var cloud := Node3D.new()
		cloud.name = "GardenSkyCloud_%d" % cloud_index
		cloud.position = [Vector3(-13.0, 11.5, 16.0), Vector3(-5.0, 13.0, 27.0), Vector3(7.0, 12.0, 19.0), Vector3(14.0, 11.0, 34.0)][cloud_index]
		cloud.set_meta("drift_speed", 0.10 + float(cloud_index) * 0.025)
		add_child(cloud)
		var cloud_material := StandardMaterial3D.new()
		cloud_material.albedo_color = Color(1.0, 0.96, 0.90, 0.42)
		cloud_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cloud_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cloud_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		for puff_index in range(3):
			var puff := MeshInstance3D.new()
			puff.name = "CloudPuff"
			var puff_mesh := SphereMesh.new()
			puff_mesh.radius = 1.0
			puff_mesh.height = 1.0
			puff.mesh = puff_mesh
			puff.scale = [Vector3(1.8, 0.65, 0.45), Vector3(1.25, 0.85, 0.50), Vector3(1.45, 0.72, 0.48)][puff_index]
			puff.position = Vector3((float(puff_index) - 1.0) * 1.10, 0.0 if puff_index == 0 else 0.28, 0.0)
			puff.material_override = cloud_material
			cloud.add_child(puff)
		sky_clouds.append(cloud)


func _build_garden_showcase_window() -> void:
	# A clear, non-colliding pane lets garden cats look straight into the showcase.
	var glass := MeshInstance3D.new()
	glass.name = "GardenShowcaseWindow"
	var glass_mesh := BoxMesh.new()
	glass_mesh.size = Vector3(3.78, 2.18, 0.045)
	glass.mesh = glass_mesh
	glass.position = Vector3(5.0, 1.90, 7.0)
	var glass_material := StandardMaterial3D.new()
	glass_material.albedo_color = Color(0.66, 0.84, 0.88, 0.22)
	glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	glass_material.metallic = 0.12
	glass_material.roughness = 0.18
	glass.material_override = glass_material
	add_child(glass)
	var frame_color := Color(0.38, 0.23, 0.16)
	for face_z in [6.79, 7.21]:
		_add_upgrade_visual_box(self, "GardenShowcaseWindowFrame", Vector3(3.0, 1.90, face_z), Vector3(0.13, 2.32, 0.10), frame_color)
		_add_upgrade_visual_box(self, "GardenShowcaseWindowFrame", Vector3(7.0, 1.90, face_z), Vector3(0.13, 2.32, 0.10), frame_color)
		_add_upgrade_visual_box(self, "GardenShowcaseWindowFrame", Vector3(5.0, 3.045, face_z), Vector3(4.0, 0.13, 0.10), frame_color)
		_add_upgrade_visual_box(self, "GardenShowcaseWindowFrame", Vector3(5.0, 0.755, face_z), Vector3(4.0, 0.13, 0.10), frame_color)


func _build_toy_display_table() -> void:
	# To the left of the garden door when viewed from the knitting workbench.
	var table_center := Vector3(5.0, 1.0, 5.75)
	_add_box(self, "FinishedToyDisplayTable", table_center, Vector3(3.6, 0.20, 2.0), Color(0.70, 0.48, 0.32))
	for leg_x in [-1.55, 1.55]:
		for leg_z in [-0.76, 0.76]:
			_add_box(self, "Finished toy display leg", Vector3(table_center.x + leg_x, 0.48, table_center.z + leg_z), Vector3(0.16, 0.96, 0.16), Color(0.42, 0.27, 0.20))
	var sign := Label3D.new()
	sign.name = "FinishedToyDisplaySign"
	sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sign.text = "ГОТОВЫЕ ИЗДЕЛИЯ"
	sign.position = Vector3(table_center.x, 1.72, table_center.z - 1.08)
	sign.rotation.y = PI
	sign.font_size = 30
	sign.outline_size = 5
	sign.modulate = Color(1.0, 0.87, 0.66)
	sign.outline_modulate = Color(0.24, 0.15, 0.12)
	add_child(sign)


func _build_crochet_lamp() -> void:
	# A simple floor lamp beside the crochet workbench.
	var lamp := Node3D.new()
	lamp.name = "CrochetLamp"
	lamp.position = Vector3(-2.15, 0.0, -1.18)
	add_child(lamp)

	var pole_material := StandardMaterial3D.new()
	pole_material.albedo_color = Color(0.25, 0.39, 0.39)
	pole_material.metallic = 0.48
	pole_material.roughness = 0.34
	var brass_material := StandardMaterial3D.new()
	brass_material.albedo_color = Color(0.78, 0.56, 0.30)
	brass_material.metallic = 0.72
	brass_material.roughness = 0.28
	var shade_material := StandardMaterial3D.new()
	shade_material.albedo_color = Color(0.96, 0.82, 0.62)
	shade_material.roughness = 0.68
	var bulb_material := StandardMaterial3D.new()
	bulb_material.albedo_color = Color(1.0, 0.97, 0.84)
	bulb_material.emission_enabled = true
	bulb_material.emission = Color(1.0, 0.79, 0.45)
	bulb_material.emission_energy_multiplier = 2.0

	# Wide, stable base resting directly on the workshop floor.
	var base := MeshInstance3D.new()
	base.name = "LampBase"
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 0.19
	base_mesh.bottom_radius = 0.235
	base_mesh.height = 0.08
	base_mesh.radial_segments = 40
	base.mesh = base_mesh
	base.position = Vector3(0.0, 0.045, 0.0)
	base.material_override = pole_material
	lamp.add_child(base)

	var base_trim := MeshInstance3D.new()
	base_trim.name = "LampBaseTrim"
	var trim_mesh := TorusMesh.new()
	trim_mesh.inner_radius = 0.207
	trim_mesh.outer_radius = 0.235
	trim_mesh.ring_segments = 32
	trim_mesh.rings = 10
	base_trim.mesh = trim_mesh
	base_trim.position = Vector3(0.0, 0.035, 0.0)
	base_trim.material_override = brass_material
	lamp.add_child(base_trim)

	# One straight metal pole keeps the silhouette clean and unmistakably floor-standing.
	var stem := MeshInstance3D.new()
	stem.name = "LampStem"
	var stem_mesh := CylinderMesh.new()
	stem_mesh.top_radius = 0.034
	stem_mesh.bottom_radius = 0.045
	stem_mesh.height = 1.72
	stem_mesh.radial_segments = 24
	stem.mesh = stem_mesh
	stem.position = Vector3(0.0, 0.92, 0.0)
	stem.material_override = pole_material
	lamp.add_child(stem)

	var stem_collar := MeshInstance3D.new()
	stem_collar.name = "LampStemCollar"
	var collar_mesh := CylinderMesh.new()
	collar_mesh.top_radius = 0.065
	collar_mesh.bottom_radius = 0.065
	collar_mesh.height = 0.07
	collar_mesh.radial_segments = 24
	stem_collar.mesh = collar_mesh
	stem_collar.position = Vector3(0.0, 1.78, 0.0)
	stem_collar.material_override = brass_material
	lamp.add_child(stem_collar)

	# Small flared shade and warm bulb at the top of the stand.
	var shade := MeshInstance3D.new()
	shade.name = "LampShade"
	var shade_mesh := CylinderMesh.new()
	shade_mesh.top_radius = 0.105
	shade_mesh.bottom_radius = 0.235
	shade_mesh.height = 0.34
	shade_mesh.radial_segments = 40
	shade.mesh = shade_mesh
	shade.position = Vector3(0.0, 1.96, 0.0)
	shade.material_override = shade_material
	lamp.add_child(shade)

	var shade_cap := MeshInstance3D.new()
	shade_cap.name = "LampShadeCap"
	var cap_mesh := SphereMesh.new()
	cap_mesh.radius = 0.065
	cap_mesh.height = 0.10
	shade_cap.mesh = cap_mesh
	shade_cap.position = Vector3(0.0, 2.14, 0.0)
	shade_cap.material_override = brass_material
	lamp.add_child(shade_cap)

	var bulb := MeshInstance3D.new()
	bulb.name = "LampBulb"
	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.058
	bulb_mesh.height = 0.082
	bulb.mesh = bulb_mesh
	bulb.position = Vector3(0.0, 1.78, 0.0)
	bulb.material_override = bulb_material
	lamp.add_child(bulb)

	var light := SpotLight3D.new()
	light.name = "WorkLight"
	light.position = Vector3(0.0, 1.76, 0.0)
	light.rotation.x = deg_to_rad(-90.0)
	light.light_color = Color(1.0, 0.82, 0.56)
	light.light_energy = 2.4
	light.spot_range = 4.5
	light.spot_angle = 54.0
	light.spot_attenuation = 1.08
	light.shadow_enabled = true
	lamp.add_child(light)

	lamp.visible = false


func _build_workshop_ceiling_lamp() -> void:
	var fixture := Node3D.new()
	fixture.name = "WorkshopCeilingLamp"
	fixture.position = Vector3(0.2, 4.43, -1.0)
	add_child(fixture)
	var base := MeshInstance3D.new()
	base.name = "CeilingLampMount"
	var mount_mesh := CylinderMesh.new()
	mount_mesh.top_radius = 0.19
	mount_mesh.bottom_radius = 0.19
	mount_mesh.height = 0.055
	base.mesh = mount_mesh
	base.position.y = 0.015
	var trim_material := StandardMaterial3D.new()
	trim_material.albedo_color = Color(0.34, 0.29, 0.25)
	trim_material.metallic = 0.35
	base.material_override = trim_material
	fixture.add_child(base)
	var shade := MeshInstance3D.new()
	shade.name = "CeilingLampShade"
	var shade_mesh := CylinderMesh.new()
	shade_mesh.top_radius = 0.15
	shade_mesh.bottom_radius = 0.34
	shade_mesh.height = 0.16
	shade.mesh = shade_mesh
	shade.position.y = -0.10
	var shade_material := StandardMaterial3D.new()
	shade_material.albedo_color = Color(0.82, 0.67, 0.48)
	shade_material.roughness = 0.55
	shade.material_override = shade_material
	fixture.add_child(shade)
	var diffuser := MeshInstance3D.new()
	diffuser.name = "CeilingLampDiffuser"
	var diffuser_mesh := CylinderMesh.new()
	diffuser_mesh.top_radius = 0.27
	diffuser_mesh.bottom_radius = 0.27
	diffuser_mesh.height = 0.025
	diffuser.mesh = diffuser_mesh
	diffuser.position.y = -0.19
	var diffuser_material := StandardMaterial3D.new()
	diffuser_material.albedo_color = Color(1.0, 0.88, 0.66)
	diffuser_material.emission_enabled = true
	diffuser_material.emission = Color(1.0, 0.72, 0.42)
	diffuser_material.emission_energy_multiplier = 0.55
	diffuser.material_override = diffuser_material
	fixture.add_child(diffuser)
	var glow := OmniLight3D.new()
	glow.name = "WorkshopCeilingGlow"
	glow.position.y = -0.28
	glow.light_color = Color(1.0, 0.78, 0.55)
	glow.light_energy = 0.85
	glow.omni_range = 5.8
	fixture.add_child(glow)


func _build_crochet_hook() -> void:
	# Reusable display model: a simple stick with a round bead at the end.
	var hook := Node3D.new()
	hook.name = "CrochetHook"
	hook.position = Vector3(-0.78, 1.18, -0.62)
	add_child(hook)
	var shaft := MeshInstance3D.new()
	shaft.name = "HookShaft"
	var shaft_mesh := CapsuleMesh.new()
	shaft_mesh.radius = 0.026
	shaft_mesh.height = 0.52
	shaft.mesh = shaft_mesh
	shaft.position = Vector3(0.12, 0.20, 0.0)
	shaft.rotation.z = deg_to_rad(66.0)
	hook.add_child(shaft)
	var tip := MeshInstance3D.new()
	tip.name = "HookHead"
	var tip_mesh := SphereMesh.new()
	tip_mesh.radius = 0.055
	tip_mesh.height = 0.11
	tip.mesh = tip_mesh
	tip.position = Vector3(0.31, 0.39, 0.0)
	hook.add_child(tip)
	_update_crochet_hook_visual()

func _update_crochet_hook_visual() -> void:
	var hook := get_node_or_null("CrochetHook")
	var material := StandardMaterial3D.new()
	match hook_upgrade_level:
		1:
			material.albedo_color = Color(0.66, 0.72, 0.80)
			material.metallic = 0.86
			material.roughness = 0.24
		2:
			material.albedo_color = Color(1.0, 0.72, 0.18)
			material.metallic = 0.94
			material.roughness = 0.18
		3:
			material.albedo_color = Color(0.32, 0.84, 0.97)
			material.metallic = 0.72
			material.roughness = 0.16
			material.emission_enabled = true
			material.emission = Color(0.12, 0.52, 0.78)
			material.emission_energy_multiplier = 0.28
		4:
			material.albedo_color = Color(0.72, 0.46, 1.0)
			material.metallic = 0.82
			material.roughness = 0.12
			material.emission_enabled = true
			material.emission = Color(0.40, 0.14, 0.88)
			material.emission_energy_multiplier = 0.72
		_:
			material.albedo_color = Color(0.66, 0.39, 0.23)
			material.metallic = 0.0
			material.roughness = 0.72
	if hook != null:
		for part_name in ["HookShaft", "HookHead"]:
			var part := hook.get_node_or_null(part_name) as MeshInstance3D
			if part != null:
				part.material_override = material
	if player != null and player.has_method("set_crochet_hook_upgrade"):
		player.call("set_crochet_hook_upgrade", hook_upgrade_level)

func _add_warehouse_door() -> void:
	var door := StaticBody3D.new()
	door.name = "WarehouseDoor"
	door.position = Vector3(-1.7, 0.0, -7.35)
	door.process_mode = Node.PROCESS_MODE_PAUSABLE
	door.set_script(WAREHOUSE_DOOR_SCRIPT)
	door.add_to_group("interactable")
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	collision.position = Vector3(1.7, 1.62, 0.0)
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.4, 3.2, 0.22)
	collision.shape = shape
	door.add_child(collision)
	var panel := MeshInstance3D.new()
	panel.name = "DoorPanel"
	panel.position = Vector3(1.7, 1.62, 0.0)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(3.4, 3.2, 0.22)
	panel.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.43, 0.26, 0.22)
	material.roughness = 0.9
	panel.material_override = material
	door.add_child(panel)
	var handle := MeshInstance3D.new()
	handle.position = Vector3(2.92, 1.6, 0.16)
	var handle_mesh := SphereMesh.new()
	handle_mesh.radius = 0.09
	handle_mesh.height = 0.18
	handle.mesh = handle_mesh
	var handle_material := StandardMaterial3D.new()
	handle_material.albedo_color = Color(0.9, 0.72, 0.35)
	handle.material_override = handle_material
	door.add_child(handle)
	add_child(door)
	door.connect("door_state_changed", _on_door_state_changed)

func _build_warehouse() -> void:
	# Large connected room beyond the workshop doorway.
	_add_textured_room_box(self, "Warehouse floor", Vector3(0, -0.2, -18.75), Vector3(21, 0.4, 23.5), Color(0.48, 0.43, 0.40), ROOM_SURFACE_CONCRETE, 0.72)
	var warehouse_left_wall := _add_textured_room_box(self, "Warehouse left wall", Vector3(-10.5, 3.7, -18.5), Vector3(0.35, 7.4, 24), Color(0.66, 0.65, 0.61), ROOM_SURFACE_CONCRETE, 0.55)
	_set_body_visual_layers(warehouse_left_wall, 4)
	_add_textured_room_box(self, "Warehouse right wall", Vector3(10.5, 3.7, -18.5), Vector3(0.35, 7.4, 24), Color(0.66, 0.65, 0.61), ROOM_SURFACE_CONCRETE, 0.55)
	_add_textured_room_box(self, "Warehouse rear wall", Vector3(0, 3.7, -30.5), Vector3(21, 7.4, 0.35), Color(0.66, 0.65, 0.61), ROOM_SURFACE_CONCRETE, 0.55)
	# Close the hangar entrance wall around the existing doorway. The center stays open for the hinged door.
	_add_textured_room_box(self, "Warehouse front wall left", Vector3(-6.225, 3.7, -7.35), Vector3(8.55, 7.4, 0.35), Color(0.66, 0.65, 0.61), ROOM_SURFACE_CONCRETE, 0.55)
	_add_textured_room_box(self, "Warehouse front wall right", Vector3(6.225, 3.7, -7.35), Vector3(8.55, 7.4, 0.35), Color(0.66, 0.65, 0.61), ROOM_SURFACE_CONCRETE, 0.55)
	_add_textured_room_box(self, "Warehouse front lintel", Vector3(0, 6.98, -7.35), Vector3(3.9, 0.70, 0.35), Color(0.66, 0.65, 0.61), ROOM_SURFACE_CONCRETE, 0.55)
	# Solid wall strip connects the door lintel to the upper window sill.
	_add_textured_room_box(self, "WarehouseDoorWallInfill", Vector3(0, 4.125, -7.35), Vector3(3.9, 0.85, 0.35), Color(0.66, 0.65, 0.61), ROOM_SURFACE_CONCRETE, 0.55)
	# Upper wall infill with a window above the hangar door.
	_add_textured_room_box(self, "Warehouse upper window side left", Vector3(-1.60, 5.59, -7.35), Vector3(0.70, 2.12, 0.35), Color(0.66, 0.65, 0.61), ROOM_SURFACE_CONCRETE, 0.55)
	_add_textured_room_box(self, "Warehouse upper window side right", Vector3(1.60, 5.59, -7.35), Vector3(0.70, 2.12, 0.35), Color(0.66, 0.65, 0.61), ROOM_SURFACE_CONCRETE, 0.55)
	_add_textured_room_box(self, "Warehouse upper window sill", Vector3(0, 4.68, -7.35), Vector3(2.5, 0.26, 0.35), Color(0.57, 0.55, 0.51), ROOM_SURFACE_CONCRETE, 0.55)
	_add_textured_room_box(self, "Warehouse upper window header", Vector3(0, 6.42, -7.35), Vector3(2.5, 0.46, 0.35), Color(0.57, 0.55, 0.51), ROOM_SURFACE_CONCRETE, 0.55)
	var upper_window := _add_box(self, "WarehouseDoorUpperWindow", Vector3(0, 5.55, -7.35), Vector3(2.5, 1.48, 0.10), Color(0.55, 0.78, 0.85))
	var upper_glass := upper_window.get_child(1) as MeshInstance3D
	var upper_glass_material := StandardMaterial3D.new()
	upper_glass_material.albedo_color = Color(0.55, 0.80, 0.88, 0.48)
	upper_glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	upper_glass_material.metallic = 0.18
	upper_glass_material.roughness = 0.16
	upper_glass.material_override = upper_glass_material
	var window_frame_color := Color(0.31, 0.22, 0.19)
	var window_frame_z := -7.62
	_add_box(self, "Warehouse window frame left", Vector3(-1.36, 5.55, window_frame_z), Vector3(0.16, 1.72, 0.16), window_frame_color)
	_add_box(self, "Warehouse window frame right", Vector3(1.36, 5.55, window_frame_z), Vector3(0.16, 1.72, 0.16), window_frame_color)
	_add_box(self, "Warehouse window frame top", Vector3(0.0, 6.40, window_frame_z), Vector3(2.88, 0.16, 0.16), window_frame_color)
	_add_box(self, "Warehouse window frame bottom", Vector3(0.0, 4.70, window_frame_z), Vector3(2.88, 0.16, 0.16), window_frame_color)
	_add_box(self, "Warehouse window mullion vertical", Vector3(0.0, 5.55, window_frame_z - 0.015), Vector3(0.075, 1.52, 0.19), Color(0.40, 0.29, 0.23))
	_add_box(self, "Warehouse window mullion horizontal", Vector3(0.0, 5.55, window_frame_z - 0.015), Vector3(2.58, 0.075, 0.19), Color(0.40, 0.29, 0.23))
	_add_textured_room_box(self, "Warehouse roof", Vector3(0, 7.5, -18.5), Vector3(21, 0.3, 24), Color(0.55, 0.56, 0.55), ROOM_SURFACE_CONCRETE, 0.48)

	# Roof beams give the hangar a recognizable industrial silhouette.
	for beam_z in [-10.0, -16.0, -22.0, -28.0]:
		_add_box(self, "Roof support beam", Vector3(0, 7.05, beam_z), Vector3(20.5, 0.22, 0.3), Color(0.39, 0.40, 0.40))
		_add_box(self, "Left roof support", Vector3(-9.7, 6.75, beam_z), Vector3(0.22, 0.7, 0.22), Color(0.39, 0.40, 0.40))
		_add_box(self, "Right roof support", Vector3(9.7, 6.75, beam_z), Vector3(0.22, 0.7, 0.22), Color(0.39, 0.40, 0.40))

	for light_z in [-11.0, -18.0, -25.0]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, 6.65, light_z)
		lamp.light_color = Color(1.0, 0.86, 0.68)
		lamp.light_energy = 2.0
		lamp.omni_range = 13.0
		add_child(lamp)
		_add_box(self, "Ceiling lamp housing", Vector3(0, 7.12, light_z), Vector3(1.2, 0.12, 0.55), Color(0.87, 0.82, 0.68))

	# Brand plaque on the rear hangar wall, facing the yarn storage area.
	_add_box(self, "Warehouse shop signboard", Vector3(0, 5.25, -29.94), Vector3(8.6, 1.65, 0.18), Color(0.34, 0.20, 0.15))
	var warehouse_sign := Label3D.new()
	warehouse_sign.name = "WarehouseShopSign"
	warehouse_sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	warehouse_sign.text = "МУР-МОТОК"
	warehouse_sign.position = Vector3(0, 5.34, -29.82)
	warehouse_sign.rotation_degrees.y = 0.0
	warehouse_sign.font_size = 72
	warehouse_sign.outline_size = 11
	warehouse_sign.modulate = Color(1.0, 0.86, 0.63)
	warehouse_sign.outline_modulate = Color(0.22, 0.13, 0.10)
	add_child(warehouse_sign)
	var warehouse_subtitle := Label3D.new()
	warehouse_subtitle.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	warehouse_subtitle.text = "МАСТЕРСКАЯ ПРЯЖИ"
	warehouse_subtitle.position = Vector3(0, 4.80, -29.82)
	warehouse_subtitle.rotation_degrees.y = 0.0
	warehouse_subtitle.font_size = 26
	warehouse_subtitle.outline_size = 6
	warehouse_subtitle.modulate = Color(1.0, 0.91, 0.77)
	warehouse_subtitle.outline_modulate = Color(0.22, 0.13, 0.10)
	add_child(warehouse_subtitle)

	# Old storage racks at the far sides leave the center clear for the yarn mountain.
	for side in [-1.0, 1.0]:
		var rack_x: float = side * 8.9
		for shelf_y in [1.2, 2.5, 3.8]:
			_add_box(self, "Warehouse storage shelf", Vector3(rack_x, shelf_y, -20.0), Vector3(1.6, 0.16, 7.0), Color(0.42, 0.34, 0.29))
		for rack_z in [-23.2, -20.0, -16.8]:
			_add_box(self, "Warehouse rack upright", Vector3(rack_x, 2.45, rack_z), Vector3(0.16, 4.9, 0.16), Color(0.34, 0.29, 0.26))
		var supply_crate := _add_box(self, "Warehouse supply crate", Vector3(side * 8.45, 0.48, -27.2), Vector3(1.15, 0.92, 1.05), Color(0.48, 0.31, 0.21))
		supply_crate.add_to_group("warehouse_crates")
		var crate_mesh := supply_crate.get_child(1) as MeshInstance3D
		var crate_material := ShaderMaterial.new()
		crate_material.shader = ROOM_SURFACE_SHADER
		crate_material.set_shader_parameter("base_color", Color(0.48, 0.31, 0.21))
		crate_material.set_shader_parameter("surface_style", ROOM_SURFACE_WOOD)
		crate_material.set_shader_parameter("detail_scale", 1.1)
		crate_material.set_shader_parameter("detail_strength", 0.30)
		crate_mesh.material_override = crate_material
		var crate_lid := _add_box(self, "Warehouse crate lid", Vector3(side * 8.45, 0.96, -27.2), Vector3(1.20, 0.09, 1.10), Color(0.66, 0.45, 0.29))
		crate_lid.add_to_group("warehouse_crates")
		var lid_mesh := crate_lid.get_child(1) as MeshInstance3D
		var lid_material := ShaderMaterial.new()
		lid_material.shader = ROOM_SURFACE_SHADER
		lid_material.set_shader_parameter("base_color", Color(0.66, 0.45, 0.29))
		lid_material.set_shader_parameter("surface_style", ROOM_SURFACE_WOOD)
		lid_material.set_shader_parameter("detail_scale", 0.9)
		lid_material.set_shader_parameter("detail_strength", 0.30)
		lid_mesh.material_override = lid_material
		for spool_index in range(6):
			var shelf_color: Color = [Color(0.91, 0.43, 0.53), Color(0.95, 0.71, 0.38), Color(0.45, 0.69, 0.70), Color(0.68, 0.56, 0.79), Color(0.88, 0.79, 0.65), Color(0.55, 0.72, 0.48)][spool_index]
			var shelf_y: float = [1.52, 2.82][int(spool_index / 3)]
			var shelf_z := -22.15 + float(spool_index % 3) * 2.05
			_add_yarn_decoration(Vector3(side * 8.55, shelf_y, shelf_z), 0.20, shelf_color)
	_build_story_note("warehouse_log", Vector3(-8.45, 1.38, -26.56), 0.0)
	_build_golden_hideout()


func _build_golden_hideout() -> void:
	# Split the concrete floor into four sections so the hatch is a real opening,
	# not a transparent decal laid over an intact floor mesh.
	var warehouse_floor := get_node_or_null("Warehouse floor") as StaticBody3D
	if warehouse_floor != null:
		for child in warehouse_floor.get_children():
			if child is CollisionShape3D:
				(child as CollisionShape3D).disabled = true
			elif child is MeshInstance3D:
				(child as MeshInstance3D).visible = false
		var floor_panels := [
			{"name": "Warehouse floor left hatch panel", "position": Vector3(-5.8, -0.2, -18.75), "size": Vector3(9.4, 0.4, 23.5)},
			{"name": "Warehouse floor right hatch panel", "position": Vector3(5.8, -0.2, -18.75), "size": Vector3(9.4, 0.4, 23.5)},
			{"name": "Warehouse floor front hatch panel", "position": Vector3(0.0, -0.2, -13.15), "size": Vector3(2.2, 0.4, 12.3)},
			{"name": "Warehouse floor rear hatch panel", "position": Vector3(0.0, -0.2, -25.8), "size": Vector3(2.2, 0.4, 9.4)}
		]
		for panel_data in floor_panels:
			_add_textured_room_box(
				self,
				str(panel_data.name),
				panel_data.position,
				panel_data.size,
				Color(0.48, 0.43, 0.40),
				ROOM_SURFACE_CONCRETE,
				0.72
			)

	golden_hatch = StaticBody3D.new()
	golden_hatch.name = "GoldenHatch"
	golden_hatch.position = Vector3(0.0, 0.03, -20.2)
	golden_hatch.set_script(GOLDEN_HATCH_SCRIPT)
	add_child(golden_hatch)
	golden_hatch.call("configure", self)
	var hatch_hint := Label3D.new()
	hatch_hint.name = "GoldenHatchHint"
	hatch_hint.text = "✦  СТАРЫЙ ТАЙНИК  ✦"
	hatch_hint.position = Vector3(0.0, 1.18, 0.0)
	hatch_hint.font_size = 26
	hatch_hint.outline_size = 6
	hatch_hint.modulate = Color(1.0, 0.86, 0.52)
	hatch_hint.outline_modulate = Color(0.20, 0.13, 0.09)
	golden_hatch.add_child(hatch_hint)

	golden_vault_root = Node3D.new()
	golden_vault_root.name = "GoldenHideout"
	golden_vault_root.position = Vector3(0.0, 0.03, -20.2)
	add_child(golden_vault_root)

	_add_box(golden_vault_root, "GoldenHideoutFloor", Vector3(0.0, -4.10, 0.0), Vector3(7.4, 0.3, 7.4), Color(0.25, 0.22, 0.21))
	_add_box(golden_vault_root, "GoldenHideoutLeftWall", Vector3(-3.7, -2.0, 0.0), Vector3(0.25, 4.2, 7.4), Color(0.37, 0.32, 0.29))
	_add_box(golden_vault_root, "GoldenHideoutRightWall", Vector3(3.7, -2.0, 0.0), Vector3(0.25, 4.2, 7.4), Color(0.37, 0.32, 0.29))
	_add_box(golden_vault_root, "GoldenHideoutBackWall", Vector3(0.0, -2.0, -3.7), Vector3(7.4, 4.2, 0.25), Color(0.37, 0.32, 0.29))
	_add_box(golden_vault_root, "GoldenHideoutFrontLeftWall", Vector3(-2.55, -2.0, 3.7), Vector3(2.3, 4.2, 0.25), Color(0.37, 0.32, 0.29))
	_add_box(golden_vault_root, "GoldenHideoutFrontRightWall", Vector3(2.55, -2.0, 3.7), Vector3(2.3, 4.2, 0.25), Color(0.37, 0.32, 0.29))

	# The short shaft guides the player through the floor opening and opens into the room.
	_add_box(golden_vault_root, "GoldenHideoutShaftLeft", Vector3(-1.18, -1.75, -0.58), Vector3(0.16, 3.5, 2.25), Color(0.31, 0.27, 0.25))
	_add_box(golden_vault_root, "GoldenHideoutShaftRight", Vector3(1.18, -1.75, -0.58), Vector3(0.16, 3.5, 2.25), Color(0.31, 0.27, 0.25))
	for rung_index in range(8):
		var rung := MeshInstance3D.new()
		rung.name = "GoldenHideoutLadderRung_%02d" % rung_index
		var rung_mesh := BoxMesh.new()
		rung_mesh.size = Vector3(1.88, 0.075, 0.10)
		rung.mesh = rung_mesh
		rung.position = Vector3(0.0, -0.18 - float(rung_index) * 0.42, -1.52)
		var rung_material := StandardMaterial3D.new()
		rung_material.albedo_color = Color(0.49, 0.34, 0.22)
		rung.material_override = rung_material
		golden_vault_root.add_child(rung)

	var vault_light := OmniLight3D.new()
	vault_light.name = "GoldenHideoutWarmLight"
	vault_light.position = Vector3(0.0, -2.65, -0.9)
	vault_light.light_color = Color(1.0, 0.70, 0.28)
	vault_light.light_energy = 1.7
	vault_light.omni_range = 9.0
	vault_light.light_cull_mask = 7
	golden_vault_root.add_child(vault_light)
	golden_vault_root.visible = false
	for yarn_index in range(GOLDEN_YARN_REQUIRED_COUNT):
		_create_golden_yarn_item(yarn_index)
	golden_hatch.call("set_story_unlocked", false)


func _create_golden_yarn_item(yarn_index: int) -> void:
	if golden_vault_root == null or not is_instance_valid(golden_vault_root):
		return
	if yarn_index < 0 or yarn_index >= GOLDEN_YARN_REQUIRED_COUNT:
		return
	if golden_yarn_collected_ids.has(yarn_index) or golden_yarn_used:
		return
	for existing_item in golden_yarn_items:
		if existing_item != null and is_instance_valid(existing_item) and int(existing_item.get_meta("golden_yarn_index", -1)) == yarn_index:
			return
	var positions: Array[Vector3] = [
		Vector3(-1.55, -3.95, -1.10),
		Vector3(-0.78, -3.95, -0.55),
		Vector3(0.0, -3.95, -1.15),
		Vector3(0.78, -3.95, -0.55),
		Vector3(1.55, -3.95, -1.10)
	]
	var item := StaticBody3D.new()
	item.name = "GoldenYarnStoryItem_%d" % (yarn_index + 1)
	item.set_script(GOLDEN_YARN_SCRIPT)
	item.position = positions[yarn_index]
	item.set_meta("golden_yarn_index", yarn_index)
	item.call("configure", self, yarn_index)
	item.collision_layer = 0
	golden_vault_root.add_child(item)
	golden_yarn_items.append(item)


func _refresh_golden_hideout() -> void:
	if golden_hatch == null or not is_instance_valid(golden_hatch):
		return
	var unlocked := story_step >= 4
	if unlocked and not golden_hatch_area_cleared:
		var found_pile := false
		for pile in get_tree().get_nodes_in_group("yarn_pile"):
			if pile.has_method("reveal_secret_hatch_patch"):
				pile.call("reveal_secret_hatch_patch", Vector3(0.0, 0.03, -20.2), 1.46, 8.0)
				found_pile = true
		golden_hatch_area_cleared = found_pile or golden_hatch_area_cleared
	golden_hatch.call("set_story_unlocked", unlocked)
	golden_hatch.call("set_open", golden_hatch_open and unlocked, false)
	if golden_vault_root != null and is_instance_valid(golden_vault_root):
		golden_vault_root.visible = golden_hatch_open and unlocked
	if not golden_yarn_used:
		for yarn_index in range(GOLDEN_YARN_REQUIRED_COUNT):
			_create_golden_yarn_item(yarn_index)
	for item in golden_yarn_items:
		if item == null or not is_instance_valid(item):
			continue
		var yarn_index := int(item.get_meta("golden_yarn_index", -1))
		var already_collected := golden_yarn_collected_ids.has(yarn_index)
		if already_collected:
			item.visible = false
			item.collision_layer = 0
			item.queue_free()
			continue
		var item_visible := golden_hatch_open and unlocked and not golden_yarn_used
		item.visible = item_visible
		item.collision_layer = 2 if item_visible else 0


func get_network_golden_hatch_position() -> Vector3:
	return golden_hatch.global_position if golden_hatch != null and is_instance_valid(golden_hatch) else Vector3.INF


func get_network_golden_yarn_position(yarn_index: int) -> Vector3:
	for item in golden_yarn_items:
		if item != null and is_instance_valid(item) and int(item.get_meta("golden_yarn_index", -1)) == yarn_index:
			return item.global_position + Vector3(0.0, 0.30, 0.0)
	return Vector3.INF


func _get_local_golden_story_state() -> Dictionary:
	return {
		"hatch_open": golden_hatch_open,
		"hatch_area_cleared": golden_hatch_area_cleared,
		"collected_ids": golden_yarn_collected_ids.duplicate(),
		"yarn_used": golden_yarn_used,
		"sweater_knitted": golden_sweater_knitted,
		"stitch_count": craft_loop_count if str(selected_craft_recipe.get("id", "")) == "golden_sweater" else shared_golden_stitch_count,
		"accurate_stitch_count": craft_accuracy_score if str(selected_craft_recipe.get("id", "")) == "golden_sweater" else shared_golden_accuracy_count,
		"completion_time_seconds": completion_time_seconds,
		"game_completed": game_completed
	}


func _restore_local_golden_story_state(state: Dictionary) -> void:
	golden_hatch_open = bool(state.get("hatch_open", false))
	golden_hatch_area_cleared = bool(state.get("hatch_area_cleared", golden_hatch_area_cleared))
	completion_time_seconds = maxf(0.0, float(state.get("completion_time_seconds", completion_time_seconds)))
	game_completed = bool(state.get("game_completed", game_completed))
	golden_yarn_collected_ids.clear()
	var raw_ids: Variant = state.get("collected_ids", [])
	if raw_ids is Array:
		for raw_id in raw_ids:
			var yarn_id := int(raw_id)
			if yarn_id >= 0 and yarn_id < GOLDEN_YARN_REQUIRED_COUNT and not golden_yarn_collected_ids.has(yarn_id):
				golden_yarn_collected_ids.append(yarn_id)
	golden_yarn_collected_ids.sort()
	golden_yarn_used = bool(state.get("yarn_used", false))
	golden_sweater_knitted = bool(state.get("sweater_knitted", false))
	if golden_yarn_used:
		golden_yarn_collected_ids.clear()
	golden_yarn_count = golden_yarn_collected_ids.size()
	golden_yarn_found = golden_yarn_count >= GOLDEN_YARN_REQUIRED_COUNT and not golden_yarn_used
	shared_golden_stitch_count = clampi(int(state.get("stitch_count", 0)), 0, GOLDEN_SWEATER_LOOP_TARGET)
	shared_golden_accuracy_count = clampi(int(state.get("accurate_stitch_count", 0)), 0, shared_golden_stitch_count)
	craft_loop_count = shared_golden_stitch_count
	craft_accuracy_score = shared_golden_accuracy_count


func open_golden_hatch() -> String:
	if NetworkManager.is_session_active():
		return NetworkManager.request_golden_hatch_open()
	if golden_hatch == null or not is_instance_valid(golden_hatch):
		return "Люк пока не найден."
	if story_step < 4:
		return "Сначала собери все подсказки о золотой нити."
	if golden_hatch_open:
		return "Люк уже открыт. В тайнике видны пять золотых мотков."
	golden_hatch_open = true
	golden_hatch.call("set_story_unlocked", true)
	golden_hatch.call("set_open", true, true)
	if golden_vault_root != null and is_instance_valid(golden_vault_root):
		golden_vault_root.visible = true
	_refresh_golden_hideout()
	_save_game()
	_show_message("Люк открылся. В тайнике под горой спрятаны пять золотых мотков!", 5.0)
	return "Ты открыл люк. Спустись в тайник и собери все пять золотых мотков."


func exit_golden_hideout() -> String:
	if player == null or not is_instance_valid(player):
		return "Сейчас нельзя выбраться наверх."
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(0.0, 0.08, -16.2)
	_show_message("Ты выбрался обратно в ангар.", 3.0)
	_save_game()
	return "Ты поднялся обратно в ангар."


func collect_golden_yarn(yarn_index: int = 0) -> String:
	if NetworkManager.is_session_active():
		return NetworkManager.request_golden_yarn_collection(yarn_index)
	if not golden_hatch_open or golden_yarn_used:
		return "Золотые мотки пока недоступны."
	if yarn_index < 0 or yarn_index >= GOLDEN_YARN_REQUIRED_COUNT or golden_yarn_collected_ids.has(yarn_index):
		return "Этот золотой моток уже подобран."
	var collected_item: StaticBody3D
	for item in golden_yarn_items:
		if item != null and is_instance_valid(item) and int(item.get_meta("golden_yarn_index", -1)) == yarn_index:
			collected_item = item
			break
	if collected_item != null and is_instance_valid(collected_item):
		collected_item.queue_free()
		golden_yarn_items.erase(collected_item)
	golden_yarn_collected_ids.append(yarn_index)
	golden_yarn_collected_ids.sort()
	golden_yarn_count = mini(golden_yarn_collected_ids.size(), GOLDEN_YARN_REQUIRED_COUNT)
	golden_yarn_found = golden_yarn_count >= GOLDEN_YARN_REQUIRED_COUNT
	_restore_held_golden_yarn()
	_refresh_recipe_options()
	_update_story_tracker()
	_save_game()
	if golden_yarn_found:
		story_step = 5
		_update_story_tracker()
		_save_game()
		_open_golden_pattern_panel()
		return "Ты собрал все пять золотых мотков! Они появились у тебя в лапах. Открыта выкройка золотого свитера."
	return "Золотой моток подобран: %d/%d. Собери остальные в тайнике." % [golden_yarn_count, GOLDEN_YARN_REQUIRED_COUNT]


func _create_held_golden_yarn_visual() -> void:
	if player == null or not is_instance_valid(player) or golden_yarn_count <= 0 or golden_yarn_used:
		return
	var camera := player.get_node_or_null("Head/Camera3D") as Camera3D
	if camera == null:
		return
	golden_yarn_held_visual = Node3D.new()
	golden_yarn_held_visual.name = "GoldenYarnInPaws"
	golden_yarn_held_visual.position = Vector3(0.36, -0.30, -0.78)
	golden_yarn_held_visual.rotation_degrees = Vector3(18.0, -14.0, -18.0)
	golden_yarn_held_visual.scale = Vector3.ONE * 0.82
	camera.add_child(golden_yarn_held_visual)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.67, 0.12)
	gold.metallic = 0.28
	gold.roughness = 0.34
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.48, 0.05)
	gold.emission_energy_multiplier = 1.35
	var bright := StandardMaterial3D.new()
	bright.albedo_color = Color(1.0, 0.88, 0.43)
	bright.emission_enabled = true
	bright.emission = Color(1.0, 0.64, 0.13)
	bright.emission_energy_multiplier = 1.3
	for yarn_index in range(golden_yarn_count):
		var ball := Node3D.new()
		ball.name = "GoldenYarnInPawsBall_%d" % (yarn_index + 1)
		var column := float(yarn_index % 3) - 1.0
		var row := float(int(yarn_index / 3)) - 0.5
		ball.position = Vector3(column * 0.19, row * 0.20, 0.0)
		ball.rotation_degrees = Vector3(float(yarn_index) * 17.0, float(yarn_index) * 31.0, float(yarn_index) * 13.0)
		golden_yarn_held_visual.add_child(ball)
		var core := MeshInstance3D.new()
		core.name = "GoldenYarnCore"
		var sphere := SphereMesh.new()
		sphere.radius = 0.135
		sphere.height = 0.27
		core.mesh = sphere
		core.material_override = gold
		ball.add_child(core)
		for strand_index in range(3):
			var strand := MeshInstance3D.new()
			strand.name = "GoldenYarnStrand_%d" % strand_index
			var torus := TorusMesh.new()
			torus.inner_radius = 0.098
			torus.outer_radius = 0.12
			strand.mesh = torus
			strand.rotation_degrees = Vector3(float(strand_index) * 43.0 + 20.0, float(strand_index) * 59.0, float(strand_index) * 37.0)
			strand.material_override = bright if strand_index % 2 == 0 else gold
			ball.add_child(strand)
	var glow := OmniLight3D.new()
	glow.name = "GoldenYarnInPawsGlow"
	glow.light_color = Color(1.0, 0.68, 0.20)
	glow.light_energy = 0.72
	glow.omni_range = 2.4
	glow.light_cull_mask = 7
	golden_yarn_held_visual.add_child(glow)


func _restore_held_golden_yarn() -> void:
	if golden_yarn_held_visual != null and is_instance_valid(golden_yarn_held_visual):
		var old_visual := golden_yarn_held_visual
		golden_yarn_held_visual = null
		if old_visual.get_parent() != null:
			old_visual.get_parent().remove_child(old_visual)
		old_visual.queue_free()
	if golden_yarn_count > 0 and not golden_yarn_used:
		_create_held_golden_yarn_visual()
	if craft_recipe_option != null:
		_refresh_recipe_options()


func _create_physical_stool(parent: Node3D, body_name: String, stool_position: Vector3, group_name: String, collision_enabled: bool, part_prefix: String) -> StaticBody3D:
	var stool := StaticBody3D.new()
	stool.name = body_name
	stool.position = stool_position
	stool.collision_layer = 1 if collision_enabled else 0
	stool.collision_mask = 1 if collision_enabled else 0
	stool.add_to_group("physical_stools")
	if not group_name.is_empty():
		stool.add_to_group(group_name)
	parent.add_child(stool)
	var leg_color := Color(0.39, 0.26, 0.19)
	var seat_color := Color(0.78, 0.55, 0.43)
	var leg_index := 0
	for x in [-0.27, 0.27]:
		for z in [-0.27, 0.27]:
			_add_stool_part(stool, "%sLeg_%d" % [part_prefix, leg_index], Vector3(x, 0.34, z), Vector3(0.10, 0.68, 0.10), leg_color)
			leg_index += 1
	_add_stool_part(stool, "%sSeat" % part_prefix, Vector3(0.0, 0.71, 0.0), Vector3(0.82, 0.14, 0.82), seat_color)
	return stool


func _add_stool_part(parent: StaticBody3D, part_name: String, part_position: Vector3, part_size: Vector3, color: Color) -> void:
	_add_upgrade_visual_box(parent, part_name, part_position, part_size, color)
	var collision := CollisionShape3D.new()
	collision.name = part_name + "Collision"
	var shape := BoxShape3D.new()
	shape.size = part_size
	collision.shape = shape
	collision.position = part_position
	parent.add_child(collision)


func _add_street_door() -> void:
	var door := StaticBody3D.new()
	door.name = "StreetDoor"
	door.position = Vector3(-1.7, 0.0, 7.0)
	door.process_mode = Node.PROCESS_MODE_PAUSABLE
	door.set_script(STREET_DOOR_SCRIPT)
	door.add_to_group("interactable")
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	collision.position = Vector3(1.7, 1.62, 0.0)
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.4, 3.2, 0.22)
	collision.shape = shape
	door.add_child(collision)
	var panel := MeshInstance3D.new()
	panel.name = "DoorPanel"
	panel.position = Vector3(1.7, 1.62, 0.0)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(3.4, 3.2, 0.22)
	panel.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.48, 0.29, 0.23)
	material.roughness = 0.9
	panel.material_override = material
	door.add_child(panel)
	var handle := MeshInstance3D.new()
	handle.position = Vector3(2.92, 1.6, 0.16)
	var handle_mesh := SphereMesh.new()
	handle_mesh.radius = 0.09
	handle_mesh.height = 0.18
	handle.mesh = handle_mesh
	var handle_material := StandardMaterial3D.new()
	handle_material.albedo_color = Color(0.95, 0.76, 0.4)
	handle.material_override = handle_material
	door.add_child(handle)
	add_child(door)
	door.connect("door_state_changed", _on_door_state_changed)

func _build_street() -> void:
	# A small, enclosed street outside the workshop. Collision walls keep the player in the level.
	_add_textured_room_box(self, "Street ground", Vector3(0, -0.22, 24.3), Vector3(34, 0.44, 34.6), Color(0.34, 0.52, 0.31), ROOM_SURFACE_GRASS, 0.68)
	_add_textured_room_box(self, "Street walking path", Vector3(0, 0.015, 24.0), Vector3(5.2, 0.035, 33.5), Color(0.61, 0.62, 0.59), ROOM_SURFACE_STONE, 0.80)
	_add_textured_room_box(self, "Left path curb", Vector3(-2.75, 0.055, 24.0), Vector3(0.16, 0.11, 33.5), Color(0.87, 0.82, 0.71), ROOM_SURFACE_STONE, 0.38)
	_add_textured_room_box(self, "Right path curb", Vector3(2.75, 0.055, 24.0), Vector3(0.16, 0.11, 33.5), Color(0.87, 0.82, 0.71), ROOM_SURFACE_STONE, 0.38)

	# Complete tall garden perimeter. The front wall has a doorway aligned with the workshop exit.
	var garden_left := _add_textured_room_box(self, "Garden boundary left", Vector3(-17.0, 2.0, 24.2), Vector3(0.55, 4.0, 34.8), Color(0.52, 0.48, 0.42), ROOM_SURFACE_CONCRETE, 0.58)
	garden_left.add_to_group("world_bounds")
	var garden_right := _add_textured_room_box(self, "Garden boundary right", Vector3(17.0, 2.0, 24.2), Vector3(0.55, 4.0, 34.8), Color(0.52, 0.48, 0.42), ROOM_SURFACE_CONCRETE, 0.58)
	garden_right.add_to_group("world_bounds")
	var garden_back := _add_textured_room_box(self, "Garden boundary back", Vector3(0, 2.0, 41.4), Vector3(34.5, 4.0, 0.55), Color(0.52, 0.48, 0.42), ROOM_SURFACE_CONCRETE, 0.58)
	garden_back.add_to_group("world_bounds")
	var garden_front_left := _add_textured_room_box(self, "Garden entrance wall left", Vector3(-13.0, 2.0, 7.0), Vector3(8.0, 4.0, 0.55), Color(0.52, 0.48, 0.42), ROOM_SURFACE_CONCRETE, 0.58)
	garden_front_left.add_to_group("world_bounds")
	var garden_front_right := _add_textured_room_box(self, "Garden entrance wall right", Vector3(13.0, 2.0, 7.0), Vector3(8.0, 4.0, 0.55), Color(0.52, 0.48, 0.42), ROOM_SURFACE_CONCRETE, 0.58)
	garden_front_right.add_to_group("world_bounds")
	var garden_front_lintel := _add_textured_room_box(self, "Garden entrance lintel", Vector3(0, 3.8, 7.0), Vector3(3.0, 0.4, 0.55), Color(0.52, 0.48, 0.42), ROOM_SURFACE_CONCRETE, 0.58)
	garden_front_lintel.add_to_group("world_bounds")

	# Fence rails soften the hard boundary and make the end of the playable area readable.
	for side in [-1.0, 1.0]:
		var fence_x: float = side * 16.55
		for rail_y in [0.55, 1.05, 1.55]:
			_add_box(self, "Street fence rail", Vector3(fence_x, rail_y, 24.0), Vector3(0.16, 0.12, 33.0), Color(0.43, 0.32, 0.25))
		for post_index in range(9):
			var post_z: float = 8.5 + float(post_index) * 3.85
			_add_box(self, "Street fence post", Vector3(fence_x, 0.85, post_z), Vector3(0.22, 1.7, 0.22), Color(0.38, 0.27, 0.22))

	for tree_z in [12.0, 23.0, 34.0]:
		_add_street_tree(Vector3(-12.0, 0.0, tree_z), Color(0.42, 0.63, 0.43))
		_add_street_tree(Vector3(12.0, 0.0, tree_z + 1.4), Color(0.54, 0.68, 0.46))

	for lamp_z in [13.0, 25.0, 36.0]:
		# Both rows face the central walkway and share matching Z positions.
		_add_street_lamp(Vector3(-5.0, 0.0, lamp_z), false)
		_add_street_lamp(Vector3(5.0, 0.0, lamp_z), true)

	_add_street_bench(Vector3(-7.2, 0.0, 18.0))
	_add_street_bench(Vector3(7.2, 0.0, 30.0))
	_add_flower_bed(Vector3(-10.0, 0.0, 18.0), Color(0.92, 0.49, 0.58))
	_add_flower_bed(Vector3(10.0, 0.0, 31.0), Color(0.94, 0.74, 0.38))
	_build_garden_detailing()
	_build_sky_clouds()
	_build_garden_cottage()

	# Large wooden brand plaque above the garden entrance, facing the path outside.
	_add_box(self, "Garden shop signboard", Vector3(0.0, 3.66, 7.38), Vector3(5.8, 1.35, 0.18), Color(0.34, 0.20, 0.15))
	var street_sign := Label3D.new()
	street_sign.name = "GardenSign"
	street_sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	street_sign.text = "МУР-МОТОК"
	street_sign.position = Vector3(0.0, 3.88, 7.50)
	street_sign.rotation_degrees.y = 0.0
	street_sign.font_size = 70
	street_sign.outline_size = 10
	street_sign.modulate = Color(1.0, 0.86, 0.63)
	street_sign.outline_modulate = Color(0.22, 0.13, 0.10)
	add_child(street_sign)
	var garden_subtitle := Label3D.new()
	garden_subtitle.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	garden_subtitle.text = "ВЯЗАНЫЕ ИГРУШКИ"
	garden_subtitle.position = Vector3(0.0, 3.38, 7.50)
	garden_subtitle.rotation_degrees.y = 0.0
	garden_subtitle.font_size = 25
	garden_subtitle.outline_size = 5
	garden_subtitle.modulate = Color(1.0, 0.91, 0.77)
	garden_subtitle.outline_modulate = Color(0.22, 0.13, 0.10)
	add_child(garden_subtitle)


func _add_street_tree(tree_position: Vector3, leaf_color: Color) -> void:
	var trunk := MeshInstance3D.new()
	trunk.position = tree_position + Vector3(0.0, 1.0, 0.0)
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.22
	trunk_mesh.bottom_radius = 0.34
	trunk_mesh.height = 2.0
	trunk.mesh = trunk_mesh
	var trunk_material := StandardMaterial3D.new()
	trunk_material.albedo_color = Color(0.42, 0.27, 0.19)
	trunk_material.roughness = 1.0
	trunk.material_override = trunk_material
	add_child(trunk)

	for canopy_offset in [Vector3(0, 2.5, 0), Vector3(-0.55, 2.15, 0.15), Vector3(0.55, 2.2, -0.12)]:
		var canopy := MeshInstance3D.new()
		canopy.position = tree_position + canopy_offset
		var canopy_mesh := SphereMesh.new()
		canopy_mesh.radius = 1.0
		canopy_mesh.height = 1.8
		canopy_mesh.radial_segments = 16
		canopy_mesh.rings = 10
		canopy.mesh = canopy_mesh
		var canopy_material := StandardMaterial3D.new()
		canopy_material.albedo_color = leaf_color
		canopy_material.roughness = 1.0
		canopy.material_override = canopy_material
		add_child(canopy)


func _add_street_lamp(lamp_position: Vector3, mirrored: bool = false) -> void:
	var arm_direction := -1.0 if mirrored else 1.0
	_add_box(self, "Street lamp post", lamp_position + Vector3(0, 2.0, 0), Vector3(0.16, 4.0, 0.16), Color(0.25, 0.25, 0.27))
	var arm := _add_box(self, "Street lamp arm", lamp_position + Vector3(arm_direction * 0.38, 3.85, 0), Vector3(0.9, 0.12, 0.12), Color(0.25, 0.25, 0.27))
	var lamp_side := "Left" if lamp_position.x < 0.0 else "Right"
	arm.name = "StreetLampArm" + lamp_side
	arm.add_to_group("street_lamp_arms")
	arm.set_meta("mirrored", mirrored)
	arm.set_meta("lamp_center_x", lamp_position.x)
	arm.set_meta("lamp_center_z", lamp_position.z)
	arm.set_meta("arm_direction", arm_direction)
	var globe := MeshInstance3D.new()
	globe.name = "StreetLampGlobe" + lamp_side
	globe.position = lamp_position + Vector3(arm_direction * 0.77, 3.72, 0)
	var globe_mesh := SphereMesh.new()
	globe_mesh.radius = 0.3
	globe_mesh.height = 0.6
	globe.mesh = globe_mesh
	var globe_material := StandardMaterial3D.new()
	globe_material.albedo_color = Color(1.0, 0.87, 0.62)
	globe_material.emission_enabled = true
	globe_material.emission = Color(1.0, 0.72, 0.4)
	globe_material.emission_energy_multiplier = 0.42
	globe.material_override = globe_material
	globe.add_to_group("street_lamp_globes")
	add_child(globe)

	var light := OmniLight3D.new()
	light.position = globe.position
	light.light_color = Color(1.0, 0.78, 0.54)
	light.light_energy = 0.035
	light.omni_range = 5.5
	light.add_to_group("street_lamp_lights")
	add_child(light)


func _add_street_bench(bench_position: Vector3) -> void:
	_add_box(self, "Street bench seat", bench_position + Vector3(0, 0.62, 0), Vector3(2.0, 0.18, 0.7), Color(0.55, 0.34, 0.25))
	_add_box(self, "Street bench back", bench_position + Vector3(0, 1.12, -0.28), Vector3(2.0, 0.85, 0.16), Color(0.62, 0.40, 0.29))
	for leg_x in [-0.78, 0.78]:
		_add_box(self, "Street bench leg", bench_position + Vector3(leg_x, 0.3, 0), Vector3(0.13, 0.6, 0.13), Color(0.28, 0.27, 0.27))


func _build_garden_cottage() -> void:
	var cottage := Node3D.new()
	cottage.name = "GardenCraftCottage"
	cottage.position = Vector3(10.2, 0.25, 20.8)
	add_child(cottage)

	_add_textured_room_box(cottage, "Cottage floor", Vector3(0.0, -0.12, 0.0), Vector3(5.8, 0.24, 5.0), Color(0.52, 0.34, 0.25), ROOM_SURFACE_WOOD, 0.55)
	_add_textured_room_box(cottage, "Cottage back wall", Vector3(0.0, 1.45, 2.42), Vector3(5.8, 2.9, 0.18), Color(0.72, 0.48, 0.33), ROOM_SURFACE_WOOD, 0.65)
	_add_textured_room_box(cottage, "Cottage left wall", Vector3(-2.82, 1.45, 0.0), Vector3(0.18, 2.9, 5.0), Color(0.72, 0.48, 0.33), ROOM_SURFACE_WOOD, 0.65)
	_add_textured_room_box(cottage, "Cottage right wall", Vector3(2.82, 1.45, 0.0), Vector3(0.18, 2.9, 5.0), Color(0.72, 0.48, 0.33), ROOM_SURFACE_WOOD, 0.65)
	_add_textured_room_box(cottage, "Cottage entrance left wall", Vector3(-2.0, 1.45, -2.42), Vector3(1.65, 2.9, 0.18), Color(0.72, 0.48, 0.33), ROOM_SURFACE_WOOD, 0.65)
	_add_textured_room_box(cottage, "Cottage entrance right wall", Vector3(2.0, 1.45, -2.42), Vector3(1.65, 2.9, 0.18), Color(0.72, 0.48, 0.33), ROOM_SURFACE_WOOD, 0.65)
	_add_textured_room_box(cottage, "Cottage entrance lintel", Vector3(0.0, 2.72, -2.42), Vector3(2.4, 0.36, 0.18), Color(0.56, 0.34, 0.23), ROOM_SURFACE_WOOD, 0.65)

	# Two sloping roof panels meet above the little timber gable.
	var roof_material := _make_clock_material(Color(0.35, 0.22, 0.18))
	for side in [-1.0, 1.0]:
		var roof := MeshInstance3D.new()
		roof.name = "CottageRoofPanel"
		var roof_mesh := BoxMesh.new()
		roof_mesh.size = Vector3(3.25, 0.24, 5.35)
		roof.mesh = roof_mesh
		roof.position = Vector3(side * 1.37, 3.72, 0.0)
		roof.rotation.z = -side * deg_to_rad(32.0)
		roof.material_override = roof_material
		cottage.add_child(roof)
		var fascia := MeshInstance3D.new()
		fascia.name = "CottageRoofFascia"
		var fascia_mesh := BoxMesh.new()
		fascia_mesh.size = Vector3(0.15, 0.25, 5.42)
		fascia.mesh = fascia_mesh
		fascia.position = Vector3(side * 2.73, 2.82, 0.0)
		fascia.rotation.z = -side * deg_to_rad(32.0)
		fascia.material_override = _make_clock_material(Color(0.28, 0.18, 0.15))
		cottage.add_child(fascia)
	_add_box(cottage, "Cottage ridge beam", Vector3(0.0, 4.53, 0.0), Vector3(0.20, 0.20, 5.4), Color(0.31, 0.20, 0.16))

	# Front windows and a small welcoming porch.
	for side in [-1.0, 1.0]:
		var window := MeshInstance3D.new()
		window.name = "CottageFrontWindow"
		var window_mesh := BoxMesh.new()
		window_mesh.size = Vector3(0.95, 0.88, 0.045)
		window.mesh = window_mesh
		window.position = Vector3(side * 1.92, 1.74, -2.54)
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.63, 0.82, 0.87, 0.40)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.metallic = 0.12
		glass.roughness = 0.2
		window.material_override = glass
		cottage.add_child(window)
		for vertical in [-1.0, 1.0]:
			_add_upgrade_visual_box(cottage, "CottageWindowTrim", Vector3(side * 1.92 + vertical * 0.50, 1.74, -2.58), Vector3(0.08, 1.02, 0.08), Color(0.38, 0.24, 0.17))
		_add_upgrade_visual_box(cottage, "CottageWindowTrim", Vector3(side * 1.92, 1.74, -2.58), Vector3(1.08, 0.08, 0.08), Color(0.38, 0.24, 0.17))
	_add_box(cottage, "CottagePorchStep", Vector3(0.0, -0.125, -2.85), Vector3(2.2, 0.25, 0.85), Color(0.49, 0.32, 0.23))
	_add_box(cottage, "CottageDoorMat", Vector3(0.0, 0.015, -2.86), Vector3(1.0, 0.03, 0.48), Color(0.78, 0.57, 0.47))
	_add_upgrade_visual_box(cottage, "CottageNamePlaque", Vector3(0.0, 3.00, -2.57), Vector3(2.35, 0.48, 0.10), Color(0.36, 0.22, 0.16))
	var cottage_sign := Label3D.new()
	cottage_sign.name = "CottageNameSign"
	cottage_sign.text = "ИЗБУШКА МАСТЕРА"
	cottage_sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	cottage_sign.position = Vector3(0.0, 3.0, -2.65)
	cottage_sign.rotation.y = PI
	cottage_sign.font_size = 25
	cottage_sign.outline_size = 5
	cottage_sign.modulate = Color(1.0, 0.88, 0.67)
	cottage_sign.outline_modulate = Color(0.22, 0.13, 0.10)
	cottage.add_child(cottage_sign)

	# A warm lantern makes the entrance easy to find after sunset.
	var lantern := OmniLight3D.new()
	lantern.name = "CottageEntranceLantern"
	lantern.position = Vector3(1.45, 2.25, -2.85)
	lantern.light_color = Color(1.0, 0.68, 0.38)
	lantern.light_energy = 0.8
	lantern.omni_range = 5.0
	cottage.add_child(lantern)
	var lantern_glass := MeshInstance3D.new()
	lantern_glass.name = "CottageLanternGlass"
	var lantern_mesh := SphereMesh.new()
	lantern_mesh.radius = 0.16
	lantern_mesh.height = 0.32
	lantern_glass.mesh = lantern_mesh
	lantern_glass.position = lantern.position
	var lantern_material := StandardMaterial3D.new()
	lantern_material.albedo_color = Color(1.0, 0.76, 0.47)
	lantern_material.emission_enabled = true
	lantern_material.emission = Color(1.0, 0.56, 0.24)
	lantern_material.emission_energy_multiplier = 0.85
	lantern_glass.material_override = lantern_material
	cottage.add_child(lantern_glass)

	# Small craft table with colorful handmade objects, tools and accessories.
	_add_box(cottage, "Cottage craft table top", Vector3(-0.72, 0.96, -0.75), Vector3(2.15, 0.16, 1.0), Color(0.48, 0.29, 0.20))
	for leg_x in [-1.62, 0.18]:
		for leg_z in [-1.15, -0.35]:
			_add_box(cottage, "Cottage craft table leg", Vector3(leg_x, 0.47, leg_z), Vector3(0.13, 0.94, 0.13), Color(0.34, 0.21, 0.16))
	_add_upgrade_visual_box(cottage, "CottageCraftMat", Vector3(-0.72, 1.055, -0.75), Vector3(1.55, 0.025, 0.66), Color(0.82, 0.63, 0.65))
	_add_yarn_decoration(Vector3(9.55, 1.47, 20.05), 0.18, Color(0.92, 0.45, 0.50))
	_add_yarn_decoration(Vector3(10.05, 1.47, 19.95), 0.17, Color(0.96, 0.75, 0.36))
	_add_yarn_decoration(Vector3(10.55, 1.47, 20.05), 0.17, Color(0.48, 0.70, 0.78))

	# A wall shelf holds miniature figures, bows, scarves and crochet tools.
	_add_box(cottage, "Cottage display shelf", Vector3(2.48, 1.72, 0.55), Vector3(0.46, 0.12, 3.35), Color(0.43, 0.27, 0.19))
	_add_box(cottage, "Cottage display shelf lower", Vector3(2.48, 0.92, 0.55), Vector3(0.46, 0.12, 3.35), Color(0.43, 0.27, 0.19))
	_add_cottage_figurine(cottage, Vector3(2.18, 2.02, -0.55), Color(0.92, 0.70, 0.52))
	_add_cottage_figurine(cottage, Vector3(2.18, 2.02, 0.35), Color(0.74, 0.62, 0.88))
	_add_cottage_figurine(cottage, Vector3(2.18, 2.02, 1.20), Color(0.60, 0.76, 0.66))
	_add_cottage_tool(cottage, Vector3(2.18, 1.07, -0.55), Color(0.72, 0.74, 0.82))
	_add_cottage_tool(cottage, Vector3(2.18, 1.07, 0.25), Color(0.90, 0.67, 0.35))
	_add_upgrade_visual_box(cottage, "CottageRibbonAccessory", Vector3(2.17, 1.10, 1.18), Vector3(0.10, 0.20, 0.38), Color(0.88, 0.49, 0.65))
	# A broad bed with two sleeping places leaves space for future multiplayer.
	var bed := StaticBody3D.new()
	bed.name = "CottageBed"
	bed.position = Vector3(-0.42, 0.0, 1.58)
	bed.set_script(SLEEP_BED_SCRIPT)
	bed.collision_layer = 1
	bed.collision_mask = 1
	cottage.add_child(bed)
	bed.call("configure", self)
	sleep_bed = bed
	var mattress_collision := CollisionShape3D.new()
	mattress_collision.name = "MattressInteractionShape"
	var mattress_shape := BoxShape3D.new()
	mattress_shape.size = Vector3(2.35, 0.34, 1.75)
	mattress_collision.shape = mattress_shape
	mattress_collision.position = Vector3(0.0, 0.98, 0.0)
	bed.add_child(mattress_collision)
	_add_box(bed, "BedFrame", Vector3(0.0, 0.70, 0.0), Vector3(2.65, 0.34, 1.95), Color(0.40, 0.25, 0.18))
	_add_box(bed, "BedMattress", Vector3(0.0, 0.96, 0.0), Vector3(2.43, 0.22, 1.78), Color(0.89, 0.78, 0.72))
	_add_box(bed, "BedBlanket", Vector3(0.0, 1.085, -0.10), Vector3(2.35, 0.07, 1.18), Color(0.70, 0.68, 0.86))
	_add_box(bed, "BedHeadboard", Vector3(0.0, 1.25, 0.91), Vector3(2.65, 0.95, 0.18), Color(0.49, 0.30, 0.22))
	for pillow_x in [-0.57, 0.57]:
		_add_upgrade_visual_box(bed, "BedPillow", Vector3(pillow_x, 1.12, 0.55), Vector3(0.80, 0.14, 0.40), Color(1.0, 0.89, 0.80))
	for bed_leg_x in [-1.05, 1.05]:
		for bed_leg_z in [-0.68, 0.68]:
			_add_box(bed, "BedLeg", Vector3(bed_leg_x, 0.34, bed_leg_z), Vector3(0.15, 0.68, 0.15), Color(0.31, 0.20, 0.16))

	var cottage_light := OmniLight3D.new()
	cottage_light.name = "CottageInteriorLight"
	cottage_light.position = Vector3(0.0, 2.55, 0.3)
	cottage_light.light_color = Color(1.0, 0.77, 0.55)
	cottage_light.light_energy = 1.05
	cottage_light.omni_range = 8.0
	cottage.add_child(cottage_light)


func _add_cottage_figurine(parent: Node3D, position: Vector3, color: Color) -> void:
	var figure := Node3D.new()
	figure.name = "CottageHandmadeFigurine"
	figure.position = position
	parent.add_child(figure)
	_menu_add_sphere(figure, "FigurineBody", Vector3(0.0, 0.12, 0.0), 0.19, color)
	_menu_add_sphere(figure, "FigurineHead", Vector3(0.0, 0.38, -0.04), 0.15, color.lightened(0.08))
	for side in [-1.0, 1.0]:
		_menu_add_sphere(figure, "FigurineEar", Vector3(side * 0.095, 0.51, -0.03), 0.065, color.darkened(0.04))


func _add_cottage_tool(parent: Node3D, position: Vector3, color: Color) -> void:
	var tool := MeshInstance3D.new()
	tool.name = "DecorativeCrochetHook"
	var tool_mesh := CylinderMesh.new()
	tool_mesh.top_radius = 0.028
	tool_mesh.bottom_radius = 0.035
	tool_mesh.height = 0.72
	tool.mesh = tool_mesh
	tool.position = position
	tool.rotation.z = deg_to_rad(76.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.55
	material.roughness = 0.35
	tool.material_override = material
	parent.add_child(tool)


func _add_flower_bed(bed_position: Vector3, flower_color: Color) -> void:
	_add_box(self, "Flower bed planter", bed_position + Vector3(0, 0.25, 0), Vector3(2.4, 0.5, 1.2), Color(0.53, 0.36, 0.27))
	for flower_index in range(7):
		var flower := MeshInstance3D.new()
		flower.position = bed_position + Vector3(-0.9 + float(flower_index) * 0.3, 0.62, 0.0)
		var flower_mesh := SphereMesh.new()
		flower_mesh.radius = 0.18
		flower_mesh.height = 0.18
		flower.mesh = flower_mesh
		var flower_material := StandardMaterial3D.new()
		flower_material.albedo_color = flower_color if flower_index % 2 == 0 else Color(0.95, 0.82, 0.49)
		flower_material.roughness = 0.9
		flower.material_override = flower_material
		add_child(flower)


func _spawn_yarn_mountain(collected_indices: Array = [], active_physics_balls: Array = [], restore_slot_occupants: Array = []) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 24731
	var colors: Array[Color] = [
		Color(0.91, 0.42, 0.49),
		Color(0.96, 0.69, 0.34),
		Color(0.39, 0.67, 0.69),
		Color(0.68, 0.55, 0.78),
		Color(0.94, 0.82, 0.68),
		Color(0.55, 0.72, 0.48),
		Color(0.84, 0.58, 0.68)
	]
	var positions: Array[Vector3] = []
	var yarn_colors: Array[Color] = []
	var occupied_columns: Dictionary = {}
	var peak_candidates: Array[Dictionary] = []
	var mountain_center := Vector3(0.0, 0.0, -20.2)

	# Keep the original 619 positions first. Existing saves refer to these ball IDs.
	# The three main humps stay in place while the heap gains a broad irregular base.
	var row_index := 0
	var z := -4.0
	while z <= 4.001:
		var x := -5.0 + (0.31 if row_index % 2 == 1 else 0.0)
		while x <= 5.001:
			var normalized_x := x / 5.0
			var normalized_z := z / 4.0
			var uneven_edge := 1.0 + 0.06 * sin(x * 1.7 + z * 0.8) + 0.04 * sin(z * 2.3 - x * 0.9)
			if normalized_x * normalized_x + normalized_z * normalized_z <= uneven_edge:
				var broad_base := 1.2 * exp(-pow(x / 4.9, 2.0) - pow(z / 3.9, 2.0))
				var left_peak := 4.1 * exp(-pow((x + 1.5) / 2.3, 2.0) - pow((z + 0.5) / 1.92, 2.0))
				var right_peak := 3.8 * exp(-pow((x - 1.6) / 2.0, 2.0) - pow((z - 0.7) / 1.68, 2.0))
				var rear_peak := 3.1 * exp(-pow(x / 2.4, 2.0) - pow((z - 1.9) / 1.32, 2.0))
				var local_height := broad_base + maxf(left_peak, maxf(right_peak, rear_peak))
				var layer_count := clampi(int(floor((local_height - 0.74) / 0.54)) + 1, 1, 9)
				occupied_columns["%.3f:%.3f" % [x, z]] = true
				peak_candidates.append({"position": Vector2(x, z), "layers": layer_count})
				for layer in range(layer_count):
					positions.append(mountain_center + Vector3(x, 0.37 + float(layer) * 0.54, z))
			x += 0.62
		z += 0.537
		row_index += 1

	# Extend the mound only with columns that actually rise above the floor.
	# Single-ball outer columns created a flat carpet, so they are deliberately omitted.
	var added_outer_balls := 0
	var outer_edge_extensions: Array[Vector3] = []
	for expanded_row in range(-4, 21):
		var expanded_z := -4.0 + float(expanded_row) * 0.537
		var row_offset := 0.31 if posmod(expanded_row, 2) == 1 else 0.0
		var expanded_row_xs: Array[float] = []
		var left_x := -5.62 + row_offset
		while left_x >= -7.501:
			expanded_row_xs.append(left_x)
			left_x -= 0.62
		var right_x := -5.0 + row_offset
		while right_x <= 7.501:
			expanded_row_xs.append(right_x)
			right_x += 0.62
		for expanded_x in expanded_row_xs:
			var column_key := "%.3f:%.3f" % [expanded_x, expanded_z]
			if occupied_columns.has(column_key):
				continue
			var normalized_x := expanded_x / 7.5
			var normalized_z := expanded_z / 6.0
			var uneven_edge := 1.0 + 0.06 * sin(expanded_x * 1.7 + expanded_z * 0.8) + 0.04 * sin(expanded_z * 2.3 - expanded_x * 0.9)
			if normalized_x * normalized_x + normalized_z * normalized_z > uneven_edge:
				continue
			var broad_base := 1.35 * exp(-pow(expanded_x / 7.0, 2.0) - pow(expanded_z / 5.6, 2.0))
			var left_peak := 4.5 * exp(-pow((expanded_x + 1.7) / 2.5, 2.0) - pow((expanded_z + 0.55) / 2.15, 2.0))
			var right_peak := 4.2 * exp(-pow((expanded_x - 1.9) / 2.3, 2.0) - pow((expanded_z - 0.8) / 1.9, 2.0))
			var rear_peak := 3.5 * exp(-pow(expanded_x / 2.6, 2.0) - pow((expanded_z - 2.15) / 1.5, 2.0))
			var local_height := broad_base + maxf(left_peak, maxf(right_peak, rear_peak))
			# Keep the original 1.5x skirt first so existing saved ball IDs do not move.
			var original_layer_count := clampi(int(floor((local_height * 1.5 - 0.74) / 0.54)) + 1, 1, 7)
			var raised_layer_count := clampi(int(floor((local_height * 2.4 - 0.74) / 0.54)) + 1, 1, 7)
			# These first layers are the already-shipped 159 balls; preserve their order.
			if original_layer_count >= 2:
				for layer in range(original_layer_count):
					positions.append(mountain_center + Vector3(expanded_x, 0.37 + float(layer) * 0.54, expanded_z))
					added_outer_balls += 1
				occupied_columns[column_key] = true
			# New raised side layers are queued for the tail of the array, preserving
			# every existing yarn ID used by previous save files.
			if raised_layer_count >= 2:
				var first_new_layer := original_layer_count if original_layer_count >= 2 else 0
				for layer in range(first_new_layer, raised_layer_count):
					outer_edge_extensions.append(mountain_center + Vector3(expanded_x, 0.37 + float(layer) * 0.54, expanded_z))

	# Add 171 balls as upper layers on the existing mound, not as more floor spread.
	# Every multi-layer core column gets one extra ball, and the 47 highest columns
	# receive a further cap ball to make the central heap fuller and taller.
	var stacked_core_candidates: Array[Dictionary] = []
	for candidate in peak_candidates:
		if int(candidate.get("layers", 0)) >= 2:
			stacked_core_candidates.append(candidate)
	var added_core_balls := 0
	for candidate_index in range(stacked_core_candidates.size()):
		var candidate: Dictionary = stacked_core_candidates[candidate_index]
		var column_position: Vector2 = candidate.get("position", Vector2.ZERO)
		var column_layers := int(candidate.get("layers", 0))
		var stack_phase := float(candidate_index) * 2.399963
		var stack_offset := Vector3(0.075 * cos(stack_phase), 0.0, 0.075 * sin(stack_phase))
		positions.append(mountain_center + Vector3(column_position.x, 0.37 + float(column_layers) * 0.54, column_position.y) + stack_offset)
		added_core_balls += 1

	var highest_core_columns := stacked_core_candidates.duplicate()
	highest_core_columns.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("layers", 0)) > int(b.get("layers", 0))
	)
	var extra_peak_count := mini(47, highest_core_columns.size())
	for candidate_index in range(extra_peak_count):
		var candidate: Dictionary = highest_core_columns[candidate_index]
		var column_position: Vector2 = candidate.get("position", Vector2.ZERO)
		var column_layers := int(candidate.get("layers", 0))
		var cap_phase := float(candidate_index) * 2.399963 + 1.1
		var cap_offset := Vector3(0.075 * cos(cap_phase), 0.0, 0.075 * sin(cap_phase))
		positions.append(mountain_center + Vector3(column_position.x, 0.37 + float(column_layers + 1) * 0.54, column_position.y) + cap_offset)
		added_core_balls += 1

	assert(added_outer_balls == 159, "The raised outer skirt should contain 159 balls.")
	assert(added_core_balls == 171, "The upper mound layers should contain 171 balls.")

	# Fill the triangular gaps between neighboring columns with an interleaved layer.
	# This keeps the silhouette rounded instead of leaving deep holes between yarn balls.
	var core_layers_by_key: Dictionary = {}
	for candidate in peak_candidates:
		var core_column_position: Vector2 = candidate.get("position", Vector2.ZERO)
		core_layers_by_key["%.3f:%.3f" % [core_column_position.x, core_column_position.y]] = int(candidate.get("layers", 0))
	var smooth_fill_count := 0
	var smooth_fill_columns := 0
	for fill_row_index in range(15):
		var fill_row_z := -4.0 + float(fill_row_index) * 0.537
		var fill_row_offset := 0.31 if posmod(fill_row_index, 2) == 1 else 0.0
		var fill_column_x := -5.0 + fill_row_offset
		while fill_column_x + 0.62 <= 5.001:
			var lower_left_key := "%.3f:%.3f" % [fill_column_x, fill_row_z]
			var lower_right_key := "%.3f:%.3f" % [fill_column_x + 0.62, fill_row_z]
			var upper_key := "%.3f:%.3f" % [fill_column_x + 0.31, fill_row_z + 0.537]
			if core_layers_by_key.has(lower_left_key) and core_layers_by_key.has(lower_right_key) and core_layers_by_key.has(upper_key):
				var left_layers := int(core_layers_by_key[lower_left_key])
				var right_layers := int(core_layers_by_key[lower_right_key])
				var upper_layers := int(core_layers_by_key[upper_key])
				var lowest_support_layers := mini(left_layers, mini(right_layers, upper_layers))
				var highest_support_layers := maxi(left_layers, maxi(right_layers, upper_layers))
				# Add only in shallow transitions where all three balls can support the filler.
				if highest_support_layers - lowest_support_layers <= 1:
					for fill_layer in range(lowest_support_layers):
						var fill_position := mountain_center + Vector3(fill_column_x + 0.31, 0.37 + float(fill_layer + 1) * 0.54, fill_row_z + 0.179)
						positions.append(fill_position)
						smooth_fill_count += 1
					smooth_fill_columns += 1
			fill_column_x += 0.62

	assert(smooth_fill_columns == 85, "The interleaved yarn layer should smooth 85 triangular gaps.")
	assert(smooth_fill_count == 237, "The interleaved yarn layer should add 237 supportable balls.")

	# Add caps above the 63 original single-layer perimeter columns to lift the rim.
	var original_edge_caps: Array[Vector3] = []
	for candidate in peak_candidates:
		if int(candidate.get("layers", 0)) == 1:
			var edge_position: Vector2 = candidate.get("position", Vector2.ZERO)
			original_edge_caps.append(mountain_center + Vector3(edge_position.x, 0.91, edge_position.y))

	assert(original_edge_caps.size() == 63, "The original low rim should receive 63 upper balls.")
	assert(outer_edge_extensions.size() == 362, "The raised outer skirt should add 362 higher edge balls.")
	# Append new IDs only after the original 1186 balls: old save slot mappings remain valid.
	positions.append_array(original_edge_caps)
	positions.append_array(outer_edge_extensions)
	assert(positions.size() == YARN_PILE_VISIBLE_COUNT, "The higher-edged yarn mountain must match its configured ball count.")

	for index in range(positions.size()):
		yarn_colors.append(colors[rng.randi_range(0, colors.size() - 1)])

	var pile := Area3D.new()
	pile.name = "YarnPileMultiMesh"
	pile.process_mode = Node.PROCESS_MODE_PAUSABLE
	pile.set_script(YARN_PILE_SCRIPT)
	pile.add_to_group("yarn_pile")
	pile.add_to_group("yarn_pile_surface")
	add_child(pile)
	pile.call("configure", self, positions, yarn_colors, collected_indices, active_physics_balls, restore_slot_occupants)

func _add_box(parent: Node3D, object_name: String, object_position: Vector3, object_size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = object_name
	body.position = object_position

	var collision := CollisionShape3D.new()
	var collision_box := BoxShape3D.new()
	collision_box.size = object_size
	collision.shape = collision_box
	body.add_child(collision)

	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = object_size
	mesh_instance.mesh = mesh

	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	mesh_instance.material_override = material
	body.add_child(mesh_instance)

	parent.add_child(body)
	return body


func _add_textured_room_box(parent: Node3D, object_name: String, object_position: Vector3, object_size: Vector3, color: Color, surface_style: int, texture_scale: float = 1.0) -> StaticBody3D:
	var body := _add_box(parent, object_name, object_position, object_size, color)
	for child in body.get_children():
		var mesh_instance := child as MeshInstance3D
		if mesh_instance == null:
			continue
		var material := ShaderMaterial.new()
		material.shader = ROOM_SURFACE_SHADER
		material.set_shader_parameter("base_color", color)
		material.set_shader_parameter("surface_style", surface_style)
		material.set_shader_parameter("detail_scale", texture_scale)
		mesh_instance.material_override = material
		break
	return body


func _add_yarn_decoration(ball_position: Vector3, radius: float, color: Color) -> void:
	var ball := MeshInstance3D.new()
	ball.name = "Decorative yarn ball"
	ball.position = ball_position
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 16
	sphere.rings = 10
	ball.mesh = sphere
	var shape_seed := int(absf(ball_position.x * 157.0 + ball_position.y * 83.0 + ball_position.z * 47.0))
	ball.scale = YARN_APPEARANCE_SCRIPT.get_shape_scale(shape_seed)
	ball.material_override = YARN_APPEARANCE_SCRIPT.create_material(color)
	add_child(ball)


func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate() as CharacterBody3D
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.position = Vector3(0, 0.04, 4.7)
	player.call("configure_network_identity", NetworkManager.get_local_peer_id(), true)
	add_child(player)
	player.add_to_group("player")
	player.add_to_group("players")
	_refresh_player_avatar()
	_apply_mouse_sensitivity()
	player.connect("prompt_changed", _on_prompt_changed)





func _setup_network_player_replication() -> void:
	network_players_root = Node3D.new()
	network_players_root.name = "NetworkPlayers"
	network_players_root.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(network_players_root)

	network_player_spawner = MultiplayerSpawner.new()
	network_player_spawner.process_mode = Node.PROCESS_MODE_ALWAYS
	network_player_spawner.name = "NetworkPlayerSpawner"
	network_player_spawner.spawn_path = NodePath("../NetworkPlayers")
	network_player_spawner.spawn_function = Callable(self, "_create_network_player")
	add_child(network_player_spawner)

	if not NetworkManager.session_started.is_connected(_on_network_session_started):
		NetworkManager.session_started.connect(_on_network_session_started)
	if not NetworkManager.session_ended.is_connected(_on_network_session_ended):
		NetworkManager.session_ended.connect(_on_network_session_ended)
	if not NetworkManager.peer_joined.is_connected(_on_network_peer_joined):
		NetworkManager.peer_joined.connect(_on_network_peer_joined)
	if not NetworkManager.peer_left.is_connected(_on_network_peer_left):
		NetworkManager.peer_left.connect(_on_network_peer_left)
	if not NetworkManager.player_profile_updated.is_connected(_on_network_player_profile_updated):
		NetworkManager.player_profile_updated.connect(_on_network_player_profile_updated)
	if not NetworkManager.player_motion_received.is_connected(_on_network_player_motion_received):
		NetworkManager.player_motion_received.connect(_on_network_player_motion_received)
	if not NetworkManager.yarn_pile_ball_collected.is_connected(_on_network_yarn_pile_ball_collected):
		NetworkManager.yarn_pile_ball_collected.connect(_on_network_yarn_pile_ball_collected)
	if not NetworkManager.yarn_pile_state_received.is_connected(_on_network_yarn_pile_state_received):
		NetworkManager.yarn_pile_state_received.connect(_on_network_yarn_pile_state_received)
	if not NetworkManager.yarn_pile_pickup_rejected.is_connected(_on_network_yarn_pile_pickup_rejected):
		NetworkManager.yarn_pile_pickup_rejected.connect(_on_network_yarn_pile_pickup_rejected)
	if not NetworkManager.toy_ownership_changed.is_connected(_on_network_toy_ownership_changed):
		NetworkManager.toy_ownership_changed.connect(_on_network_toy_ownership_changed)
	if not NetworkManager.toy_action_rejected.is_connected(_on_network_toy_action_rejected):
		NetworkManager.toy_action_rejected.connect(_on_network_toy_action_rejected)
	if not NetworkManager.player_rest_action_rejected.is_connected(_on_network_rest_action_rejected):
		NetworkManager.player_rest_action_rejected.connect(_on_network_rest_action_rejected)
	if not NetworkManager.crafting_state_changed.is_connected(_on_network_crafting_state_changed):
		NetworkManager.crafting_state_changed.connect(_on_network_crafting_state_changed)
	if not NetworkManager.crafting_action_rejected.is_connected(_on_network_crafting_action_rejected):
		NetworkManager.crafting_action_rejected.connect(_on_network_crafting_action_rejected)
	if not NetworkManager.shared_story_state_changed.is_connected(_on_network_shared_story_state_changed):
		NetworkManager.shared_story_state_changed.connect(_on_network_shared_story_state_changed)
	if not NetworkManager.shared_story_action_rejected.is_connected(_on_network_story_action_rejected):
		NetworkManager.shared_story_action_rejected.connect(_on_network_story_action_rejected)
	if not NetworkManager.shared_golden_state_changed.is_connected(_on_network_shared_golden_state_changed):
		NetworkManager.shared_golden_state_changed.connect(_on_network_shared_golden_state_changed)
	if not NetworkManager.golden_action_rejected.is_connected(_on_network_golden_action_rejected):
		NetworkManager.golden_action_rejected.connect(_on_network_golden_action_rejected)
	if not NetworkManager.customer_order_state_changed.is_connected(_on_network_customer_order_state_changed):
		NetworkManager.customer_order_state_changed.connect(_on_network_customer_order_state_changed)
	if not NetworkManager.customer_sale_completed.is_connected(_on_network_customer_sale_completed):
		NetworkManager.customer_sale_completed.connect(_on_network_customer_sale_completed)
	if not NetworkManager.customer_sale_rejected.is_connected(_on_network_customer_sale_rejected):
		NetworkManager.customer_sale_rejected.connect(_on_network_customer_sale_rejected)
	if not NetworkManager.status_changed.is_connected(_on_network_status_changed):
		NetworkManager.status_changed.connect(_on_network_status_changed)
	if not NetworkManager.connection_error.is_connected(_on_network_connection_error):
		NetworkManager.connection_error.connect(_on_network_connection_error)
	if not network_players_root.child_entered_tree.is_connected(_on_network_player_node_changed):
		network_players_root.child_entered_tree.connect(_on_network_player_node_changed)
	if not network_players_root.child_exiting_tree.is_connected(_on_network_player_node_changed):
		network_players_root.child_exiting_tree.connect(_on_network_player_node_changed)


func _create_network_player(data: Variant) -> Node:
	if not (data is Dictionary):
		push_warning("Ignored invalid network player spawn data.")
		return null
	var spawn_data: Dictionary = data.duplicate(true)
	var peer_id := int(spawn_data.get("peer_id", 1))
	if network_player_profiles.has(peer_id):
		spawn_data["appearance"] = network_player_profiles[peer_id].duplicate(true)
	var remote_player := REMOTE_PLAYER_SCENE.instantiate()
	remote_player.call("configure", spawn_data)
	return remote_player


func _spawn_network_player(peer_id: int, profile: Dictionary, spawn_position: Vector3, spawn_yaw: float) -> void:
	if not NetworkManager.is_host() or network_player_spawner == null:
		return
	var node_name := "RemotePlayer_%d" % peer_id
	if network_players_root.get_node_or_null(node_name) != null:
		return
	var spawn_data := {
		"peer_id": peer_id,
		"appearance": profile.duplicate(true),
		"position": spawn_position,
		"yaw": spawn_yaw,
		"head_pitch": 0.0,
		"move_speed": 0.0,
		"is_crouching": false,
		"is_seated": false,
		"is_sleeping": false,
		"is_crafting": bool(NetworkManager.get_crafting_state(peer_id).get("active", false)),
		"is_grounded": true,
		"held_toy_record": NetworkManager.get_held_toy_record(peer_id),
		"crafting_state": NetworkManager.get_crafting_state(peer_id)
	}
	network_player_spawner.spawn(spawn_data)


func _on_network_session_started(role: String) -> void:
	_network_golden_pattern_pending = false
	_network_golden_pattern_shown = false
	_refresh_multiplayer_lobby()
	_update_story_tracker()
	if role == "host" and NetworkManager.is_host():
		NetworkManager.initialize_shared_story_state({
			"story_step": story_step,
			"story_notes_found": story_notes_found.duplicate(),
			"story_rumors_heard": story_rumors_heard.duplicate(true)
		})
		NetworkManager.initialize_shared_golden_state(_get_local_golden_story_state())
		_ensure_order_queue()
		_publish_network_customer_order_state()
	elif role == "client":
		_network_story_backup = {
			"story_step": story_step,
			"story_notes_found": story_notes_found.duplicate(),
			"story_rumors_heard": story_rumors_heard.duplicate(true)
		}
		_network_story_backup_valid = true
		_network_golden_backup = _get_local_golden_story_state()
		_network_golden_backup_valid = true
		NetworkManager.request_shared_story_state()
		NetworkManager.request_customer_order_state()
		NetworkManager.request_shared_golden_state()
	NetworkManager.register_local_yarn_inventory(_get_flat_yarn_inventory())
	if role == "host" and NetworkManager.is_host() and player != null:
		var local_id := NetworkManager.get_local_peer_id()
		player.call("configure_network_identity", local_id, true)
		_spawn_network_player(local_id, NetworkManager.get_local_profile(), player.global_position, player.rotation.y)
	elif role == "client" and player != null:
		player.call("configure_network_identity", NetworkManager.get_local_peer_id(), true)


func _on_network_session_ended(_reason: String) -> void:
	network_player_profiles.clear()
	if _network_story_backup_valid:
		story_step = clampi(int(_network_story_backup.get("story_step", 0)), 0, 7)
		story_notes_found.clear()
		for raw_note in _network_story_backup.get("story_notes_found", []):
			var note_id := str(raw_note)
			if STORY_NOTE_DATA.has(note_id) and not story_notes_found.has(note_id):
				story_notes_found.append(note_id)
		story_rumors_heard.clear()
		for raw_rumor in _network_story_backup.get("story_rumors_heard", []):
			if raw_rumor is Dictionary:
				story_rumors_heard.append(raw_rumor.duplicate(true))
		_network_story_backup.clear()
		_network_story_backup_valid = false
		_refresh_golden_hideout()
		_update_story_journal()
		_save_game()
	if _network_golden_backup_valid:
		_restore_local_golden_story_state(_network_golden_backup)
		_network_golden_backup.clear()
		_network_golden_backup_valid = false
		_network_golden_attempt_serial_seen = 0
		_network_golden_pattern_pending = false
		_network_golden_pattern_shown = false
		_refresh_golden_hideout()
		_restore_held_golden_yarn()
		_refresh_recipe_options()
		_update_story_tracker()
		_save_game()
	_refresh_multiplayer_lobby()
	_update_story_tracker()
	if network_players_root == null:
		return
	for remote_player in network_players_root.get_children():
		remote_player.queue_free()


func _on_network_peer_joined(peer_id: int) -> void:
	_refresh_multiplayer_lobby()
	if not NetworkManager.is_host() or player == null:
		return
	NetworkManager.send_yarn_pile_state_to_peer(peer_id)
	# ENet peer IDs are random values, not player slots. Use the shared
	# sorted peer roster to choose a small deterministic spawn offset.
	var peer_ids: Array[int] = NetworkManager.get_connected_peer_ids()
	var peer_slot := maxi(1, peer_ids.find(peer_id))
	var spawn_offset := Vector3(float(peer_slot) * 0.95, 0.0, 0.0)
	_spawn_network_player(peer_id, network_player_profiles.get(peer_id, CHARACTER_APPEARANCE_SCRIPT.get_default_appearance()), player.global_position + spawn_offset, player.rotation.y)


func _on_network_peer_left(peer_id: int) -> void:
	network_player_profiles.erase(peer_id)
	_refresh_multiplayer_lobby()
	if not NetworkManager.is_host() or network_players_root == null:
		return
	var remote_player := network_players_root.get_node_or_null("RemotePlayer_%d" % peer_id)
	if remote_player != null:
		remote_player.queue_free()


func _on_network_player_profile_updated(peer_id: int, profile: Dictionary) -> void:
	network_player_profiles[peer_id] = profile.duplicate(true)
	_refresh_multiplayer_lobby()
	if network_players_root == null:
		return
	var remote_player := network_players_root.get_node_or_null("RemotePlayer_%d" % peer_id)
	if remote_player != null and remote_player.has_method("set_player_profile"):
		remote_player.call("set_player_profile", profile)






func _on_network_shared_story_state_changed(state: Dictionary) -> void:
	var previous_note_count := story_notes_found.size()
	var previous_rumor_count := story_rumors_heard.size()
	story_step = clampi(int(state.get("story_step", story_step)), 0, 7)
	story_notes_found.clear()
	var raw_notes: Variant = state.get("story_notes_found", [])
	if raw_notes is Array:
		for raw_note in raw_notes:
			var note_id := str(raw_note)
			if STORY_NOTE_DATA.has(note_id) and not story_notes_found.has(note_id):
				story_notes_found.append(note_id)
	story_rumors_heard.clear()
	var raw_rumors: Variant = state.get("story_rumors_heard", [])
	if raw_rumors is Array:
		for raw_rumor in raw_rumors:
			if raw_rumor is Dictionary:
				story_rumors_heard.append(raw_rumor.duplicate(true))
	if story_step >= 4:
		_refresh_golden_hideout()
	_update_story_tracker()
	_update_story_journal()
	if NetworkManager.is_host():
		_save_game()
	if story_notes_found.size() > previous_note_count:
		_show_message("Новая записка добавлена в общий дневник подсказок.")
	elif story_rumors_heard.size() > previous_rumor_count:
		_show_message("Услышан новый слух о золотой нити. Запись появилась у всех игроков.")


func _on_network_shared_golden_state_changed(state: Dictionary) -> void:
	if not NetworkManager.is_session_active():
		return
	var previous_hatch_open := golden_hatch_open
	var previous_yarn_count := golden_yarn_count
	var previous_yarn_used := golden_yarn_used
	var previous_sweater_knitted := golden_sweater_knitted
	var previous_attempt_serial := _network_golden_attempt_serial_seen
	golden_hatch_open = bool(state.get("hatch_open", golden_hatch_open))
	golden_yarn_collected_ids.clear()
	var raw_ids: Variant = state.get("collected_ids", [])
	if raw_ids is Array:
		for raw_id in raw_ids:
			var yarn_id := int(raw_id)
			if yarn_id >= 0 and yarn_id < GOLDEN_YARN_REQUIRED_COUNT and not golden_yarn_collected_ids.has(yarn_id):
				golden_yarn_collected_ids.append(yarn_id)
	golden_yarn_collected_ids.sort()
	golden_yarn_used = bool(state.get("yarn_used", golden_yarn_used))
	golden_sweater_knitted = bool(state.get("sweater_knitted", golden_sweater_knitted))
	if golden_yarn_used:
		golden_yarn_collected_ids.clear()
	golden_yarn_count = golden_yarn_collected_ids.size()
	golden_yarn_found = golden_yarn_count >= GOLDEN_YARN_REQUIRED_COUNT and not golden_yarn_used
	var shared_loop_count := clampi(int(state.get("stitch_count", craft_loop_count)), 0, GOLDEN_SWEATER_LOOP_TARGET)
	var shared_accuracy_count := clampi(int(state.get("accurate_stitch_count", craft_accuracy_score)), 0, shared_loop_count)
	var attempt_serial := int(state.get("attempt_serial", _network_golden_attempt_serial_seen))
	var last_attempt_accuracy := clampi(int(state.get("last_attempt_accuracy", 0)), 0, GOLDEN_SWEATER_LOOP_TARGET)
	var last_attempt_success := bool(state.get("last_attempt_success", false))
	_network_golden_attempt_serial_seen = attempt_serial
	shared_golden_stitch_count = shared_loop_count
	shared_golden_accuracy_count = shared_accuracy_count
	if crafting_open and str(selected_craft_recipe.get("id", "")) == "golden_sweater":
		craft_loop_count = shared_loop_count
		craft_accuracy_score = shared_accuracy_count
		_update_craft_progress_label()
	if previous_hatch_open != golden_hatch_open or previous_yarn_count != golden_yarn_count or previous_yarn_used != golden_yarn_used or previous_sweater_knitted != golden_sweater_knitted:
		_refresh_golden_hideout()
		_restore_held_golden_yarn()
		_refresh_recipe_options()
		_update_story_tracker()
		_update_craft_availability()
		if golden_yarn_found and not _network_golden_pattern_shown:
			if in_main_menu:
				_network_golden_pattern_pending = true
			else:
				_network_golden_pattern_pending = false
				_network_golden_pattern_shown = true
				_open_golden_pattern_panel()
		if NetworkManager.is_host():
			_save_game()
	if attempt_serial > previous_attempt_serial:
		if last_attempt_success:
			_complete_network_golden_sweater(last_attempt_accuracy)
		else:
			_show_message("Пока не получилось: точных петель %d из 100, нужно минимум 50. Все пять золотых мотков остались у команды — можно попробовать снова!" % last_attempt_accuracy, 6.0)
			shared_golden_stitch_count = 0
			shared_golden_accuracy_count = 0
			if crafting_open and str(selected_craft_recipe.get("id", "")) == "golden_sweater":
				craft_status_label.text = "Не хватило точных петель (%d/50). Пять мотков сохранены — начинаем заново." % last_attempt_accuracy
				craft_loop_count = 0
				craft_accuracy_score = 0
				_update_craft_progress_label()
				_update_craft_availability()
			if NetworkManager.is_host():
				_save_game()


func _complete_network_golden_sweater(accurate_stitches: int) -> void:
	if not golden_sweater_knitted:
		return
	golden_yarn_used = true
	golden_yarn_found = false
	golden_yarn_count = 0
	golden_yarn_collected_ids.clear()
	story_step = maxi(story_step, 6)
	completion_time_seconds = game_elapsed_seconds
	shared_golden_stitch_count = 0
	shared_golden_accuracy_count = 0
	craft_loop_count = 0
	craft_accuracy_score = 0
	_restore_held_golden_yarn()
	golden_pattern_open = false
	if golden_pattern_panel != null:
		golden_pattern_panel.visible = false
	if crafting_open:
		_close_crafting()
	else:
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var avatar := player.get_node_or_null("CharacterAvatar") as Node3D if player != null else null
	if avatar != null:
		_add_golden_sweater_to_avatar(avatar)
	_refresh_recipe_options()
	_update_story_tracker()
	_show_message("Золотой свитер готов! Команда связала %d точных петель из 100. Свитер автоматически надет!" % accurate_stitches, 6.0)
	_save_game()
	if not skip_ending_cutscene_for_tests and not ending_in_progress and not game_completed:
		call_deferred("_begin_ending_cutscene")


func _on_network_golden_action_rejected(peer_id: int, reason: String) -> void:
	if peer_id == NetworkManager.get_local_peer_id():
		_show_message(reason)


func _on_network_story_action_rejected(peer_id: int, reason: String) -> void:
	if peer_id == NetworkManager.get_local_peer_id():
		_show_message(reason)


func _on_network_yarn_pile_ball_collected(peer_id: int, ball_id: int, yarn_color: Color) -> void:
	var pile := get_tree().get_first_node_in_group("yarn_pile_surface")
	if pile != null and pile.has_method("apply_network_collection"):
		pile.call("apply_network_collection", ball_id)
	if peer_id == NetworkManager.get_local_peer_id():
		_on_yarn_collected(yarn_color)
	elif NetworkManager.is_host():
		# The host owns the shared pile save even when a guest picked the ball.
		call_deferred("_save_game")


func _on_network_yarn_pile_state_received(collected_ids: Array) -> void:
	var pile := get_tree().get_first_node_in_group("yarn_pile_surface")
	if pile != null and pile.has_method("apply_network_state"):
		pile.call("apply_network_state", collected_ids)


func _on_network_yarn_pile_pickup_rejected(peer_id: int, _ball_id: int, reason: String) -> void:
	if peer_id == NetworkManager.get_local_peer_id():
		_show_message(reason)


func _get_flat_yarn_inventory() -> Array[String]:
	var colors: Array[String] = []
	for entry in yarn_inventory:
		for color_key in _get_stack_colors(entry):
			colors.append(color_key)
	return colors


func _apply_authoritative_yarn_inventory(raw_colors: Array) -> void:
	yarn_inventory.clear()
	for raw_color in raw_colors:
		var color_key := str(raw_color).trim_prefix("#").to_lower()
		if color_key.length() == 6:
			_store_yarn_color(color_key, 1)
	yarn_total = _get_inventory_total()
	selected_inventory_slot = -1
	_update_inventory_ui()
	if crafting_open:
		_refresh_crafting_options()


func _on_network_crafting_state_changed(peer_id: int, state: Dictionary) -> void:
	var remote_player := network_players_root.get_node_or_null("RemotePlayer_%d" % peer_id) if network_players_root != null else null
	if remote_player != null and remote_player.has_method("set_network_crafting_state"):
		remote_player.call("set_network_crafting_state", state)

	var local_peer_id := NetworkManager.get_local_peer_id()
	var is_local_player := peer_id == local_peer_id
	if is_local_player:
		craft_loop_count = clampi(int(state.get("loop_count", 0)), 0, craft_loop_target)
		craft_accuracy_score = clampi(int(state.get("accuracy_score", 0)), 0, craft_loop_target)
		craft_loop_target = maxi(1, int(state.get("loop_target", craft_loop_target)))
		if craft_progress_label != null:
			_update_craft_progress_label()
		if bool(state.get("active", false)):
			if craft_loop_count == 1:
				craft_status_label.text = "Вяжем «%s»! Лови зелёную зону." % str(selected_craft_recipe.get("name", "изделие"))
			elif craft_loop_count == int(ceil(float(craft_loop_target) * 0.5)):
				AudioManager.play_sound("row_complete", "Effects", -6.0)
			if player != null and player.has_method("play_crochet_action"):
				player.call("play_crochet_action")
			_play_character_action("craft")
		if bool(state.get("cancelled", false)):
			craft_loop_count = 0
			craft_accuracy_score = 0
			if craft_progress_label != null:
				_update_craft_progress_label()
		if bool(state.get("completed", false)):
			var remaining_colors: Variant = state.get("inventory_colors", [])
			if remaining_colors is Array:
				_apply_authoritative_yarn_inventory(remaining_colors)
			var toy_name := str(state.get("toy_record", {}).get("name", "игрушка"))
			var toy_quality := str(state.get("toy_record", {}).get("quality", "Простое"))
			if craft_status_label != null:
				craft_status_label.text = "Готово! Ты связал «%s». Качество: %s." % [toy_name, toy_quality]
			if craft_progress_label != null:
				craft_progress_label.text = "Точные петли: %d из %d." % [craft_accuracy_score, craft_loop_target]
			AudioManager.play_sound("craft_finish", "Effects", -5.0)

	if bool(state.get("completed", false)):
		var toy_record: Variant = state.get("toy_record", {})
		if toy_record is Dictionary and not toy_record.is_empty():
			var visual_id := str(toy_record.get("visual_id", ""))
			var already_present := false
			for existing_toy in crafted_toys:
				if str(existing_toy.get("visual_id", "")) == visual_id:
					already_present = true
					break
			if not already_present:
				crafted_toys.append(toy_record.duplicate(true))
				_spawn_crafted_toy(
					str(toy_record.get("color", "e88da8")),
					str(toy_record.get("quality", "Простое")),
					str(toy_record.get("name", "Вязаная игрушка")),
					str(toy_record.get("recipe_id", "plush_cat")),
					visual_id
				)
				_update_economy_ui()
				_save_game()


func _on_network_crafting_action_rejected(peer_id: int, reason: String) -> void:
	if peer_id != NetworkManager.get_local_peer_id():
		return
	if craft_status_label != null and crafting_open:
		craft_status_label.text = reason
	_show_message(reason)


func _find_crafted_toy_visual(visual_id: String) -> StaticBody3D:
	for node in get_tree().get_nodes_in_group("crafted_toys"):
		var visual := node as StaticBody3D
		if visual != null and str(visual.get_meta("visual_id", "")) == visual_id:
			return visual
	return null


func get_network_toy_record(visual_id: String) -> Dictionary:
	for raw_toy in crafted_toys:
		if str(raw_toy.get("visual_id", "")) == visual_id:
			return raw_toy.duplicate(true)
	return {}


func get_network_toy_world_position(visual_id: String) -> Vector3:
	var visual := _find_crafted_toy_visual(visual_id)
	if visual != null:
		return visual.global_position
	return global_transform * _get_toy_display_position(visual_id)


func create_network_held_toy_visual(record: Dictionary, peer_id: int) -> StaticBody3D:
	var visual_id := str(record.get("visual_id", ""))
	if visual_id.is_empty():
		return null
	var clone_id := "network_%d_%s" % [peer_id, visual_id]
	var clone := _spawn_crafted_toy(
		str(record.get("color", "e88da8")),
		str(record.get("quality", "Простое")),
		str(record.get("name", "Вязаная игрушка")),
		str(record.get("recipe_id", "plush_cat")),
		clone_id
	) as StaticBody3D
	if clone == null:
		return null
	clone.remove_from_group("crafted_toys")
	clone.collision_layer = 0
	clone.collision_mask = 0
	var collider := clone.get_node_or_null("PickupCollider")
	if collider != null:
		collider.queue_free()
	for child in clone.get_children():
		if child is Label3D:
			child.queue_free()
	return clone


func _ensure_local_toy_visual(record: Dictionary) -> StaticBody3D:
	var visual_id := str(record.get("visual_id", ""))
	var visual := _find_crafted_toy_visual(visual_id)
	if visual != null:
		return visual
	var has_record := false
	for toy in crafted_toys:
		if str(toy.get("visual_id", "")) == visual_id:
			has_record = true
			break
	if not has_record:
		crafted_toys.append(record.duplicate(true))
	return _spawn_crafted_toy(
		str(record.get("color", "e88da8")),
		str(record.get("quality", "Простое")),
		str(record.get("name", "Вязаная игрушка")),
		str(record.get("recipe_id", "plush_cat")),
		visual_id
	) as StaticBody3D


func _on_network_toy_ownership_changed(peer_id: int, toy_record: Dictionary, is_held: bool) -> void:
	var visual_id := str(toy_record.get("visual_id", ""))
	if visual_id.is_empty():
		return
	var table_visual := _find_crafted_toy_visual(visual_id)
	var owner_proxy := network_players_root.get_node_or_null("RemotePlayer_%d" % peer_id) if network_players_root != null else null
	if owner_proxy != null and owner_proxy.has_method("set_network_held_toy"):
		owner_proxy.call("set_network_held_toy", toy_record if is_held else {})
	if is_held:
		if table_visual != null:
			table_visual.visible = false
			table_visual.collision_layer = 0
			var pickup_shape := table_visual.get_node_or_null("PickupCollider") as CollisionShape3D
			if pickup_shape != null:
				pickup_shape.set_deferred("disabled", true)
		if peer_id == NetworkManager.get_local_peer_id():
			var local_visual := _ensure_local_toy_visual(toy_record)
			held_toy_visual_id = visual_id
			if local_visual != null:
				local_visual.visible = true
				_attach_crafted_toy_to_hand(local_visual)
			_play_character_action("pickup")
			_show_message("Ты взял «%s»." % str(toy_record.get("name", "игрушку")))
		else:
			var remote_player := network_players_root.get_node_or_null("RemotePlayer_%d" % peer_id) if network_players_root != null else null
			if remote_player != null and remote_player.has_method("set_network_held_toy"):
				remote_player.call("set_network_held_toy", toy_record)
	else:
		var remote_player := network_players_root.get_node_or_null("RemotePlayer_%d" % peer_id) if network_players_root != null else null
		if remote_player != null and remote_player.has_method("set_network_held_toy"):
			remote_player.call("set_network_held_toy", {})
		if peer_id == NetworkManager.get_local_peer_id():
			var local_visual := held_toy_visual
			if local_visual == null or not is_instance_valid(local_visual):
				local_visual = _ensure_local_toy_visual(toy_record)
			if local_visual != null:
				local_visual.reparent(self, false)
				local_visual.position = _get_toy_display_position(visual_id)
				local_visual.rotation = Vector3.ZERO
				local_visual.scale = Vector3.ONE
				local_visual.visible = true
				local_visual.collision_layer = 2
				var pickup_shape := local_visual.get_node_or_null("PickupCollider") as CollisionShape3D
				if pickup_shape != null:
					pickup_shape.set_deferred("disabled", false)
			held_toy_visual_id = ""
			held_toy_visual = null
			_play_character_action("place")
			_show_message("Игрушка возвращена на общий стол.")
		else:
			var returned_visual := table_visual if table_visual != null else _ensure_local_toy_visual(toy_record)
			if returned_visual != null:
				returned_visual.reparent(self, false)
				returned_visual.position = _get_toy_display_position(visual_id)
				returned_visual.rotation = Vector3.ZERO
				returned_visual.scale = Vector3.ONE
				returned_visual.visible = true
				returned_visual.collision_layer = 2
				var pickup_shape := returned_visual.get_node_or_null("PickupCollider") as CollisionShape3D
				if pickup_shape != null:
					pickup_shape.set_deferred("disabled", false)
	if NetworkManager.is_host():
		call_deferred("_save_game")


func _on_network_toy_action_rejected(peer_id: int, reason: String) -> void:
	if peer_id == NetworkManager.get_local_peer_id():
		_show_message(reason)


func _on_network_rest_action_rejected(reason: String) -> void:
	if player != null and (player.is_seated or player.is_sleeping):
		player.leave_resting_place()
	_show_message(reason)


func _on_network_player_motion_received(peer_id: int, state: Dictionary) -> void:
	if not NetworkManager.is_host() or network_players_root == null:
		return
	var remote_player := network_players_root.get_node_or_null("RemotePlayer_%d" % peer_id) as Node3D
	if remote_player == null:
		return
	remote_player.set("network_position", state.get("position", remote_player.get("network_position")))
	remote_player.set("network_yaw", float(state.get("yaw", 0.0)))
	remote_player.set("network_head_pitch", float(state.get("head_pitch", 0.0)))
	remote_player.set("network_move_speed", float(state.get("move_speed", 0.0)))
	remote_player.set("network_is_crouching", bool(state.get("is_crouching", false)))
	remote_player.set("network_is_seated", bool(state.get("is_seated", false)))
	remote_player.set("network_is_sleeping", bool(state.get("is_sleeping", false)))
	remote_player.set("network_is_crafting", bool(state.get("is_crafting", false)))
	remote_player.set("network_is_grounded", bool(state.get("is_grounded", true)))


func _sync_local_network_avatar() -> void:
	if not NetworkManager.is_session_active() or network_players_root == null or player == null:
		return
	var local_proxy := network_players_root.get_node_or_null("RemotePlayer_%d" % NetworkManager.get_local_peer_id()) as Node3D
	if local_proxy == null:
		return

	var motion_state := {
		"position": player.global_position,
		"yaw": player.rotation.y,
		"head_pitch": player.head.rotation.x,
		"move_speed": Vector2(player.velocity.x, player.velocity.z).length(),
		"is_crouching": player.is_crouching,
		"is_seated": player.is_seated,
		"is_sleeping": player.is_sleeping,
		"is_crafting": crafting_open,
		"is_grounded": player.is_on_floor()
	}
	if NetworkManager.is_host():
		_on_network_player_motion_received(NetworkManager.get_local_peer_id(), motion_state)
	elif NetworkManager.is_client():
		NetworkManager.submit_local_motion(motion_state)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HUD"
	add_child(canvas)

	economy_label = Label.new()
	economy_label.name = "EconomyLabel"
	economy_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	economy_label.offset_left = -350
	economy_label.offset_right = -18
	economy_label.offset_top = 14
	economy_label.offset_bottom = 116
	economy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	economy_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	economy_label.add_theme_font_size_override("font_size", 14)
	economy_label.add_theme_color_override("font_color", Color(1.0, 0.93, 0.82))
	economy_label.add_theme_color_override("font_shadow_color", Color(0.15, 0.1, 0.1, 0.8))
	economy_label.add_theme_constant_override("shadow_offset_x", 2)
	economy_label.add_theme_constant_override("shadow_offset_y", 2)
	canvas.add_child(economy_label)
	day_status_label = Label.new()
	day_status_label.name = "DayNightStatusLabel"
	day_status_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	day_status_label.offset_left = 18
	day_status_label.offset_right = 210
	day_status_label.offset_top = 16
	day_status_label.offset_bottom = 44
	day_status_label.add_theme_font_size_override("font_size", 18)
	day_status_label.add_theme_color_override("font_shadow_color", Color(0.12, 0.10, 0.16, 0.85))
	day_status_label.add_theme_constant_override("shadow_offset_x", 2)
	day_status_label.add_theme_constant_override("shadow_offset_y", 2)
	canvas.add_child(day_status_label)
	order_history_label = Label.new()
	order_history_label.name = "OrderHistoryLabel"
	order_history_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	order_history_label.offset_left = -340
	order_history_label.offset_right = -22
	order_history_label.offset_top = 132
	order_history_label.offset_bottom = 270
	order_history_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	order_history_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	order_history_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	order_history_label.add_theme_font_size_override("font_size", 14)
	order_history_label.add_theme_color_override("font_color", Color(1.0, 0.91, 0.79))
	order_history_label.add_theme_color_override("font_shadow_color", Color(0.15, 0.1, 0.1, 0.8))
	order_history_label.add_theme_constant_override("shadow_offset_x", 2)
	order_history_label.add_theme_constant_override("shadow_offset_y", 2)
	canvas.add_child(order_history_label)
	_build_story_tracker(canvas)

	customer_timer_hud_label = Label.new()
	customer_timer_hud_label.name = "CustomerTimerLabel"
	customer_timer_hud_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	customer_timer_hud_label.offset_left = -190
	customer_timer_hud_label.offset_right = 190
	customer_timer_hud_label.offset_top = 40
	customer_timer_hud_label.offset_bottom = 68
	customer_timer_hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	customer_timer_hud_label.add_theme_font_size_override("font_size", 18)
	customer_timer_hud_label.add_theme_color_override("font_color", Color(1.0, 0.91, 0.69))
	customer_timer_hud_label.add_theme_color_override("font_shadow_color", Color(0.15, 0.1, 0.1, 0.85))
	customer_timer_hud_label.add_theme_constant_override("shadow_offset_x", 2)
	customer_timer_hud_label.add_theme_constant_override("shadow_offset_y", 2)
	customer_timer_hud_label.visible = false
	canvas.add_child(customer_timer_hud_label)
	_update_economy_ui()
	_update_order_history_ui()
	_update_order_queue_ui()
	_update_customer_timer_display()
	_update_day_night_visuals()
	_build_golden_story_panels()

	var crosshair := Label.new()
	crosshair.text = "+"
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-7, -17)
	crosshair.add_theme_font_size_override("font_size", 22)
	crosshair.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))
	canvas.add_child(crosshair)

	prompt_label = Label.new()
	prompt_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	prompt_label.offset_left = 20
	prompt_label.offset_right = -20
	prompt_label.offset_top = -86
	prompt_label.offset_bottom = -48
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 18)
	prompt_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.83))
	canvas.add_child(prompt_label)

	message_label = Label.new()
	message_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	message_label.offset_left = 90
	message_label.offset_right = -90
	message_label.offset_top = 58
	message_label.offset_bottom = 112
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 18)
	message_label.add_theme_color_override("font_color", Color(1.0, 0.87, 0.61))
	message_label.visible = false
	canvas.add_child(message_label)

	inventory_panel = _make_panel(
		canvas,
		"ИНВЕНТАРЬ",
		"Пряжа: 0 / 3 мотка",
		Vector2(540, 700)
	)
	var inventory_content := inventory_panel.get_node("Content") as VBoxContainer
	inventory_text_label = inventory_panel.get_node("Content/PanelBody") as Label
	inventory_text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inventory_text_label.add_theme_font_size_override("font_size", 15)
	var inventory_scroll := ScrollContainer.new()
	inventory_scroll.name = "InventoryScroll"
	inventory_scroll.custom_minimum_size = Vector2(450, 450)
	inventory_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inventory_content.add_child(inventory_scroll)
	inventory_slots = GridContainer.new()
	inventory_slots.name = "YarnSlots"
	inventory_slots.columns = 4
	inventory_slots.add_theme_constant_override("h_separation", 10)
	inventory_slots.add_theme_constant_override("v_separation", 10)
	inventory_scroll.add_child(inventory_slots)
	for slot_index in range(16):
		_add_inventory_ui_slot(slot_index)

	craft_panel = _make_panel(
		canvas,
		"ВЯЖЕМ КОТИКА",
		"Выбери изделие и цвет пряжи.",
		Vector2(720, 600)
	)
	var craft_content := craft_panel.get_node("Content") as VBoxContainer
	craft_content.add_theme_constant_override("separation", 10)
	craft_status_label = craft_panel.get_node("Content/PanelBody") as Label
	craft_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	craft_status_label.add_theme_font_size_override("font_size", 15)

	var yarn_select_label := Label.new()
	yarn_select_label.text = "Выбери цвет пряжи:"
	yarn_select_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	craft_content.add_child(yarn_select_label)

	craft_yarn_option = OptionButton.new()
	craft_yarn_option.custom_minimum_size = Vector2(300, 42)
	craft_yarn_option.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	craft_yarn_option.item_selected.connect(_on_craft_color_selected)
	craft_content.add_child(craft_yarn_option)

	var recipe_label := Label.new()
	recipe_label.text = "Выбери изделие:"
	recipe_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	craft_content.add_child(recipe_label)

	craft_recipe_option = OptionButton.new()
	craft_recipe_option.custom_minimum_size = Vector2(340, 42)
	craft_recipe_option.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	craft_recipe_option.item_selected.connect(_on_craft_recipe_selected)
	craft_content.add_child(craft_recipe_option)

	craft_timing_hint = Label.new()
	craft_timing_hint.name = "CraftTimingHint"
	craft_timing_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	craft_timing_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	craft_timing_hint.add_theme_font_size_override("font_size", 14)
	craft_content.add_child(craft_timing_hint)
	_update_precision_hint()

	craft_meter = ProgressBar.new()
	craft_meter.min_value = 0.0
	craft_meter.max_value = 1.0
	craft_meter.value = 0.0
	craft_meter.show_percentage = false
	craft_meter.custom_minimum_size = Vector2(420, 24)
	craft_meter.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var meter_background := StyleBoxFlat.new()
	meter_background.bg_color = Color(0.16, 0.13, 0.15)
	meter_background.set_corner_radius_all(8)
	craft_meter.add_theme_stylebox_override("background", meter_background)
	var meter_fill := StyleBoxFlat.new()
	meter_fill.bg_color = Color(0.91, 0.53, 0.40)
	meter_fill.set_corner_radius_all(8)
	craft_meter.add_theme_stylebox_override("fill", meter_fill)
	craft_content.add_child(craft_meter)

	craft_progress_label = Label.new()
	craft_progress_label.text = "Петель: 0 / %d   •   Точные попадания: 0" % craft_loop_target
	craft_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	craft_progress_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	craft_progress_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	craft_progress_label.custom_minimum_size = Vector2(0, 82)
	craft_progress_label.add_theme_font_size_override("font_size", 15)
	craft_content.add_child(craft_progress_label)

	craft_button = Button.new()
	craft_button.text = "Сделать петлю"
	craft_button.custom_minimum_size = Vector2(300, 48)
	craft_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	craft_button.pressed.connect(_craft_stitch)
	craft_content.add_child(craft_button)

	var close_craft_button := Button.new()
	close_craft_button.text = "Закончить вязание"
	close_craft_button.custom_minimum_size = Vector2(300, 40)
	close_craft_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_craft_button.pressed.connect(_close_crafting)
	craft_content.add_child(close_craft_button)

	pause_panel = PanelContainer.new()
	pause_panel.name = "PausePanel"
	pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	pause_panel.position = Vector2(-190, -205)
	pause_panel.custom_minimum_size = Vector2(380, 470)
	pause_panel.visible = false
	pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.add_theme_stylebox_override("panel", _make_panel_style())
	canvas.add_child(pause_panel)

	var pause_box := VBoxContainer.new()
	pause_box.name = "PauseContent"
	pause_box.add_theme_constant_override("separation", 12)
	pause_panel.add_child(pause_box)

	var pause_title := Label.new()
	pause_title.text = "ПАУЗА"
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_title.add_theme_font_size_override("font_size", 28)
	pause_box.add_child(pause_title)

	var resume_button := Button.new()
	resume_button.text = "Продолжить"
	resume_button.custom_minimum_size.y = 42
	resume_button.pressed.connect(_toggle_pause)
	pause_box.add_child(resume_button)

	var save_button := Button.new()
	save_button.text = "Сохранить игру"
	save_button.custom_minimum_size.y = 42
	save_button.pressed.connect(_save_from_pause)
	pause_box.add_child(save_button)

	var menu_button := Button.new()
	menu_button.text = "Главное меню"
	menu_button.custom_minimum_size.y = 42
	menu_button.pressed.connect(_return_to_main_menu)
	pause_box.add_child(menu_button)

	var pause_settings_button := Button.new()
	pause_settings_button.name = "PauseSettingsButton"
	pause_settings_button.text = "Настройки"
	pause_settings_button.custom_minimum_size.y = 42
	pause_settings_button.pressed.connect(_open_settings.bind("pause"))
	pause_box.add_child(pause_settings_button)

	var quit_button := Button.new()
	quit_button.text = "Выйти из игры"
	quit_button.custom_minimum_size.y = 42
	quit_button.pressed.connect(func() -> void:
		_save_game()
		get_tree().quit()
	)
	pause_box.add_child(quit_button)

	shop_upgrades_panel = _make_panel(canvas, "МАГАЗИН", "", Vector2(610, 690))
	var upgrades_content := shop_upgrades_panel.get_node("Content") as VBoxContainer
	waiting_area_button = Button.new()
	waiting_area_button.custom_minimum_size = Vector2(470, 48)
	waiting_area_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	waiting_area_button.pressed.connect(_show_upgrade_details.bind("waiting_area"))
	upgrades_content.add_child(waiting_area_button)
	showcase_button = Button.new()
	showcase_button.custom_minimum_size = Vector2(470, 48)
	showcase_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	showcase_button.pressed.connect(_show_upgrade_details.bind("showcase"))
	upgrades_content.add_child(showcase_button)
	precision_hook_button = Button.new()
	precision_hook_button.custom_minimum_size = Vector2(470, 48)
	precision_hook_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	precision_hook_button.pressed.connect(_show_upgrade_details.bind("hook"))
	upgrades_content.add_child(precision_hook_button)
	crochet_lamp_button = Button.new()
	crochet_lamp_button.custom_minimum_size = Vector2(470, 48)
	crochet_lamp_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	crochet_lamp_button.pressed.connect(_show_upgrade_details.bind("crochet_lamp"))
	upgrades_content.add_child(crochet_lamp_button)
	workshop_upgrade_button = Button.new()
	workshop_upgrade_button.custom_minimum_size = Vector2(470, 48)
	workshop_upgrade_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	workshop_upgrade_button.pressed.connect(_show_upgrade_details.bind("workshop"))
	upgrades_content.add_child(workshop_upgrade_button)
	inventory_upgrade_button = Button.new()
	inventory_upgrade_button.custom_minimum_size = Vector2(470, 48)
	inventory_upgrade_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	inventory_upgrade_button.pressed.connect(_show_upgrade_details.bind("inventory"))
	upgrades_content.add_child(inventory_upgrade_button)
	var close_upgrades_button := Button.new()
	close_upgrades_button.text = "Закрыть магазин (Esc)"
	close_upgrades_button.custom_minimum_size = Vector2(340, 40)
	close_upgrades_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_upgrades_button.pressed.connect(_toggle_shop_upgrades)
	upgrades_content.add_child(close_upgrades_button)
	_update_shop_upgrades_ui()

	upgrade_detail_panel = _make_panel(canvas, "УЛУЧШЕНИЕ", "", Vector2(560, 470))
	var detail_content := upgrade_detail_panel.get_node("Content") as VBoxContainer
	upgrade_detail_title = detail_content.get_child(0) as Label
	upgrade_detail_title.name = "UpgradeDetailTitle"
	upgrade_detail_description = detail_content.get_child(1) as Label
	upgrade_detail_description.name = "UpgradeDetailDescription"
	upgrade_detail_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	upgrade_detail_description.custom_minimum_size.y = 78
	upgrade_detail_price = Label.new()
	upgrade_detail_price.name = "UpgradeDetailPrice"
	upgrade_detail_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	upgrade_detail_price.add_theme_font_size_override("font_size", 17)
	detail_content.add_child(upgrade_detail_price)
	upgrade_detail_status = Label.new()
	upgrade_detail_status.name = "UpgradeDetailStatus"
	upgrade_detail_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	upgrade_detail_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_content.add_child(upgrade_detail_status)
	upgrade_detail_buy_button = Button.new()
	upgrade_detail_buy_button.name = "UpgradeDetailBuyButton"
	upgrade_detail_buy_button.custom_minimum_size = Vector2(330, 48)
	upgrade_detail_buy_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	upgrade_detail_buy_button.pressed.connect(_buy_selected_upgrade)
	detail_content.add_child(upgrade_detail_buy_button)
	var detail_close_button := Button.new()
	detail_close_button.name = "UpgradeDetailCloseButton"
	detail_close_button.text = "Закрыть"
	detail_close_button.custom_minimum_size = Vector2(250, 42)
	detail_close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	detail_close_button.pressed.connect(_close_upgrade_details)
	detail_content.add_child(detail_close_button)

	developer_panel = _make_panel(canvas, "РЕЖИМ РАЗРАБОТЧИКА", "F3 — открыть или закрыть. Панель доступна только во время игры.", Vector2(500, 680))
	developer_panel.name = "DeveloperPanel"
	var developer_content := developer_panel.get_node("Content") as VBoxContainer
	developer_panel_body = developer_panel.get_node("Content/PanelBody") as Label
	developer_panel_body.text = "Инструменты тестирования: деньги, репутация, схемы, пряжа и таймер котика."
	developer_infinite_inventory_toggle = CheckButton.new()
	developer_infinite_inventory_toggle.name = "InfiniteInventoryToggle"
	developer_infinite_inventory_toggle.text = "Бесконечный инвентарь"
	developer_infinite_inventory_toggle.tooltip_text = "Снимает ограничение на количество переносимых мотков. Пряжа по-прежнему расходуется при вязании."
	developer_infinite_inventory_toggle.button_pressed = infinite_inventory_enabled
	developer_infinite_inventory_toggle.toggled.connect(_set_developer_infinite_inventory)
	developer_content.add_child(developer_infinite_inventory_toggle)
	var developer_button_texts: Array[String] = [
		"Выдать 1 000 монет",
		"Выдать 100 репутации",
		"Выдать 10 000 монет и 1 000 репутации",
		"Открыть все схемы вязания",
		"Заполнить рюкзак пряжей",
		"Котик уйдёт через 5 секунд",
		"Вызвать следующего котика"
	]
	var developer_button_actions: Array[Callable] = [
		Callable(self, "_developer_grant").bind(1000, 0),
		Callable(self, "_developer_grant").bind(0, 100),
		Callable(self, "_developer_grant").bind(10000, 1000),
		Callable(self, "_developer_unlock_all_recipes"),
		Callable(self, "_developer_refill_yarn"),
		Callable(self, "_developer_test_customer_timeout"),
		Callable(self, "_developer_spawn_customer")
	]
	for dev_index in range(developer_button_actions.size()):
		var dev_button := Button.new()
		dev_button.text = developer_button_texts[dev_index]
		dev_button.custom_minimum_size = Vector2(430, 42)
		dev_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		dev_button.pressed.connect(developer_button_actions[dev_index])
		developer_content.add_child(dev_button)
	var close_developer_button := Button.new()
	close_developer_button.text = "Закрыть (F3 / Esc)"
	close_developer_button.custom_minimum_size = Vector2(320, 40)
	close_developer_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_developer_button.pressed.connect(_toggle_developer_mode)
	developer_content.add_child(close_developer_button)

	main_menu_panel = Control.new()
	main_menu_panel.name = "MainMenuPanel"
	main_menu_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_menu_panel.offset_left = 0
	main_menu_panel.offset_top = 0
	main_menu_panel.offset_right = 0
	main_menu_panel.offset_bottom = 0
	main_menu_panel.visible = false
	main_menu_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	canvas.add_child(main_menu_panel)

	var menu_scene_container := SubViewportContainer.new()
	menu_scene_container.name = "MenuScene3D"
	menu_scene_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_scene_container.offset_left = 0
	menu_scene_container.offset_top = 0
	menu_scene_container.offset_right = 0
	menu_scene_container.offset_bottom = 0
	menu_scene_container.stretch = true
	menu_scene_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_menu_panel.add_child(menu_scene_container)

	var menu_viewport := SubViewport.new()
	menu_viewport.name = "MenuViewport"
	menu_viewport.size = Vector2i(1600, 900)
	# Keep the decorative menu shop in its own 3D world, never in the playable workshop.
	menu_viewport.own_world_3d = true
	menu_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	menu_viewport.process_mode = Node.PROCESS_MODE_ALWAYS
	menu_viewport.msaa_3d = Viewport.MSAA_4X
	menu_scene_container.add_child(menu_viewport)
	_build_main_menu_scene(menu_viewport)

	# Illustrated title screen; the 3D scene remains available as a fallback.
	var menu_background := TextureRect.new()
	menu_background.name = "MenuIllustrationBackground"
	menu_background.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_background.offset_left = 0
	menu_background.offset_top = 0
	menu_background.offset_right = 0
	menu_background.offset_bottom = 0
	menu_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	menu_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	menu_background.texture = load("res://assets/menu_background.svg") as Texture2D
	main_menu_panel.add_child(menu_background)
	if menu_background.texture != null:
		menu_scene_container.visible = false
		menu_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

	var menu_card := PanelContainer.new()
	menu_card.name = "MenuCard"
	menu_card.position = Vector2(42, 34)
	menu_card.size = Vector2(480, 680)
	menu_card.add_theme_stylebox_override("panel", _make_menu_card_style())
	main_menu_panel.add_child(menu_card)

	var menu_box := VBoxContainer.new()
	menu_box.name = "MenuButtons"
	menu_box.add_theme_constant_override("separation", 11)
	menu_card.add_child(menu_box)

	var menu_title := Label.new()
	menu_title.text = GAME_TITLE
	menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_title.add_theme_font_size_override("font_size", 46)
	menu_title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.62))
	menu_title.add_theme_color_override("font_shadow_color", Color(0.10, 0.07, 0.09, 0.95))
	menu_title.add_theme_constant_override("shadow_offset_x", 3)
	menu_title.add_theme_constant_override("shadow_offset_y", 3)
	menu_box.add_child(menu_title)

	var menu_subtitle := Label.new()
	menu_subtitle.text = "ИГРА О ПРЯЖЕ, ИГРУШКАХ И КОТИКАХ"
	menu_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_subtitle.add_theme_font_size_override("font_size", 20)
	menu_subtitle.add_theme_color_override("font_color", Color(1.0, 0.91, 0.79))
	menu_box.add_child(menu_subtitle)

	var menu_description := Label.new()
	menu_description.text = "Собирай пряжу, вяжи игрушки и радуй котиков"
	menu_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_description.add_theme_font_size_override("font_size", 14)
	menu_description.add_theme_color_override("font_color", Color(0.95, 0.87, 0.80))
	menu_box.add_child(menu_description)

	var menu_spacer := Control.new()
	menu_spacer.custom_minimum_size.y = 10
	menu_box.add_child(menu_spacer)

	_add_menu_button(menu_box, "НОВАЯ ИГРА", _start_new_game)
	continue_button = _add_menu_button(
		menu_box,
		"ПРОДОЛЖИТЬ",
		_continue_game,
		FileAccess.file_exists(SAVE_PATH)
	)
	_add_menu_button(menu_box, "МУЛЬТИПЛЕЕР", _open_multiplayer_lobby)
	_add_menu_button(menu_box, "НАСТРОЙКИ", _open_settings.bind("menu"))
	_add_menu_button(menu_box, "ПЕРСОНАЖ", _open_character_editor_from_menu)
	_add_menu_button(menu_box, "ВЫХОД", func() -> void: get_tree().quit())

	menu_notice_label = Label.new()
	menu_notice_label.name = "MenuNotice"
	menu_notice_label.custom_minimum_size.y = 42
	menu_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_notice_label.add_theme_font_size_override("font_size", 13)
	menu_notice_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.66))
	menu_notice_label.visible = false
	menu_box.add_child(menu_notice_label)
	_build_character_editor(canvas)
	_build_settings_panel(canvas)
	_connect_ui_sound_hooks(canvas)
	_build_multiplayer_lobby()




func _build_multiplayer_lobby() -> void:
	multiplayer_panel = PanelContainer.new()
	multiplayer_panel.name = "MultiplayerPanel"
	multiplayer_panel.set_anchors_preset(Control.PRESET_CENTER)
	multiplayer_panel.offset_left = -300
	multiplayer_panel.offset_top = -380
	multiplayer_panel.offset_right = 300
	multiplayer_panel.offset_bottom = 380
	multiplayer_panel.custom_minimum_size = Vector2(600, 760)
	multiplayer_panel.add_theme_stylebox_override("panel", _make_menu_card_style())
	multiplayer_panel.visible = false
	multiplayer_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	main_menu_panel.add_child(multiplayer_panel)

	var content := VBoxContainer.new()
	content.name = "MultiplayerContent"
	content.add_theme_constant_override("separation", 9)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	multiplayer_panel.add_child(content)

	var title := Label.new()
	title.name = "MultiplayerTitle"
	title.text = "СОВМЕСТНАЯ МАСТЕРСКАЯ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.62))
	content.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "До 4 игроков • порт 2456"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.add_theme_color_override("font_color", Color(1.0, 0.91, 0.79))
	content.add_child(subtitle)

	multiplayer_status_label = Label.new()
	multiplayer_status_label.name = "RoomStatus"
	multiplayer_status_label.text = "Одиночная игра. Создай комнату или введи адрес друга."
	multiplayer_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	multiplayer_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	multiplayer_status_label.custom_minimum_size.y = 44
	multiplayer_status_label.add_theme_font_size_override("font_size", 15)
	multiplayer_status_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.66))
	content.add_child(multiplayer_status_label)

	multiplayer_host_button = Button.new()
	multiplayer_host_button.name = "HostRoomButton"
	multiplayer_host_button.text = "СОЗДАТЬ КОМНАТУ"
	multiplayer_host_button.custom_minimum_size = Vector2(480, 46)
	multiplayer_host_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	multiplayer_host_button.pressed.connect(_on_multiplayer_host_pressed)
	_style_lobby_button(multiplayer_host_button)
	content.add_child(multiplayer_host_button)

	var address_label := Label.new()
	address_label.text = "Адрес комнаты друга"
	address_label.add_theme_font_size_override("font_size", 15)
	address_label.add_theme_color_override("font_color", Color(1.0, 0.91, 0.79))
	content.add_child(address_label)

	multiplayer_address_input = LineEdit.new()
	multiplayer_address_input.name = "RoomAddressInput"
	multiplayer_address_input.placeholder_text = "Например, 192.168.1.25"
	multiplayer_address_input.custom_minimum_size = Vector2(480, 42)
	multiplayer_address_input.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	multiplayer_address_input.clear_button_enabled = true
	multiplayer_address_input.max_length = 128
	content.add_child(multiplayer_address_input)

	multiplayer_join_button = Button.new()
	multiplayer_join_button.name = "JoinRoomButton"
	multiplayer_join_button.text = "ПОДКЛЮЧИТЬСЯ"
	multiplayer_join_button.custom_minimum_size = Vector2(480, 46)
	multiplayer_join_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	multiplayer_join_button.pressed.connect(_on_multiplayer_join_pressed)
	_style_lobby_button(multiplayer_join_button)
	content.add_child(multiplayer_join_button)

	multiplayer_address_hint_label = Label.new()
	multiplayer_address_hint_label.name = "RoomAddressHint"
	multiplayer_address_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	multiplayer_address_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	multiplayer_address_hint_label.custom_minimum_size.y = 40
	multiplayer_address_hint_label.add_theme_font_size_override("font_size", 12)
	multiplayer_address_hint_label.add_theme_color_override("font_color", Color(0.90, 0.82, 0.73))
	content.add_child(multiplayer_address_hint_label)

	var players_title := Label.new()
	players_title.text = "ИГРОКИ В КОМНАТЕ"
	players_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	players_title.add_theme_font_size_override("font_size", 20)
	players_title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.62))
	content.add_child(players_title)

	multiplayer_players_label = Label.new()
	multiplayer_players_label.name = "RoomPlayers"
	multiplayer_players_label.custom_minimum_size = Vector2(480, 66)
	multiplayer_players_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	multiplayer_players_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	multiplayer_players_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	multiplayer_players_label.add_theme_font_size_override("font_size", 16)
	multiplayer_players_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.84))
	content.add_child(multiplayer_players_label)

	multiplayer_enter_button = Button.new()
	multiplayer_enter_button.name = "EnterWorkshopButton"
	multiplayer_enter_button.text = "ВОЙТИ В МАСТЕРСКУЮ"
	multiplayer_enter_button.custom_minimum_size = Vector2(480, 48)
	multiplayer_enter_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	multiplayer_enter_button.pressed.connect(_on_multiplayer_enter_pressed)
	_style_lobby_button(multiplayer_enter_button)
	content.add_child(multiplayer_enter_button)

	multiplayer_disconnect_button = Button.new()
	multiplayer_disconnect_button.name = "DisconnectRoomButton"
	multiplayer_disconnect_button.text = "ОТКЛЮЧИТЬСЯ"
	multiplayer_disconnect_button.custom_minimum_size = Vector2(480, 40)
	multiplayer_disconnect_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	multiplayer_disconnect_button.pressed.connect(_on_multiplayer_disconnect_pressed)
	_style_lobby_button(multiplayer_disconnect_button)
	content.add_child(multiplayer_disconnect_button)

	var back_button := Button.new()
	back_button.name = "BackToMainMenuButton"
	back_button.text = "НАЗАД"
	back_button.custom_minimum_size = Vector2(300, 38)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back_button.pressed.connect(_close_multiplayer_lobby)
	_style_lobby_button(back_button)
	content.add_child(back_button)
	_refresh_multiplayer_lobby()


func _style_lobby_button(button: Button) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", Color(1.0, 0.94, 0.84))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.78, 0.47))
	button.add_theme_stylebox_override("normal", _make_menu_button_style(Color(0.31, 0.20, 0.20, 0.96), Color(0.78, 0.56, 0.39)))
	button.add_theme_stylebox_override("hover", _make_menu_button_style(Color(0.47, 0.27, 0.22, 0.99), Color(1.0, 0.80, 0.48)))
	button.add_theme_stylebox_override("pressed", _make_menu_button_style(Color(0.19, 0.13, 0.16, 0.99), Color(0.95, 0.68, 0.40)))


func _open_multiplayer_lobby() -> void:
	var menu_card := main_menu_panel.get_node_or_null("MenuCard") as Control
	if menu_card != null:
		menu_card.visible = false
	multiplayer_panel.visible = true
	_refresh_multiplayer_lobby()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_multiplayer_lobby() -> void:
	if multiplayer_panel != null:
		multiplayer_panel.visible = false
	var menu_card := main_menu_panel.get_node_or_null("MenuCard") as Control
	if menu_card != null:
		menu_card.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_multiplayer_host_pressed() -> void:
	var error := NetworkManager.host_game()
	if error != OK:
		multiplayer_last_status = "Не удалось создать комнату (код %d)." % error
	_refresh_multiplayer_lobby()


func _on_multiplayer_join_pressed() -> void:
	var address := multiplayer_address_input.text.strip_edges()
	if address.is_empty():
		multiplayer_last_status = "Сначала введи IP-адрес комнаты."
		_refresh_multiplayer_lobby()
		return
	var error := NetworkManager.join_game(address)
	if error != OK:
		multiplayer_last_status = "Не удалось начать подключение (код %d)." % error
	_refresh_multiplayer_lobby()


func _on_multiplayer_enter_pressed() -> void:
	if not NetworkManager.is_session_active():
		multiplayer_last_status = "Сначала создай комнату или подключись к ней."
		_refresh_multiplayer_lobby()
		return
	_enter_game()


func _on_multiplayer_disconnect_pressed() -> void:
	NetworkManager.disconnect_session("Ты отключился от комнаты.")
	_refresh_multiplayer_lobby()


func _on_network_status_changed(_state: int, message: String) -> void:
	multiplayer_last_status = message
	_refresh_multiplayer_lobby()


func _on_network_connection_error(message: String) -> void:
	multiplayer_last_status = message
	_refresh_multiplayer_lobby()


func _on_network_player_node_changed(_node: Node) -> void:
	_refresh_multiplayer_lobby()


func _refresh_multiplayer_lobby() -> void:
	if multiplayer_panel == null or multiplayer_status_label == null or multiplayer_players_label == null:
		return
	multiplayer_status_label.text = multiplayer_last_status
	multiplayer_host_button.disabled = NetworkManager.session_state != NetworkManager.SessionState.OFFLINE
	multiplayer_join_button.disabled = NetworkManager.session_state != NetworkManager.SessionState.OFFLINE
	multiplayer_address_input.editable = NetworkManager.session_state == NetworkManager.SessionState.OFFLINE
	multiplayer_enter_button.disabled = not NetworkManager.is_session_active()
	multiplayer_disconnect_button.disabled = NetworkManager.session_state == NetworkManager.SessionState.OFFLINE
	multiplayer_disconnect_button.visible = NetworkManager.session_state != NetworkManager.SessionState.OFFLINE

	var peer_ids: Array[int] = [NetworkManager.get_local_peer_id()]
	if network_players_root != null:
		for remote_node in network_players_root.get_children():
			var remote_id := int(remote_node.get("network_peer_id"))
			if not peer_ids.has(remote_id):
				peer_ids.append(remote_id)
	peer_ids.sort()
	multiplayer_players_label.text = "Игроки: %d/%d\n" % [maxi(NetworkManager.get_connected_peer_count(), peer_ids.size()), NetworkManager.MAX_TOTAL_PLAYERS]
	for peer_id in peer_ids:
		var role := "Хост" if peer_id == 1 else "Участник"
		var local_suffix := " — это ты" if peer_id == NetworkManager.get_local_peer_id() else ""
		multiplayer_players_label.text += "• Игрок %d — %s%s\n" % [peer_id, role, local_suffix]

	if NetworkManager.is_host():
		var addresses: PackedStringArray = NetworkManager.get_local_ipv4_addresses()
		if addresses.is_empty():
			multiplayer_address_hint_label.text = "Комната открыта на порту %d. Узнай локальный IP компьютера-хоста." % NetworkManager.DEFAULT_PORT
		else:
			multiplayer_address_hint_label.text = "Адрес для устройств в одной сети:\n%s:%d" % [", ".join(addresses), NetworkManager.DEFAULT_PORT]
	elif NetworkManager.is_client():
		multiplayer_address_hint_label.text = "Ты подключён к комнате. Игроки будут отображаться здесь."
	elif NetworkManager.session_state == NetworkManager.SessionState.CONNECTING:
		multiplayer_address_hint_label.text = "Ожидаем ответ от хоста..."
	else:
		multiplayer_address_hint_label.text = "В этой версии подключение работает через локальную сеть. Для игры через интернет позже добавим ретранслятор соединения."


func _build_character_editor(canvas: CanvasLayer) -> void:
	character_editor_panel = PanelContainer.new()
	character_editor_panel.name = "CharacterEditorPanel"
	character_editor_panel.set_anchors_preset(Control.PRESET_CENTER)
	character_editor_panel.offset_left = -560
	character_editor_panel.offset_top = -365
	character_editor_panel.offset_right = 560
	character_editor_panel.offset_bottom = 365
	character_editor_panel.custom_minimum_size = Vector2(1120, 730)
	character_editor_panel.add_theme_stylebox_override("panel", _make_panel_style())
	character_editor_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	character_editor_panel.visible = false
	canvas.add_child(character_editor_panel)

	var layout := HBoxContainer.new()
	layout.name = "CharacterEditorContent"
	layout.add_theme_constant_override("separation", 22)
	character_editor_panel.add_child(layout)

	var preview_container := SubViewportContainer.new()
	preview_container.name = "CharacterPreview"
	preview_container.custom_minimum_size = Vector2(520, 640)
	preview_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_container.stretch = true
	preview_container.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	preview_container.mouse_filter = Control.MOUSE_FILTER_STOP
	preview_container.gui_input.connect(_on_character_preview_gui_input)
	layout.add_child(preview_container)

	var preview_viewport := SubViewport.new()
	preview_viewport.name = "CharacterPreviewViewport"
	preview_viewport.size = Vector2i(520, 640)
	preview_viewport.own_world_3d = true
	preview_viewport.transparent_bg = false
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	preview_viewport.process_mode = Node.PROCESS_MODE_ALWAYS
	preview_container.add_child(preview_viewport)

	var preview_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.77, 0.72, 0.80)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(1.0, 0.87, 0.78)
	environment.ambient_light_energy = 0.85
	preview_environment.environment = environment
	preview_viewport.add_child(preview_environment)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-38.0, -24.0, 0.0)
	key_light.light_color = Color(1.0, 0.84, 0.70)
	key_light.light_energy = 1.15
	key_light.shadow_enabled = true
	preview_viewport.add_child(key_light)

	var fill_light := OmniLight3D.new()
	fill_light.position = Vector3(2.1, 2.6, -1.0)
	fill_light.light_color = Color(0.74, 0.82, 1.0)
	fill_light.light_energy = 0.65
	fill_light.omni_range = 5.0
	preview_viewport.add_child(fill_light)

	var preview_camera := Camera3D.new()
	preview_camera.name = "CharacterPreviewCamera"
	preview_camera.position = Vector3(0.0, 1.02, -3.05)
	preview_camera.fov = 42.0
	preview_camera.near = 0.05
	preview_camera.far = 30.0
	preview_viewport.add_child(preview_camera)
	preview_camera.look_at(Vector3(0.0, 0.98, 0.0), Vector3.UP)
	preview_camera.make_current()
	var preview_platform := MeshInstance3D.new()
	preview_platform.name = "CharacterPreviewPlatform"
	var platform_mesh := CylinderMesh.new()
	platform_mesh.top_radius = 0.72
	platform_mesh.bottom_radius = 0.72
	platform_mesh.height = 0.08
	platform_mesh.radial_segments = 48
	preview_platform.mesh = platform_mesh
	preview_platform.position = Vector3(0.0, -0.045, 0.0)
	var platform_material := StandardMaterial3D.new()
	platform_material.albedo_color = Color(0.65, 0.56, 0.70)
	platform_material.roughness = 0.9
	preview_platform.material_override = platform_material
	preview_viewport.add_child(preview_platform)

	character_preview_root = Node3D.new()
	character_preview_root.name = "CharacterPreviewRoot"
	preview_viewport.add_child(character_preview_root)

	var controls_scroll := ScrollContainer.new()
	controls_scroll.name = "CharacterControlsScroll"
	controls_scroll.custom_minimum_size = Vector2(520, 640)
	controls_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	controls_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(controls_scroll)

	var controls := VBoxContainer.new()
	controls.name = "CharacterControls"
	controls.custom_minimum_size = Vector2(500, 0)
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_theme_constant_override("separation", 11)
	controls_scroll.add_child(controls)

	var title := Label.new()
	title.text = "РЕДАКТОР ПЕРСОНАЖА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 27)
	title.add_theme_color_override("font_color", Color(0.96, 0.78, 0.55))
	controls.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Создай своего котика для мастерской"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.add_theme_color_override("font_color", Color(0.92, 0.86, 0.82))
	controls.add_child(subtitle)

	var gender_choices: Array[String] = ["Мужская моделька", "Женская моделька"]
	character_gender_option = _add_character_option(controls, "Модель", "CharacterGenderOption", gender_choices, 0, _on_character_gender_selected)
	var fur_choices: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_fur_names()
	character_fur_option = _add_character_option(controls, "Цвет шерсти", "CharacterFurOption", fur_choices, 0, _on_character_fur_selected)
	var hair_choices: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_hair_names()
	character_hair_option = _add_character_option(controls, "Причёска", "CharacterHairOption", hair_choices, 1, _on_character_hair_selected)
	var accessory_choices: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_accessory_names()
	character_accessory_option = _add_character_option(controls, "Аксессуар", "CharacterAccessoryOption", accessory_choices, 0, _on_character_accessory_selected)
	var outfit_choices: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_outfit_names()
	character_outfit_option = _add_character_option(controls, "Одежда", "CharacterOutfitOption", outfit_choices, 0, _on_character_outfit_selected)
	var pattern_choices: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_fur_pattern_names()
	character_pattern_option = _add_character_option(controls, "Рисунок шерсти", "CharacterFurPatternOption", pattern_choices, 0, _on_character_fur_pattern_selected)
	var eye_color_choices: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_eye_color_names()
	character_eye_color_option = _add_character_option(controls, "Цвет глаз", "CharacterEyeColorOption", eye_color_choices, 0, _on_character_eye_color_selected)
	var eye_shape_choices: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_eye_shape_names()
	character_eye_shape_option = _add_character_option(controls, "Форма глаз", "CharacterEyeShapeOption", eye_shape_choices, 0, _on_character_eye_shape_selected)
	var pupil_shape_choices: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_pupil_shape_names()
	character_pupil_shape_option = _add_character_option(controls, "Форма зрачков", "CharacterPupilShapeOption", pupil_shape_choices, 1, _on_character_pupil_shape_selected)
	var tail_style_choices: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_tail_style_names()
	character_tail_style_option = _add_character_option(controls, "Форма хвоста", "CharacterTailStyleOption", tail_style_choices, 0, _on_character_tail_style_selected)

	var hint := Label.new()
	hint.text = "Потяни мышью по модели, чтобы рассмотреть её со всех сторон. Изменения сохраняются автоматически."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.80, 0.74, 0.72))
	controls.add_child(hint)

	character_editor_status = Label.new()
	character_editor_status.name = "CharacterEditorStatus"
	character_editor_status.text = "Образ готов к настройке."
	character_editor_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	character_editor_status.add_theme_color_override("font_color", Color(0.70, 0.88, 0.72))
	controls.add_child(character_editor_status)

	var save_button := Button.new()
	save_button.name = "SaveCharacterAppearance"
	save_button.text = "СОХРАНИТЬ ОБРАЗ"
	save_button.custom_minimum_size = Vector2(360, 48)
	save_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	save_button.pressed.connect(_save_character_appearance_from_button)
	controls.add_child(save_button)

	var close_button := Button.new()
	close_button.name = "CloseCharacterEditor"
	close_button.text = "ГОТОВО"
	close_button.custom_minimum_size = Vector2(360, 48)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(_close_character_editor)
	controls.add_child(close_button)

	_refresh_character_preview()


func _add_character_option(parent: VBoxContainer, label_text: String, node_name: String, choices: Array[String], selected_index: int, callback: Callable) -> OptionButton:
	var row := VBoxContainer.new()
	row.name = node_name + "Row"
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(1.0, 0.91, 0.79))
	row.add_child(label)
	var option := OptionButton.new()
	option.name = node_name
	option.custom_minimum_size = Vector2(440, 42)
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for choice in choices:
		option.add_item(choice)
	option.select(clampi(selected_index, 0, maxi(0, choices.size() - 1)))
	option.item_selected.connect(callback)
	row.add_child(option)
	return option


func _refresh_character_preview() -> void:
	if character_preview_root == null:
		return
	for child in character_preview_root.get_children():
		character_preview_root.remove_child(child)
		child.queue_free()
	character_preview_root.visible = true
	character_preview_model = CHARACTER_APPEARANCE_SCRIPT.create_character(character_preview_root, character_appearance, "CharacterPreviewModel")
	character_preview_model.visible = true
	character_preview_model.position = Vector3(0.0, 0.015, 0.0)
	character_preview_model.scale = Vector3(1.08, 1.08, 1.08)
	character_preview_model.rotation.y = character_preview_rotation_y


func _on_character_preview_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		character_preview_dragging = event.pressed
	elif event is InputEventMouseMotion and character_preview_dragging and character_preview_model != null:
		character_preview_rotation_y = wrapf(character_preview_rotation_y - event.relative.x * 0.012, -TAU, TAU)
		character_preview_model.rotation.y = character_preview_rotation_y


func _on_character_fur_pattern_selected(index: int) -> void:
	var pattern_ids: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_fur_pattern_ids()
	character_appearance["fur_pattern"] = pattern_ids[clampi(index, 0, pattern_ids.size() - 1)]
	_apply_character_appearance()


func _on_character_eye_color_selected(index: int) -> void:
	character_appearance["eye_color"] = clampi(index, 0, CHARACTER_APPEARANCE_SCRIPT.get_eye_color_names().size() - 1)
	_apply_character_appearance()


func _on_character_eye_shape_selected(index: int) -> void:
	var ids: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_eye_shape_ids()
	character_appearance["eye_shape"] = ids[clampi(index, 0, ids.size() - 1)]
	_apply_character_appearance()


func _on_character_pupil_shape_selected(index: int) -> void:
	var ids: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_pupil_shape_ids()
	character_appearance["pupil_shape"] = ids[clampi(index, 0, ids.size() - 1)]
	_apply_character_appearance()


func _on_character_tail_style_selected(index: int) -> void:
	var ids: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_tail_style_ids()
	character_appearance["tail_style"] = ids[clampi(index, 0, ids.size() - 1)]
	_apply_character_appearance()


func _on_character_outfit_selected(index: int) -> void:
	var outfit_ids: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_outfit_ids()
	character_appearance["outfit"] = outfit_ids[clampi(index, 0, outfit_ids.size() - 1)]
	_apply_character_appearance()


func _refresh_player_avatar() -> void:
	if player == null:
		return
	var old_avatar := player.get_node_or_null("CharacterAvatar")
	if old_avatar != null:
		player.remove_child(old_avatar)
		old_avatar.queue_free()
	var avatar: Node3D = CHARACTER_APPEARANCE_SCRIPT.create_character(player, character_appearance, "CharacterAvatar")
	# Render the full avatar on its own layer: first-person view stays clear while mirrors and other players see the model.
	avatar.visible = true
	_set_avatar_render_layers(avatar, 2)
	var first_person_camera := player.get_node_or_null("Head/Camera3D") as Camera3D
	if first_person_camera != null:
		first_person_camera.cull_mask = 5
	_set_scene_light_layers(self, 2 | 4)
	avatar.set_meta("character_appearance", character_appearance.duplicate(true))


func _set_avatar_render_layers(node: Node, layer_mask: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = layer_mask
	for child in node.get_children():
		_set_avatar_render_layers(child, layer_mask)


func _set_body_visual_layers(body: Node, layer_mask: int) -> void:
	for child in body.get_children():
		if child is VisualInstance3D:
			(child as VisualInstance3D).layers = layer_mask


func _set_scene_light_layers(node: Node, layer_mask: int) -> void:
	if node is Light3D:
		(node as Light3D).light_cull_mask |= layer_mask
	for child in node.get_children():
		_set_scene_light_layers(child, layer_mask)


func _open_character_editor_from_menu() -> void:
	_open_character_editor("menu")


func open_character_editor_from_mirror() -> void:
	if not in_main_menu:
		_open_character_editor("mirror")


func _open_character_editor(source: String) -> void:
	if character_editor_panel == null:
		return
	character_editor_source = source
	character_editor_open = true
	if settings_panel != null:
		settings_panel.visible = false
	if source == "menu":
		var menu_card := main_menu_panel.get_node_or_null("MenuCard") as Control
		if menu_card != null:
			menu_card.visible = false
	else:
		get_tree().paused = true
		if player != null:
			player.process_mode = Node.PROCESS_MODE_PAUSABLE
		pause_panel.visible = false
		inventory_panel.visible = false
		craft_panel.visible = false
	character_editor_panel.visible = true
	_refresh_character_preview()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_character_editor() -> void:
	if not character_editor_open:
		return
	_save_character_appearance()
	character_editor_open = false
	character_editor_panel.visible = false
	if character_editor_source == "menu":
		var menu_card := main_menu_panel.get_node_or_null("MenuCard") as Control
		if menu_card != null:
			menu_card.visible = true
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_save_game()


func _on_character_gender_selected(index: int) -> void:
	character_appearance["gender"] = "female" if index == 1 else "male"
	_apply_character_appearance()


func _on_character_fur_selected(index: int) -> void:
	character_appearance["fur_color"] = clampi(index, 0, CHARACTER_APPEARANCE_SCRIPT.get_fur_names().size() - 1)
	_apply_character_appearance()


func _on_character_hair_selected(index: int) -> void:
	var hair_ids: Array[String] = ["none", "tuft", "swept", "bun", "curls"]
	character_appearance["hairstyle"] = hair_ids[clampi(index, 0, hair_ids.size() - 1)]
	_apply_character_appearance()


func _on_character_accessory_selected(index: int) -> void:
	var accessory_ids: Array[String] = ["none", "bow", "glasses", "scarf", "flower"]
	character_appearance["accessory"] = accessory_ids[clampi(index, 0, accessory_ids.size() - 1)]
	_apply_character_appearance()


func _apply_character_appearance() -> void:
	_refresh_character_preview()
	_refresh_player_avatar()
	_save_character_appearance()
	NetworkManager.set_local_profile(character_appearance)
	if character_editor_status != null:
		character_editor_status.text = "Изменения сохранены."


func _load_character_appearance() -> void:
	character_appearance = CHARACTER_APPEARANCE_SCRIPT.get_default_appearance()
	var settings := ConfigFile.new()
	if settings.load(SETTINGS_PATH) != OK:
		return
	character_appearance["gender"] = str(settings.get_value("character", "gender", "male"))
	character_appearance["fur_color"] = clampi(int(settings.get_value("character", "fur_color", 0)), 0, CHARACTER_APPEARANCE_SCRIPT.get_fur_names().size() - 1)
	var hair_ids: Array[String] = ["none", "tuft", "swept", "bun", "curls"]
	var accessory_ids: Array[String] = ["none", "bow", "glasses", "scarf", "flower"]
	var outfit_ids: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_outfit_ids()
	var saved_hair := str(settings.get_value("character", "hairstyle", "tuft"))
	var saved_accessory := str(settings.get_value("character", "accessory", "none"))
	character_appearance["hairstyle"] = saved_hair if hair_ids.has(saved_hair) else "tuft"
	character_appearance["accessory"] = saved_accessory if accessory_ids.has(saved_accessory) else "none"
	var saved_outfit := str(settings.get_value("character", "outfit", "none"))
	character_appearance["outfit"] = saved_outfit if outfit_ids.has(saved_outfit) else "none"
	var pattern_ids: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_fur_pattern_ids()
	var saved_pattern := str(settings.get_value("character", "fur_pattern", "none"))
	character_appearance["fur_pattern"] = saved_pattern if pattern_ids.has(saved_pattern) else "none"
	character_appearance["eye_color"] = clampi(int(settings.get_value("character", "eye_color", 0)), 0, CHARACTER_APPEARANCE_SCRIPT.get_eye_color_names().size() - 1)
	var eye_shape_ids: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_eye_shape_ids()
	var saved_eye_shape := str(settings.get_value("character", "eye_shape", "round"))
	character_appearance["eye_shape"] = saved_eye_shape if eye_shape_ids.has(saved_eye_shape) else "round"
	var pupil_shape_ids: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_pupil_shape_ids()
	var saved_pupil_shape := str(settings.get_value("character", "pupil_shape", "vertical"))
	character_appearance["pupil_shape"] = saved_pupil_shape if pupil_shape_ids.has(saved_pupil_shape) else "vertical"
	var tail_style_ids: Array[String] = CHARACTER_APPEARANCE_SCRIPT.get_tail_style_ids()
	var saved_tail_style := str(settings.get_value("character", "tail_style", "curved"))
	character_appearance["tail_style"] = saved_tail_style if tail_style_ids.has(saved_tail_style) else "curved"
	if not ["male", "female"].has(str(character_appearance["gender"])):
		character_appearance["gender"] = "male"


func _save_character_appearance() -> void:
	var settings := ConfigFile.new()
	settings.load(SETTINGS_PATH)
	settings.set_value("character", "gender", str(character_appearance.get("gender", "male")))
	settings.set_value("character", "fur_color", int(character_appearance.get("fur_color", 0)))
	settings.set_value("character", "hairstyle", str(character_appearance.get("hairstyle", "tuft")))
	settings.set_value("character", "accessory", str(character_appearance.get("accessory", "none")))
	settings.set_value("character", "outfit", str(character_appearance.get("outfit", "none")))
	settings.set_value("character", "fur_pattern", str(character_appearance.get("fur_pattern", "none")))
	settings.set_value("character", "eye_color", int(character_appearance.get("eye_color", 0)))
	settings.set_value("character", "eye_shape", str(character_appearance.get("eye_shape", "round")))
	settings.set_value("character", "pupil_shape", str(character_appearance.get("pupil_shape", "vertical")))
	settings.set_value("character", "tail_style", str(character_appearance.get("tail_style", "curved")))
	var save_error := settings.save(SETTINGS_PATH)
	if save_error != OK:
		push_warning("Не удалось сохранить внешность персонажа: %s" % save_error)


func _save_character_appearance_from_button() -> void:
	_save_character_appearance()
	if character_editor_status != null:
		character_editor_status.text = "Образ сохранён!"


func _add_menu_button(parent: Node, button_text: String, action: Callable, enabled: bool = true) -> Button:
	var button := Button.new()
	button.name = button_text.replace(" ", "")
	button.text = button_text
	button.custom_minimum_size = Vector2(400, 56)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = not enabled
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_color_override("font_color", Color(1.0, 0.94, 0.84))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.78, 0.47))
	button.add_theme_color_override("font_disabled_color", Color(0.63, 0.57, 0.54))
	button.add_theme_stylebox_override("normal", _make_menu_button_style(Color(0.31, 0.20, 0.20, 0.96), Color(0.78, 0.56, 0.39)))
	button.add_theme_stylebox_override("hover", _make_menu_button_style(Color(0.47, 0.27, 0.22, 0.99), Color(1.0, 0.80, 0.48)))
	button.add_theme_stylebox_override("pressed", _make_menu_button_style(Color(0.19, 0.13, 0.16, 0.99), Color(0.95, 0.68, 0.40)))
	button.add_theme_stylebox_override("disabled", _make_menu_button_style(Color(0.20, 0.18, 0.19, 0.78), Color(0.47, 0.40, 0.37)))
	button.add_theme_stylebox_override("focus", _make_menu_button_style(Color(0.31, 0.20, 0.20, 0.96), Color(0.78, 0.56, 0.39)))
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _make_menu_button_style(background_color: Color, border_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background_color
	style.border_color = border_color
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func _make_menu_card_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.10, 0.14, 0.82)
	style.border_color = Color(0.84, 0.65, 0.46, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(20)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 24
	style.content_margin_bottom = 22
	return style


func _build_main_menu_scene(viewport: SubViewport) -> void:
	var world := Node3D.new()
	world.name = "MenuWorld"
	viewport.add_child(world)

	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.35, 0.27, 0.40)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(1.0, 0.78, 0.68)
	environment.ambient_light_energy = 0.75
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_environment.environment = environment
	world.add_child(world_environment)

	var sunlight := DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	sunlight.light_color = Color(1.0, 0.72, 0.55)
	sunlight.light_energy = 1.35
	sunlight.shadow_enabled = true
	world.add_child(sunlight)

	var fill_light := OmniLight3D.new()
	fill_light.position = Vector3(4.0, 6.0, 2.0)
	fill_light.light_color = Color(1.0, 0.78, 0.62)
	fill_light.light_energy = 1.4
	fill_light.omni_range = 16.0
	world.add_child(fill_light)

	var camera := Camera3D.new()
	camera.name = "MenuCamera"
	camera.position = Vector3(0.0, 7.4, 18.0)
	camera.fov = 43.0
	world.add_child(camera)
	camera.look_at(Vector3(2.1, 2.1, -1.2), Vector3.UP)
	camera.current = true

	_menu_add_box(world, "GardenGround", Vector3(0.0, -0.22, -1.0), Vector3(30.0, 0.4, 36.0), Color(0.39, 0.43, 0.35))
	_menu_add_box(world, "GardenPath", Vector3(0.0, 0.015, 6.8), Vector3(4.8, 0.04, 25.0), Color(0.58, 0.54, 0.49))
	for stone_index in range(13):
		var stone_z := 15.0 - float(stone_index) * 1.65
		_menu_add_box(world, "PathStone_%02d" % stone_index, Vector3(0.0, 0.05, stone_z), Vector3(3.7, 0.07, 1.28), Color(0.70, 0.63, 0.56))

	# Warm timber-and-plaster shop with a pitched roof and a striped awning.
	_menu_add_box(world, "ShopBody", Vector3(4.6, 2.2, -3.2), Vector3(8.7, 4.4, 5.6), Color(0.85, 0.66, 0.57))
	_menu_add_box(world, "ShopBaseTrim", Vector3(4.6, 0.42, -0.28), Vector3(8.9, 0.26, 0.28), Color(0.40, 0.23, 0.17))
	_menu_add_box(world, "ShopRoofLeft", Vector3(2.45, 4.67, -3.15), Vector3(5.2, 0.38, 6.5), Color(0.39, 0.20, 0.19), Vector3(0.0, 0.0, deg_to_rad(20.0)))
	_menu_add_box(world, "ShopRoofRight", Vector3(6.75, 4.67, -3.15), Vector3(5.2, 0.38, 6.5), Color(0.43, 0.22, 0.20), Vector3(0.0, 0.0, deg_to_rad(-20.0)))
	_menu_add_box(world, "ShopGable", Vector3(4.6, 4.85, -0.29), Vector3(3.5, 1.1, 0.25), Color(0.91, 0.73, 0.64))

	_menu_add_box(world, "ShopDoorFrame", Vector3(4.55, 1.48, -0.20), Vector3(1.65, 2.75, 0.22), Color(0.34, 0.21, 0.17))
	_menu_add_box(world, "ShopDoor", Vector3(4.55, 1.42, -0.05), Vector3(1.30, 2.55, 0.12), Color(0.61, 0.35, 0.25))
	_menu_add_box(world, "ShopDoorWindow", Vector3(4.55, 1.90, 0.025), Vector3(0.86, 1.15, 0.04), Color(0.97, 0.70, 0.45))
	_menu_add_sphere(world, "DoorHandle", Vector3(5.02, 1.28, 0.11), 0.09, Color(0.94, 0.72, 0.38))

	for side_x in [1.9, 7.25]:
		_menu_add_box(world, "ShopWindowFrame", Vector3(side_x, 2.12, -0.20), Vector3(2.0, 2.05, 0.24), Color(0.36, 0.22, 0.18))
		_menu_add_box(world, "ShopWindowGlass", Vector3(side_x, 2.12, -0.055), Vector3(1.73, 1.78, 0.05), Color(0.98, 0.74, 0.53))
		_menu_add_box(world, "ShopWindowSill", Vector3(side_x, 1.06, -0.18), Vector3(2.25, 0.16, 0.38), Color(0.42, 0.25, 0.18))
		for yarn_index in range(3):
			var yarn_x: float = float(side_x) - 0.53 + float(yarn_index) * 0.52
			_menu_add_sphere(world, "WindowYarn_%d_%d" % [int(side_x), yarn_index], Vector3(yarn_x, 1.62, 0.08), 0.22, [Color(0.89, 0.42, 0.52), Color(0.94, 0.71, 0.38), Color(0.43, 0.69, 0.70)][yarn_index])

	_menu_add_box(world, "AwningTop", Vector3(4.6, 3.22, 0.38), Vector3(8.8, 0.16, 1.1), Color(0.87, 0.48, 0.51))
	for stripe_index in range(9):
		var stripe_x := 0.55 + float(stripe_index) * 1.01
		_menu_add_box(world, "AwningStripe_%02d" % stripe_index, Vector3(stripe_x, 3.13, 0.42), Vector3(0.48, 0.08, 1.12), Color(0.97, 0.82, 0.68))
		_menu_add_box(world, "AwningValance_%02d" % stripe_index, Vector3(stripe_x, 2.99, 0.91), Vector3(0.49, 0.30, 0.16), Color(0.94, 0.57, 0.58) if stripe_index % 2 == 0 else Color(0.98, 0.85, 0.72))

	_menu_add_box(world, "ShopSignBoard", Vector3(4.6, 4.16, 0.28), Vector3(5.6, 1.02, 0.22), Color(0.35, 0.20, 0.15))
	var shop_sign := Label3D.new()
	shop_sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	shop_sign.text = "МУР-МОТОК"
	shop_sign.position = Vector3(4.6, 4.03, 0.42)
	shop_sign.font_size = 68
	shop_sign.outline_size = 10
	shop_sign.modulate = Color(1.0, 0.86, 0.62)
	shop_sign.outline_modulate = Color(0.18, 0.11, 0.09)
	world.add_child(shop_sign)

	var shop_subtitle := Label3D.new()
	shop_subtitle.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	shop_subtitle.text = "ПРЯЖА • ИГРУШКИ • УЮТ"
	shop_subtitle.position = Vector3(4.6, 3.55, 0.42)
	shop_subtitle.font_size = 24
	shop_subtitle.outline_size = 5
	shop_subtitle.modulate = Color(1.0, 0.91, 0.78)
	shop_subtitle.outline_modulate = Color(0.18, 0.11, 0.09)
	world.add_child(shop_subtitle)

	for light_x in [1.0, 8.1]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(light_x, 3.05, 0.72)
		lamp.light_color = Color(1.0, 0.64, 0.36)
		lamp.light_energy = 1.5
		lamp.omni_range = 5.5
		world.add_child(lamp)
		_menu_add_sphere(world, "ShopLamp", lamp.position, 0.19, Color(1.0, 0.79, 0.49))

	# Garden trees, a bench, flower beds, and baskets of yarn.
	_menu_add_tree(world, Vector3(-8.5, 0.0, -0.3), Color(0.33, 0.53, 0.38))
	_menu_add_tree(world, Vector3(11.0, 0.0, 0.9), Color(0.40, 0.59, 0.38))
	_menu_add_tree(world, Vector3(-11.0, 0.0, 7.5), Color(0.47, 0.59, 0.40))
	_menu_add_box(world, "BenchSeat", Vector3(-6.5, 0.67, 4.0), Vector3(3.0, 0.22, 0.72), Color(0.47, 0.28, 0.20))
	_menu_add_box(world, "BenchBack", Vector3(-6.5, 1.22, 4.31), Vector3(3.0, 0.9, 0.18), Color(0.53, 0.33, 0.24))
	for leg_x in [-7.65, -5.35]:
		_menu_add_box(world, "BenchLeg", Vector3(leg_x, 0.34, 4.0), Vector3(0.16, 0.68, 0.16), Color(0.25, 0.23, 0.23))

	for bed_x in [-10.0, 9.8]:
		_menu_add_box(world, "GardenPlanter", Vector3(bed_x, 0.25, 10.0), Vector3(3.1, 0.5, 1.5), Color(0.43, 0.29, 0.22))
		for flower_index in range(7):
			_menu_add_sphere(world, "GardenFlower", Vector3(bed_x - 1.2 + flower_index * 0.39, 0.68, 9.95), 0.16, [Color(0.94, 0.57, 0.65), Color(0.98, 0.80, 0.43), Color(0.82, 0.66, 0.84)][flower_index % 3])

	for yarn_index in range(6):
		var yarn_pos := Vector3(5.7 + float(yarn_index % 3) * 0.46, 0.58 + float(yarn_index / 3) * 0.36, 1.28)
		_menu_add_sphere(world, "FrontYarn_%02d" % yarn_index, yarn_pos, 0.23, [Color(0.91, 0.43, 0.54), Color(0.94, 0.72, 0.39), Color(0.48, 0.69, 0.72)][yarn_index % 3])

	_menu_add_cat(world, Vector3(-1.6, 0.0, 4.0), Color(0.84, 0.78, 0.68), Color(0.63, 0.42, 0.68), "Луна")
	_menu_add_cat(world, Vector3(7.6, 0.0, 3.4), Color(0.91, 0.52, 0.32), Color(0.89, 0.60, 0.42), "Рыжик")
	_menu_add_cat(world, Vector3(-6.5, 0.78, 4.0), Color(0.88, 0.72, 0.51), Color(0.72, 0.47, 0.70), "")


func _menu_material(color: Color, roughness: float = 0.9, emission: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	return material


func _menu_add_box(parent: Node3D, object_name: String, position: Vector3, size: Vector3, color: Color, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = object_name
	mesh_instance.position = position
	mesh_instance.rotation = rotation
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = _menu_material(color)
	parent.add_child(mesh_instance)
	return mesh_instance


func _menu_add_sphere(parent: Node3D, object_name: String, position: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = object_name
	mesh_instance.position = position
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 24
	mesh.rings = 16
	mesh_instance.mesh = mesh
	mesh_instance.material_override = _menu_material(color)
	parent.add_child(mesh_instance)
	return mesh_instance


func _menu_add_tree(parent: Node3D, position: Vector3, leaf_color: Color) -> void:
	var trunk := MeshInstance3D.new()
	trunk.position = position + Vector3(0.0, 1.25, 0.0)
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.20
	trunk_mesh.bottom_radius = 0.32
	trunk_mesh.height = 2.5
	trunk.mesh = trunk_mesh
	trunk.material_override = _menu_material(Color(0.34, 0.22, 0.17))
	parent.add_child(trunk)
	for offset in [Vector3(0.0, 3.0, 0.0), Vector3(-0.62, 2.65, 0.10), Vector3(0.60, 2.70, -0.12)]:
		_menu_add_sphere(parent, "TreeCanopy", position + offset, 1.18, leaf_color)


func _create_curved_cat_tail(parent: Node3D, tail_material: Material, tail_position: Vector3) -> Node3D:
	var tail := Node3D.new()
	tail.name = "CatTail"
	tail.position = tail_position
	parent.add_child(tail)
	var points: Array[Vector3] = [
		Vector3.ZERO,
		Vector3(0.10, 0.12, 0.02),
		Vector3(0.22, 0.26, 0.03),
		Vector3(0.25, 0.40, 0.00),
		Vector3(0.17, 0.52, -0.04),
		Vector3(0.02, 0.54, -0.07)
	]
	for segment_index in range(points.size() - 1):
		_add_cat_tail_segment(tail, "CatTailSegment_%d" % segment_index, points[segment_index], points[segment_index + 1], 0.073, tail_material)
	var tip := MeshInstance3D.new()
	tip.name = "CatTailTip"
	var tip_mesh := SphereMesh.new()
	tip_mesh.radius = 0.067
	tip_mesh.height = 0.13
	tip_mesh.radial_segments = 20
	tip_mesh.rings = 12
	tip.mesh = tip_mesh
	tip.position = points[points.size() - 1]
	tip.material_override = tail_material
	tail.add_child(tip)
	return tail


func _add_cat_tail_segment(parent: Node3D, object_name: String, start: Vector3, finish: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var direction := finish - start
	var segment := MeshInstance3D.new()
	segment.name = object_name
	var capsule := CapsuleMesh.new()
	capsule.radius = radius
	capsule.height = direction.length() + radius * 2.0
	capsule.radial_segments = 20
	capsule.rings = 10
	segment.mesh = capsule
	segment.position = (start + finish) * 0.5
	if direction.length_squared() > 0.0001:
		segment.rotation = Quaternion(Vector3.UP, direction.normalized()).get_euler()
	segment.material_override = material
	parent.add_child(segment)
	return segment


func _menu_add_cat(parent: Node3D, position: Vector3, fur_color: Color, scarf_color: Color, cat_name: String) -> void:
	var cat := Node3D.new()
	cat.name = "MenuCat_" + (cat_name if not cat_name.is_empty() else "Bench")
	cat.position = position
	parent.add_child(cat)
	_menu_add_sphere(cat, "CatBody", Vector3(0.0, 0.43, 0.05), 0.47, fur_color)
	_menu_add_sphere(cat, "CatHead", Vector3(0.0, 0.98, -0.19), 0.36, fur_color)
	_menu_add_sphere(cat, "CatScarf", Vector3(0.0, 0.63, 0.03), 0.33, scarf_color)
	for side in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		ear.name = "CatEarLeft" if side < 0.0 else "CatEarRight"
		var ear_mesh := CylinderMesh.new()
		ear_mesh.top_radius = 0.015
		ear_mesh.bottom_radius = 0.12
		ear_mesh.height = 0.26
		ear.mesh = ear_mesh
		ear.position = Vector3(side * 0.22, 1.28, -0.19)
		ear.rotation.z = side * deg_to_rad(-12.0)
		ear.material_override = _menu_material(fur_color)
		cat.add_child(ear)
		_menu_add_sphere(cat, "CatEye", Vector3(side * 0.13, 1.00, -0.52), 0.035, Color(0.18, 0.14, 0.14))
	_menu_add_sphere(cat, "CatNose", Vector3(0.0, 0.88, -0.535), 0.04, Color(0.92, 0.55, 0.63))
	_create_curved_cat_tail(cat, _menu_material(fur_color), Vector3(0.29, 0.34, 0.23))
	if not cat_name.is_empty():
		var name_label := Label3D.new()
		name_label.text = cat_name
		name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		name_label.position = Vector3(0.0, 1.65, 0.0)
		name_label.font_size = 22
		name_label.outline_size = 5
		name_label.modulate = Color(1.0, 0.91, 0.77)
		name_label.outline_modulate = Color(0.20, 0.13, 0.12)
		cat.add_child(name_label)


func _load_settings() -> void:
	var settings := ConfigFile.new()
	if settings.load(SETTINGS_PATH) == OK:
		window_style = str(settings.get_value("display", "window_style", "borderless"))
		master_volume_percent = clampi(int(settings.get_value("audio", "master_volume_percent", 80)), 0, 100)
		music_volume_percent = clampi(int(settings.get_value("audio", "music_volume_percent", 58)), 0, 100)
		effects_volume_percent = clampi(int(settings.get_value("audio", "effects_volume_percent", 82)), 0, 100)
		cats_volume_percent = clampi(int(settings.get_value("audio", "cats_volume_percent", 88)), 0, 100)
		mouse_sensitivity_percent = clampi(int(settings.get_value("controls", "mouse_sensitivity_percent", 100)), 50, 200)
	else:
		window_style = "borderless"
		master_volume_percent = 80
		music_volume_percent = 58
		effects_volume_percent = 82
		cats_volume_percent = 88
		mouse_sensitivity_percent = 100
	_apply_window_style(window_style, false)
	_apply_master_volume()
	_apply_audio_categories()
	_apply_mouse_sensitivity()


func _apply_window_style(style: String, save_setting: bool = true) -> void:
	window_style = "windowed" if style == "windowed" else "borderless"
	if not OS.has_environment("YARN_AND_PAWS_SMOKE_TEST") and DisplayServer.get_name() != "headless":
		if window_style == "borderless":
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
	if save_setting:
		_save_display_and_control_settings()
	_update_settings_ui()


func _build_settings_panel(canvas: CanvasLayer) -> void:
	settings_panel = PanelContainer.new()
	settings_panel.name = "SettingsPanel"
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.offset_left = -330
	settings_panel.offset_top = -300
	settings_panel.offset_right = 330
	settings_panel.offset_bottom = 300
	settings_panel.custom_minimum_size = Vector2(660, 600)
	settings_panel.add_theme_stylebox_override("panel", _make_panel_style())
	settings_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	settings_panel.visible = false
	canvas.add_child(settings_panel)

	var settings_scroll := ScrollContainer.new()
	settings_scroll.name = "SettingsScroll"
	settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	settings_panel.add_child(settings_scroll)
	var settings_box := VBoxContainer.new()
	settings_box.name = "SettingsContent"
	settings_box.custom_minimum_size.x = 600
	settings_box.add_theme_constant_override("separation", 12)
	settings_scroll.add_child(settings_box)

	var title := Label.new()
	title.text = "НАСТРОЙКИ ИГРЫ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	settings_box.add_child(title)

	var display_title := Label.new()
	display_title.text = "Режим отображения"
	display_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	display_title.add_theme_font_size_override("font_size", 18)
	settings_box.add_child(display_title)
	settings_mode_label = Label.new()
	settings_mode_label.name = "CurrentWindowMode"
	settings_mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_mode_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	settings_box.add_child(settings_mode_label)

	var borderless_button := Button.new()
	borderless_button.name = "BorderlessButton"
	borderless_button.text = "Полный экран без рамок"
	borderless_button.custom_minimum_size = Vector2(500, 44)
	borderless_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	borderless_button.pressed.connect(_apply_window_style.bind("borderless"))
	settings_box.add_child(borderless_button)
	var windowed_button := Button.new()
	windowed_button.name = "WindowedButton"
	windowed_button.text = "Большое окно с рамками"
	windowed_button.custom_minimum_size = Vector2(500, 44)
	windowed_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	windowed_button.pressed.connect(_apply_window_style.bind("windowed"))
	settings_box.add_child(windowed_button)

	settings_sensitivity_label = Label.new()
	settings_sensitivity_label.name = "MouseSensitivityLabel"
	settings_sensitivity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_box.add_child(settings_sensitivity_label)
	settings_sensitivity_slider = HSlider.new()
	settings_sensitivity_slider.name = "MouseSensitivitySlider"
	settings_sensitivity_slider.min_value = 50
	settings_sensitivity_slider.max_value = 200
	settings_sensitivity_slider.step = 5
	settings_sensitivity_slider.value = mouse_sensitivity_percent
	settings_sensitivity_slider.custom_minimum_size = Vector2(500, 28)
	settings_sensitivity_slider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	settings_sensitivity_slider.value_changed.connect(_on_mouse_sensitivity_changed)
	settings_box.add_child(settings_sensitivity_slider)

	settings_volume_label = Label.new()
	settings_volume_label.name = "MasterVolumeLabel"
	settings_volume_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_box.add_child(settings_volume_label)
	settings_volume_slider = HSlider.new()
	settings_volume_slider.name = "MasterVolumeSlider"
	settings_volume_slider.min_value = 0
	settings_volume_slider.max_value = 100
	settings_volume_slider.step = 1
	settings_volume_slider.value = master_volume_percent
	settings_volume_slider.custom_minimum_size = Vector2(500, 28)
	settings_volume_slider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	settings_volume_slider.value_changed.connect(_on_master_volume_changed)
	settings_box.add_child(settings_volume_slider)

	settings_music_label = Label.new()
	settings_music_label.name = "MusicVolumeLabel"
	settings_music_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_box.add_child(settings_music_label)
	settings_music_slider = HSlider.new()
	settings_music_slider.name = "MusicVolumeSlider"
	settings_music_slider.min_value = 0
	settings_music_slider.max_value = 100
	settings_music_slider.step = 1
	settings_music_slider.value = music_volume_percent
	settings_music_slider.custom_minimum_size = Vector2(500, 28)
	settings_music_slider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	settings_music_slider.value_changed.connect(_on_music_volume_changed)
	settings_box.add_child(settings_music_slider)

	settings_effects_label = Label.new()
	settings_effects_label.name = "EffectsVolumeLabel"
	settings_effects_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_box.add_child(settings_effects_label)
	settings_effects_slider = HSlider.new()
	settings_effects_slider.name = "EffectsVolumeSlider"
	settings_effects_slider.min_value = 0
	settings_effects_slider.max_value = 100
	settings_effects_slider.step = 1
	settings_effects_slider.value = effects_volume_percent
	settings_effects_slider.custom_minimum_size = Vector2(500, 28)
	settings_effects_slider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	settings_effects_slider.value_changed.connect(_on_effects_volume_changed)
	settings_box.add_child(settings_effects_slider)

	settings_cats_label = Label.new()
	settings_cats_label.name = "CatsVolumeLabel"
	settings_cats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_box.add_child(settings_cats_label)
	settings_cats_slider = HSlider.new()
	settings_cats_slider.name = "CatsVolumeSlider"
	settings_cats_slider.min_value = 0
	settings_cats_slider.max_value = 100
	settings_cats_slider.step = 1
	settings_cats_slider.value = cats_volume_percent
	settings_cats_slider.custom_minimum_size = Vector2(500, 28)
	settings_cats_slider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	settings_cats_slider.value_changed.connect(_on_cats_volume_changed)
	settings_box.add_child(settings_cats_slider)

	var back_button := Button.new()
	back_button.name = "SettingsBackButton"
	back_button.text = "Назад"
	back_button.custom_minimum_size = Vector2(300, 44)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back_button.pressed.connect(_close_settings)
	settings_box.add_child(back_button)
	_update_settings_ui()


func _open_settings(source: String = "menu") -> void:
	if settings_panel == null:
		return
	settings_return_to = "pause" if source == "pause" else "menu"
	if settings_return_to == "menu":
		var menu_card := main_menu_panel.get_node_or_null("MenuCard") as Control
		if menu_card != null:
			menu_card.visible = false
	else:
		pause_panel.visible = false
	settings_panel.visible = true
	_update_settings_ui()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_settings() -> void:
	if settings_panel == null or not settings_panel.visible:
		return
	settings_panel.visible = false
	if settings_return_to == "pause":
		get_tree().paused = true
		pause_panel.visible = true
	else:
		var menu_card := main_menu_panel.get_node_or_null("MenuCard") as Control
		if menu_card != null:
			menu_card.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_mouse_sensitivity_changed(value: float) -> void:
	mouse_sensitivity_percent = clampi(roundi(value), 50, 200)
	_apply_mouse_sensitivity()
	if settings_sensitivity_label != null:
		settings_sensitivity_label.text = "Чувствительность мыши: %d%%" % mouse_sensitivity_percent
	_save_display_and_control_settings()


func _apply_mouse_sensitivity() -> void:
	if player != null and is_instance_valid(player):
		player.mouse_sensitivity = 0.0018 * float(mouse_sensitivity_percent) / 100.0


func _on_master_volume_changed(value: float) -> void:
	master_volume_percent = clampi(roundi(value), 0, 100)
	_apply_master_volume()
	if settings_volume_label != null:
		settings_volume_label.text = "Общая громкость: %d%%" % master_volume_percent
	_save_display_and_control_settings()


func _apply_master_volume() -> void:
	var master_bus := AudioServer.get_bus_index("Master")
	if master_bus >= 0:
		AudioServer.set_bus_volume_db(master_bus, linear_to_db(maxf(float(master_volume_percent) / 100.0, 0.0001)))


func _save_display_and_control_settings() -> void:
	var settings := ConfigFile.new()
	settings.load(SETTINGS_PATH)
	settings.set_value("display", "window_style", window_style)
	settings.set_value("audio", "master_volume_percent", master_volume_percent)
	settings.set_value("audio", "music_volume_percent", music_volume_percent)
	settings.set_value("audio", "effects_volume_percent", effects_volume_percent)
	settings.set_value("audio", "cats_volume_percent", cats_volume_percent)
	settings.set_value("controls", "mouse_sensitivity_percent", mouse_sensitivity_percent)
	var save_error := settings.save(SETTINGS_PATH)
	if save_error != OK:
		push_warning("Не удалось сохранить настройки игры: %s" % save_error)


func _update_settings_ui() -> void:
	if settings_panel == null:
		return
	if settings_mode_label != null:
		settings_mode_label.text = "Выбран режим: %s" % ("полный экран без рамок" if window_style == "borderless" else "большое окно с рамками")
	var borderless_button := settings_panel.get_node_or_null("SettingsScroll/SettingsContent/BorderlessButton") as Button
	var windowed_button := settings_panel.get_node_or_null("SettingsScroll/SettingsContent/WindowedButton") as Button
	if borderless_button != null:
		borderless_button.text = "Полный экран без рамок ✓" if window_style == "borderless" else "Полный экран без рамок"
	if windowed_button != null:
		windowed_button.text = "Большое окно с рамками ✓" if window_style == "windowed" else "Большое окно с рамками"
	if settings_sensitivity_label != null:
		settings_sensitivity_label.text = "Чувствительность мыши: %d%%" % mouse_sensitivity_percent
	if settings_volume_label != null:
		settings_volume_label.text = "Общая громкость: %d%%" % master_volume_percent
	if settings_music_label != null:
		settings_music_label.text = "Музыка: %d%%" % music_volume_percent
	if settings_effects_label != null:
		settings_effects_label.text = "Звуки действий и окружения: %d%%" % effects_volume_percent
	if settings_cats_label != null:
		settings_cats_label.text = "Звуки котиков: %d%%" % cats_volume_percent
	if settings_music_slider != null:
		settings_music_slider.set_value_no_signal(music_volume_percent)
	if settings_effects_slider != null:
		settings_effects_slider.set_value_no_signal(effects_volume_percent)
	if settings_cats_slider != null:
		settings_cats_slider.set_value_no_signal(cats_volume_percent)



func _apply_audio_categories() -> void:
	AudioManager.set_category_volume("Music", music_volume_percent)
	AudioManager.set_category_volume("Effects", effects_volume_percent)
	AudioManager.set_category_volume("Cats", cats_volume_percent)


func _on_music_volume_changed(value: float) -> void:
	music_volume_percent = clampi(roundi(value), 0, 100)
	AudioManager.set_category_volume("Music", music_volume_percent)
	if settings_music_label != null:
		settings_music_label.text = "Музыка: %d%%" % music_volume_percent
	_save_display_and_control_settings()


func _on_effects_volume_changed(value: float) -> void:
	effects_volume_percent = clampi(roundi(value), 0, 100)
	AudioManager.set_category_volume("Effects", effects_volume_percent)
	if settings_effects_label != null:
		settings_effects_label.text = "Звуки действий и окружения: %d%%" % effects_volume_percent
	_save_display_and_control_settings()


func _on_cats_volume_changed(value: float) -> void:
	cats_volume_percent = clampi(roundi(value), 0, 100)
	AudioManager.set_category_volume("Cats", cats_volume_percent)
	if settings_cats_label != null:
		settings_cats_label.text = "Звуки котиков: %d%%" % cats_volume_percent
	_save_display_and_control_settings()


func _connect_ui_sound_hooks(node: Node) -> void:
	for child in node.get_children():
		if child is Button:
			var callback := Callable(AudioManager, "play_ui_click")
			if not (child as Button).pressed.is_connected(callback):
				(child as Button).pressed.connect(callback)
		_connect_ui_sound_hooks(child)


func _show_character_editor_placeholder() -> void:
	_open_character_editor_from_menu()


func _make_slot_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.25, 0.20, 0.21, 0.96)
	style.border_color = Color(0.55, 0.42, 0.38, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style


func _make_panel(parent: Node, title_text: String, body_text: String, panel_size: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = -panel_size * 0.5
	panel.custom_minimum_size = panel_size
	panel.visible = false
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	parent.add_child(panel)

	var box := VBoxContainer.new()
	box.name = "Content"
	box.add_theme_constant_override("separation", 18)
	panel.add_child(box)

	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 25)
	box.add_child(title)

	var body := Label.new()
	body.name = "PanelBody"
	body.text = body_text
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 16)
	box.add_child(body)
	return panel


func _make_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.18, 0.14, 0.17, 0.96)
	style.border_color = Color(0.79, 0.61, 0.49, 1.0)
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	return style


func _unhandled_input(event: InputEvent) -> void:
	if settings_panel != null and settings_panel.visible:
		if event.is_action_pressed("pause") and not event.is_echo():
			_close_settings()
			get_viewport().set_input_as_handled()
		return
	if character_editor_open:
		if event.is_action_pressed("pause") and not event.is_echo():
			_close_character_editor()
			get_viewport().set_input_as_handled()
		return
	if in_main_menu:
		return
	if developer_mode_open:
		if event.is_action_pressed("developer_mode") or event.is_action_pressed("pause"):
			_toggle_developer_mode()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("developer_mode") and not event.is_echo():
		_toggle_developer_mode()
		get_viewport().set_input_as_handled()
		return
	if crafting_open:
		if event.is_action_pressed("pause") and not event.is_echo():
			_close_crafting()
			get_viewport().set_input_as_handled()
		return
	if shop_upgrades_open:
		if event.is_action_pressed("pause") and not event.is_echo():
			if upgrade_detail_panel.visible:
				_close_upgrade_details()
			else:
				_toggle_shop_upgrades()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and not event.is_echo():
		if inventory_open:
			_toggle_inventory()
		else:
			_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("inventory") and not event.is_echo() and not get_tree().paused:
		_toggle_inventory()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact_mouse") and not event.is_echo():
		if not get_tree().paused and not inventory_open and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var target: Object = player.call("get_interaction_target")
			var target_is_customer := target is Node and (target as Node).is_in_group("customers")
			var target_is_seat_or_bed := target is Node and (target as Node).has_method("interact_by")
			if not held_toy_visual_id.is_empty() and not target_is_customer and not target_is_seat_or_bed:
				_show_message(drop_held_toy())
			else:
				_show_message(str(player.call("try_interact")))
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not get_tree().paused and not inventory_open:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _toggle_developer_mode() -> void:
	if in_main_menu or crafting_open:
		return
	if not developer_mode_open and get_tree().paused:
		return
	developer_mode_open = not developer_mode_open
	developer_panel.visible = developer_mode_open
	if developer_mode_open:
		shop_upgrades_open = false
		inventory_open = false
		shop_upgrades_panel.visible = false
		inventory_panel.visible = false
		pause_panel.visible = false
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _developer_grant(coins_amount: int, reputation_amount: int) -> void:
	coins = maxi(0, coins + coins_amount)
	shop_reputation = maxi(0, shop_reputation + reputation_amount)
	_update_economy_ui()
	_save_game()
	if developer_panel_body != null:
		developer_panel_body.text = "Выдано: +%d монет и +%d репутации. Текущий баланс: %d монет, %d репутации." % [coins_amount, reputation_amount, coins, shop_reputation]


func _developer_unlock_all_recipes() -> void:
	workshop_level = 4
	_refresh_recipe_options()
	_update_shop_upgrades_ui()
	_save_game()
	if developer_panel_body != null:
		developer_panel_body.text = "Все 10 схем вязания открыты. Прогресс мастерской: уровень 4."


func _developer_refill_yarn() -> void:
	var free_space := maxi(0, _get_inventory_capacity() - _get_inventory_total())
	if free_space <= 0:
		if developer_panel_body != null:
			developer_panel_body.text = "Рюкзак уже заполнен."
		return
	_store_yarn_color("e88da8", free_space)
	_update_inventory_ui()
	_refresh_crafting_options()
	_save_game()
	if developer_panel_body != null:
		developer_panel_body.text = "Рюкзак заполнен: %d/%d мотков." % [_get_inventory_total(), _get_inventory_capacity()]

func _developer_test_customer_timeout() -> void:
	if active_customer == null or not is_instance_valid(active_customer):
		_developer_spawn_customer()
	if active_customer != null and is_instance_valid(active_customer):
		customer_time_left = 5.0
		_update_customer_timer_display()
		_save_game()
		if developer_panel_body != null:
			developer_panel_body.text = "Проверка ожидания включена: котик уйдёт через 5 секунд."


func _developer_spawn_customer() -> void:
	if active_customer != null and is_instance_valid(active_customer):
		if developer_panel_body != null:
			developer_panel_body.text = "Котик уже находится в саду. Сначала заверши его заказ или проверь таймер."
		return
	customer_spawn_cooldown = 0.0
	customer_time_left = _get_customer_wait_time()
	_spawn_customer()
	_update_customer_timer_display()
	if developer_panel_body != null:
		developer_panel_body.text = "Следующий котик вызван в сад."


func _open_shop_shelf() -> void:
	if crafting_open or in_main_menu or get_tree().paused:
		return
	if not shop_upgrades_open:
		_toggle_shop_upgrades()


func _toggle_shop_upgrades() -> void:
	if crafting_open:
		return
	if not shop_upgrades_open and get_tree().paused:
		return
	shop_upgrades_open = not shop_upgrades_open
	shop_upgrades_panel.visible = shop_upgrades_open
	if upgrade_detail_panel != null:
		upgrade_detail_panel.visible = false
	selected_upgrade_id = ""
	if shop_upgrades_open:
		inventory_open = false
		inventory_panel.visible = false
		pause_panel.visible = false
		get_tree().paused = true
		player.process_mode = Node.PROCESS_MODE_PAUSABLE
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		get_tree().paused = false
		player.process_mode = Node.PROCESS_MODE_PAUSABLE
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _toggle_inventory() -> void:
	if get_tree().paused or crafting_open:
		return
	inventory_open = not inventory_open
	inventory_panel.visible = inventory_open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if inventory_open else Input.MOUSE_MODE_CAPTURED


func _toggle_pause() -> void:
	if crafting_open:
		return
	var should_pause := not get_tree().paused
	get_tree().paused = should_pause
	pause_panel.visible = should_pause
	if should_pause:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_door_state_changed() -> void:
	call_deferred("_save_game")



func _on_crafting_requested() -> void:
	if in_main_menu or get_tree().paused:
		return
	if crafted_toys.size() >= MAX_DISPLAY_TOYS:
		_show_message("Стол готовых изделий заполнен. Возьми игрушку в руки или продай её котику.")
		return
	crafting_open = true
	AudioManager.play_sound("workbench_start", "Effects", -6.0)
	if player != null and is_instance_valid(player):
		player.velocity = Vector3.ZERO
	_set_character_crafting_pose(true)
	inventory_open = false
	inventory_panel.visible = false
	pause_panel.visible = false
	craft_panel.visible = true
	craft_loop_count = 0
	craft_accuracy_score = 0
	craft_progress_label.text = "Петель: 0 / %d   •   Точные попадания: 0" % craft_loop_target
	craft_status_label.text = "Выбери схему и цвет пряжи. Для изготовления можно сочетать разные цвета."
	craft_button.text = "Сделать петлю"
	_refresh_recipe_options()
	_refresh_crafting_options()
	if NetworkManager.is_session_active():
		get_tree().paused = false
		player.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		get_tree().paused = true
		player.process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_crafting() -> void:
	if NetworkManager.is_session_active():
		NetworkManager.request_cancel_crafting()
	crafting_open = false
	craft_panel.visible = false
	_set_character_crafting_pose(false)
	get_tree().paused = false
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _refresh_crafting_options() -> void:
	if craft_yarn_option == null:
		return
	var previous_color := selected_craft_color
	craft_yarn_option.clear()
	var selected_index := -1
	var color_totals: Dictionary = {}
	for entry in yarn_inventory:
		for color_key in _get_stack_colors(entry):
			color_totals[color_key] = int(color_totals.get(color_key, 0)) + 1
	for raw_color_key in color_totals.keys():
		var color_key := str(raw_color_key)
		var count := int(color_totals[raw_color_key])
		var display_color := Color.from_string("#" + color_key, Color.WHITE)
		var color_name := "цвет #%s" % color_key.to_upper()
		if display_color.r > 0.75 and display_color.g < 0.65:
			color_name = "розовая"
		elif display_color.r > 0.78 and display_color.g > 0.62 and display_color.b < 0.62:
			color_name = "персиковая"
		elif display_color.g > display_color.r and display_color.g > display_color.b:
			color_name = "зелёная"
		elif display_color.b > display_color.r and display_color.b > display_color.g:
			color_name = "голубая"
		craft_yarn_option.add_item("%s × %d" % [color_name, count])
		var item_index := craft_yarn_option.item_count - 1
		craft_yarn_option.set_item_metadata(item_index, color_key)
		if color_key == previous_color:
			selected_index = item_index
	if craft_yarn_option.item_count == 0:
		selected_craft_color = ""
		craft_button.disabled = true
		craft_status_label.text = "Пока нет пряжи. Собери мотки в саду или в ангаре."
		return
	if selected_index < 0:
		selected_index = 0
	craft_yarn_option.select(selected_index)
	selected_craft_color = str(craft_yarn_option.get_item_metadata(selected_index))
	_on_craft_color_selected(selected_index)

func _refresh_recipe_options() -> void:
	if craft_recipe_option == null:
		return
	craft_recipe_option.clear()
	var selected := 0
	var available_recipes := _get_unlocked_recipes()
	for index in range(available_recipes.size()):
		var recipe: Dictionary = available_recipes[index]
		var material_label := "золот. мотк." if str(recipe.get("id", "")) == "golden_sweater" else "мотк."
		craft_recipe_option.add_item("%s  •  %d %s  •  %d петель" % [recipe.name, int(recipe.get("golden_yarn_cost", recipe.get("yarn_cost", 0))), material_label, recipe.loops])
		craft_recipe_option.set_item_metadata(index, recipe.id)
		if str(recipe.id) == str(selected_craft_recipe.get("id", "plush_cat")):
			selected = index
	craft_recipe_option.select(selected)
	_on_craft_recipe_selected(selected)


func _on_craft_recipe_selected(index: int) -> void:
	if craft_recipe_option == null or index < 0 or index >= craft_recipe_option.item_count:
		return
	var recipe_id := str(craft_recipe_option.get_item_metadata(index))
	for recipe in CRAFT_RECIPES:
		if str(recipe.id) == recipe_id:
			selected_craft_recipe = recipe.duplicate(true)
			craft_loop_target = int(recipe.loops)
			break
	craft_loop_count = 0
	craft_accuracy_score = 0
	if golden_yarn_held_visual != null and is_instance_valid(golden_yarn_held_visual):
		golden_yarn_held_visual.visible = recipe_id != "golden_sweater"
	_update_craft_progress_label()
	_update_craft_availability()


func _update_craft_availability() -> void:
	if selected_craft_recipe.is_empty():
		craft_button.disabled = true
		return
	var recipe_id := str(selected_craft_recipe.get("id", ""))
	if recipe_id == "golden_sweater":
		var enough_golden_yarn := golden_yarn_count >= GOLDEN_YARN_REQUIRED_COUNT and not golden_yarn_used
		craft_button.disabled = not enough_golden_yarn
		if not enough_golden_yarn:
			craft_status_label.text = "Нужно собрать 5 золотых мотков в тайнике: %d/5." % golden_yarn_count
		else:
			craft_status_label.text = "Золотые мотки готовы. Свяжи 100 петель и попади точно минимум 50 раз."
		return
	if selected_craft_color.is_empty():
		craft_button.disabled = true
		return
	var required := int(selected_craft_recipe.get("yarn_cost", 3))
	var available := _get_inventory_total()
	craft_button.disabled = available < required
	if available < required:
		craft_status_label.text = "Для «%s» нужно %d мотка. В инвентаре: %d/%d." % [
			str(selected_craft_recipe.name), required, available, _get_inventory_capacity()
		]
	else:
		craft_status_label.text = "Материалы готовы для «%s»! Выбранный цвет задаёт основной цвет изделия." % str(selected_craft_recipe.name)


func _on_craft_color_selected(index: int) -> void:
	if index < 0 or index >= craft_yarn_option.item_count:
		return
	selected_craft_color = str(craft_yarn_option.get_item_metadata(index))
	_update_craft_availability()
	

func _get_yarn_count(color_key: String) -> int:
	var normalized_color := color_key.trim_prefix("#")
	var total := 0
	for entry in yarn_inventory:
		for stored_color in _get_stack_colors(entry):
			if stored_color == normalized_color:
				total += 1
	return total

func _get_standard_inventory_slot_capacity() -> int:
	return clampi(inventory_upgrade_level + 1, 1, MAX_INVENTORY_UPGRADE_LEVEL + 1)


func _get_inventory_slot_capacity() -> int:
	var standard_capacity := _get_standard_inventory_slot_capacity()
	if infinite_inventory_enabled:
		# Keep one additional free cell available so collecting can continue without a cap.
		return maxi(standard_capacity, yarn_inventory.size() + 1)
	# Preserve access to any overflow already carried when the switch is turned off.
	return maxi(standard_capacity, yarn_inventory.size())


func _get_inventory_capacity() -> int:
	return _get_standard_inventory_slot_capacity() * BASE_INVENTORY_CAPACITY

func _get_unlocked_recipes(include_story_recipe: bool = true) -> Array[Dictionary]:
	var available: Array[Dictionary] = []
	for recipe in CRAFT_RECIPES:
		if str(recipe.get("id", "")) == "golden_sweater":
			continue
		if int(recipe.get("unlock_level", 0)) <= workshop_level:
			available.append(recipe)
	if golden_yarn_found and not golden_yarn_used and include_story_recipe:
		var special_recipe := get_recipe_balance("golden_sweater")
		if not special_recipe.is_empty():
			available.append(special_recipe)
	return available


func get_recipe_balance(recipe_id: String) -> Dictionary:
	for recipe in CRAFT_RECIPES:
		if str(recipe.get("id", "")) == recipe_id:
			return recipe.duplicate(true)
	return {}


func get_next_available_display_slot() -> int:
	return _get_next_available_display_slot()


func get_craft_quality(accurate_stitches: int) -> String:
	return _get_craft_quality(accurate_stitches)


func create_network_crafted_toy_record(recipe_id: String, color_key: String, quality: String) -> Dictionary:
	var recipe := get_recipe_balance(recipe_id)
	var display_slot := _get_next_available_display_slot()
	if recipe.is_empty() or display_slot < 0:
		return {}
	var visual_id := "toy_%06d" % toy_visual_serial
	toy_visual_serial += 1
	return {
		"name": str(recipe.get("name", "Вязаная игрушка")),
		"recipe_id": recipe_id,
		"color": color_key.trim_prefix("#").to_lower(),
		"quality": quality,
		"visual_id": visual_id,
		"display_slot": display_slot
	}


func _can_collect_yarn() -> bool:
	if infinite_inventory_enabled:
		return true
	if _get_inventory_total() >= _get_inventory_capacity():
		_show_message("Инвентарь заполнен (%d/%d мотка). Улучши рюкзак или используй пряжу." % [
			_get_inventory_total(), _get_inventory_capacity()
		])
		return false
	return true


func _remove_yarn(color_key: String, amount: int) -> bool:
	if _get_inventory_total() < amount:
		return false
	var remaining_to_remove := amount
	var normalized_color := color_key.trim_prefix("#")
	# Consume the chosen colour first, then other colours if the recipe needs more.
	for pass_index in range(2):
		for slot_index in range(yarn_inventory.size() - 1, -1, -1):
			if remaining_to_remove <= 0:
				break
			var stack_colors := _get_stack_colors(yarn_inventory[slot_index])
			for color_index in range(stack_colors.size() - 1, -1, -1):
				if remaining_to_remove <= 0:
					break
				var matches_selected := stack_colors[color_index] == normalized_color
				if (pass_index == 0 and not matches_selected) or (pass_index == 1 and matches_selected):
					continue
				stack_colors.remove_at(color_index)
				remaining_to_remove -= 1
			if stack_colors.is_empty():
				yarn_inventory.remove_at(slot_index)
			else:
				_set_stack_colors(yarn_inventory[slot_index], stack_colors)
	if remaining_to_remove > 0:
		return false
	_update_inventory_ui()
	return true

func _update_craft_meter_feedback() -> void:
	var in_zone := _is_precise_stitch(craft_meter.value)
	if in_zone == craft_meter_in_zone:
		return
	craft_meter_in_zone = in_zone
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = Color(0.35, 0.78, 0.49) if in_zone else Color(0.91, 0.53, 0.40)
	fill_style.set_corner_radius_all(8)
	craft_meter.add_theme_stylebox_override("fill", fill_style)


func _update_craft_progress_label() -> void:
	# Keep long recipes (especially the 100-stitch golden sweater) inside the
	# crafting window by displaying stitch markers in rows instead of one long line.
	var stitch_rows := PackedStringArray()
	var stitches_in_row := ""
	for index in range(craft_loop_target):
		if index > 0 and index % 20 == 0:
			stitch_rows.append(stitches_in_row.strip_edges())
			stitches_in_row = ""
		stitches_in_row += "● " if index < craft_loop_count else "○ "
	if not stitches_in_row.is_empty():
		stitch_rows.append(stitches_in_row.strip_edges())
	stitch_rows.append("Точные: %d / %d" % [craft_accuracy_score, craft_loop_target])
	craft_progress_label.text = "\n".join(stitch_rows)


func _craft_stitch() -> void:
	var recipe_id := str(selected_craft_recipe.get("id", ""))
	if NetworkManager.is_session_active():
		if recipe_id == "golden_sweater":
			if golden_yarn_count < GOLDEN_YARN_REQUIRED_COUNT or golden_yarn_used:
				craft_status_label.text = "Команде нужно собрать все пять золотых мотков."
				return
			var precise_golden_stitch := _is_precise_stitch(craft_meter.value)
			var golden_reply := NetworkManager.request_golden_sweater_stitch(precise_golden_stitch)
			if golden_reply.begins_with("Не удалось"):
				craft_status_label.text = golden_reply
				return
			AudioManager.play_sound("stitch", "Effects", -5.0)
			if precise_golden_stitch:
				AudioManager.play_sound("thread_pull", "Effects", -10.0)
			if player.has_method("play_crochet_action"):
				player.call("play_crochet_action")
			_play_character_action("craft")
			craft_status_label.text = "Команда вяжет общий золотой свитер…"
			return
		if selected_craft_recipe.is_empty() or selected_craft_color.is_empty():
			craft_status_label.text = "Выбери схему и цвет пряжи."
			return
		var request_result := NetworkManager.request_craft_stitch(
			str(selected_craft_recipe.get("id", "")),
			selected_craft_color,
			_is_precise_stitch(craft_meter.value)
		)
		if request_result != "Петля связана.":
			craft_status_label.text = "Ожидаем подтверждение хоста…"
		return
	if recipe_id == "golden_sweater":
		if golden_yarn_count < GOLDEN_YARN_REQUIRED_COUNT or golden_yarn_used:
			craft_button.disabled = true
			craft_status_label.text = "Для золотого свитера нужны все 5 золотых мотков."
			return
	else:
		if selected_craft_color.is_empty() or _get_inventory_total() < int(selected_craft_recipe.get("yarn_cost", 3)):
			craft_button.disabled = true
			craft_status_label.text = "Не хватает пряжи для выбранного изделия."
			return

	if craft_loop_count == 0:
		craft_accuracy_score = 0
		craft_status_label.text = "Вяжем «%s»! Лови зелёную зону." % str(selected_craft_recipe.get("name", "изделие"))
	var meter_value := craft_meter.value
	var precise_stitch := _is_precise_stitch(meter_value)
	if precise_stitch:
		craft_accuracy_score += 1
		craft_status_label.text = "Отлично! Петля ровная — так держать."
	if recipe_id == "golden_sweater":
		shared_golden_stitch_count = craft_loop_count + 1
		shared_golden_accuracy_count = craft_accuracy_score
	else:
		craft_status_label.text = "Петля готова, но можно точнее. Попробуй попасть в зелёную зону."
	AudioManager.play_sound("stitch", "Effects", -5.0)
	if precise_stitch:
		AudioManager.play_sound("thread_pull", "Effects", -10.0)
	if player.has_method("play_crochet_action"):
		player.call("play_crochet_action")
	_play_character_action("craft")
	craft_loop_count += 1
	if craft_loop_count == int(ceil(float(craft_loop_target) * 0.5)):
		AudioManager.play_sound("row_complete", "Effects", -6.0)
	_update_craft_progress_label()

	if craft_loop_count >= craft_loop_target:
		_finish_crafted_toy()


func _get_craft_quality(accurate_stitches: int) -> String:
	if accurate_stitches >= 10:
		return "Идеальное"
	if accurate_stitches >= 6:
		return "Отличное"
	if accurate_stitches >= 4:
		return "Хорошее"
	if accurate_stitches >= 2:
		return "Простое"
	return "Плохое"


func _finish_crafted_toy() -> void:
	if NetworkManager.is_session_active():
		return
	var recipe_id := str(selected_craft_recipe.get("id", ""))
	if recipe_id == "golden_sweater":
		if golden_yarn_count < GOLDEN_YARN_REQUIRED_COUNT or golden_yarn_used:
			craft_status_label.text = "Для золотого свитера нужны все 5 золотых мотков из тайника."
			craft_loop_count = 0
			craft_accuracy_score = 0
			_update_craft_progress_label()
			return
		var final_stitches := craft_accuracy_score
		if final_stitches < GOLDEN_SWEATER_MIN_ACCURATE_STITCHES:
			# Golden yarn is only consumed when the sweater meets the minimum stitch quality.
			# On failure, all five skeins stay in the story inventory for another attempt.
			craft_loop_count = 0
			craft_accuracy_score = 0
			shared_golden_stitch_count = 0
			shared_golden_accuracy_count = 0
			if golden_yarn_held_visual != null and is_instance_valid(golden_yarn_held_visual):
				golden_yarn_held_visual.visible = true
			_update_craft_progress_label()
			craft_status_label.text = "Пока не получилось: точных петель %d из 100, нужно минимум 50. Все 5 золотых мотков возвращены в инвентарь — попробуй ещё раз!" % final_stitches
			craft_button.disabled = false
			_save_game()
			return

		# Success consumes the five story skeins, equips the sweater, then starts the ending.
		golden_yarn_used = true
		golden_yarn_found = false
		golden_yarn_count = 0
		golden_yarn_collected_ids.clear()
		golden_sweater_knitted = true
		shared_golden_stitch_count = 0
		shared_golden_accuracy_count = 0
		story_step = 6
		completion_time_seconds = game_elapsed_seconds
		_restore_held_golden_yarn()
		if golden_pattern_panel != null:
			golden_pattern_panel.visible = false
		golden_pattern_open = false
		craft_loop_count = 0
		craft_accuracy_score = 0
		craft_status_label.text = "Золотой свитер готов! Точные петли: %d из 100. Ты автоматически надел его." % final_stitches
		craft_progress_label.text = "Золотой свитер готов."
		var avatar := player.get_node_or_null("CharacterAvatar") as Node3D
		if avatar != null:
			_add_golden_sweater_to_avatar(avatar)
		_refresh_recipe_options()
		_update_story_tracker()
		_update_economy_ui()
		_close_crafting()
		_save_game()
		if not skip_ending_cutscene_for_tests:
			call_deferred("_begin_ending_cutscene")
		return

	if crafted_toys.size() >= MAX_DISPLAY_TOYS:
		craft_status_label.text = "Стол готовых изделий заполнен. Возьми или продай одну из игрушек."
		craft_loop_count = 0
		craft_accuracy_score = 0
		return
	var yarn_cost := int(selected_craft_recipe.get("yarn_cost", 3))
	if not _remove_yarn(selected_craft_color, yarn_cost):
		craft_status_label.text = "Не хватает пряжи, чтобы закончить игрушку."
		craft_loop_count = 0
		craft_accuracy_score = 0
		return

	var quality := _get_craft_quality(craft_accuracy_score)
	AudioManager.play_sound("craft_finish", "Effects", -5.0)
	var quality_sound := "quality_bad"
	match quality:
		"Простое":
			quality_sound = "quality_simple"
		"Хорошее":
			quality_sound = "quality_good"
		"Отличное":
			quality_sound = "quality_excellent"
		"Идеальное":
			quality_sound = "quality_ideal"
	AudioManager.play_sound(quality_sound, "Effects", -4.0)

	var visual_id := "toy_%06d" % toy_visual_serial
	toy_visual_serial += 1
	var toy_data: Dictionary = {
		"name": str(selected_craft_recipe.get("name", "Вязаный котик")),
		"recipe_id": str(selected_craft_recipe.get("id", "plush_cat")),
		"color": selected_craft_color,
		"quality": quality,
		"visual_id": visual_id,
		"display_slot": _get_next_available_display_slot()
	}
	crafted_toys.append(toy_data)
	_spawn_crafted_toy(selected_craft_color, quality, str(toy_data.name), str(toy_data.recipe_id), visual_id)
	var final_accuracy := craft_accuracy_score
	var final_loop_target := craft_loop_target
	var completed_name := str(toy_data.get("name", "изделие"))
	craft_loop_count = 0
	craft_accuracy_score = 0
	_refresh_crafting_options()
	craft_status_label.text = "Готово! Ты связал «%s». Качество: %s.\nВсего изделий: %d." % [completed_name, quality, crafted_toys.size()]
	craft_progress_label.text = "Точные петли: %d из %d." % [final_accuracy, final_loop_target]
	_update_economy_ui()
	if story_step == 1 and str(toy_data.get("recipe_id", "")) == "plush_cat":
		_advance_story(2, "Первый котик готов! Возьми его со стола и отнеси покупателю в сад.", 4.8)
	_save_game()




func _update_order_history_ui() -> void:
	if order_history_label == null:
		return
	if recent_orders.is_empty():
		order_history_label.text = "ПОСЛЕДНИЕ ЗАКАЗЫ\nПока заказов нет"
		return
	var lines: Array[String] = ["ПОСЛЕДНИЕ ЗАКАЗЫ"]
	for index in range(mini(recent_orders.size(), 5)):
		var order: Dictionary = recent_orders[index]
		if bool(order.get("fulfilled", true)):
			lines.append("%s: %s — %s (+%d)  ★★★★★" % [
				str(order.get("customer", "Котик")),
				str(order.get("item", "Изделие")),
				str(order.get("quality", "Простое")),
				int(order.get("price", 0))
			])
		else:
			lines.append("%s: не дождался заказа  ☆☆☆☆☆" % str(order.get("customer", "Котик")))
	order_history_label.text = "\n".join(lines)


func _get_shop_rating_text() -> String:
	if shop_rating_count <= 0:
		return "без оценок"
	var average := float(shop_rating_total) / float(shop_rating_count)
	return "%.1f/5 (%d отзывов)" % [average, shop_rating_count]


func _update_shop_upgrades_ui() -> void:
	if waiting_area_button != null:
		waiting_area_button.text = "Зона ожидания ✓" if has_waiting_area else "Зона ожидания"
		waiting_area_button.disabled = false
	if showcase_button != null:
		showcase_button.text = "Витрина ✓" if has_showcase else "Красивая витрина"
		showcase_button.disabled = false
	if precision_hook_button != null:
		var hook_names: Array[String] = ["Деревянный", "Железный", "Золотой", "Алмазный", "Зачарованный"]
		precision_hook_button.text = "Крючок: %s" % hook_names[clampi(hook_upgrade_level, 0, 4)]
		precision_hook_button.disabled = false
	if gold_hook_button != null:
		gold_hook_button.visible = false
	if crochet_lamp_button != null:
		crochet_lamp_button.text = "Рабочая лампа ✓" if has_crochet_lamp else "Рабочая лампа"
		crochet_lamp_button.disabled = false
	if workshop_upgrade_button != null:
		workshop_upgrade_button.text = "Мастерская: уровень %d / 4" % workshop_level
		workshop_upgrade_button.disabled = false
	if inventory_upgrade_button != null:
		inventory_upgrade_button.text = "Рюкзак: %d / 16 ячеек" % _get_inventory_slot_capacity()
		inventory_upgrade_button.disabled = false
	var lamp := get_node_or_null("CrochetLamp") as Node3D
	if lamp != null:
		lamp.visible = has_crochet_lamp
	var waiting_visual := get_node_or_null("WaitingAreaUpgradeVisual") as Node3D
	if waiting_visual != null:
		waiting_visual.visible = has_waiting_area
	var showcase_visual := get_node_or_null("ShowcaseUpgradeVisual") as Node3D
	if showcase_visual != null:
		showcase_visual.visible = has_showcase
	for level in range(1, 5):
		var level_visual := get_node_or_null("WorkshopLevel%dVisual" % level) as Node3D
		if level_visual != null:
			level_visual.visible = workshop_level >= level
	var workshop_stool := get_node_or_null("WorkshopLevel2Visual/WorkshopStoolPhysicsBody") as StaticBody3D
	if workshop_stool != null:
		var stool_enabled := workshop_level >= 2
		workshop_stool.collision_layer = 1 if stool_enabled else 0
		workshop_stool.collision_mask = 1 if stool_enabled else 0
	_update_crochet_hook_visual()

func _get_upgrade_offer(upgrade_id: String) -> Dictionary:
	match upgrade_id:
		"waiting_area":
			return {"title": "Уютная зона ожидания", "description": "Появится крытая деревянная беседка с мягкой скамьёй, подушками и цветочными ящиками. Котики будут ждать заказ на 30 секунд дольше.", "cost": 50, "reputation": 3, "button": "Купить", "maxed": has_waiting_area}
		"showcase":
			return {"title": "Красивая витрина", "description": "Готовые игрушки окажутся в стеклянной витрине с деревянной рамой и тёплой подсветкой. За каждый заказ будет дополнительно начисляться 2 монеты.", "cost": 50, "reputation": 5, "button": "Купить", "maxed": has_showcase}
		"hook":
			if hook_upgrade_level >= HOOK_UPGRADE_NAMES.size():
				return {"title": "Зачарованный крючок", "description": "Это высшая ступень крючка. Его магическое сияние и широкая зона точных петель уже открыты.", "cost": 0, "reputation": 0, "button": "Максимальный уровень", "maxed": true}
			var descriptions: Array[String] = ["Прочный металлический крючок легче контролировать. Зелёная зона точных петель станет шире.", "Золотой крючок лучше сбалансирован и ещё сильнее расширяет зону точности.", "Алмазный крючок очень лёгкий и точный. Он заметно облегчает выполнение идеальных петель.", "Зачарованный крючок светится магией и даёт самую широкую зону точности."]
			return {"title": "Улучшить крючок: %s" % HOOK_UPGRADE_NAMES[hook_upgrade_level], "description": descriptions[hook_upgrade_level], "cost": HOOK_UPGRADE_COSTS[hook_upgrade_level], "reputation": HOOK_UPGRADE_REPUTATION_COSTS[hook_upgrade_level], "button": "Улучшить", "maxed": false}
		"crochet_lamp":
			return {"title": "Рабочая лампа", "description": "Настольная лампа освещает вязание и помогает точнее попадать в зелёную зону.", "cost": 90, "reputation": 9, "button": "Купить", "maxed": has_crochet_lamp}
		"workshop":
			if workshop_level >= WORKSHOP_UPGRADE_COSTS.size():
				return {"title": "Мастерская мастера", "description": "Открыты все 10 схем вязания. Все улучшения мастерской уже приобретены.", "cost": 0, "reputation": 0, "button": "Максимальный уровень", "maxed": true}
			var workshop_names: Array[String] = ["Набор игрушек: зайчик и цветок", "Мягкая мастерская: подушечка-лапка", "Цветная мастерская: шапочка и корзинка", "Коллекция мастера: плюшевый мишка и подушка-сердечко"]
			var visual_names: Array[String] = ["панель инструментов и держатели для мотков", "табурет и шкафчик для материалов", "новый коврик и настольное оформление", "галерея схем и полка мастера"]
			return {"title": "Улучшить мастерскую: уровень %d" % (workshop_level + 1), "description": "Обнови мастерскую: появятся %s. Также откроются новые схемы: %s." % [visual_names[workshop_level], workshop_names[workshop_level]], "cost": WORKSHOP_UPGRADE_COSTS[workshop_level], "reputation": WORKSHOP_UPGRADE_REPUTATION_COSTS[workshop_level], "button": "Улучшить", "maxed": false}
		"inventory":
			if inventory_upgrade_level >= MAX_INVENTORY_UPGRADE_LEVEL:
				return {"title": "Рюкзак полностью улучшен", "description": "Открыты все 16 ячеек. Можно переносить до 48 клубков пряжи.", "cost": 0, "reputation": 0, "button": "Максимальный уровень", "maxed": true}
			return {"title": "Улучшить рюкзак: ячейка %d" % (inventory_upgrade_level + 2), "description": "Добавится одна новая ячейка. В каждой ячейке помещается до трёх клубков, поэтому общая вместимость станет %d клубков." % (_get_inventory_capacity() + 3), "cost": INVENTORY_UPGRADE_COSTS[inventory_upgrade_level], "reputation": INVENTORY_UPGRADE_REPUTATION_COSTS[inventory_upgrade_level], "button": "Улучшить", "maxed": false}
	return {}


func _show_upgrade_details(upgrade_id: String) -> void:
	if not shop_upgrades_open or upgrade_detail_panel == null:
		return
	selected_upgrade_id = upgrade_id
	var offer := _get_upgrade_offer(upgrade_id)
	if offer.is_empty():
		return
	shop_upgrades_panel.visible = false
	upgrade_detail_panel.visible = true
	upgrade_detail_title.text = str(offer.get("title", "Улучшение"))
	upgrade_detail_description.text = str(offer.get("description", ""))
	var cost := int(offer.get("cost", 0))
	var rep := int(offer.get("reputation", 0))
	var maxed := bool(offer.get("maxed", false))
	if maxed:
		upgrade_detail_price.text = "Уже приобретено" if upgrade_id in ["waiting_area", "showcase", "crochet_lamp"] else "Максимальный уровень"
	else:
		upgrade_detail_price.text = "Стоимость: %d монет\nРепутация: %d" % [cost, rep]
	upgrade_detail_buy_button.text = str(offer.get("button", "Купить"))
	upgrade_detail_buy_button.disabled = maxed or coins < cost or shop_reputation < rep
	upgrade_detail_status.text = ""
	if not maxed and coins < cost:
		upgrade_detail_status.text = "Не хватает %d монет." % (cost - coins)
	elif not maxed and shop_reputation < rep:
		upgrade_detail_status.text = "Не хватает %d репутации." % (rep - shop_reputation)


func _close_upgrade_details() -> void:
	if upgrade_detail_panel != null:
		upgrade_detail_panel.visible = false
	if shop_upgrades_open:
		shop_upgrades_panel.visible = true
	selected_upgrade_id = ""


func _buy_selected_upgrade() -> void:
	if selected_upgrade_id.is_empty() or upgrade_detail_buy_button.disabled:
		return
	var bought_id := selected_upgrade_id
	_purchase_shop_upgrade(bought_id)
	_show_upgrade_details(bought_id)
	upgrade_detail_status.text = "Улучшение приобретено!"




func _update_precision_hint() -> void:
	if craft_timing_hint == null:
		return
	var tier_names: Array[String] = ["Деревянный", "Железный", "Золотой", "Алмазный", "Зачарованный"]
	var tier_windows: Array[String] = ["70–86%", "64–90%", "56–94%", "52–98%", "48–99%"]
	var tier := clampi(hook_upgrade_level, 0, 4)
	var hint := "%s крючок: зелёная зона %s." % [tier_names[tier], tier_windows[tier]]
	if has_crochet_lamp:
		hint += " Лампа дополнительно расширяет зону."
	craft_timing_hint.text = hint

func _get_precision_window() -> Vector2:
	var windows: Array[Vector2] = [Vector2(0.70, 0.86), Vector2(0.64, 0.90), Vector2(0.56, 0.94), Vector2(0.52, 0.98), Vector2(0.48, 0.99)]
	var window := windows[clampi(hook_upgrade_level, 0, 4)]
	if has_crochet_lamp:
		window.x = maxf(0.42, window.x - 0.04)
		window.y = minf(0.995, window.y + 0.04)
	return window

func _is_precise_stitch(value: float) -> bool:
	var window := _get_precision_window()
	return value >= window.x and value <= window.y


func _purchase_shop_upgrade(upgrade_id: String) -> void:
	var target_id := upgrade_id
	if target_id == "precision_hook" or target_id == "gold_hook":
		target_id = "hook"
	if target_id == "waiting_area":
		if has_waiting_area or coins < 50 or shop_reputation < 3:
			return
		coins -= 50
		shop_reputation -= 3
		has_waiting_area = true
		_show_message("Готово! Котики теперь ждут на 30 секунд дольше.")
	elif target_id == "showcase":
		if has_showcase or coins < 50 or shop_reputation < 5:
			return
		coins -= 50
		shop_reputation -= 5
		has_showcase = true
		_show_message("Готово! Витрина добавляет 2 монеты к оплате за заказ.")
	elif target_id == "hook":
		if hook_upgrade_level >= HOOK_UPGRADE_NAMES.size():
			return
		var cost := HOOK_UPGRADE_COSTS[hook_upgrade_level]
		var rep_cost := HOOK_UPGRADE_REPUTATION_COSTS[hook_upgrade_level]
		if coins < cost or shop_reputation < rep_cost:
			return
		coins -= cost
		shop_reputation -= rep_cost
		hook_upgrade_level += 1
		has_precision_hook = hook_upgrade_level >= 1
		has_gold_hook = hook_upgrade_level >= 2
		_update_precision_hint()
		_show_message("Крючок улучшен: %s!" % HOOK_UPGRADE_NAMES[hook_upgrade_level - 1])
	elif target_id == "crochet_lamp":
		if has_crochet_lamp or coins < 90 or shop_reputation < 9:
			return
		coins -= 90
		shop_reputation -= 9
		has_crochet_lamp = true
		_update_precision_hint()
		_show_message("Лампа закреплена и направляет свет прямо на вязание.")
	elif target_id == "inventory":
		if inventory_upgrade_level >= MAX_INVENTORY_UPGRADE_LEVEL:
			return
		var cost := INVENTORY_UPGRADE_COSTS[inventory_upgrade_level]
		var rep_cost := INVENTORY_UPGRADE_REPUTATION_COSTS[inventory_upgrade_level]
		if coins < cost or shop_reputation < rep_cost:
			return
		coins -= cost
		shop_reputation -= rep_cost
		inventory_upgrade_level += 1
		_update_inventory_ui()
		_show_message("Рюкзак увеличен до %d ячеек — теперь можно носить %d клубков." % [_get_inventory_slot_capacity(), _get_inventory_capacity()])
	elif target_id == "workshop":
		if workshop_level >= WORKSHOP_UPGRADE_COSTS.size():
			return
		var cost := WORKSHOP_UPGRADE_COSTS[workshop_level]
		var rep_cost := WORKSHOP_UPGRADE_REPUTATION_COSTS[workshop_level]
		if coins < cost or shop_reputation < rep_cost:
			return
		coins -= cost
		shop_reputation -= rep_cost
		workshop_level += 1
		_refresh_recipe_options()
		_show_message("Мастерская улучшена до уровня %d! Открыты новые схемы вязания." % workshop_level)
	else:
		return
	_update_economy_ui()
	_update_shop_upgrades_ui()
	AudioManager.play_sound("upgrade_purchase", "Effects", -3.0)
	_save_game()

func _update_order_queue_ui() -> void:
	if order_queue_label == null:
		return
	if pending_order_queue.is_empty():
		order_queue_label.text = "ОЧЕРЕДЬ ЗАКАЗОВ\nПока заказов нет"
		return
	var lines: Array[String] = ["ОЧЕРЕДЬ ЗАКАЗОВ"]
	for index in range(mini(pending_order_queue.size(), ORDER_QUEUE_CAPACITY)):
		var order: Dictionary = pending_order_queue[index]
		var marker := "СЕЙЧАС" if index == 0 else "ДАЛЕЕ %d" % index
		var repeat_note := " (снова)" if int(order.get("visit_number", 1)) > 1 else ""
		lines.append("%s: %s%s\n  %s — не ниже «%s»" % [
			marker,
			str(order.get("customer_name", "Котик")),
			repeat_note,
			str(order.get("recipe_name", "Изделие")),
			str(order.get("required_quality", "Простое"))
		])
	order_queue_label.text = "\n".join(lines)


func _make_customer_order(order_index: int) -> Dictionary:
	var customer_names: Array[String] = ["Луна", "Плюш", "Марципан", "Снежок", "Пиксель", "Ириска"]
	var fur_colors: Array[Color] = [
		Color(0.88, 0.73, 0.56),
		Color(0.48, 0.46, 0.55),
		Color(0.92, 0.63, 0.38),
		Color(0.90, 0.88, 0.82),
		Color(0.55, 0.66, 0.70),
		Color(0.83, 0.61, 0.68)
	]
	var personalities: Array[String] = ["Мечтатель", "Коллекционер", "Практик", "Перфекционист", "Весельчак", "Модница"]
	var quality_requirements: Array[String] = ["Отличное", "Хорошее", "Простое", "Отличное", "Хорошее", "Отличное"]
	var customer_index := posmod(order_index, customer_names.size())
	var visit_number := int(order_index / customer_names.size()) + 1
	var unlocked_recipes := _get_unlocked_recipes(false)
	var recipe_index := posmod(order_index + visit_number - 1, unlocked_recipes.size())
	var quality_index := posmod(order_index + visit_number - 1, quality_requirements.size())
	var required_quality := quality_requirements[quality_index]
	if shop_rating_count >= 2 and float(shop_rating_total) / float(shop_rating_count) < 3.0:
		var easy_order_roll := posmod(order_index * 7 + visit_number, 10)
		if easy_order_roll < 8:
			required_quality = "Простое"
		else:
			required_quality = "Хорошее"
	var recipe: Dictionary = unlocked_recipes[recipe_index]
	return {
		"order_number": order_index + 1,
		"customer_name": customer_names[customer_index],
		"customer_index": customer_index,
		"fur_color": fur_colors[customer_index].to_html(false),
		"recipe_id": str(recipe.get("id", "plush_cat")),
		"recipe_name": str(recipe.get("name", "Вязаный котик")),
		"required_quality": required_quality,
		"personality_name": personalities[customer_index],
		"visit_number": visit_number
	}


func _ensure_order_queue() -> void:
	while pending_order_queue.size() < ORDER_QUEUE_CAPACITY:
		var next_order_index := orders_resolved + pending_order_queue.size()
		pending_order_queue.append(_make_customer_order(next_order_index))
	_update_order_queue_ui()


func _build_golden_story_panels() -> void:
	golden_pattern_canvas = CanvasLayer.new()
	golden_pattern_canvas.name = "GoldenPatternCanvas"
	golden_pattern_canvas.layer = 18
	golden_pattern_canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(golden_pattern_canvas)
	golden_pattern_panel = PanelContainer.new()
	golden_pattern_panel.name = "GoldenSweaterPatternPanel"
	golden_pattern_panel.set_anchors_preset(Control.PRESET_CENTER)
	golden_pattern_panel.offset_left = -320.0
	golden_pattern_panel.offset_top = -220.0
	golden_pattern_panel.offset_right = 320.0
	golden_pattern_panel.offset_bottom = 220.0
	golden_pattern_panel.custom_minimum_size = Vector2(640.0, 440.0)
	golden_pattern_panel.visible = false
	var pattern_style := StyleBoxFlat.new()
	pattern_style.bg_color = Color(0.16, 0.12, 0.12, 0.98)
	pattern_style.border_color = Color(1.0, 0.74, 0.25)
	pattern_style.set_border_width_all(3)
	pattern_style.set_corner_radius_all(16)
	pattern_style.content_margin_left = 22.0
	pattern_style.content_margin_right = 22.0
	pattern_style.content_margin_top = 18.0
	pattern_style.content_margin_bottom = 18.0
	golden_pattern_panel.add_theme_stylebox_override("panel", pattern_style)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	golden_pattern_panel.add_child(layout)
	var title := Label.new()
	title.text = "✦  ВЫКРОЙКА ОТКРЫТА  ✦"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.40))
	layout.add_child(title)
	var sweater_title := Label.new()
	sweater_title.text = "ЗОЛОТОЙ СВИТЕР"
	sweater_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sweater_title.add_theme_font_size_override("font_size", 30)
	sweater_title.add_theme_color_override("font_color", Color(1.0, 0.91, 0.62))
	layout.add_child(sweater_title)
	var preview := Control.new()
	preview.name = "GoldenSweaterPatternPreview"
	preview.custom_minimum_size = Vector2(220.0, 145.0)
	preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var body_shape := ColorRect.new()
	body_shape.position = Vector2(80.0, 25.0)
	body_shape.size = Vector2(60.0, 95.0)
	body_shape.color = Color(0.94, 0.62, 0.12)
	preview.add_child(body_shape)
	for side in [-1.0, 1.0]:
		var sleeve := ColorRect.new()
		sleeve.position = Vector2(33.0 if side < 0.0 else 139.0, 36.0)
		sleeve.size = Vector2(45.0, 76.0)
		sleeve.color = Color(0.98, 0.72, 0.20)
		preview.add_child(sleeve)
	var collar := ColorRect.new()
	collar.position = Vector2(91.0, 20.0)
	collar.size = Vector2(38.0, 15.0)
	collar.color = Color(1.0, 0.86, 0.43)
	preview.add_child(collar)
	layout.add_child(preview)
	var details := Label.new()
	details.text = "Для вязания нужно:\n• 5 золотых мотков из тайника\n• 100 петель\n• не меньше 50 точных петель из 100"
	details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	details.add_theme_font_size_override("font_size", 18)
	details.add_theme_color_override("font_color", Color(1.0, 0.94, 0.83))
	layout.add_child(details)
	var close_pattern := Button.new()
	close_pattern.text = "Сохранить выкройку"
	close_pattern.custom_minimum_size = Vector2(0.0, 42.0)
	close_pattern.pressed.connect(_close_golden_pattern_panel)
	layout.add_child(close_pattern)
	golden_pattern_canvas.add_child(golden_pattern_panel)

	golden_victory_canvas = CanvasLayer.new()
	golden_victory_canvas.name = "GoldenVictoryCanvas"
	golden_victory_canvas.layer = 35
	golden_victory_canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(golden_victory_canvas)
	golden_victory_panel = PanelContainer.new()
	golden_victory_panel.name = "GameCompletedPanel"
	golden_victory_panel.set_anchors_preset(Control.PRESET_CENTER)
	golden_victory_panel.offset_left = -350.0
	golden_victory_panel.offset_top = -220.0
	golden_victory_panel.offset_right = 350.0
	golden_victory_panel.offset_bottom = 220.0
	golden_victory_panel.custom_minimum_size = Vector2(700.0, 440.0)
	golden_victory_panel.visible = false
	var victory_style := StyleBoxFlat.new()
	victory_style.bg_color = Color(0.14, 0.105, 0.10, 0.98)
	victory_style.border_color = Color(1.0, 0.75, 0.25)
	victory_style.set_border_width_all(3)
	victory_style.set_corner_radius_all(18)
	victory_style.content_margin_left = 28.0
	victory_style.content_margin_right = 28.0
	victory_style.content_margin_top = 28.0
	victory_style.content_margin_bottom = 24.0
	golden_victory_panel.add_theme_stylebox_override("panel", victory_style)
	var victory_layout := VBoxContainer.new()
	victory_layout.add_theme_constant_override("separation", 14)
	golden_victory_panel.add_child(victory_layout)
	var victory_title := Label.new()
	victory_title.name = "VictoryTitle"
	victory_title.text = "✦  ТЫ ПРОШЁЛ «МУР-МОТОК»!  ✦"
	victory_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	victory_title.add_theme_font_size_override("font_size", 29)
	victory_title.add_theme_color_override("font_color", Color(1.0, 0.83, 0.39))
	victory_layout.add_child(victory_title)
	var victory_story := Label.new()
	victory_story.text = "Ты нашёл золотую нить, связал свой свитер и долетел до Луны.\nМастерская всегда будет помнить твою историю."
	victory_story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	victory_story.add_theme_font_size_override("font_size", 18)
	victory_story.add_theme_color_override("font_color", Color(1.0, 0.94, 0.84))
	victory_layout.add_child(victory_story)
	var time_caption := Label.new()
	time_caption.text = "ВРЕМЯ ПРОХОЖДЕНИЯ"
	time_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_caption.add_theme_font_size_override("font_size", 16)
	time_caption.add_theme_color_override("font_color", Color(0.94, 0.79, 0.58))
	victory_layout.add_child(time_caption)
	victory_time_label = Label.new()
	victory_time_label.name = "VictoryTimeLabel"
	victory_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	victory_time_label.add_theme_font_size_override("font_size", 38)
	victory_time_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.52))
	victory_layout.add_child(victory_time_label)
	var menu_button := Button.new()
	menu_button.text = "В главное меню"
	menu_button.custom_minimum_size = Vector2(0.0, 46.0)
	menu_button.pressed.connect(_return_to_main_menu)
	victory_layout.add_child(menu_button)
	var quit_button := Button.new()
	quit_button.text = "Выйти из игры"
	quit_button.pressed.connect(func() -> void:
		_save_game()
		get_tree().quit()
	)
	victory_layout.add_child(quit_button)
	golden_victory_canvas.add_child(golden_victory_panel)


func _open_golden_pattern_panel() -> void:
	if golden_pattern_panel == null or not golden_yarn_found or golden_sweater_knitted:
		return
	golden_pattern_open = true
	golden_pattern_panel.visible = true
	get_tree().paused = true
	if player != null and is_instance_valid(player):
		player.process_mode = Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_golden_pattern_panel() -> void:
	golden_pattern_open = false
	if golden_pattern_panel != null:
		golden_pattern_panel.visible = false
	get_tree().paused = false
	if player != null and is_instance_valid(player):
		player.process_mode = Node.PROCESS_MODE_PAUSABLE
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _format_game_time(total_seconds: float) -> String:
	var seconds_total := maxi(0, int(floor(total_seconds)))
	var hours := int(seconds_total / 3600)
	var minutes := int((seconds_total % 3600) / 60)
	return "%02d:%02d:%02d" % [hours, minutes, seconds_total % 60]


func _show_victory_screen() -> void:
	if golden_victory_panel == null:
		return
	ending_in_progress = false
	game_completed = true
	story_step = 7
	if NetworkManager.is_session_active() and NetworkManager.is_host():
		NetworkManager.set_shared_story_step(7)
	if completion_time_seconds <= 0.0:
		completion_time_seconds = game_elapsed_seconds
	if victory_time_label != null:
		victory_time_label.text = _format_game_time(completion_time_seconds)
	golden_victory_panel.visible = true
	if ending_overlay != null and is_instance_valid(ending_overlay):
		ending_overlay.visible = false
	if (ending_camera == null or not is_instance_valid(ending_camera)) and player != null:
		var first_camera := player.get_node_or_null("Head/Camera3D") as Camera3D
		if first_camera != null:
			first_camera.current = true
	if player != null and is_instance_valid(player):
		player.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_story_tracker()
	_save_game()


func _add_golden_sweater_to_avatar(avatar: Node3D) -> void:
	if avatar == null:
		return
	var previous := avatar.get_node_or_null("GoldenSweaterOnAvatar") as Node3D
	if previous != null:
		ending_sweater_visual = previous
		return
	ending_sweater_visual = Node3D.new()
	ending_sweater_visual.name = "GoldenSweaterOnAvatar"
	avatar.add_child(ending_sweater_visual)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.68, 0.15)
	gold.metallic = 0.22
	gold.roughness = 0.36
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.48, 0.06)
	gold.emission_energy_multiplier = 1.35
	var bright := StandardMaterial3D.new()
	bright.albedo_color = Color(1.0, 0.86, 0.38)
	bright.metallic = 0.15
	bright.roughness = 0.30
	bright.emission_enabled = true
	bright.emission = Color(1.0, 0.68, 0.15)
	bright.emission_energy_multiplier = 1.6
	var body := MeshInstance3D.new()
	body.name = "GoldenSweaterBody"
	var body_mesh := SphereMesh.new()
	body_mesh.radius = 1.0
	body_mesh.height = 2.0
	body.mesh = body_mesh
	body.position = Vector3(0.0, 0.66, 0.055)
	body.scale = Vector3(0.455, 0.405, 0.49)
	body.material_override = gold
	ending_sweater_visual.add_child(body)
	var collar := MeshInstance3D.new()
	collar.name = "GoldenSweaterCollar"
	var collar_mesh := TorusMesh.new()
	collar_mesh.inner_radius = 0.24
	collar_mesh.outer_radius = 0.30
	collar.mesh = collar_mesh
	collar.position = Vector3(0.0, 1.00, 0.015)
	collar.scale = Vector3(1.0, 1.0, 0.76)
	collar.material_override = bright
	ending_sweater_visual.add_child(collar)
	for side in [-1.0, 1.0]:
		var sleeve := MeshInstance3D.new()
		sleeve.name = "GoldenSweaterSleeve"
		var sleeve_mesh := CapsuleMesh.new()
		sleeve_mesh.radius = 0.155
		sleeve_mesh.height = 0.60
		sleeve.mesh = sleeve_mesh
		sleeve.position = Vector3(side * 0.41, 0.62, 0.04)
		sleeve.rotation.z = side * deg_to_rad(29.0)
		sleeve.material_override = gold
		ending_sweater_visual.add_child(sleeve)
		var cuff := MeshInstance3D.new()
		cuff.name = "GoldenSweaterCuff"
		var cuff_mesh := TorusMesh.new()
		cuff_mesh.inner_radius = 0.115
		cuff_mesh.outer_radius = 0.16
		cuff.mesh = cuff_mesh
		cuff.position = Vector3(side * 0.53, 0.34, 0.035)
		cuff.rotation = Vector3(deg_to_rad(90.0), 0.0, side * deg_to_rad(25.0))
		cuff.material_override = bright
		ending_sweater_visual.add_child(cuff)


func _apply_golden_glow(node: Node, material: Material) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).material_overlay = material
	for child in node.get_children():
		_apply_golden_glow(child, material)


func _begin_ending_cutscene() -> void:
	if skip_ending_cutscene_for_tests or ending_in_progress or game_completed or not golden_sweater_knitted:
		return
	if player == null or not is_instance_valid(player):
		return
	ending_in_progress = true
	if golden_pattern_panel != null:
		golden_pattern_panel.visible = false
	golden_pattern_open = false
	if golden_victory_panel != null:
		golden_victory_panel.visible = false
	var start_position := player.global_position
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	player.set_process_input(false)
	player.set_process_unhandled_input(false)
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if prompt_label != null:
		prompt_label.visible = false
	if message_label != null:
		message_label.visible = false
	if story_tracker_panel != null:
		story_tracker_panel.visible = false
	if customer_timer_hud_label != null:
		customer_timer_hud_label.visible = false
	if economy_label != null:
		economy_label.visible = false
	if order_history_label != null:
		order_history_label.visible = false
	if order_queue_label != null:
		order_queue_label.visible = false
	var first_camera := player.get_node_or_null("Head/Camera3D") as Camera3D
	if first_camera != null:
		first_camera.current = false
	var avatar := player.get_node_or_null("CharacterAvatar") as Node3D
	if avatar != null:
		avatar.visible = true
		_add_golden_sweater_to_avatar(avatar)
	var aura_material := StandardMaterial3D.new()
	aura_material.albedo_color = Color(1.0, 0.76, 0.27, 0.35)
	aura_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_material.emission_enabled = true
	aura_material.emission = Color(1.0, 0.55, 0.10)
	aura_material.emission_energy_multiplier = 1.55
	if avatar != null:
		_apply_golden_glow(avatar, aura_material)
	var aura_light := OmniLight3D.new()
	aura_light.name = "GoldenCharacterAura"
	aura_light.position = Vector3(0.0, 1.0, 0.0)
	aura_light.light_color = Color(1.0, 0.65, 0.18)
	aura_light.light_energy = 0.0
	aura_light.omni_range = 7.0
	aura_light.light_cull_mask = 7
	player.add_child(aura_light)

	ending_moon = Node3D.new()
	ending_moon.name = "EndingMoon"
	var flight_delta := Vector3(0.0, 15.5, -24.0)
	var destination := start_position + flight_delta
	add_child(ending_moon)
	ending_moon.global_position = destination + Vector3(0.0, 2.0, -6.0)
	var moon := MeshInstance3D.new()
	moon.name = "EndingMoonSphere"
	var moon_mesh := SphereMesh.new()
	moon_mesh.radius = 5.0
	moon_mesh.height = 10.0
	moon_mesh.radial_segments = 40
	moon_mesh.rings = 24
	moon.mesh = moon_mesh
	var moon_material := StandardMaterial3D.new()
	moon_material.albedo_color = Color(1.0, 0.88, 0.67)
	moon_material.roughness = 0.95
	moon_material.emission_enabled = true
	moon_material.emission = Color(1.0, 0.74, 0.45)
	moon_material.emission_energy_multiplier = 0.72
	moon.material_override = moon_material
	ending_moon.add_child(moon)
	for crater_index in range(7):
		var crater := MeshInstance3D.new()
		crater.name = "EndingMoonCrater_%d" % crater_index
		var crater_mesh := SphereMesh.new()
		crater_mesh.radius = 1.0
		crater_mesh.height = 2.0
		crater.mesh = crater_mesh
		var angle := TAU * float(crater_index) / 7.0
		crater.position = Vector3(cos(angle) * 2.4, sin(angle * 1.7) * 2.0, 4.35)
		crater.scale = Vector3(0.42 + float(crater_index % 3) * 0.08, 0.28 + float(crater_index % 2) * 0.07, 0.12)
		var crater_material := StandardMaterial3D.new()
		crater_material.albedo_color = Color(0.79, 0.67, 0.51)
		crater.material_override = crater_material
		ending_moon.add_child(crater)
	var moon_light := OmniLight3D.new()
	moon_light.position = Vector3(0.0, 0.0, 4.0)
	moon_light.light_color = Color(1.0, 0.82, 0.59)
	moon_light.light_energy = 1.6
	moon_light.omni_range = 25.0
	moon_light.light_cull_mask = 7
	ending_moon.add_child(moon_light)

	if ending_camera_rig != null and is_instance_valid(ending_camera_rig):
		ending_camera_rig.queue_free()
	ending_camera_rig = Node3D.new()
	ending_camera_rig.name = "EndingCameraRig"
	add_child(ending_camera_rig)
	ending_camera_rig.global_position = start_position + Vector3(6.0, 3.0, 8.0)
	ending_camera_rig.look_at(start_position + Vector3(0.0, 0.95, 0.0), Vector3.UP)
	ending_camera = Camera3D.new()
	ending_camera.name = "EndingCamera"
	ending_camera.fov = 54.0
	ending_camera.cull_mask = 7
	ending_camera_rig.add_child(ending_camera)
	ending_camera.current = true

	ending_canvas = CanvasLayer.new()
	ending_canvas.name = "EndingCinematicCanvas"
	ending_canvas.layer = 30
	ending_canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ending_canvas)
	ending_overlay = ColorRect.new()
	ending_overlay.name = "EndingFadeOverlay"
	ending_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ending_overlay.color = Color(0.025, 0.015, 0.035, 0.0)
	ending_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ending_canvas.add_child(ending_overlay)
	ending_caption = Label.new()
	ending_caption.name = "EndingCaption"
	ending_caption.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	ending_caption.offset_left = -420.0
	ending_caption.offset_top = -112.0
	ending_caption.offset_right = 420.0
	ending_caption.offset_bottom = -54.0
	ending_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ending_caption.add_theme_font_size_override("font_size", 30)
	ending_caption.add_theme_color_override("font_color", Color(1.0, 0.88, 0.56))
	ending_caption.text = "Золотая нить пробуждается..."
	ending_canvas.add_child(ending_caption)
	AudioManager.set_location("golden")

	var glow_tween := create_tween()
	glow_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	glow_tween.tween_property(aura_light, "light_energy", 3.4, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	glow_tween.parallel().tween_property(aura_light, "omni_range", 11.0, 2.2)
	if ending_sweater_visual != null:
		glow_tween.parallel().tween_property(ending_sweater_visual, "scale", Vector3.ONE * 1.07, 2.2)
	await glow_tween.finished
	ending_caption.text = "Ты начинаешь светиться золотом..."
	var glow_pause := create_tween()
	glow_pause.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	glow_pause.tween_interval(1.0)
	await glow_pause.finished
	var flight := create_tween()
	flight.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	flight.set_parallel(true)
	flight.tween_property(player, "global_position", destination, 6.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	flight.tween_property(ending_camera_rig, "global_position", destination + Vector3(6.0, 3.0, 8.0), 6.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	flight.tween_property(player, "rotation:z", deg_to_rad(-4.0), 2.0)
	await flight.finished
	ending_caption.text = "До самой Луны!"
	var moon_pause := create_tween()
	moon_pause.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	moon_pause.tween_interval(1.8)
	await moon_pause.finished
	var fade := create_tween()
	fade.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_property(ending_overlay, "color:a", 1.0, 1.0)
	await fade.finished
	_show_victory_screen()


func _build_story_tracker(canvas: CanvasLayer) -> void:
	story_tracker_panel = PanelContainer.new()
	story_tracker_panel.name = "StoryTracker"
	story_tracker_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	story_tracker_panel.offset_left = 18.0
	story_tracker_panel.offset_top = 56.0
	story_tracker_panel.offset_right = 370.0
	story_tracker_panel.offset_bottom = 190.0
	story_tracker_panel.custom_minimum_size = Vector2(352.0, 134.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.16, 0.12, 0.15, 0.88)
	panel_style.border_color = Color(0.72, 0.50, 0.40, 0.92)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 11.0
	panel_style.content_margin_right = 11.0
	panel_style.content_margin_top = 7.0
	panel_style.content_margin_bottom = 7.0
	story_tracker_panel.add_theme_stylebox_override("panel", panel_style)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 3)
	story_tracker_panel.add_child(content)
	story_heading_label = Label.new()
	story_heading_label.name = "StoryHeading"
	story_heading_label.add_theme_font_size_override("font_size", 12)
	story_heading_label.add_theme_color_override("font_color", Color(1.0, 0.83, 0.55))
	content.add_child(story_heading_label)
	story_body_label = Label.new()
	story_body_label.name = "StoryObjective"
	story_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_body_label.add_theme_font_size_override("font_size", 13)
	story_body_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.86))
	content.add_child(story_body_label)
	story_journal_button = Button.new()
	story_journal_button.name = "StoryJournalButton"
	story_journal_button.text = "ЖУРНАЛ ПОДСКАЗОК (J)"
	story_journal_button.custom_minimum_size = Vector2(0.0, 26.0)
	story_journal_button.visible = false
	story_journal_button.pressed.connect(_toggle_story_journal)
	content.add_child(story_journal_button)
	canvas.add_child(story_tracker_panel)
	_build_story_journal_panel(canvas)
	_update_story_tracker()


func _build_story_journal_panel(canvas: CanvasLayer) -> void:
	story_journal_panel = PanelContainer.new()
	story_journal_panel.name = "StoryJournalPanel"
	story_journal_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	story_journal_panel.set_anchors_preset(Control.PRESET_CENTER)
	story_journal_panel.offset_left = -340.0
	story_journal_panel.offset_top = -205.0
	story_journal_panel.offset_right = 340.0
	story_journal_panel.offset_bottom = 205.0
	story_journal_panel.custom_minimum_size = Vector2(680.0, 410.0)
	story_journal_panel.visible = false
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.17, 0.13, 0.15, 0.97)
	panel_style.border_color = Color(0.79, 0.60, 0.42, 1.0)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(12)
	panel_style.content_margin_left = 22.0
	panel_style.content_margin_right = 22.0
	panel_style.content_margin_top = 18.0
	panel_style.content_margin_bottom = 16.0
	story_journal_panel.add_theme_stylebox_override("panel", panel_style)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	story_journal_panel.add_child(content)
	var heading := Label.new()
	heading.text = "ДНЕВНИК • ЛЕГЕНДА О ЗОЛОТОЙ НИТИ"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 22)
	heading.add_theme_color_override("font_color", Color(1.0, 0.84, 0.58))
	content.add_child(heading)
	var journal_scroll := ScrollContainer.new()
	journal_scroll.name = "StoryJournalScroll"
	journal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	journal_scroll.custom_minimum_size = Vector2(0.0, 300.0)
	content.add_child(journal_scroll)
	story_journal_label = Label.new()
	story_journal_label.name = "StoryJournalText"
	story_journal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_journal_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	story_journal_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story_journal_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	story_journal_label.custom_minimum_size = Vector2(620.0, 0.0)
	story_journal_label.add_theme_font_size_override("font_size", 16)
	story_journal_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.83))
	journal_scroll.add_child(story_journal_label)
	var close_button := Button.new()
	close_button.text = "Закрыть журнал  •  J"
	close_button.custom_minimum_size = Vector2(0.0, 38.0)
	close_button.pressed.connect(_toggle_story_journal)
	content.add_child(close_button)
	canvas.add_child(story_journal_panel)
	_update_story_journal()


func _toggle_story_journal() -> void:
	if story_journal_panel == null or not is_instance_valid(story_journal_panel):
		return
	if story_step < 3 or NetworkManager.is_session_active() or in_main_menu:
		return
	story_journal_open = not story_journal_open
	story_journal_panel.visible = story_journal_open
	if story_journal_open:
		_update_story_journal()
		get_tree().paused = true
		if player != null and is_instance_valid(player):
			player.process_mode = Node.PROCESS_MODE_ALWAYS
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		get_tree().paused = false
		if player != null and is_instance_valid(player):
			player.process_mode = Node.PROCESS_MODE_PAUSABLE
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _get_story_journal_text() -> String:
	var lines: Array[String] = [
		"ЛЕГЕНДА",
		"После первой продажи ты узнал о золотом клубке, спрятанном среди обычной пряжи. Говорят, из него можно связать особенный свитер.",
		"",
		"СЛУХИ КОТИКОВ"
	]
	if story_rumors_heard.is_empty():
		lines.append("Пока никто не рассказал новых подробностей.")
	else:
		for rumor in story_rumors_heard:
			lines.append("• %s (%s): %s" % [
				str(rumor.get("customer", "Котик")),
				str(rumor.get("personality", "характер")),
				str(rumor.get("line", ""))
			])
	lines.append("")
	if golden_yarn_found:
		lines.append("НАЙДЕНО: золотой моток. Выкройка золотого свитера открыта.")
	elif golden_yarn_used:
		lines.append("Золотой моток уже стал частью свитера.")
	lines.append("")
	lines.append("НАЙДЕННЫЕ ЗАПИСКИ")
	var any_note := false
	for raw_note_id in STORY_NOTE_DATA.keys():
		var note_id := str(raw_note_id)
		if not story_notes_found.has(note_id):
			continue
		any_note = true
		var note_data: Dictionary = STORY_NOTE_DATA[note_id]
		lines.append(str(note_data.get("title", "Записка")))
		lines.append(str(note_data.get("body", "")))
		lines.append("")
	if not any_note:
		lines.append("Записок пока нет. Одну можно отыскать в мастерской, вторую — в ангаре.")
	return "\n".join(lines)


func _update_story_journal() -> void:
	if story_journal_label != null:
		story_journal_label.text = _get_story_journal_text()


func _build_story_note(note_id: String, note_position: Vector3, note_yaw: float) -> StaticBody3D:
	var note := StaticBody3D.new()
	note.name = "StoryNote_%s" % note_id
	note.set_script(STORY_NOTE_SCRIPT)
	note.position = note_position
	note.rotation.y = note_yaw
	var note_data: Dictionary = STORY_NOTE_DATA.get(note_id, {})
	note.call("configure", self, note_id, str(note_data.get("title", "Старая записка")))
	add_child(note)
	return note


func is_story_note_available(note_id: String) -> bool:
	return story_step >= 3 and STORY_NOTE_DATA.has(note_id) and not story_notes_found.has(note_id)


func read_story_note(note_id: String, _reader: Node = null) -> String:
	if NetworkManager.is_session_active():
		return NetworkManager.request_story_note_read(note_id)
	if story_step < 3:
		return "Чернила почти выцвели. Сначала нужно узнать легенду о золотом клубке."
	if not STORY_NOTE_DATA.has(note_id):
		return "На бумаге не осталось понятных слов."
	if story_notes_found.has(note_id):
		return "Эта записка уже переписана в дневник."
	story_notes_found.append(note_id)
	_update_story_tracker()
	_update_story_journal()
	_refresh_story_chapter_progress()
	_save_game()
	_toggle_story_journal()
	return "Записка добавлена в дневник подсказок."


func _has_unheard_story_rumor(customer: Node) -> bool:
	if story_step < 3 or customer == null or not is_instance_valid(customer) or not customer.has_method("get_story_rumor_line"):
		return false
	var personality := str(customer.get("personality_name"))
	for rumor in story_rumors_heard:
		if str(rumor.get("personality", "")) == personality:
			return false
	return true


func _try_story_rumor(customer: Node) -> String:
	if NetworkManager.is_session_active():
		return NetworkManager.request_story_rumor()
	if not _has_unheard_story_rumor(customer):
		return ""
	var personality := str(customer.get("personality_name"))
	var rumor_line := str(customer.call("get_story_rumor_line"))
	if rumor_line.is_empty():
		return ""
	var rumor_customer_name := str(customer.get("customer_name"))
	if rumor_customer_name.is_empty():
		rumor_customer_name = "Котик"
	story_rumors_heard.append({
		"personality": personality,
		"customer": rumor_customer_name,
		"line": rumor_line
	})
	if customer.has_method("say_dialogue_line"):
		customer.call("say_dialogue_line", rumor_line, 7.0, "surprised")
	_update_story_tracker()
	_update_story_journal()
	_refresh_story_chapter_progress()
	_save_game()
	return rumor_line


func _is_story_chapter_two_complete() -> bool:
	return story_notes_found.size() >= STORY_NOTE_DATA.size() and story_rumors_heard.size() >= 2


func _refresh_story_chapter_progress() -> void:
	if NetworkManager.is_session_active():
		return
	if story_step == 3 and _is_story_chapter_two_complete():
		story_step = 4
		_refresh_golden_hideout()
		_update_story_tracker()
		_update_story_journal()
		_show_message("Ты собрал две старые записи и услышал разные версии легенды. Теперь известно: ищи звёздную метку возле старой партии пряжи в ангаре.", 7.0)
	else:
		_update_story_tracker()
		_update_story_journal()


func _update_story_tracker() -> void:
	if story_tracker_panel == null or not is_instance_valid(story_tracker_panel):
		return
	story_tracker_panel.visible = not in_main_menu
	if story_heading_label == null or story_body_label == null:
		return
	match story_step:
		0:
			story_heading_label.text = "ПРОЛОГ • ПЕРВЫЕ ПЕТЛИ"
			story_body_label.text = "Найди и подбери два клубка пряжи. (%d / 2)" % mini(_get_inventory_total(), 2)
		1:
			story_heading_label.text = "ПРОЛОГ • ПЕРВЫЕ ПЕТЛИ"
			story_body_label.text = "Свяжи своего первого вязаного котика на рабочем столе."
		2:
			story_heading_label.text = "ПРОЛОГ • ПЕРВЫЙ ЗАКАЗ"
			story_body_label.text = "Возьми котика со стола и продай его одному из покупателей в саду."
		3:
			story_heading_label.text = "ГЛАВА 2 • СЛЕДЫ ЗОЛОТОЙ НИТИ"
			story_body_label.text = "Легенда о золотом клубке открыта. Поговори с двумя разными котиками и найди две старые записки. Слухи: %d/2 • Записки: %d/2" % [mini(story_rumors_heard.size(), 2), mini(story_notes_found.size(), 2)]
		4:
			story_heading_label.text = "ГЛАВА 3 • ТАЙНИК ПОД ГОРОЙ"
			if not golden_hatch_open:
				story_body_label.text = "Подсказки собраны. Ищи звёздную метку и открой люк под горой пряжи в ангаре."
			else:
				story_body_label.text = "Спустись в тайник и собери пять золотых мотков: %d/5." % golden_yarn_count
		5:
			story_heading_label.text = "ГЛАВА 4 • ЗОЛОТАЯ ВЫКРОЙКА"
			story_body_label.text = "Пять золотых мотков у тебя в лапах. Свяжи 100 петель и попади точно не меньше 50 раз, чтобы свитер получился."
		6:
			story_heading_label.text = "ФИНАЛ • ПОЛЁТ К ЛУНЕ"
			story_body_label.text = "Золотой свитер готов. Золотое сияние поднимает тебя к Луне..."
		_:
			story_heading_label.text = "ИСТОРИЯ ЗАВЕРШЕНА"
			story_body_label.text = "Ты связал золотой свитер и завершил своё путешествие. Время: %s" % _format_game_time(completion_time_seconds)
	if story_journal_button != null:
		story_journal_button.visible = story_step >= 3
		story_journal_button.text = "ЖУРНАЛ ПОДСКАЗОК (J) • %d/4" % mini(story_notes_found.size() + story_rumors_heard.size(), 4)
	_update_story_journal()


func _advance_story(next_step: int, notification: String = "", duration: float = 3.2) -> void:
	if NetworkManager.is_session_active():
		if NetworkManager.is_host() and next_step > story_step:
			NetworkManager.set_shared_story_step(next_step)
			if not notification.is_empty():
				_show_message(notification, duration)
		return
	if next_step <= story_step:
		return
	story_step = clampi(next_step, 0, 7)
	_update_story_tracker()
	if not notification.is_empty():
		_show_message(notification, duration)


func _update_economy_ui() -> void:
	if economy_label == null:
		return
	economy_label.text = "Монеты: %d  •  Изделия: %d\nПокупки: %d  •  Репутация: %d\nРейтинг: %s\nПлохие отзывы: %d" % [
		coins,
		crafted_toys.size(),
		customers_served,
		shop_reputation,
		_get_shop_rating_text(),
		bad_reviews
	]
	_update_shop_upgrades_ui()


func _get_toy_price(quality: String, toy_name: String = "Вязаный котик") -> int:
	var base_price := 8
	for recipe in CRAFT_RECIPES:
		if str(recipe.name) == toy_name:
			base_price = int(recipe.base_price)
			break
	match quality:
		"Идеальное":
			return base_price + 18
		"Отличное":
			return base_price + 10
		"Хорошее":
			return base_price + 4
		_:
			return base_price


func _spawn_customer(restore_timer: bool = false) -> void:
	if not daytime_active:
		return
	if active_customer != null and is_instance_valid(active_customer):
		return
	_ensure_order_queue()
	if not restore_timer or customer_time_left <= 0.0:
		customer_time_left = _get_customer_wait_time()
	if pending_order_queue.is_empty():
		return

	var order: Dictionary = pending_order_queue[0]
	var customer_name := str(order.get("customer_name", "Луна"))
	var fur_color_hex := str(order.get("fur_color", "e0bb90")).trim_prefix("#")
	var fur_color := Color.from_string("#" + fur_color_hex, Color(0.88, 0.73, 0.56))
	var preferred_recipe_id := str(order.get("recipe_id", "plush_cat"))
	var preferred_recipe_name := str(order.get("recipe_name", "Вязаный котик"))
	var required_quality := str(order.get("required_quality", "Простое"))
	var personality_name := str(order.get("personality_name", "Мечтатель"))
	var visit_number := maxi(1, int(order.get("visit_number", 1)))

	var customer := StaticBody3D.new()
	customer.name = "Customer_%02d" % int(order.get("order_number", orders_resolved + 1))
	customer.position = Vector3(-1.45, 0.0, 11.8)
	customer.process_mode = Node.PROCESS_MODE_PAUSABLE
	customer.set_script(CUSTOMER_CAT_SCRIPT)
	customer.add_to_group("customers")
	customer.add_to_group("interactable")
	customer.call("configure", self, customer_name, fur_color, preferred_recipe_id, preferred_recipe_name, required_quality, personality_name, visit_number)
	customer.set_meta("order_number", int(order.get("order_number", orders_resolved + 1)))

	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	collision.position = Vector3(0.0, 0.66, 0.0)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.43
	capsule.height = 1.35
	collision.shape = capsule
	customer.add_child(collision)

	var fur_material := StandardMaterial3D.new()
	fur_material.albedo_color = fur_color
	fur_material.roughness = 0.98
	var dark_material := StandardMaterial3D.new()
	dark_material.albedo_color = Color(0.20, 0.16, 0.18)
	var nose_material := StandardMaterial3D.new()
	nose_material.albedo_color = Color(0.94, 0.58, 0.65)

	var body := MeshInstance3D.new()
	body.name = "CatBody"
	var body_mesh := SphereMesh.new()
	body_mesh.radius = 0.43
	body_mesh.height = 0.78
	body.mesh = body_mesh
	body.position = Vector3(0.0, 0.36, 0.04)
	body.scale = Vector3(1.08, 0.84, 1.22)
	body.material_override = fur_material
	customer.add_child(body)
	var leg_mesh := CapsuleMesh.new()
	leg_mesh.radius = 0.078
	leg_mesh.height = 0.30
	for side in [-1.0, 1.0]:
		for is_front in [true, false]:
			var leg := MeshInstance3D.new()
			leg.name = ("CatFrontLegLeft" if side < 0.0 else "CatFrontLegRight") if is_front else ("CatBackLegLeft" if side < 0.0 else "CatBackLegRight")
			leg.mesh = leg_mesh
			leg.position = Vector3(side * 0.235, 0.205, -0.18 if is_front else 0.265)
			leg.material_override = fur_material
			customer.add_child(leg)
	var chest_patch := MeshInstance3D.new()
	chest_patch.name = "CatChestPatch"
	var chest_mesh := SphereMesh.new()
	chest_mesh.radius = 0.18
	chest_mesh.height = 0.17
	chest_patch.mesh = chest_mesh
	chest_patch.position = Vector3(0.0, 0.36, -0.295)
	chest_patch.scale = Vector3(1.0, 0.92, 0.40)
	var chest_material := StandardMaterial3D.new()
	chest_material.albedo_color = fur_color.lightened(0.17)
	chest_material.roughness = 0.98
	chest_patch.material_override = chest_material
	customer.add_child(chest_patch)
	var head := MeshInstance3D.new()
	head.name = "CatHead"
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.36
	head_mesh.height = 0.64
	head.mesh = head_mesh
	head.position = Vector3(0.0, 0.91, -0.15)
	head.scale = Vector3(1.12, 1.0, 1.04)
	head.material_override = fur_material
	customer.add_child(head)

	for side in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		ear.name = "CatEarLeft" if side < 0.0 else "CatEarRight"
		var ear_mesh := CylinderMesh.new()
		ear_mesh.top_radius = 0.012
		ear_mesh.bottom_radius = 0.12
		ear_mesh.height = 0.27
		ear_mesh.radial_segments = 16
		ear.mesh = ear_mesh
		ear.position = Vector3(side * 0.205, 1.145, -0.14)
		ear.scale = Vector3(0.92, 1.0, 0.76)
		ear.rotation.z = side * deg_to_rad(-10.0)
		ear.material_override = fur_material
		customer.add_child(ear)
		var inner_ear := MeshInstance3D.new()
		inner_ear.name = "CatInnerEar"
		var inner_ear_mesh := CylinderMesh.new()
		inner_ear_mesh.top_radius = 0.004
		inner_ear_mesh.bottom_radius = 0.058
		inner_ear_mesh.height = 0.17
		inner_ear_mesh.radial_segments = 12
		inner_ear.mesh = inner_ear_mesh
		inner_ear.position = Vector3(side * 0.205, 1.15, -0.205)
		inner_ear.scale = Vector3(0.88, 0.90, 0.80)
		inner_ear.rotation.z = side * deg_to_rad(-10.0)
		inner_ear.material_override = nose_material
		customer.add_child(inner_ear)
		var eye := MeshInstance3D.new()
		eye.name = "CatEye" if side < 0.0 else "CatEyeRight"
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.043
		eye_mesh.height = 0.078
		eye.mesh = eye_mesh
		eye.position = Vector3(side * 0.125, 0.94, -0.468)
		eye.material_override = dark_material
		customer.add_child(eye)
		var eye_glint := MeshInstance3D.new()
		eye_glint.name = "CatEyeGlint" if side < 0.0 else "CatEyeGlintRight"
		var eye_glint_mesh := SphereMesh.new()
		eye_glint_mesh.radius = 0.012
		eye_glint_mesh.height = 0.022
		eye_glint.mesh = eye_glint_mesh
		eye_glint.position = Vector3(side * 0.113, 0.958, -0.505)
		var glint_material := StandardMaterial3D.new()
		glint_material.albedo_color = Color(1.0, 0.96, 0.88)
		eye_glint.material_override = glint_material
		customer.add_child(eye_glint)

	# Small eyebrows make each mood readable even from the garden doorway.
	for side in [-1.0, 1.0]:
		var brow := MeshInstance3D.new()
		brow.name = "CatBrowLeft" if side < 0.0 else "CatBrowRight"
		var brow_mesh := CapsuleMesh.new()
		brow_mesh.radius = 0.012
		brow_mesh.height = 0.075
		brow.mesh = brow_mesh
		brow.position = Vector3(side * 0.13, 1.025, -0.488)
		brow.rotation.z = PI * 0.5 - side * deg_to_rad(8.0)
		brow.material_override = dark_material
		customer.add_child(brow)

	var open_mouth := MeshInstance3D.new()
	open_mouth.name = "CatOpenMouth"
	var open_mouth_mesh := SphereMesh.new()
	open_mouth_mesh.radius = 0.052
	open_mouth_mesh.height = 0.095
	open_mouth.mesh = open_mouth_mesh
	open_mouth.position = Vector3(0.0, 0.765, -0.548)
	open_mouth.scale = Vector3(0.88, 1.0, 0.42)
	open_mouth.material_override = dark_material
	open_mouth.visible = false
	customer.add_child(open_mouth)

	var cheek_material := StandardMaterial3D.new()
	cheek_material.albedo_color = Color(1.0, 0.49, 0.62, 0.58)
	cheek_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cheek_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	cheek_material.roughness = 1.0
	for side in [-1.0, 1.0]:
		var cheek := MeshInstance3D.new()
		cheek.name = "CatCheekLeft" if side < 0.0 else "CatCheekRight"
		var cheek_mesh := SphereMesh.new()
		cheek_mesh.radius = 0.065
		cheek_mesh.height = 0.045
		cheek.mesh = cheek_mesh
		cheek.position = Vector3(side * 0.235, 0.825, -0.463)
		cheek.scale = Vector3(1.0, 0.62, 0.30)
		cheek.material_override = cheek_material
		cheek.visible = false
		customer.add_child(cheek)
	var muzzle_material := StandardMaterial3D.new()
	muzzle_material.albedo_color = fur_color.lightened(0.30)
	muzzle_material.roughness = 0.98
	for side in [-1.0, 1.0]:
		var muzzle := MeshInstance3D.new()
		muzzle.name = "CatMuzzleLeft" if side < 0.0 else "CatMuzzleRight"
		var muzzle_mesh := SphereMesh.new()
		muzzle_mesh.radius = 0.105
		muzzle_mesh.height = 0.11
		muzzle.mesh = muzzle_mesh
		muzzle.position = Vector3(side * 0.065, 0.82, -0.475)
		muzzle.scale = Vector3(1.05, 0.80, 0.62)
		muzzle.material_override = muzzle_material
		customer.add_child(muzzle)
	var nose := MeshInstance3D.new()
	var nose_mesh := SphereMesh.new()
	nose_mesh.radius = 0.038
	nose_mesh.height = 0.048
	nose.mesh = nose_mesh
	nose.position = Vector3(0.0, 0.835, -0.535)
	nose.scale = Vector3(1.0, 0.78, 0.72)
	nose.material_override = nose_material
	customer.add_child(nose)
	for side in [-1.0, 1.0]:
		var mouth_line := MeshInstance3D.new()
		mouth_line.name = "CatMouth" if side < 0.0 else "CatMouthRight"
		var mouth_mesh := CapsuleMesh.new()
		mouth_mesh.radius = 0.007
		mouth_mesh.height = 0.043
		mouth_line.mesh = mouth_mesh
		mouth_line.position = Vector3(side * 0.014, 0.785, -0.535)
		mouth_line.rotation.z = side * deg_to_rad(24.0)
		mouth_line.material_override = dark_material
		customer.add_child(mouth_line)
		for whisker_index in range(2):
			var whisker := MeshInstance3D.new()
			whisker.name = "CatWhisker"
			var whisker_mesh := CapsuleMesh.new()
			whisker_mesh.radius = 0.004
			whisker_mesh.height = 0.105
			whisker.mesh = whisker_mesh
			whisker.position = Vector3(side * (0.205 + float(whisker_index) * 0.028), 0.835 + float(whisker_index) * 0.035, -0.49)
			whisker.rotation.z = side * deg_to_rad(72.0 + float(whisker_index) * 12.0)
			whisker.material_override = dark_material
			customer.add_child(whisker)
	var scarf := MeshInstance3D.new()
	var scarf_mesh := SphereMesh.new()
	scarf_mesh.radius = 0.28
	scarf_mesh.height = 0.14
	scarf.mesh = scarf_mesh
	scarf.scale = Vector3(1.0, 0.42, 0.90)
	scarf.position = Vector3(0.0, 0.63, -0.02)
	var scarf_material := StandardMaterial3D.new()
	scarf_material.albedo_color = Color(0.82, 0.43, 0.60)
	scarf_material.roughness = 0.9
	scarf.name = "CatNeckRibbon"
	scarf.material_override = scarf_material
	customer.add_child(scarf)
	var collar_bell := MeshInstance3D.new()
	collar_bell.name = "CatCollarBell"
	var bell_mesh := SphereMesh.new()
	bell_mesh.radius = 0.065
	bell_mesh.height = 0.09
	collar_bell.mesh = bell_mesh
	collar_bell.position = Vector3(0.0, 0.58, -0.30)
	var bell_material := StandardMaterial3D.new()
	bell_material.albedo_color = Color(0.96, 0.74, 0.32)
	bell_material.metallic = 0.42
	bell_material.roughness = 0.28
	collar_bell.material_override = bell_material
	customer.add_child(collar_bell)
	var front_paw_mesh := SphereMesh.new()
	front_paw_mesh.radius = 0.095
	front_paw_mesh.height = 0.14
	var back_paw_mesh := SphereMesh.new()
	back_paw_mesh.radius = 0.10
	back_paw_mesh.height = 0.14
	for side in [-1.0, 1.0]:
		var front_paw := MeshInstance3D.new()
		front_paw.name = "CatFrontPawLeft" if side < 0.0 else "CatFrontPawRight"
		front_paw.mesh = front_paw_mesh
		front_paw.position = Vector3(side * 0.23, 0.12, -0.16)
		front_paw.material_override = fur_material
		customer.add_child(front_paw)
		var back_paw := MeshInstance3D.new()
		back_paw.name = "CatBackPawLeft" if side < 0.0 else "CatBackPawRight"
		back_paw.mesh = back_paw_mesh
		back_paw.position = Vector3(side * 0.23, 0.12, 0.27)
		back_paw.material_override = fur_material
		customer.add_child(back_paw)
	var tail := _create_curved_cat_tail(customer, fur_material, Vector3(0.27, 0.31, 0.25))

	var name_label := Label3D.new()
	name_label.name = "CustomerName"
	name_label.text = customer_name
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.position = Vector3(0.0, 1.55, 0.0)
	name_label.font_size = 30
	name_label.outline_size = 6
	name_label.modulate = Color(1.0, 0.92, 0.79)
	name_label.outline_modulate = Color(0.20, 0.14, 0.16)
	customer.add_child(name_label)

	var greeting_label := Label3D.new()
	greeting_label.name = "CustomerGreeting"
	greeting_label.text = str(customer.call("get_greeting_line"))
	greeting_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	greeting_label.position = Vector3(0.0, 1.94, 0.0)
	greeting_label.font_size = 12
	greeting_label.outline_size = 4
	greeting_label.modulate = Color(1.0, 0.91, 0.76)
	greeting_label.outline_modulate = Color(0.20, 0.14, 0.16)
	customer.add_child(greeting_label)

	var speech := Label3D.new()
	speech.name = "CustomerOrder"
	var repeat_visit_note := "\nСнова в гостях!" if visit_number > 1 else ""
	speech.text = "Заказ: %s\nКачество: не ниже «%s»\nХарактер: %s%s" % [preferred_recipe_name, required_quality, personality_name, repeat_visit_note]
	speech.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	speech.position = Vector3(0.0, 2.22, 0.0)
	speech.font_size = 16
	speech.outline_size = 5
	speech.modulate = Color(1.0, 0.86, 0.69)
	speech.outline_modulate = Color(0.22, 0.13, 0.16)
	customer.add_child(speech)

	var timer_label := Label3D.new()
	timer_label.name = "CustomerTimer"
	timer_label.text = _format_customer_time(customer_time_left)
	timer_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	timer_label.position = Vector3(0.0, 2.78, 0.0)
	timer_label.font_size = 20
	timer_label.outline_size = 5
	timer_label.modulate = Color(0.98, 0.85, 0.53)
	timer_label.outline_modulate = Color(0.22, 0.13, 0.16)
	customer.add_child(timer_label)

	add_child(customer)
	active_customer = customer
	customer_warning_sound_played = false
	AudioManager.play_sound("new_order", "Effects", -4.0)
	_update_order_queue_ui()
	_update_customer_timer_display()
	if NetworkManager.is_host() and NetworkManager.is_session_active():
		_publish_network_customer_order_state()


func get_network_active_customer_order_id() -> int:
	if active_customer == null or not is_instance_valid(active_customer):
		return 0
	return int(active_customer.get_meta("order_number", 0))


func get_network_active_customer_position() -> Vector3:
	if active_customer == null or not is_instance_valid(active_customer):
		return Vector3.ZERO
	return active_customer.global_position


func get_network_customer_order_state() -> Dictionary:
	var active_order: Dictionary = {}
	var active_position := Vector3.ZERO
	if active_customer != null and is_instance_valid(active_customer):
		if not pending_order_queue.is_empty():
			active_order = pending_order_queue[0].duplicate(true)
		active_position = active_customer.global_position
	return {
		"orders_resolved": orders_resolved,
		"pending_order_queue": pending_order_queue.duplicate(true),
		"active_order": active_order,
		"active_order_position": active_position,
		"customer_time_left": customer_time_left,
		"customer_spawn_cooldown": customer_spawn_cooldown,
		"day_cycle_phase": day_cycle_phase,
		"daytime_active": daytime_active,
		"coins": coins,
		"customers_served": customers_served,
		"shop_reputation": shop_reputation,
		"shop_rating_total": shop_rating_total,
		"shop_rating_count": shop_rating_count,
		"bad_reviews": bad_reviews,
		"recent_orders": recent_orders.duplicate(true)
	}


func _publish_network_customer_order_state() -> void:
	if NetworkManager.is_session_active() and NetworkManager.is_host():
		NetworkManager.publish_customer_order_state(get_network_customer_order_state())


func _on_network_customer_order_state_changed(state: Dictionary) -> void:
	if not NetworkManager.is_session_active():
		return
	orders_resolved = clampi(int(state.get("orders_resolved", orders_resolved)), 0, 1000000)
	pending_order_queue.clear()
	var raw_queue: Variant = state.get("pending_order_queue", [])
	if raw_queue is Array:
		for raw_order in raw_queue:
			if raw_order is Dictionary and pending_order_queue.size() < ORDER_QUEUE_CAPACITY:
				pending_order_queue.append(raw_order.duplicate(true))
	coins = maxi(0, int(state.get("coins", coins)))
	customers_served = maxi(0, int(state.get("customers_served", customers_served)))
	shop_reputation = maxi(0, int(state.get("shop_reputation", shop_reputation)))
	shop_rating_total = maxi(0, int(state.get("shop_rating_total", shop_rating_total)))
	shop_rating_count = maxi(0, int(state.get("shop_rating_count", shop_rating_count)))
	bad_reviews = maxi(0, int(state.get("bad_reviews", bad_reviews)))
	recent_orders.clear()
	var raw_history: Variant = state.get("recent_orders", [])
	if raw_history is Array:
		for raw_entry in raw_history:
			if raw_entry is Dictionary and recent_orders.size() < 5:
				recent_orders.append(raw_entry.duplicate(true))
	customer_time_left = clampf(float(state.get("customer_time_left", customer_time_left)), 0.0, 180.0)
	customer_spawn_cooldown = clampf(float(state.get("customer_spawn_cooldown", customer_spawn_cooldown)), 0.0, 180.0)
	day_cycle_phase = clampf(float(state.get("day_cycle_phase", day_cycle_phase)), 0.0, 0.999999)
	daytime_active = bool(state.get("daytime_active", daytime_active))
	var active_order: Dictionary = state.get("active_order", {})
	var incoming_order_number := int(active_order.get("order_number", 0)) if not active_order.is_empty() else 0
	var current_order_number := get_network_active_customer_order_id()
	if incoming_order_number != current_order_number:
		if active_customer != null and is_instance_valid(active_customer):
			active_customer.remove_from_group("customers")
			active_customer.remove_from_group("interactable")
			var old_customer_body := active_customer as CollisionObject3D
			if old_customer_body != null:
				old_customer_body.collision_layer = 0
				old_customer_body.collision_mask = 0
			active_customer.queue_free()
			active_customer = null
		if incoming_order_number > 0 and not in_main_menu:
			_spawn_customer(true)
			if active_customer != null:
				active_customer.set_meta("order_number", incoming_order_number)
				active_customer.global_position = state.get("active_order_position", active_customer.global_position)
	else:
		if incoming_order_number > 0 and active_customer != null and is_instance_valid(active_customer):
			var host_position: Variant = state.get("active_order_position", active_customer.global_position)
			if host_position is Vector3:
				active_customer.global_position = host_position
	_update_day_night_visuals()
	_update_customer_timer_display()
	_update_economy_ui()
	_update_order_history_ui()
	_update_order_queue_ui()
	_update_story_tracker()


func _on_network_customer_sale_completed(peer_id: int, toy_record: Dictionary, result: Dictionary) -> void:
	var visual_id := str(toy_record.get("visual_id", ""))
	if visual_id.is_empty():
		return
	for index in range(crafted_toys.size() - 1, -1, -1):
		if str(crafted_toys[index].get("visual_id", "")) == visual_id:
			crafted_toys.remove_at(index)
			break
	var visual := _find_crafted_toy_visual(visual_id)
	if visual != null:
		visual.remove_from_group("crafted_toys")
		visual.queue_free()
	if held_toy_visual != null and is_instance_valid(held_toy_visual) and str(held_toy_visual.get_meta("visual_id", "")) == visual_id:
		held_toy_visual.queue_free()
		held_toy_visual = null
	if held_toy_visual_id == visual_id:
		held_toy_visual_id = ""
	var remote_player := network_players_root.get_node_or_null("RemotePlayer_%d" % peer_id) if network_players_root != null else null
	if remote_player != null and remote_player.has_method("set_network_held_toy"):
		remote_player.call("set_network_held_toy", {})
	if active_customer != null and is_instance_valid(active_customer) and get_network_active_customer_order_id() == int(result.get("order_number", 0)):
		active_customer.remove_from_group("customers")
		active_customer.remove_from_group("interactable")
		var customer_body := active_customer as CollisionObject3D
		if customer_body != null:
			customer_body.collision_layer = 0
			customer_body.collision_mask = 0
		if active_customer.has_method("say_dialogue_line"):
			active_customer.call("say_dialogue_line", str(result.get("reaction", "Спасибо за игрушку!")), 1.8, "excited")
		if active_customer.has_method("play_delivery_reaction"):
			active_customer.call("play_delivery_reaction", str(result.get("quality", "Хорошее")))
		else:
			active_customer.queue_free()
		active_customer = null
		customer_time_left = 0.0
	if peer_id == NetworkManager.get_local_peer_id():
		_play_character_action("give")
		_show_message(str(result.get("message", "Котик с радостью принял игрушку!")))
	_update_economy_ui()
	_update_order_history_ui()
	_update_customer_timer_display()


func _on_network_customer_sale_rejected(peer_id: int, reason: String) -> void:
	if peer_id == NetworkManager.get_local_peer_id():
		_show_message(reason)


func _get_customer_wait_time() -> float:
	return CUSTOMER_WAIT_TIME + (30.0 if has_waiting_area else 0.0)


func _format_customer_time(time_left: float) -> String:
	var seconds := maxi(0, int(ceil(time_left)))
	return "%02d:%02d" % [int(seconds / 60), seconds % 60]


func _update_customer_timer_display() -> void:
	var has_customer := active_customer != null and is_instance_valid(active_customer)
	if has_customer and customer_time_left <= CUSTOMER_WARNING_TIME and not customer_warning_sound_played:
		AudioManager.play_sound("customer_warning", "Effects", -6.0)
		customer_warning_sound_played = true
	elif not has_customer:
		customer_warning_sound_played = false
	if customer_timer_hud_label != null:
		customer_timer_hud_label.visible = has_customer
		if has_customer:
			customer_timer_hud_label.text = "До ухода котика: %s" % _format_customer_time(customer_time_left)
			var hud_color := Color(1.0, 0.91, 0.69) if customer_time_left > CUSTOMER_WARNING_TIME else Color(1.0, 0.38, 0.32)
			customer_timer_hud_label.add_theme_color_override("font_color", hud_color)
	if has_customer:
		if active_customer.has_method("get_emotion") and active_customer.has_method("set_emotion"):
			var current_emotion := str(active_customer.call("get_emotion"))
			if customer_time_left <= CUSTOMER_WARNING_TIME and current_emotion not in ["impatient", "disappointed", "happy", "excited", "amazed"]:
				active_customer.call("set_emotion", "impatient")
			elif customer_time_left > CUSTOMER_WARNING_TIME and current_emotion == "impatient":
				active_customer.call("set_emotion", "neutral")
		var timer_label := active_customer.get_node_or_null("CustomerTimer") as Label3D
		if timer_label != null:
			timer_label.text = "Осталось: %s" % _format_customer_time(customer_time_left)
			timer_label.modulate = Color(0.98, 0.85, 0.53) if customer_time_left > CUSTOMER_WARNING_TIME else Color(1.0, 0.38, 0.32)


func _expire_active_customer() -> void:
	if NetworkManager.is_session_active() and not NetworkManager.is_host():
		return
	if active_customer == null or not is_instance_valid(active_customer):
		return
	var buyer_name := str(active_customer.get("customer_name"))
	AudioManager.play_3d("cat_disappointed", active_customer.global_position, "Cats", -4.0)
	var order: Dictionary = pending_order_queue[0].duplicate(true) if not pending_order_queue.is_empty() else {}
	recent_orders.push_front({
		"customer": buyer_name,
		"personality": str(active_customer.get("personality_name")),
		"item": str(order.get("recipe_name", active_customer.get("preferred_recipe_name"))),
		"recipe_id": str(order.get("recipe_id", active_customer.get("preferred_recipe_id"))),
		"quality": "Не выполнен",
		"required_quality": str(order.get("required_quality", active_customer.get("required_quality"))),
		"price": 0,
		"tip": 0,
		"fulfilled": false,
		"rating": 0
	})
	while recent_orders.size() > 5:
		recent_orders.pop_back()
	shop_rating_total += 0
	shop_rating_count += 1
	bad_reviews += 1
	shop_reputation = maxi(0, shop_reputation - 2)
	orders_resolved += 1
	if not pending_order_queue.is_empty():
		pending_order_queue.pop_front()
	_ensure_order_queue()
	var departing_customer := active_customer
	departing_customer.remove_from_group("customers")
	departing_customer.remove_from_group("interactable")
	var departing_body := departing_customer as CollisionObject3D
	if departing_body != null:
		departing_body.collision_layer = 0
		departing_body.collision_mask = 0
	if departing_customer.has_method("play_timeout_reaction"):
		departing_customer.call("play_timeout_reaction")
	else:
		departing_customer.queue_free()
	active_customer = null
	customer_time_left = 0.0
	customer_spawn_cooldown = 8.0
	_update_economy_ui()
	_update_order_history_ui()
	_update_order_queue_ui()
	_update_customer_timer_display()
	_save_game()
	_show_message("%s не дождался заказа и ушёл. Он оставил 0 звёзд. Репутация мастерской снизилась." % buyer_name)
	_publish_network_customer_order_state()


func _clear_active_customer() -> void:
	if active_customer != null and is_instance_valid(active_customer):
		active_customer.remove_from_group("customers")
		active_customer.queue_free()
	active_customer = null


func _map_previous_dense_yarn_index(old_index: int) -> int:
	if old_index < 0:
		return -1
	var mapped_index := int(floor(float(old_index) * float(LEGACY_YARN_PILE_VISIBLE_COUNT) / float(PREVIOUS_YARN_PILE_VISIBLE_COUNT)))
	return clampi(mapped_index, 0, LEGACY_YARN_PILE_VISIBLE_COUNT - 1)


func _map_previous_compact_yarn_index(old_index: int) -> int:
	if old_index < 0:
		return -1
	var mapped_index := int(floor(float(old_index) * float(LEGACY_YARN_PILE_VISIBLE_COUNT) / float(PREVIOUS_COMPACT_YARN_PILE_VISIBLE_COUNT)))
	return clampi(mapped_index, 0, LEGACY_YARN_PILE_VISIBLE_COUNT - 1)


func _map_legacy_yarn_index(old_index: int) -> int:
	var previous_index := int(old_index / 6) * 30 + old_index % 6
	return _map_previous_dense_yarn_index(previous_index)


func _quality_rank(quality: String) -> int:
	match quality:
		"Идеальное":
			return 4
		"Отличное":
			return 3
		"Хорошее":
			return 2
		"Простое":
			return 1
		"Плохое":
			return 0
		_:
			return 0


func _get_next_available_display_slot() -> int:
	var used_slots: Dictionary = {}
	for toy in crafted_toys:
		var slot := int(toy.get("display_slot", -1))
		if slot >= 0 and slot < MAX_DISPLAY_TOYS:
			used_slots[slot] = true
	for slot in range(MAX_DISPLAY_TOYS):
		if not used_slots.has(slot):
			return slot
	return -1


func _get_toy_display_position(visual_id: String) -> Vector3:
	var slot_index := -1
	for index in range(crafted_toys.size()):
		if str(crafted_toys[index].get("visual_id", "")) == visual_id:
			slot_index = int(crafted_toys[index].get("display_slot", index))
			break
	if slot_index < 0:
		slot_index = get_tree().get_nodes_in_group("crafted_toys").size()
	slot_index = clampi(slot_index, 0, MAX_DISPLAY_TOYS - 1)
	var column := slot_index % 4
	var row := int(slot_index / 4)
	return Vector3(3.78 + float(column) * 0.81, 1.12, 5.10 + float(row) * 0.65)


func _attach_crafted_toy_to_hand(toy_visual: StaticBody3D) -> void:
	if toy_visual == null or player == null:
		return
	var camera := player.get_node_or_null("Head/Camera3D") as Camera3D
	if camera == null:
		return
	toy_visual.reparent(camera, false)
	toy_visual.position = Vector3(0.40, -0.30, -0.78)
	toy_visual.rotation = Vector3(deg_to_rad(4.0), deg_to_rad(-12.0), deg_to_rad(-10.0))
	toy_visual.scale = Vector3.ONE * 0.48
	toy_visual.collision_layer = 0
	var collider := toy_visual.get_node_or_null("PickupCollider") as CollisionShape3D
	if collider != null:
		collider.disabled = true
	held_toy_visual = toy_visual


func pick_up_crafted_toy(visual_id: String) -> String:
	if NetworkManager.is_session_active():
		return NetworkManager.request_toy_pickup(visual_id)
	if not held_toy_visual_id.is_empty():
		return "Сначала положи игрушку: ПКМ в стороне от котика."
	for node in get_tree().get_nodes_in_group("crafted_toys"):
		var toy_visual := node as StaticBody3D
		if toy_visual == null or str(toy_visual.get_meta("visual_id", "")) != visual_id:
			continue
		held_toy_visual_id = visual_id
		_attach_crafted_toy_to_hand(toy_visual)
		_play_character_action("pickup")
		var toy_name := "игрушку"
		for toy in crafted_toys:
			if str(toy.get("visual_id", "")) == visual_id:
				toy_name = str(toy.get("name", toy_name))
				break
		_show_message("Ты взял «%s». Теперь можно отнести её котику." % toy_name)
		_save_game()
		return "Игрушка в руках. ПКМ по котику — продать, ПКМ в стороне — положить на стол."
	return "Не удалось найти эту игрушку на столе."


func drop_held_toy() -> String:
	if NetworkManager.is_session_active():
		return NetworkManager.request_toy_drop()
	if held_toy_visual_id.is_empty() or held_toy_visual == null or not is_instance_valid(held_toy_visual):
		held_toy_visual_id = ""
		held_toy_visual = null
		return "В руках сейчас ничего нет."
	var dropped_id := held_toy_visual_id
	var toy_visual := held_toy_visual
	toy_visual.reparent(self, false)
	toy_visual.position = _get_toy_display_position(dropped_id)
	toy_visual.rotation = Vector3.ZERO
	toy_visual.scale = Vector3.ONE
	toy_visual.collision_layer = 2
	var collider := toy_visual.get_node_or_null("PickupCollider") as CollisionShape3D
	if collider != null:
		collider.disabled = false
	held_toy_visual_id = ""
	held_toy_visual = null
	_play_character_action("place")
	_save_game()
	return "Игрушка возвращена на стол готовых изделий."


func _get_held_toy_record() -> Dictionary:
	if held_toy_visual_id.is_empty():
		return {}
	for toy in crafted_toys:
		if str(toy.get("visual_id", "")) == held_toy_visual_id:
			return toy
	return {}


func _customer_dialogue_reply(customer: Node, topic: String, item_name: String = "", item_quality: String = "", required_quality: String = "") -> String:
	var reply := "Сначала посмотри на мой заказ, пожалуйста."
	if customer != null and customer.has_method("get_conversation_line"):
		reply = str(customer.call("get_conversation_line", topic, item_name, item_quality, required_quality))
	if customer != null and customer.has_method("say_dialogue_line"):
		customer.call("say_dialogue_line", reply, 3.6, "curious")
	return reply


func get_customer_interaction_text(customer: Node) -> String:
	if customer == null:
		return "ПКМ — посмотреть заказ"
	var requested_name := str(customer.get("preferred_recipe_name"))
	var required_quality := str(customer.get("required_quality"))
	var held := _get_held_toy_record()
	if held.is_empty():
		if _has_unheard_story_rumor(customer):
			return "ПКМ — спросить о золотой легенде"
		return "ПКМ — заказ «%s» (сначала возьми игрушку со стола)" % requested_name
	if str(held.get("recipe_id", "")) != str(customer.get("preferred_recipe_id")):
		return "ПКМ — заказ «%s» (в руках другое изделие)" % requested_name
	if _quality_rank(str(held.get("quality", "Простое"))) < _quality_rank(required_quality):
		return "ПКМ — заказ «%s» (нужно качество «%s»)" % [requested_name, required_quality]
	return "ПКМ — продать «%s» котику" % str(held.get("name", requested_name))


func sell_toy_to_customer(customer: Node) -> String:
	if NetworkManager.is_session_active():
		if customer == null or not is_instance_valid(customer) or customer != active_customer:
			return "Этот котик уже ушёл за покупкой."
		if held_toy_visual_id.is_empty():
			return _try_story_rumor(customer)
		return NetworkManager.request_customer_sale(get_network_active_customer_order_id())
	if customer == null or customer != active_customer or not is_instance_valid(customer):
		return "Этот котик уже ушёл за покупкой."
	if held_toy_visual_id.is_empty():
		var story_rumor := _try_story_rumor(customer)
		if not story_rumor.is_empty():
			return "%s: %s" % [str(customer.get("customer_name")), story_rumor]
	if crafted_toys.is_empty():
		var empty_stock_reply := _customer_dialogue_reply(customer, "empty_hands")
		return "%s: %s" % [str(customer.get("customer_name")), empty_stock_reply]
	if held_toy_visual_id.is_empty():
		var empty_hands_reply := _customer_dialogue_reply(customer, "empty_hands")
		return "%s: %s" % [str(customer.get("customer_name")), empty_hands_reply]
	var held_index := -1
	for index in range(crafted_toys.size()):
		if str(crafted_toys[index].get("visual_id", "")) == held_toy_visual_id:
			held_index = index
			break
	if held_index < 0:
		var lost_toy_reply := _customer_dialogue_reply(customer, "empty_hands")
		return "%s: %s" % [str(customer.get("customer_name")), lost_toy_reply]
	var held_toy: Dictionary = crafted_toys[held_index]
	var requested_recipe := str(customer.get("preferred_recipe_id"))
	var requested_name := str(customer.get("preferred_recipe_name"))
	var required_quality := str(customer.get("required_quality"))
	if required_quality.is_empty():
		required_quality = "Простое"
	if str(held_toy.get("recipe_id", "")) != requested_recipe:
		var wrong_item_reply := _customer_dialogue_reply(customer, "wrong_item", str(held_toy.get("name", "другое изделие")))
		return "%s: %s" % [str(customer.get("customer_name")), wrong_item_reply]
	var held_quality := str(held_toy.get("quality", "Простое"))
	if _quality_rank(held_quality) < _quality_rank(required_quality):
		var low_quality_reply := _customer_dialogue_reply(customer, "low_quality", "", held_quality, required_quality)
		return "%s: %s" % [str(customer.get("customer_name")), low_quality_reply]

	var matching_toy_index := held_index

	var toy: Dictionary = crafted_toys[matching_toy_index]
	var toy_name := str(toy.get("name", requested_name))
	var toy_recipe := str(toy.get("recipe_id", requested_recipe))
	var quality := str(toy.get("quality", "Простое"))
	var personality_name := str(customer.get("personality_name"))
	var quality_bonus := 0
	var reaction := "Спасибо! Это именно то, что я заказывал."
	if customer.has_method("get_delivery_line"):
		reaction = str(customer.call("get_delivery_line", quality, toy_name))
	var spoken_reaction := reaction
	if _quality_rank(quality) > _quality_rank(required_quality):
		quality_bonus = 2
		if personality_name == "Коллекционер" and quality == "Отличное":
			quality_bonus += 2
		reaction += " Качество даже лучше, чем я просил!"
	if has_showcase:
		quality_bonus += 2
		reaction += " Витрина подчеркнула красоту изделия!"
	var price := _get_toy_price(quality, toy_name) + quality_bonus

	var visual_id := str(toy.get("visual_id", ""))
	_play_character_action("give")
	AudioManager.play_sound("toy_place", "Effects", -8.0)
	var toy_visuals := get_tree().get_nodes_in_group("crafted_toys")
	var visual_removed := false
	for visual in toy_visuals:
		if visual_id.is_empty():
			if str(visual.get_meta("recipe_id", "")) != toy_recipe or str(visual.get_meta("quality", "")) != quality:
				continue
			var visual_color := str(visual.get_meta("color", ""))
			if not str(toy.get("color", "")).is_empty() and visual_color != str(toy.get("color", "")):
				continue
		elif str(visual.get_meta("visual_id", "")) != visual_id:
			continue
		visual.remove_from_group("crafted_toys")
		visual.queue_free()
		visual_removed = true
		break
	if not visual_removed:
		push_warning("Could not find the workbench model for sold item: " + toy_name)

	crafted_toys.remove_at(matching_toy_index)
	held_toy_visual_id = ""
	held_toy_visual = null
	var buyer_name := str(customer.get("customer_name"))
	recent_orders.push_front({
		"customer": buyer_name,
		"personality": personality_name,
		"item": toy_name,
		"recipe_id": toy_recipe,
		"quality": quality,
		"required_quality": required_quality,
		"price": price,
		"tip": quality_bonus,
		"fulfilled": true,
		"rating": 5
	})
	while recent_orders.size() > 5:
		recent_orders.pop_back()
	coins += price
	customers_served += 1
	orders_resolved += 1
	if story_step == 2 and toy_recipe == "plush_cat":
		_advance_story(3, "%s: В старых историях говорят о золотом клубке, спрятанном в горе пряжи. Из него можно связать особенный свитер!" % buyer_name, 6.0)
	AudioManager.play_sound("coin_cash", "Effects", -3.0)
	AudioManager.play_sound("reputation_up", "Effects", -7.0)
	AudioManager.play_3d("cat_happy", customer.global_position, "Cats", -3.0)
	AudioManager.play_3d("cat_purr", customer.global_position, "Cats", -9.0)
	shop_reputation += 1
	if quality_bonus > 0:
		shop_reputation += 1
	shop_rating_total += 5
	shop_rating_count += 1
	if not pending_order_queue.is_empty():
		pending_order_queue.pop_front()
	_ensure_order_queue()
	customer.remove_from_group("customers")
	customer.remove_from_group("interactable")
	var customer_body := customer as CollisionObject3D
	if customer_body != null:
		customer_body.collision_layer = 0
		customer_body.collision_mask = 0
	if customer.has_method("say_dialogue_line"):
		customer.call("say_dialogue_line", spoken_reaction, 1.5, "excited")
	if customer.has_method("play_delivery_reaction"):
		customer.call("play_delivery_reaction", quality)
	else:
		customer.queue_free()
	active_customer = null
	customer_time_left = 0.0
	customer_spawn_cooldown = 12.0
	_update_customer_timer_display()
	_update_economy_ui()
	_update_order_history_ui()
	_update_order_queue_ui()
	_save_game()
	if quality_bonus > 0:
		return "%s: %s «%s» качества «%s» продано за %d монет, включая %d монеты чаевых!" % [
			buyer_name, reaction, toy_name, quality, price, quality_bonus
		]
	return "%s: %s «%s» качества «%s» продано за %d монет!" % [
		buyer_name, reaction, toy_name, quality, price
	]

func resolve_network_customer_sale(peer_id: int, order_number: int, held_record: Dictionary) -> Dictionary:
	if not NetworkManager.is_host():
		return {"success": false, "message": "Продажу может подтвердить только хост."}
	if active_customer == null or not is_instance_valid(active_customer) or get_network_active_customer_order_id() != order_number:
		return {"success": false, "message": "Этот котик уже ушёл за покупкой."}
	var visual_id := str(held_record.get("visual_id", ""))
	var held_index := -1
	for index in range(crafted_toys.size()):
		if str(crafted_toys[index].get("visual_id", "")) == visual_id:
			held_index = index
			break
	if visual_id.is_empty() or held_index < 0:
		return {"success": false, "message": "Игрушка не найдена на общем столе."}
	var toy: Dictionary = crafted_toys[held_index]
	var requested_recipe := str(active_customer.get("preferred_recipe_id"))
	var requested_name := str(active_customer.get("preferred_recipe_name"))
	var required_quality := str(active_customer.get("required_quality"))
	if required_quality.is_empty():
		required_quality = "Простое"
	if str(toy.get("recipe_id", "")) != requested_recipe:
		return {"success": false, "message": _customer_dialogue_reply(active_customer, "wrong_item", str(toy.get("name", "другое изделие")))}
	var quality := str(toy.get("quality", "Простое"))
	if _quality_rank(quality) < _quality_rank(required_quality):
		return {"success": false, "message": _customer_dialogue_reply(active_customer, "low_quality", "", quality, required_quality)}
	var toy_name := str(toy.get("name", requested_name))
	var personality_name := str(active_customer.get("personality_name"))
	var quality_bonus := 0
	var reaction := "Спасибо! Это именно то, что я заказывал."
	if active_customer.has_method("get_delivery_line"):
		reaction = str(active_customer.call("get_delivery_line", quality, toy_name))
	var spoken_reaction := reaction
	if _quality_rank(quality) > _quality_rank(required_quality):
		quality_bonus = 2
		if personality_name == "Коллекционер" and quality == "Отличное":
			quality_bonus += 2
		reaction += " Качество даже лучше, чем я просил!"
	if has_showcase:
		quality_bonus += 2
		reaction += " Витрина подчеркнула красоту изделия!"
	var price := _get_toy_price(quality, toy_name) + quality_bonus
	crafted_toys.remove_at(held_index)
	var buyer_name := str(active_customer.get("customer_name"))
	recent_orders.push_front({
		"customer": buyer_name,
		"personality": personality_name,
		"item": toy_name,
		"recipe_id": str(toy.get("recipe_id", requested_recipe)),
		"quality": quality,
		"required_quality": required_quality,
		"price": price,
		"tip": quality_bonus,
		"fulfilled": true,
		"rating": 5
	})
	while recent_orders.size() > 5:
		recent_orders.pop_back()
	coins += price
	customers_served += 1
	orders_resolved += 1
	if story_step == 2 and str(toy.get("recipe_id", "")) == "plush_cat":
		_advance_story(3, "%s: В старых историях говорят о золотом клубке, спрятанном в горе пряжи. Из него можно связать особенный свитер!" % buyer_name, 6.0)
	shop_reputation += 1
	if quality_bonus > 0:
		shop_reputation += 1
	shop_rating_total += 5
	shop_rating_count += 1
	if not pending_order_queue.is_empty():
		pending_order_queue.pop_front()
	_ensure_order_queue()
	var customer_position := active_customer.global_position
	if active_customer.has_method("say_dialogue_line"):
		active_customer.call("say_dialogue_line", spoken_reaction, 1.5, "excited")
	if active_customer.has_method("play_delivery_reaction"):
		active_customer.call("play_delivery_reaction", quality)
	else:
		active_customer.queue_free()
	active_customer.remove_from_group("customers")
	active_customer.remove_from_group("interactable")
	var customer_body := active_customer as CollisionObject3D
	if customer_body != null:
		customer_body.collision_layer = 0
		customer_body.collision_mask = 0
	active_customer = null
	customer_time_left = 0.0
	customer_spawn_cooldown = 12.0
	customer_warning_sound_played = false
	_update_customer_timer_display()
	_update_economy_ui()
	_update_order_history_ui()
	_update_order_queue_ui()
	_save_game()
	var result_message := "%s: %s «%s» качества «%s» продано за %d монет." % [buyer_name, reaction, toy_name, quality, price]
	if quality_bonus > 0:
		result_message = "%s: %s «%s» качества «%s» продано за %d монет, включая %d монеты чаевых!" % [buyer_name, reaction, toy_name, quality, price, quality_bonus]
	AudioManager.play_sound("coin_cash", "Effects", -3.0)
	AudioManager.play_sound("reputation_up", "Effects", -7.0)
	AudioManager.play_3d("cat_happy", customer_position, "Cats", -3.0)
	AudioManager.play_3d("cat_purr", customer_position, "Cats", -9.0)
	return {
		"success": true,
		"message": result_message,
		"reaction": spoken_reaction,
		"quality": quality,
		"order_number": order_number
	}




func _add_toy_part(parent: Node3D, part_name: String, part_mesh: Mesh, part_position: Vector3, part_material: Material, part_scale: Vector3 = Vector3.ONE, part_rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = part_mesh
	part.position = part_position
	part.scale = part_scale
	part.rotation = part_rotation
	part.material_override = part_material
	parent.add_child(part)
	return part


func _spawn_crafted_toy(color_key: String, quality: String, toy_name: String = "Вязаный котик", recipe_id: String = "plush_cat", visual_id: String = "") -> StaticBody3D:
	var toy_root := StaticBody3D.new()
	toy_root.set_script(CRAFTED_TOY_SCRIPT)
	toy_root.collision_layer = 2
	toy_root.collision_mask = 0
	if visual_id.is_empty():
		visual_id = "toy_%06d" % toy_visual_serial
		toy_visual_serial += 1
	toy_root.name = "Crafted_%s_%s" % [recipe_id, visual_id]
	toy_root.set_meta("visual_id", visual_id)
	toy_root.set_meta("recipe_id", recipe_id)
	toy_root.set_meta("quality", quality)
	toy_root.set_meta("color", color_key)
	toy_root.position = _get_toy_display_position(visual_id)
	toy_root.add_to_group("crafted_toys")
	toy_root.call("configure", self, visual_id, recipe_id, toy_name, quality)
	var pickup_collider := CollisionShape3D.new()
	pickup_collider.name = "PickupCollider"
	pickup_collider.position = Vector3(0.0, 0.38, 0.0)
	var pickup_shape := SphereShape3D.new()
	pickup_shape.radius = 0.38
	pickup_collider.shape = pickup_shape
	toy_root.add_child(pickup_collider)
	var yarn_color := Color.from_string("#" + color_key.trim_prefix("#"), Color(0.9, 0.55, 0.65))
	var yarn_material := StandardMaterial3D.new()
	yarn_material.albedo_color = yarn_color
	yarn_material.roughness = 1.0
	var dark_material := StandardMaterial3D.new()
	dark_material.albedo_color = yarn_color.darkened(0.18)
	dark_material.roughness = 1.0

	if recipe_id == "star_charm":
		# A small five-point knitted star with a hanging loop.
		var center := MeshInstance3D.new()
		var center_mesh := SphereMesh.new()
		center_mesh.radius = 0.17
		center_mesh.height = 0.12
		center.mesh = center_mesh
		center.material_override = yarn_material
		center.position.y = 0.36
		center.scale = Vector3(1.0, 0.55, 1.0)
		toy_root.add_child(center)
		for point_index in range(5):
			var angle := -PI * 0.5 + TAU * float(point_index) / 5.0
			var point := MeshInstance3D.new()
			var point_mesh := CylinderMesh.new()
			point_mesh.top_radius = 0.015
			point_mesh.bottom_radius = 0.105
			point_mesh.height = 0.29
			point_mesh.radial_segments = 10
			point.mesh = point_mesh
			point.position = Vector3(cos(angle) * 0.20, 0.36, sin(angle) * 0.20)
			point.rotation.z = -angle - PI * 0.5
			point.material_override = yarn_material
			toy_root.add_child(point)
		var loop := MeshInstance3D.new()
		var loop_mesh := TorusMesh.new()
		loop_mesh.inner_radius = 0.055
		loop_mesh.outer_radius = 0.085
		loop.mesh = loop_mesh
		loop.position = Vector3(0.0, 0.62, 0.0)
		loop.material_override = dark_material
		toy_root.add_child(loop)
		var knot := MeshInstance3D.new()
		var knot_mesh := SphereMesh.new()
		knot_mesh.radius = 0.055
		knot.mesh = knot_mesh
		knot.position = Vector3(0.0, 0.49, 0.0)
		knot.material_override = yarn_material
		toy_root.add_child(knot)
	elif recipe_id == "warm_scarf":
		# A long soft scarf, raised stitch ridges and fringed ends.
		var scarf := MeshInstance3D.new()
		var scarf_mesh := BoxMesh.new()
		scarf_mesh.size = Vector3(0.34, 0.075, 1.05)
		scarf.mesh = scarf_mesh
		scarf.position = Vector3(0.0, 0.27, 0.0)
		scarf.material_override = yarn_material
		toy_root.add_child(scarf)
		for row_index in range(7):
			var ridge := MeshInstance3D.new()
			var ridge_mesh := BoxMesh.new()
			ridge_mesh.size = Vector3(0.355, 0.025, 0.025)
			ridge.mesh = ridge_mesh
			ridge.position = Vector3(0.0, 0.32, -0.43 + float(row_index) * 0.14)
			ridge.material_override = dark_material
			toy_root.add_child(ridge)
		for end_sign in [-1.0, 1.0]:
			for fringe_index in range(5):
				var fringe := MeshInstance3D.new()
				var fringe_mesh := CapsuleMesh.new()
				fringe_mesh.radius = 0.018
				fringe_mesh.height = 0.20
				fringe.mesh = fringe_mesh
				fringe.position = Vector3(-0.13 + float(fringe_index) * 0.065, 0.25, end_sign * 0.61)
				fringe.rotation.x = PI * 0.5
				fringe.material_override = yarn_material
				toy_root.add_child(fringe)
	elif recipe_id == "bunny_plush":
		# A separate knitted bunny with tall ears and tiny paws.
		var soft_yarn := StandardMaterial3D.new()
		soft_yarn.albedo_color = yarn_color.lightened(0.18)
		soft_yarn.roughness = 1.0
		var pink_material := StandardMaterial3D.new()
		pink_material.albedo_color = Color(0.95, 0.60, 0.68)
		var body_mesh := SphereMesh.new()
		body_mesh.radius = 0.23
		body_mesh.height = 0.48
		_add_toy_part(toy_root, "BunnyBody", body_mesh, Vector3(0.0, 0.28, 0.04), yarn_material)
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.22
		head_mesh.height = 0.42
		_add_toy_part(toy_root, "BunnyHead", head_mesh, Vector3(0.0, 0.66, -0.08), yarn_material)
		for side in [-1.0, 1.0]:
			var ear_mesh := CapsuleMesh.new()
			ear_mesh.radius = 0.065
			ear_mesh.height = 0.42
			_add_toy_part(toy_root, "BunnyEar", ear_mesh, Vector3(side * 0.12, 1.02, -0.06), yarn_material, Vector3.ONE, Vector3(0.0, 0.0, side * deg_to_rad(-12.0)))
			var inner_ear_mesh := CapsuleMesh.new()
			inner_ear_mesh.radius = 0.028
			inner_ear_mesh.height = 0.30
			_add_toy_part(toy_root, "BunnyInnerEar", inner_ear_mesh, Vector3(side * 0.12, 1.02, -0.115), pink_material, Vector3.ONE, Vector3(0.0, 0.0, side * deg_to_rad(-12.0)))
			var eye_mesh := SphereMesh.new()
			eye_mesh.radius = 0.022
			eye_mesh.height = 0.044
			_add_toy_part(toy_root, "BunnyEye", eye_mesh, Vector3(side * 0.075, 0.69, -0.275), dark_material)
			var paw_mesh := SphereMesh.new()
			paw_mesh.radius = 0.07
			paw_mesh.height = 0.10
			_add_toy_part(toy_root, "BunnyPaw", paw_mesh, Vector3(side * 0.14, 0.11, -0.12), soft_yarn)
		var nose_mesh := SphereMesh.new()
		nose_mesh.radius = 0.03
		nose_mesh.height = 0.04
		_add_toy_part(toy_root, "BunnyNose", nose_mesh, Vector3(0.0, 0.61, -0.29), pink_material)
		var tail_mesh := SphereMesh.new()
		tail_mesh.radius = 0.07
		_add_toy_part(toy_root, "BunnyTail", tail_mesh, Vector3(0.0, 0.21, 0.26), soft_yarn)
	elif recipe_id == "flower_brooch":
		# A soft six-petal flower with a raised center and a small pin backing.
		var petal_material := StandardMaterial3D.new()
		petal_material.albedo_color = yarn_color.lightened(0.22)
		for petal_index in range(6):
			var angle := TAU * float(petal_index) / 6.0
			var petal_mesh := SphereMesh.new()
			petal_mesh.radius = 0.14
			petal_mesh.height = 0.10
			_add_toy_part(toy_root, "FlowerPetal", petal_mesh, Vector3(cos(angle) * 0.17, 0.34, sin(angle) * 0.17), petal_material, Vector3(1.0, 0.85, 1.0))
		var flower_center := SphereMesh.new()
		flower_center.radius = 0.12
		flower_center.height = 0.11
		_add_toy_part(toy_root, "FlowerCenter", flower_center, Vector3(0.0, 0.40, 0.0), yarn_material)
		var pin_mesh := TorusMesh.new()
		pin_mesh.inner_radius = 0.08
		pin_mesh.outer_radius = 0.105
		_add_toy_part(toy_root, "FlowerPin", pin_mesh, Vector3(0.0, 0.20, 0.04), dark_material, Vector3.ONE, Vector3(deg_to_rad(90.0), 0.0, 0.0))
	elif recipe_id == "paw_cushion":
		# A small plush cushion with one central pad and four rounded toe pads.
		var cushion_mesh := SphereMesh.new()
		cushion_mesh.radius = 0.34
		cushion_mesh.height = 0.22
		_add_toy_part(toy_root, "PawCushionBody", cushion_mesh, Vector3(0.0, 0.24, 0.0), yarn_material, Vector3(1.0, 0.75, 1.0))
		var pad_material := StandardMaterial3D.new()
		pad_material.albedo_color = yarn_color.lightened(0.20)
		var center_pad := SphereMesh.new()
		center_pad.radius = 0.15
		center_pad.height = 0.09
		_add_toy_part(toy_root, "PawCushionCenter", center_pad, Vector3(0.0, 0.36, -0.13), pad_material, Vector3(1.0, 0.75, 0.7))
		for toe_index in range(4):
			var angle := -PI * 0.5 + TAU * float(toe_index) / 4.0
			var toe_mesh := SphereMesh.new()
			toe_mesh.radius = 0.09
			toe_mesh.height = 0.08
			_add_toy_part(toy_root, "PawCushionToe", toe_mesh, Vector3(cos(angle) * 0.20, 0.39, sin(angle) * 0.19 - 0.12), pad_material)
	elif recipe_id == "rainbow_beanie":
		# A soft knitted hat with a folded brim, colorful stripes and a pom-pom.
		var hat_mesh := CylinderMesh.new()
		hat_mesh.top_radius = 0.19
		hat_mesh.bottom_radius = 0.28
		hat_mesh.height = 0.38
		hat_mesh.radial_segments = 24
		_add_toy_part(toy_root, "BeanieBody", hat_mesh, Vector3(0.0, 0.31, 0.0), yarn_material)
		var brim_mesh := TorusMesh.new()
		brim_mesh.inner_radius = 0.22
		brim_mesh.outer_radius = 0.27
		_add_toy_part(toy_root, "BeanieBrim", brim_mesh, Vector3(0.0, 0.14, 0.0), dark_material)
		var stripe_colors: Array[Color] = [Color(0.96, 0.55, 0.48), Color(0.98, 0.78, 0.39), Color(0.49, 0.75, 0.65), Color(0.58, 0.64, 0.88)]
		for stripe_index in range(stripe_colors.size()):
			var stripe_material := StandardMaterial3D.new()
			stripe_material.albedo_color = stripe_colors[stripe_index]
			var stripe_mesh := TorusMesh.new()
			stripe_mesh.inner_radius = 0.21 - float(stripe_index) * 0.012
			stripe_mesh.outer_radius = 0.24 - float(stripe_index) * 0.012
			_add_toy_part(toy_root, "BeanieStripe", stripe_mesh, Vector3(0.0, 0.20 + float(stripe_index) * 0.065, 0.0), stripe_material)
		var pom_mesh := SphereMesh.new()
		pom_mesh.radius = 0.10
		pom_mesh.height = 0.14
		_add_toy_part(toy_root, "BeaniePom", pom_mesh, Vector3(0.0, 0.55, 0.0), yarn_material)
	elif recipe_id == "yarn_basket":
		# A little open-top yarn basket with a thick rim and a raised handle.
		var basket_mesh := CylinderMesh.new()
		basket_mesh.top_radius = 0.29
		basket_mesh.bottom_radius = 0.21
		basket_mesh.height = 0.42
		basket_mesh.radial_segments = 20
		_add_toy_part(toy_root, "YarnBasketBody", basket_mesh, Vector3(0.0, 0.25, 0.0), yarn_material)
		var rim_mesh := TorusMesh.new()
		rim_mesh.inner_radius = 0.25
		rim_mesh.outer_radius = 0.30
		_add_toy_part(toy_root, "YarnBasketRim", rim_mesh, Vector3(0.0, 0.47, 0.0), dark_material)
		var handle_mesh := TorusMesh.new()
		handle_mesh.inner_radius = 0.20
		handle_mesh.outer_radius = 0.24
		_add_toy_part(toy_root, "YarnBasketHandle", handle_mesh, Vector3(0.0, 0.48, 0.0), yarn_material, Vector3(1.0, 1.0, 0.8), Vector3(deg_to_rad(90.0), 0.0, 0.0))
	elif recipe_id == "cozy_bear":
		# A soft teddy bear with a round belly, ears, muzzle and tiny paws.
		var bear_soft_material := StandardMaterial3D.new()
		bear_soft_material.albedo_color = yarn_color.lightened(0.20)
		bear_soft_material.roughness = 1.0
		var muzzle_material := StandardMaterial3D.new()
		muzzle_material.albedo_color = Color(0.92, 0.77, 0.64)
		muzzle_material.roughness = 1.0
		var bear_body := SphereMesh.new()
		bear_body.radius = 0.27
		bear_body.height = 0.54
		_add_toy_part(toy_root, "BearBody", bear_body, Vector3(0.0, 0.34, 0.03), yarn_material)
		var bear_head := SphereMesh.new()
		bear_head.radius = 0.24
		bear_head.height = 0.46
		_add_toy_part(toy_root, "BearHead", bear_head, Vector3(0.0, 0.76, -0.06), bear_soft_material)
		for side in [-1.0, 1.0]:
			var bear_ear := SphereMesh.new()
			bear_ear.radius = 0.095
			bear_ear.height = 0.15
			_add_toy_part(toy_root, "BearEar", bear_ear, Vector3(side * 0.17, 0.96, -0.04), bear_soft_material)
			var bear_inner_ear := SphereMesh.new()
			bear_inner_ear.radius = 0.045
			bear_inner_ear.height = 0.07
			_add_toy_part(toy_root, "BearInnerEar", bear_inner_ear, Vector3(side * 0.17, 0.97, -0.123), muzzle_material)
			var bear_eye := SphereMesh.new()
			bear_eye.radius = 0.025
			bear_eye.height = 0.05
			_add_toy_part(toy_root, "BearEye", bear_eye, Vector3(side * 0.085, 0.79, -0.285), dark_material)
			var bear_arm := CapsuleMesh.new()
			bear_arm.radius = 0.065
			bear_arm.height = 0.30
			_add_toy_part(toy_root, "BearArm", bear_arm, Vector3(side * 0.28, 0.40, -0.04), yarn_material, Vector3.ONE, Vector3(0.0, 0.0, side * deg_to_rad(32.0)))
			var bear_foot := SphereMesh.new()
			bear_foot.radius = 0.105
			bear_foot.height = 0.14
			_add_toy_part(toy_root, "BearFoot", bear_foot, Vector3(side * 0.15, 0.12, -0.04), bear_soft_material)
		var bear_muzzle := SphereMesh.new()
		bear_muzzle.radius = 0.09
		bear_muzzle.height = 0.10
		_add_toy_part(toy_root, "BearMuzzle", bear_muzzle, Vector3(0.0, 0.70, -0.27), muzzle_material)
		var bear_nose := SphereMesh.new()
		bear_nose.radius = 0.035
		bear_nose.height = 0.045
		_add_toy_part(toy_root, "BearNose", bear_nose, Vector3(0.0, 0.72, -0.36), dark_material)
		var bear_belly := SphereMesh.new()
		bear_belly.radius = 0.14
		bear_belly.height = 0.08
		_add_toy_part(toy_root, "BearBellyPatch", bear_belly, Vector3(0.0, 0.36, -0.235), muzzle_material, Vector3(1.0, 1.0, 0.45))
	elif recipe_id == "heart_cushion":
		# A heart-shaped soft cushion made from rounded lobes and a pointed base.
		var heart_soft_material := StandardMaterial3D.new()
		heart_soft_material.albedo_color = yarn_color.lightened(0.20)
		heart_soft_material.roughness = 1.0
		var heart_body := SphereMesh.new()
		heart_body.radius = 0.30
		heart_body.height = 0.20
		_add_toy_part(toy_root, "HeartCushionBody", heart_body, Vector3(0.0, 0.24, 0.0), yarn_material, Vector3(1.08, 0.82, 0.72))
		for side in [-1.0, 1.0]:
			var heart_lobe := SphereMesh.new()
			heart_lobe.radius = 0.18
			heart_lobe.height = 0.17
			_add_toy_part(toy_root, "HeartCushionLobe", heart_lobe, Vector3(side * 0.16, 0.34, -0.025), heart_soft_material, Vector3(1.0, 0.92, 0.75))
		var heart_tip := MeshInstance3D.new()
		heart_tip.name = "HeartCushionTip"
		var heart_tip_mesh := CylinderMesh.new()
		heart_tip_mesh.top_radius = 0.17
		heart_tip_mesh.bottom_radius = 0.025
		heart_tip_mesh.height = 0.30
		heart_tip.mesh = heart_tip_mesh
		heart_tip.position = Vector3(0.0, 0.15, 0.0)
		heart_tip.material_override = heart_soft_material
		toy_root.add_child(heart_tip)
		var heart_stitch := TorusMesh.new()
		heart_stitch.inner_radius = 0.20
		heart_stitch.outer_radius = 0.225
		_add_toy_part(toy_root, "HeartCushionStitch", heart_stitch, Vector3(0.0, 0.25, -0.095), dark_material, Vector3(1.0, 0.72, 0.55), Vector3(deg_to_rad(90.0), 0.0, 0.0))
	else:
		# Seated knitted kitten with a rounded torso, cheeks, paws, curled tail and embroidered details.
		var soft_yarn := StandardMaterial3D.new()
		soft_yarn.albedo_color = yarn_color.lightened(0.17)
		soft_yarn.roughness = 1.0
		var stitch_material := StandardMaterial3D.new()
		stitch_material.albedo_color = yarn_color.darkened(0.20)
		stitch_material.roughness = 1.0
		var inner_ear_material := StandardMaterial3D.new()
		inner_ear_material.albedo_color = Color(0.94, 0.56, 0.64)
		inner_ear_material.roughness = 0.95
		var eye_glint_material := StandardMaterial3D.new()
		eye_glint_material.albedo_color = Color(1.0, 0.96, 0.87)
		eye_glint_material.roughness = 0.25

		var body_mesh := SphereMesh.new()
		body_mesh.radius = 0.255
		body_mesh.height = 0.55
		body_mesh.radial_segments = 32
		body_mesh.rings = 20
		_add_toy_part(toy_root, "ToyCatBody", body_mesh, Vector3(0.0, 0.29, 0.055), yarn_material, Vector3(1.0, 1.0, 0.88))

		var belly_mesh := SphereMesh.new()
		belly_mesh.radius = 0.145
		belly_mesh.height = 0.21
		_add_toy_part(toy_root, "ToyCatBelly", belly_mesh, Vector3(0.0, 0.28, -0.165), soft_yarn, Vector3(1.0, 0.92, 0.30))

		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.225
		head_mesh.height = 0.43
		head_mesh.radial_segments = 32
		head_mesh.rings = 20
		_add_toy_part(toy_root, "ToyCatHead", head_mesh, Vector3(0.0, 0.66, -0.075), yarn_material, Vector3(1.04, 1.0, 0.96))

		for side in [-1.0, 1.0]:
			var ear_mesh := CylinderMesh.new()
			ear_mesh.top_radius = 0.006
			ear_mesh.bottom_radius = 0.085
			ear_mesh.height = 0.20
			ear_mesh.radial_segments = 12
			_add_toy_part(toy_root, "ToyCatEar", ear_mesh, Vector3(side * 0.145, 0.86, -0.07), yarn_material, Vector3.ONE, Vector3(0.0, 0.0, side * deg_to_rad(-11.0)))

			var inner_ear_mesh := CylinderMesh.new()
			inner_ear_mesh.top_radius = 0.003
			inner_ear_mesh.bottom_radius = 0.044
			inner_ear_mesh.height = 0.125
			inner_ear_mesh.radial_segments = 10
			_add_toy_part(toy_root, "ToyCatInnerEar", inner_ear_mesh, Vector3(side * 0.145, 0.868, -0.126), inner_ear_material, Vector3.ONE, Vector3(0.0, 0.0, side * deg_to_rad(-11.0)))

			var eye_mesh := SphereMesh.new()
			eye_mesh.radius = 0.026
			eye_mesh.height = 0.052
			_add_toy_part(toy_root, "ToyCatEye", eye_mesh, Vector3(side * 0.078, 0.68, -0.278), dark_material)

			var glint_mesh := SphereMesh.new()
			glint_mesh.radius = 0.008
			glint_mesh.height = 0.016
			_add_toy_part(toy_root, "ToyCatEyeGlint", glint_mesh, Vector3(side * 0.071, 0.69, -0.299), eye_glint_material)

			var cheek_mesh := SphereMesh.new()
			cheek_mesh.radius = 0.077
			cheek_mesh.height = 0.115
			_add_toy_part(toy_root, "ToyCatCheek", cheek_mesh, Vector3(side * 0.052, 0.585, -0.263), soft_yarn, Vector3(1.0, 0.80, 0.72))

			var arm_mesh := CapsuleMesh.new()
			arm_mesh.radius = 0.062
			arm_mesh.height = 0.245
			_add_toy_part(toy_root, "ToyCatArm", arm_mesh, Vector3(side * 0.205, 0.29, -0.035), yarn_material, Vector3.ONE, Vector3(0.0, 0.0, side * deg_to_rad(-24.0)))

			var front_paw_mesh := SphereMesh.new()
			front_paw_mesh.radius = 0.074
			front_paw_mesh.height = 0.105
			_add_toy_part(toy_root, "ToyCatFrontPaw", front_paw_mesh, Vector3(side * 0.16, 0.105, -0.115), soft_yarn)

			var back_paw_mesh := SphereMesh.new()
			back_paw_mesh.radius = 0.075
			back_paw_mesh.height = 0.11
			_add_toy_part(toy_root, "ToyCatBackPaw", back_paw_mesh, Vector3(side * 0.14, 0.105, 0.17), yarn_material)

			for whisker_index in range(2):
				var whisker_mesh := CapsuleMesh.new()
				whisker_mesh.radius = 0.0045
				whisker_mesh.height = 0.115
				var whisker_y := 0.585 + float(whisker_index) * 0.035
				_add_toy_part(toy_root, "ToyCatWhisker", whisker_mesh, Vector3(side * (0.155 + float(whisker_index) * 0.005), whisker_y, -0.268), stitch_material, Vector3.ONE, Vector3(0.0, 0.0, side * deg_to_rad(78.0 - float(whisker_index) * 18.0)))

		var nose_mesh := SphereMesh.new()
		nose_mesh.radius = 0.032
		nose_mesh.height = 0.043
		_add_toy_part(toy_root, "ToyCatNose", nose_mesh, Vector3(0.0, 0.605, -0.315), inner_ear_material)

		var mouth_mesh := CapsuleMesh.new()
		mouth_mesh.radius = 0.008
		mouth_mesh.height = 0.055
		_add_toy_part(toy_root, "ToyCatMouthLeft", mouth_mesh, Vector3(-0.015, 0.555, -0.31), dark_material, Vector3.ONE, Vector3(0.0, 0.0, deg_to_rad(-28.0)))
		_add_toy_part(toy_root, "ToyCatMouthRight", mouth_mesh, Vector3(0.015, 0.555, -0.31), dark_material, Vector3.ONE, Vector3(0.0, 0.0, deg_to_rad(28.0)))

		var tail_base_mesh := CapsuleMesh.new()
		tail_base_mesh.radius = 0.048
		tail_base_mesh.height = 0.18
		_add_toy_part(toy_root, "ToyCatTail", tail_base_mesh, Vector3(0.32, 0.235, 0.18), yarn_material, Vector3.ONE, Vector3(0.0, 0.0, deg_to_rad(-82.0)))
		var tail_tip_mesh := SphereMesh.new()
		tail_tip_mesh.radius = 0.052
		tail_tip_mesh.height = 0.058
		_add_toy_part(toy_root, "ToyCatTailTip", tail_tip_mesh, Vector3(0.421, 0.246, 0.18), soft_yarn)

		# Small embroidered knit bars make the plush look visibly handmade.
		for stitch_index in range(5):
			var stitch_mesh := CapsuleMesh.new()
			stitch_mesh.radius = 0.007
			stitch_mesh.height = 0.032
			_add_toy_part(toy_root, "ToyCatKnitStitch", stitch_mesh, Vector3(-0.052 + float(stitch_index) * 0.026, 0.31 + sin(float(stitch_index) * 0.7) * 0.018, -0.205), stitch_material, Vector3.ONE, Vector3(0.0, 0.0, PI * 0.5))

	var quality_label := Label3D.new()
	quality_label.text = "%s\n%s" % [toy_name, quality]
	quality_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	quality_label.position = Vector3(0.0, 1.18, 0.0)
	quality_label.font_size = 26
	quality_label.outline_size = 5
	quality_label.modulate = Color(1.0, 0.91, 0.73)
	quality_label.outline_modulate = Color(0.24, 0.16, 0.16)
	toy_root.add_child(quality_label)
	add_child(toy_root)
	return toy_root

func _restore_crafted_toys() -> void:
	held_toy_visual = null
	for node in get_tree().get_nodes_in_group("crafted_toys"):
		node.remove_from_group("crafted_toys")
		node.queue_free()
	var used_display_slots: Dictionary = {}
	for index in range(crafted_toys.size()):
		var toy: Dictionary = crafted_toys[index]
		var display_slot := int(toy.get("display_slot", -1))
		if display_slot < 0 or display_slot >= MAX_DISPLAY_TOYS or used_display_slots.has(display_slot):
			display_slot = 0
			while display_slot < MAX_DISPLAY_TOYS and used_display_slots.has(display_slot):
				display_slot += 1
		if display_slot >= MAX_DISPLAY_TOYS:
			push_warning("Finished-toy display is full; extra saved toys cannot be placed.")
			continue
		toy["display_slot"] = display_slot
		used_display_slots[display_slot] = true
		var visual_id := str(toy.get("visual_id", ""))
		if visual_id.is_empty():
			visual_id = "restored_%06d" % index
			toy["visual_id"] = visual_id
		crafted_toys[index] = toy
		_spawn_crafted_toy(
			str(toy.get("color", "e88da8")),
			str(toy.get("quality", "Простое")),
			str(toy.get("name", "Вязаный котик")),
			str(toy.get("recipe_id", "plush_cat")),
			visual_id
		)
	if not held_toy_visual_id.is_empty():
		for node in get_tree().get_nodes_in_group("crafted_toys"):
			if str(node.get_meta("visual_id", "")) == held_toy_visual_id:
				_attach_crafted_toy_to_hand(node as StaticBody3D)
				break


func _set_character_crafting_pose(enabled: bool) -> void:
	if player == null or not is_instance_valid(player):
		return
	var avatar := player.get_node_or_null("CharacterAvatar")
	if avatar != null and avatar.has_method("set_crafting_pose"):
		avatar.call("set_crafting_pose", enabled)


func _play_character_action(action_name: String) -> void:
	if player == null or not is_instance_valid(player):
		return
	match action_name:
		"pickup":
			if player.has_method("play_pickup_action"):
				player.call("play_pickup_action")
		"place":
			if player.has_method("play_place_action"):
				player.call("play_place_action")
		"give":
			if player.has_method("play_give_action"):
				player.call("play_give_action")
	var avatar := player.get_node_or_null("CharacterAvatar")
	if avatar != null and avatar.has_method("play_action"):
		avatar.call("play_action", action_name)


func _on_prompt_changed(text: String) -> void:
	prompt_label.text = text


func _show_message(text: String, duration: float = 3.2) -> void:
	message_label.text = text
	message_label.visible = true
	message_time_left = maxf(0.1, duration)


func _on_yarn_collected(yarn_color: Color) -> void:
	if _get_inventory_total() >= _get_inventory_capacity():
		_show_message("Инвентарь заполнен. Улучши рюкзак или используй пряжу.")
		return
	if _store_yarn_color(yarn_color.to_html(false), 1) == 0:
		_show_message("В рюкзаке нет свободной ячейки. Улучши его на полке.")
		return
	yarn_total = _get_inventory_total()
	_update_inventory_ui()
	_update_story_tracker()
	if story_step == 0 and yarn_total >= 2:
		_advance_story(1, "Отличное начало! Теперь свяжи первого вязаного котика.", 4.2)
	_play_character_action("pickup")
	AudioManager.play_sound("yarn_pickup", "Effects", -4.0)
	if craft_panel != null and crafting_open:
		_refresh_crafting_options()
	call_deferred("_save_game")

func _get_inventory_total() -> int:
	var total := 0
	for entry in yarn_inventory:
		total += int(entry.get("count", 0))
	return total


func _get_stack_colors(entry: Dictionary) -> Array[String]:
	var colors_in_stack: Array[String] = []
	var stored_colors: Variant = entry.get("colors", [])
	if stored_colors is Array and not stored_colors.is_empty():
		for raw_color in stored_colors:
			colors_in_stack.append(str(raw_color).trim_prefix("#"))
	else:
		var legacy_color := str(entry.get("color", "ffffff")).trim_prefix("#")
		for _index in range(maxi(0, int(entry.get("count", 0)))):
			colors_in_stack.append(legacy_color)
	return colors_in_stack


func _set_stack_colors(entry: Dictionary, colors_in_stack: Array[String]) -> void:
	entry["colors"] = colors_in_stack.duplicate()
	entry["count"] = colors_in_stack.size()
	if not colors_in_stack.is_empty():
		entry["color"] = colors_in_stack[0]


func _store_yarn_color(color_key: String, amount: int = 1) -> int:
	var remaining := maxi(0, amount)
	var normalized_color := color_key.trim_prefix("#")
	while remaining > 0:
		var added_to_existing := false
		for stack_index in range(yarn_inventory.size()):
			var stack_colors := _get_stack_colors(yarn_inventory[stack_index])
			if stack_colors.size() >= BASE_INVENTORY_CAPACITY:
				continue
			stack_colors.append(normalized_color)
			_set_stack_colors(yarn_inventory[stack_index], stack_colors)
			remaining -= 1
			added_to_existing = true
			break
		if added_to_existing:
			continue
		if yarn_inventory.size() >= _get_inventory_slot_capacity():
			break
		var new_stack: Array[String] = [normalized_color]
		yarn_inventory.append({"color": normalized_color, "count": 1, "colors": new_stack})
		remaining -= 1
	return amount - remaining

func _select_inventory_yarn(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= yarn_inventory.size() or slot_index >= _get_inventory_slot_capacity():
		return
	selected_inventory_slot = slot_index
	_update_inventory_ui()


func _drop_selected_inventory_yarn() -> void:
	if selected_inventory_slot < 0 or selected_inventory_slot >= yarn_inventory.size():
		return
	_drop_inventory_yarn(selected_inventory_slot)


func _drop_inventory_yarn(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= yarn_inventory.size():
		return
	var stack_colors := _get_stack_colors(yarn_inventory[slot_index])
	if stack_colors.is_empty():
		return
	if drop_yarn_from_inventory(stack_colors[-1], slot_index):
		selected_inventory_slot = -1
		_update_inventory_ui()
		NetworkManager.register_local_yarn_inventory(_get_flat_yarn_inventory())
		_show_message("Один моток упал на пол. Его можно снова подобрать ПКМ.")

func drop_yarn_from_inventory(color_key: String, preferred_slot_index: int = -1) -> bool:
	var normalized_color := color_key.trim_prefix("#")
	var search_indices: Array[int] = []
	if preferred_slot_index >= 0 and preferred_slot_index < yarn_inventory.size():
		search_indices.append(preferred_slot_index)
	else:
		for index in range(yarn_inventory.size()):
			search_indices.append(index)
	for index in search_indices:
		var stack_colors := _get_stack_colors(yarn_inventory[index])
		var remove_color_index := -1
		for color_index in range(stack_colors.size() - 1, -1, -1):
			if preferred_slot_index >= 0 or stack_colors[color_index] == normalized_color:
				remove_color_index = color_index
				break
		if remove_color_index < 0:
			continue
		var dropped_color := stack_colors[remove_color_index]
		stack_colors.remove_at(remove_color_index)
		if stack_colors.is_empty():
			yarn_inventory.remove_at(index)
		else:
			_set_stack_colors(yarn_inventory[index], stack_colors)
		_update_inventory_ui()
		var direction := -player.global_transform.basis.z
		var spawn_position := player.global_position + Vector3.UP * 1.0 + direction * 0.85
		_spawn_dropped_yarn(Color.from_string("#" + dropped_color, Color(0.9, 0.55, 0.65)), spawn_position, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, direction * 0.9 + Vector3.UP * 0.45)
		AudioManager.play_sound("yarn_drop", "Effects", -4.0)
		_save_game()
		return true
	return false

func _create_dropped_yarn(color: Color, ball_position: Vector3, ball_rotation: Vector3 = Vector3.ZERO, linear: Vector3 = Vector3.ZERO, angular: Vector3 = Vector3.ZERO, impulse: Vector3 = Vector3.ZERO) -> RigidBody3D:
	var ball := RigidBody3D.new()
	ball.name = "DroppedYarnBall"
	ball.set_script(YARN_BALL_SCRIPT)
	ball.set("yarn_color", color)
	ball.set("shop_owner", self)
	ball.mass = 0.055
	ball.linear_damp = 1.3
	ball.angular_damp = 1.6
	ball.collision_layer = 1
	ball.collision_mask = 1
	var physics_material := PhysicsMaterial.new()
	physics_material.friction = 0.82
	physics_material.bounce = 0.08
	ball.physics_material_override = physics_material
	var shape_seed := int(absf(ball_position.x * 173.0 + ball_position.y * 89.0 + ball_position.z * 53.0))
	var shape_scale: Vector3 = YARN_APPEARANCE_SCRIPT.get_shape_scale(shape_seed)
	var collision := CollisionShape3D.new()
	var sphere_shape := SphereShape3D.new()
	sphere_shape.radius = 0.15 * maxf(shape_scale.x, maxf(shape_scale.y, shape_scale.z))
	collision.shape = sphere_shape
	ball.add_child(collision)
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = 0.145
	sphere_mesh.height = 0.29
	sphere_mesh.radial_segments = 16
	sphere_mesh.rings = 10
	var visual := MeshInstance3D.new()
	visual.name = "YarnSurface"
	visual.mesh = sphere_mesh
	visual.scale = shape_scale
	visual.material_override = YARN_APPEARANCE_SCRIPT.create_material(color)
	ball.add_child(visual)
	ball.add_to_group("dropped_yarn")
	add_child(ball)
	ball.global_position = ball_position
	ball.global_rotation = ball_rotation
	ball.linear_velocity = linear
	ball.angular_velocity = angular
	if impulse.length_squared() > 0.0:
		ball.apply_central_impulse(impulse)
	return ball


func _spawn_dropped_yarn(color: Color, ball_position: Vector3, ball_rotation: Vector3, linear: Vector3, angular: Vector3, impulse: Vector3 = Vector3.ZERO) -> RigidBody3D:
	return _create_dropped_yarn(color, ball_position, ball_rotation, linear, angular, impulse)


func _restore_dropped_yarn(saved_records: Array) -> void:
	for node in get_tree().get_nodes_in_group("dropped_yarn"):
		node.remove_from_group("dropped_yarn")
		node.queue_free()
	for raw_record in saved_records:
		if not (raw_record is Dictionary):
			continue
		var color := Color.from_string("#" + str(raw_record.get("color", "e88da8")).trim_prefix("#"), Color(0.9, 0.55, 0.65))
		_create_dropped_yarn(
			color,
			_array_to_vector3(raw_record.get("position", [])),
			_array_to_vector3(raw_record.get("rotation", [])),
			_array_to_vector3(raw_record.get("linear_velocity", [])),
			_array_to_vector3(raw_record.get("angular_velocity", []))
		)


func _set_developer_infinite_inventory(enabled: bool) -> void:
	infinite_inventory_enabled = enabled
	_update_inventory_ui()
	_refresh_crafting_options()
	NetworkManager.register_local_yarn_inventory(_get_flat_yarn_inventory())
	_save_game()
	if developer_panel_body != null:
		developer_panel_body.text = "Бесконечный инвентарь %s. Пряжа по-прежнему расходуется при вязании." % ("включён" if enabled else "выключен")


func _add_inventory_ui_slot(slot_index: int) -> void:
	var slot_column := VBoxContainer.new()
	slot_column.custom_minimum_size = Vector2(105, 112)
	slot_column.add_theme_constant_override("separation", 4)
	inventory_slots.add_child(slot_column)

	var slot_button := Button.new()
	slot_button.custom_minimum_size = Vector2(105, 82)
	slot_button.add_theme_stylebox_override("normal", _make_slot_style())
	slot_button.add_theme_stylebox_override("hover", _make_slot_style())
	slot_button.add_theme_stylebox_override("pressed", _make_slot_style())
	slot_button.pressed.connect(_select_inventory_yarn.bind(slot_index))
	slot_column.add_child(slot_button)
	inventory_slot_buttons.append(slot_button)

	var slot_box := VBoxContainer.new()
	slot_box.add_theme_constant_override("separation", 4)
	slot_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_button.add_child(slot_box)
	slot_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slot_box.alignment = BoxContainer.ALIGNMENT_CENTER
	var swatch := YarnBallIcon.new()
	swatch.name = "YarnBallIcon"
	swatch.custom_minimum_size = Vector2(90, 46)
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_box.add_child(swatch)
	inventory_slot_swatches.append(swatch)

	var slot_label := Label.new()
	slot_label.text = "Пусто"
	slot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot_label.add_theme_font_size_override("font_size", 12)
	slot_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_box.add_child(slot_label)
	inventory_slot_labels.append(slot_label)

	var drop_button := Button.new()
	drop_button.name = "DropYarnSlotButton_%d" % slot_index
	drop_button.text = "Выбросить"
	drop_button.disabled = true
	drop_button.custom_minimum_size = Vector2(105, 26)
	drop_button.add_theme_font_size_override("font_size", 12)
	drop_button.pressed.connect(_drop_inventory_yarn.bind(slot_index))
	slot_column.add_child(drop_button)
	inventory_drop_buttons.append(drop_button)


func _update_inventory_ui() -> void:
	yarn_total = _get_inventory_total()
	var capacity_text := str(_get_inventory_capacity())
	var slot_capacity_text := str(_get_standard_inventory_slot_capacity())
	if infinite_inventory_enabled:
		capacity_text = "∞"
		slot_capacity_text = "∞"
	var required_slot_count := _get_inventory_slot_capacity()
	while inventory_slot_labels.size() < required_slot_count:
		_add_inventory_ui_slot(inventory_slot_labels.size())
	if inventory_text_label != null:
		inventory_text_label.text = "Пряжа: %d / %s мотков   •   Ячейки: %d / %s" % [yarn_total, capacity_text, yarn_inventory.size(), slot_capacity_text]
	if selected_inventory_slot >= yarn_inventory.size() or selected_inventory_slot >= _get_inventory_slot_capacity():
		selected_inventory_slot = -1
	var visible_slot_count := maxi(MAX_INVENTORY_UPGRADE_LEVEL + 1, _get_inventory_slot_capacity())
	for slot_index in range(inventory_slot_labels.size()):
		var slot_button := inventory_slot_buttons[slot_index]
		var slot_column := slot_button.get_parent() as Control
		if slot_column != null:
			slot_column.visible = slot_index < visible_slot_count
		var slot_unlocked := slot_index < _get_inventory_slot_capacity()
		var has_stack := slot_unlocked and slot_index < yarn_inventory.size()
		slot_button.disabled = not has_stack
		slot_button.modulate = Color.WHITE if slot_unlocked else Color(0.58, 0.56, 0.58, 0.72)
		var slot_style := _make_slot_style()
		if has_stack and slot_index == selected_inventory_slot:
			slot_style.border_color = Color(1.0, 0.79, 0.43, 1.0)
			slot_style.set_border_width_all(3)
		slot_button.add_theme_stylebox_override("normal", slot_style)
		slot_button.add_theme_stylebox_override("hover", slot_style)
		slot_button.add_theme_stylebox_override("pressed", slot_style)
		if has_stack:
			var stack_colors := _get_stack_colors(yarn_inventory[slot_index])
			var icon_colors: Array[Color] = []
			var unique_colors: Dictionary = {}
			for stack_color in stack_colors:
				icon_colors.append(Color.from_string("#" + stack_color, Color.WHITE))
				unique_colors[stack_color] = true
			inventory_slot_swatches[slot_index].call("set_yarn_colors", icon_colors, true)
			var color_note := " • %d цвета" % unique_colors.size() if unique_colors.size() > 1 else ""
			inventory_slot_labels[slot_index].text = "Клубки %d/3%s" % [stack_colors.size(), color_note]
		else:
			inventory_slot_swatches[slot_index].call("set_yarn_colors", [], slot_unlocked)
			inventory_slot_labels[slot_index].text = "Пусто" if slot_unlocked else "Закрыто"
		inventory_drop_buttons[slot_index].disabled = not has_stack

func _show_main_menu() -> void:
	in_main_menu = true
	golden_pattern_open = false
	if golden_pattern_panel != null:
		golden_pattern_panel.visible = false
	if golden_victory_panel != null:
		golden_victory_panel.visible = false
	if ending_camera_rig != null and is_instance_valid(ending_camera_rig):
		ending_camera_rig.queue_free()
		ending_camera_rig = null
		ending_camera = null
	if ending_moon != null and is_instance_valid(ending_moon):
		ending_moon.queue_free()
		ending_moon = null
	if ending_canvas != null and is_instance_valid(ending_canvas):
		ending_canvas.queue_free()
		ending_canvas = null
		ending_overlay = null
		ending_caption = null
	if player != null and is_instance_valid(player):
		player.set_physics_process(true)
		player.set_process_input(true)
		player.set_process_unhandled_input(true)
		var main_camera := player.get_node_or_null("Head/Camera3D") as Camera3D
		if main_camera != null:
			main_camera.current = true
	AudioManager.set_location("menu")
	inventory_open = false
	crafting_open = false
	shop_upgrades_open = false
	shop_upgrades_panel.visible = false
	if upgrade_detail_panel != null:
		upgrade_detail_panel.visible = false
	craft_panel.visible = false
	get_tree().paused = true
	if player != null:
		player.process_mode = Node.PROCESS_MODE_PAUSABLE
	main_menu_panel.visible = true
	if multiplayer_panel != null:
		multiplayer_panel.visible = false
	if character_editor_panel != null:
		character_editor_panel.visible = false
	character_editor_open = false
	menu_notice_label.visible = false
	if settings_panel != null:
		settings_panel.visible = false
	if day_status_label != null:
		day_status_label.visible = false
	story_journal_open = false
	if story_journal_panel != null:
		story_journal_panel.visible = false
	_update_story_tracker()
	var menu_card := main_menu_panel.get_node_or_null("MenuCard") as Control
	if menu_card != null:
		menu_card.visible = true
	pause_panel.visible = false
	inventory_panel.visible = false
	shop_upgrades_open = false
	shop_upgrades_panel.visible = false
	continue_button.disabled = not FileAccess.file_exists(SAVE_PATH)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _enter_game() -> void:
	in_main_menu = false
	AudioManager.set_location(_get_audio_location())
	crafting_open = false
	shop_upgrades_open = false
	shop_upgrades_panel.visible = false
	if upgrade_detail_panel != null:
		upgrade_detail_panel.visible = false
	main_menu_panel.visible = false
	if character_editor_panel != null:
		character_editor_panel.visible = false
	character_editor_open = false
	menu_notice_label.visible = false
	if settings_panel != null:
		settings_panel.visible = false
	if day_status_label != null:
		day_status_label.visible = true
	if golden_pattern_panel != null:
		golden_pattern_panel.visible = false
	if golden_victory_panel != null:
		golden_victory_panel.visible = false
	if player != null:
		player.set_physics_process(true)
		player.set_process_input(true)
		player.set_process_unhandled_input(true)
	_update_story_tracker()
	pause_panel.visible = false
	inventory_panel.visible = false
	craft_panel.visible = false
	shop_upgrades_open = false
	shop_upgrades_panel.visible = false
	inventory_open = false
	if player != null:
		player.process_mode = Node.PROCESS_MODE_PAUSABLE
	get_tree().paused = false
	if NetworkManager.is_client():
		NetworkManager.request_customer_order_state()
		NetworkManager.request_shared_golden_state()
	if (_network_golden_pattern_pending or (golden_yarn_found and not _network_golden_pattern_shown)) and golden_yarn_found and not golden_sweater_knitted:
		_network_golden_pattern_pending = false
		_network_golden_pattern_shown = true
		_open_golden_pattern_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _start_new_game() -> void:
	held_toy_visual_id = ""
	held_toy_visual = null
	infinite_inventory_enabled = false
	if developer_infinite_inventory_toggle != null:
		developer_infinite_inventory_toggle.set_pressed_no_signal(false)
	yarn_inventory.clear()
	crafted_toys.clear()
	yarn_total = 0
	coins = 0
	customers_served = 0
	orders_resolved = 0
	shop_reputation = 0
	shop_rating_total = 0
	shop_rating_count = 0
	bad_reviews = 0
	story_step = 0
	story_notes_found.clear()
	story_rumors_heard.clear()
	story_journal_open = false
	golden_hatch_open = false
	golden_hatch_area_cleared = false
	golden_yarn_found = false
	golden_yarn_count = 0
	golden_yarn_collected_ids.clear()
	for golden_item in golden_yarn_items:
		if golden_item != null and is_instance_valid(golden_item):
			golden_item.queue_free()
	golden_yarn_items.clear()
	golden_yarn_used = false
	golden_sweater_knitted = false
	shared_golden_stitch_count = 0
	shared_golden_accuracy_count = 0
	_network_golden_pattern_pending = false
	_network_golden_pattern_shown = false
	_network_golden_attempt_serial_seen = 0
	game_elapsed_seconds = 0.0
	completion_time_seconds = 0.0
	game_completed = false
	ending_in_progress = false
	golden_pattern_open = false
	if golden_yarn_held_visual != null and is_instance_valid(golden_yarn_held_visual):
		golden_yarn_held_visual.queue_free()
	golden_yarn_held_visual = null
	has_waiting_area = false
	has_showcase = false
	has_precision_hook = false
	has_crochet_lamp = false
	has_gold_hook = false
	hook_upgrade_level = 0
	inventory_upgrade_level = 0
	workshop_level = 0
	toy_visual_serial = 0
	day_cycle_phase = 10.0 / 24.0
	daytime_active = true
	_update_day_night_visuals()
	customer_time_left = _get_customer_wait_time()
	recent_orders.clear()
	pending_order_queue.clear()
	_ensure_order_queue()
	_update_order_history_ui()
	_update_order_queue_ui()
	customer_spawn_cooldown = 0.0
	_close_customer_visits_for_night() if not daytime_active else _clear_active_customer()
	_update_inventory_ui()
	NetworkManager.register_local_yarn_inventory(_get_flat_yarn_inventory())
	_update_economy_ui()
	_update_shop_upgrades_ui()
	_update_precision_hint()
	_restore_crafted_toys()
	_clear_yarn_pile()
	_restore_dropped_yarn([])
	_spawn_yarn_mountain()
	_refresh_golden_hideout()
	_spawn_customer()

	var warehouse_door := get_node_or_null("WarehouseDoor")
	if warehouse_door != null:
		warehouse_door.call("restore_closed")
	var street_door := get_node_or_null("StreetDoor")
	if street_door != null:
		street_door.call("restore_closed")

	player.global_position = Vector3(0.0, 0.04, 4.7)
	player.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	var head := player.get_node("Head") as Node3D
	head.rotation = Vector3.ZERO
	_enter_game()
	_save_game()
	_show_message("Каждая мастерская начинается с первого мотка. Собери два клубка и свяжи своего первого котика!", 4.8)


func _continue_game() -> void:
	if not _load_game():
		_show_message("Сохранение не удалось прочитать. Начинаем новую игру.")
		_start_new_game()
		return
	_enter_game()
	if game_completed:
		_show_victory_screen()
	elif golden_sweater_knitted:
		call_deferred("_begin_ending_cutscene")


func _save_from_pause() -> void:
	_save_game()
	_show_message("Игра сохранена!")


func _return_to_main_menu() -> void:
	_save_game()
	_show_main_menu()


func _vector_to_array(value: Vector3) -> Array:
	return [value.x, value.y, value.z]


func _array_to_vector3(value: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if value is Array and value.size() >= 3:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	return fallback


func _save_game() -> void:
	if player == null:
		return

	var remaining_yarn: Array[Dictionary] = []
	for node in get_tree().get_nodes_in_group("yarn_pile"):
		if node.has_method("get_save_record"):
			remaining_yarn.append(node.call("get_save_record"))
			continue
		var ball := node as RigidBody3D
		if ball == null or bool(ball.get("was_collected")):
			continue
		var yarn_color: Color = ball.get("yarn_color")
		remaining_yarn.append({
			"id": str(ball.get_meta("save_id", ball.name)),
			"position": _vector_to_array(ball.global_position),
			"rotation": _vector_to_array(ball.global_rotation),
			"color": yarn_color.to_html(false),
			"linear_velocity": _vector_to_array(ball.linear_velocity),
			"angular_velocity": _vector_to_array(ball.angular_velocity)
		})

	var dropped_yarn_records: Array[Dictionary] = []
	for node in get_tree().get_nodes_in_group("dropped_yarn"):
		var ball := node as RigidBody3D
		if ball == null or bool(ball.get("was_collected")):
			continue
		var yarn_color: Color = ball.get("yarn_color")
		dropped_yarn_records.append({
			"position": _vector_to_array(ball.global_position),
			"rotation": _vector_to_array(ball.global_rotation),
			"color": yarn_color.to_html(false),
			"linear_velocity": _vector_to_array(ball.linear_velocity),
			"angular_velocity": _vector_to_array(ball.angular_velocity)
		})
	var head := player.get_node("Head") as Node3D
	var warehouse_door := get_node_or_null("WarehouseDoor")
	var street_door := get_node_or_null("StreetDoor")
	var data := {
		"version": 1,
		"day_cycle_phase": day_cycle_phase,
		"yarn_total": yarn_total,
		"inventory": yarn_inventory.duplicate(true),
		"crafted_toys": crafted_toys.duplicate(true),
		"held_toy_visual_id": held_toy_visual_id,
		"coins": coins,
		"customers_served": customers_served,
		"orders_resolved": orders_resolved,
		"shop_reputation": shop_reputation,
		"shop_rating_total": shop_rating_total,
		"shop_rating_count": shop_rating_count,
		"bad_reviews": bad_reviews,
		"story_step": story_step,
		"golden_hatch_open": golden_hatch_open,
		"golden_hatch_area_cleared": golden_hatch_area_cleared,
		"golden_yarn_found": golden_yarn_found,
		"golden_yarn_count": golden_yarn_count,
		"golden_yarn_collected_ids": golden_yarn_collected_ids.duplicate(),
		"golden_yarn_used": golden_yarn_used,
		"golden_sweater_knitted": golden_sweater_knitted,
		"golden_sweater_loop_count": shared_golden_stitch_count,
		"golden_sweater_accuracy_count": shared_golden_accuracy_count,
		"game_elapsed_seconds": game_elapsed_seconds,
		"completion_time_seconds": completion_time_seconds,
		"game_completed": game_completed,
		"story_notes_found": story_notes_found.duplicate(),
		"story_rumors_heard": story_rumors_heard.duplicate(true),
		"has_waiting_area": has_waiting_area,
		"has_showcase": has_showcase,
		"has_precision_hook": has_precision_hook,
		"has_crochet_lamp": has_crochet_lamp,
		"has_gold_hook": has_gold_hook,
		"hook_upgrade_level": hook_upgrade_level,
		"inventory_upgrade_level": inventory_upgrade_level,
		"infinite_inventory_enabled": infinite_inventory_enabled,
		"workshop_level": workshop_level,
		"toy_visual_serial": toy_visual_serial,
		"customer_time_left": customer_time_left,
		"recent_orders": recent_orders.duplicate(true),
		"pending_order_queue": pending_order_queue.duplicate(true),
		"remaining_yarn": remaining_yarn,
		"dropped_yarn": dropped_yarn_records,
		"player_position": _vector_to_array(player.global_position),
		"player_yaw": player.rotation.y,
		"camera_pitch": head.rotation.x,
		"warehouse_door_open": warehouse_door != null and bool(warehouse_door.get("is_open")),
		"street_door_open": street_door != null and bool(street_door.get("is_open"))
	}

	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Could not write save file: " + SAVE_PATH)
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	if continue_button != null:
		continue_button.disabled = false


func _load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return false

	var data: Dictionary = parsed
	infinite_inventory_enabled = bool(data.get("infinite_inventory_enabled", false))
	if developer_infinite_inventory_toggle != null:
		developer_infinite_inventory_toggle.set_pressed_no_signal(infinite_inventory_enabled)
	day_cycle_phase = fposmod(float(data.get("day_cycle_phase", 10.0 / 24.0)), 1.0)
	daytime_active = _is_daytime_phase(day_cycle_phase)
	_update_day_night_visuals()
	_clear_active_customer()
	coins = maxi(0, int(data.get("coins", 0)))
	customers_served = maxi(0, int(data.get("customers_served", 0)))
	orders_resolved = maxi(customers_served, int(data.get("orders_resolved", customers_served)))
	shop_reputation = maxi(0, int(data.get("shop_reputation", 0)))
	shop_rating_total = maxi(0, int(data.get("shop_rating_total", 0)))
	shop_rating_count = maxi(0, int(data.get("shop_rating_count", 0)))
	bad_reviews = maxi(0, int(data.get("bad_reviews", 0)))
	story_step = clampi(int(data.get("story_step", -1)), -1, 7)
	golden_hatch_open = bool(data.get("golden_hatch_open", false))
	golden_hatch_area_cleared = bool(data.get("golden_hatch_area_cleared", false))
	golden_yarn_found = bool(data.get("golden_yarn_found", false))
	golden_yarn_count = clampi(int(data.get("golden_yarn_count", 0)), 0, GOLDEN_YARN_REQUIRED_COUNT)
	golden_yarn_collected_ids.clear()
	var saved_golden_ids: Variant = data.get("golden_yarn_collected_ids", [])
	if saved_golden_ids is Array:
		for raw_golden_id in saved_golden_ids:
			var golden_id := int(raw_golden_id)
			if golden_id >= 0 and golden_id < GOLDEN_YARN_REQUIRED_COUNT and not golden_yarn_collected_ids.has(golden_id):
				golden_yarn_collected_ids.append(golden_id)
	golden_yarn_collected_ids.sort()
	if golden_yarn_found and golden_yarn_count == 0 and not bool(data.get("golden_yarn_used", false)):
		# Migrate older saves where one pickup represented the complete golden-yarn quest item.
		golden_yarn_count = GOLDEN_YARN_REQUIRED_COUNT
		golden_yarn_collected_ids.clear()
		for golden_id in range(GOLDEN_YARN_REQUIRED_COUNT):
			golden_yarn_collected_ids.append(golden_id)
	if not golden_yarn_collected_ids.is_empty():
		golden_yarn_count = mini(golden_yarn_count, golden_yarn_collected_ids.size())
	golden_yarn_found = golden_yarn_count >= GOLDEN_YARN_REQUIRED_COUNT and not bool(data.get("golden_yarn_used", false))
	golden_yarn_used = bool(data.get("golden_yarn_used", false))
	if golden_yarn_used:
		golden_yarn_count = 0
		golden_yarn_collected_ids.clear()
		golden_yarn_found = false
	golden_sweater_knitted = bool(data.get("golden_sweater_knitted", false))
	shared_golden_stitch_count = clampi(int(data.get("golden_sweater_loop_count", 0)), 0, GOLDEN_SWEATER_LOOP_TARGET)
	shared_golden_accuracy_count = clampi(int(data.get("golden_sweater_accuracy_count", 0)), 0, shared_golden_stitch_count)
	game_elapsed_seconds = maxf(0.0, float(data.get("game_elapsed_seconds", 0.0)))
	completion_time_seconds = maxf(0.0, float(data.get("completion_time_seconds", 0.0)))
	game_completed = bool(data.get("game_completed", false))
	story_notes_found.clear()
	var saved_story_notes: Variant = data.get("story_notes_found", [])
	if saved_story_notes is Array:
		for raw_note_id in saved_story_notes:
			var note_key := str(raw_note_id)
			if STORY_NOTE_DATA.has(note_key) and not story_notes_found.has(note_key):
				story_notes_found.append(note_key)
	story_rumors_heard.clear()
	var saved_story_rumors: Variant = data.get("story_rumors_heard", [])
	if saved_story_rumors is Array:
		for raw_rumor in saved_story_rumors:
			if raw_rumor is Dictionary:
				story_rumors_heard.append(raw_rumor.duplicate(true))
	has_waiting_area = bool(data.get("has_waiting_area", false))
	has_showcase = bool(data.get("has_showcase", false))
	has_precision_hook = bool(data.get("has_precision_hook", false))
	has_crochet_lamp = bool(data.get("has_crochet_lamp", false))
	has_gold_hook = bool(data.get("has_gold_hook", false))
	hook_upgrade_level = clampi(int(data.get("hook_upgrade_level", 2 if has_gold_hook else (1 if has_precision_hook else 0))), 0, HOOK_UPGRADE_NAMES.size())
	has_precision_hook = hook_upgrade_level >= 1
	has_gold_hook = hook_upgrade_level >= 2
	inventory_upgrade_level = clampi(int(data.get("inventory_upgrade_level", 0)), 0, MAX_INVENTORY_UPGRADE_LEVEL)
	workshop_level = clampi(int(data.get("workshop_level", 0)), 0, WORKSHOP_UPGRADE_COSTS.size())
	toy_visual_serial = maxi(int(data.get("toy_visual_serial", 0)), 0)
	customer_time_left = clampf(float(data.get("customer_time_left", _get_customer_wait_time())), 0.0, _get_customer_wait_time())
	recent_orders.clear()
	var saved_orders: Variant = data.get("recent_orders", [])
	if saved_orders is Array:
		for raw_order in saved_orders:
			if raw_order is Dictionary:
				recent_orders.append(raw_order.duplicate(true))
	while recent_orders.size() > 5:
		recent_orders.pop_back()
	pending_order_queue.clear()
	var saved_queue: Variant = data.get("pending_order_queue", [])
	if saved_queue is Array:
		for raw_order in saved_queue:
			if raw_order is Dictionary:
				pending_order_queue.append(raw_order.duplicate(true))
	_ensure_order_queue()
	_update_economy_ui()
	_update_order_history_ui()
	_update_shop_upgrades_ui()
	_update_precision_hint()
	yarn_inventory.clear()
	var saved_inventory: Variant = data.get("inventory", [])
	# Calculate the old total first, so an overfilled legacy save is not truncated while splitting stacks.
	var saved_inventory_total := 0
	if saved_inventory is Array:
		for raw_entry in saved_inventory:
			if raw_entry is Dictionary:
				var raw_colors: Variant = raw_entry.get("colors", [])
				if raw_colors is Array and not raw_colors.is_empty():
					saved_inventory_total += raw_colors.size()
				else:
					saved_inventory_total += maxi(0, int(raw_entry.get("count", 0)))
	while saved_inventory_total > _get_inventory_capacity() and inventory_upgrade_level < MAX_INVENTORY_UPGRADE_LEVEL:
		inventory_upgrade_level += 1
	if saved_inventory is Array:
		for raw_entry in saved_inventory:
			if raw_entry is Dictionary:
				var restored_colors: Array[String] = []
				var saved_colors: Variant = raw_entry.get("colors", [])
				if saved_colors is Array and not saved_colors.is_empty():
					for raw_color in saved_colors:
						restored_colors.append(str(raw_color).trim_prefix("#"))
				else:
					var legacy_color := str(raw_entry.get("color", "ffffff")).trim_prefix("#")
					for _color_index in range(maxi(0, int(raw_entry.get("count", 0)))):
						restored_colors.append(legacy_color)
				for restored_color in restored_colors:
					_store_yarn_color(restored_color, 1)
	yarn_total = _get_inventory_total()
	NetworkManager.register_local_yarn_inventory(_get_flat_yarn_inventory())
	# If an older save has more stacks than its old backpack level allows, unlock enough cells.
	while (yarn_inventory.size() > _get_inventory_slot_capacity() or yarn_total > _get_inventory_capacity()) and inventory_upgrade_level < MAX_INVENTORY_UPGRADE_LEVEL:
		inventory_upgrade_level += 1
	_update_inventory_ui()
	_update_shop_upgrades_ui()
	held_toy_visual_id = str(data.get("held_toy_visual_id", ""))
	crafted_toys.clear()
	var saved_toys: Variant = data.get("crafted_toys", [])
	if saved_toys is Array:
		for raw_toy in saved_toys:
			if raw_toy is Dictionary:
				crafted_toys.append(raw_toy.duplicate(true))
	_restore_crafted_toys()
	if story_step < 0:
		if customers_served > 0:
			story_step = 3
		else:
			story_step = 1 if _get_inventory_total() >= 2 else 0
			for saved_toy in crafted_toys:
				if str(saved_toy.get("recipe_id", "")) == "plush_cat":
					story_step = maxi(story_step, 2)
			if story_notes_found.size() >= STORY_NOTE_DATA.size() and story_rumors_heard.size() >= 2:
				story_step = 4
	_update_story_tracker()

	var saved_yarn: Variant = data.get("remaining_yarn", [])
	if saved_yarn is Array:
		_restore_yarn_pile(saved_yarn)
	var saved_dropped_yarn: Variant = data.get("dropped_yarn", [])
	if saved_dropped_yarn is Array:
		_restore_dropped_yarn(saved_dropped_yarn)
	_refresh_golden_hideout()
	_restore_held_golden_yarn()

	player.global_position = _array_to_vector3(data.get("player_position", []), Vector3(0.0, 0.04, 4.7))
	player.rotation.y = float(data.get("player_yaw", 0.0))
	var head := player.get_node("Head") as Node3D
	head.rotation.x = clampf(float(data.get("camera_pitch", 0.0)), deg_to_rad(-86.0), deg_to_rad(86.0))
	player.velocity = Vector3.ZERO

	var warehouse_door := get_node_or_null("WarehouseDoor")
	if warehouse_door != null:
		if bool(data.get("warehouse_door_open", false)):
			warehouse_door.call("restore_open")
		else:
			warehouse_door.call("restore_closed")
	var street_door := get_node_or_null("StreetDoor")
	if street_door != null:
		if bool(data.get("street_door_open", false)):
			street_door.call("restore_open")
		else:
			street_door.call("restore_closed")
	_spawn_customer(true)
	_update_customer_timer_display()
	return true


func _clear_yarn_pile() -> void:
	for node in get_tree().get_nodes_in_group("yarn_physics_balls"):
		node.remove_from_group("yarn_physics_balls")
		node.queue_free()
	for node in get_tree().get_nodes_in_group("yarn_pile"):
		node.remove_from_group("yarn_pile")
		node.remove_from_group("yarn_pile_surface")
		node.queue_free()
	for collision_name in ["YarnMountainBaseCollision", "YarnMountainPhysicsHull"]:
		var collision_node := get_node_or_null(collision_name)
		if collision_node != null:
			collision_node.get_parent().remove_child(collision_node)
			collision_node.queue_free()


func _restore_yarn_pile(saved_records: Array) -> void:
	var collected_indices: Array[int] = []
	var restore_slot_occupants: Array = []
	if saved_records.size() == 1 and saved_records[0] is Dictionary:
		var saved_record: Dictionary = saved_records[0]
		var saved_format := str(saved_record.get("format", ""))
		if saved_format == "multimesh_yarn_v1" or saved_format == "multimesh_yarn_v2" or saved_format == "multimesh_yarn_v3" or saved_format == "pile_yarn_v4":
			var saved_indices: Variant = saved_record.get("collected_indices", [])
			if saved_indices is Array:
				for raw_index in saved_indices:
					var old_index := int(raw_index)
					var mapped_index := old_index
					if saved_format == "multimesh_yarn_v1":
						mapped_index = _map_legacy_yarn_index(old_index)
					elif saved_format == "multimesh_yarn_v2":
						mapped_index = _map_previous_dense_yarn_index(old_index)
					elif saved_format == "multimesh_yarn_v3":
						mapped_index = _map_previous_compact_yarn_index(old_index)
					if mapped_index >= 0 and mapped_index < YARN_PILE_VISIBLE_COUNT:
						collected_indices.append(mapped_index)
			if saved_format == "pile_yarn_v4":
				var saved_slots: Variant = saved_record.get("slot_occupants", [])
				if saved_slots is Array:
					restore_slot_occupants = saved_slots.duplicate()
			var existing_piles := get_tree().get_nodes_in_group("yarn_pile")
			if existing_piles.size() == 1:
				var existing_pile := existing_piles[0] as Area3D
				if existing_pile != null and int(existing_pile.get("ball_positions").size()) == YARN_PILE_VISIBLE_COUNT and existing_pile.has_method("restore_state"):
					existing_pile.call("restore_state", collected_indices, [], restore_slot_occupants)
					return
			_clear_yarn_pile()
			_spawn_yarn_mountain(collected_indices, [], restore_slot_occupants)
			return
	_clear_yarn_pile()
	var remaining_ids: Dictionary = {}
	for raw_record in saved_records:
		if raw_record is Dictionary:
			remaining_ids[str(raw_record.get("id", ""))] = true
	var base_index := 0
	for layer in range(YARN_LAYER_WIDTHS.size()):
		for row in range(YARN_LAYER_DEPTHS[layer]):
			for column in range(YARN_LAYER_WIDTHS[layer]):
				var old_id := "yarn_%02d_%02d_%02d" % [layer, row, column]
				if not remaining_ids.has(old_id):
					for sub_index in range(YARN_PILE_MULTIPLIER):
						var old_dense_index := base_index * YARN_PILE_MULTIPLIER + sub_index
						var compact_index := _map_previous_dense_yarn_index(old_dense_index)
						if compact_index >= 0:
							collected_indices.append(compact_index)
				base_index += 1
	if saved_records.is_empty():
		for index in range(YARN_PILE_VISIBLE_COUNT):
			collected_indices.append(index)
	_spawn_yarn_mountain(collected_indices)

func _create_saved_yarn(ball_id: String, ball_position: Vector3, ball_rotation: Vector3, color: Color, linear: Vector3, angular: Vector3) -> void:
	var ball := RigidBody3D.new()
	ball.process_mode = Node.PROCESS_MODE_PAUSABLE
	ball.name = ball_id
	ball.set_script(YARN_BALL_SCRIPT)
	ball.set_meta("save_id", ball_id)
	ball.add_to_group("yarn_pile")
	ball.mass = 0.42
	ball.linear_damp = 1.4
	ball.angular_damp = 1.8
	var physics_material := PhysicsMaterial.new()
	physics_material.friction = 0.92
	physics_material.bounce = 0.02
	ball.physics_material_override = physics_material
	ball.set("yarn_color", color)

	var collision := CollisionShape3D.new()
	var shape_seed := absi(hash(ball_id))
	var shape_scale: Vector3 = YARN_APPEARANCE_SCRIPT.get_shape_scale(shape_seed)
	var sphere_shape := SphereShape3D.new()
	sphere_shape.radius = 0.37 * maxf(shape_scale.x, maxf(shape_scale.y, shape_scale.z))
	collision.shape = sphere_shape
	ball.add_child(collision)

	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = 0.37
	sphere_mesh.height = 0.74
	sphere_mesh.radial_segments = 16
	sphere_mesh.rings = 10
	var ball_mesh := MeshInstance3D.new()
	ball_mesh.name = "YarnSurface"
	ball_mesh.mesh = sphere_mesh
	ball_mesh.scale = shape_scale
	ball_mesh.material_override = YARN_APPEARANCE_SCRIPT.create_material(color)
	ball.add_child(ball_mesh)

	ball.connect("collected", _on_yarn_collected)
	ball.position = ball_position
	ball.rotation = ball_rotation
	add_child(ball)
	ball.linear_velocity = linear
	ball.angular_velocity = angular


func _process(delta: float) -> void:
	if not in_main_menu and not ending_in_progress and not game_completed and (not get_tree().paused or crafting_open):
		game_elapsed_seconds += delta
	if Input.is_action_just_pressed("story_journal"):
		if story_journal_open:
			_toggle_story_journal()
		elif not in_main_menu and not get_tree().paused:
			_toggle_story_journal()
	_network_motion_send_accumulator += delta
	if _network_motion_send_accumulator >= 0.05:
		_network_motion_send_accumulator = fmod(_network_motion_send_accumulator, 0.05)
		_sync_local_network_avatar()
	for cloud in sky_clouds:
		if cloud != null and is_instance_valid(cloud):
			cloud.position.x += float(cloud.get_meta("drift_speed", 0.12)) * delta
			if cloud.position.x > 18.0:
				cloud.position.x = -18.0
	_update_collection_board()
	_update_wall_clock(delta)
	if not in_main_menu:
		audio_zone_refresh_timer -= delta
		if audio_zone_refresh_timer <= 0.0:
			audio_zone_refresh_timer = 0.85
			AudioManager.set_location(_get_audio_location())

	if message_time_left > 0.0:
		message_time_left -= delta
		if message_time_left <= 0.0:
			message_label.visible = false

	if crafting_open and craft_meter != null:
		craft_meter_phase += delta * 2.1
		craft_meter.value = (sin(craft_meter_phase) + 1.0) * 0.5
		_update_craft_meter_feedback()

	if not in_main_menu and not get_tree().paused:
		_advance_day_cycle(delta)
		var can_manage_customer_orders := not NetworkManager.is_session_active() or NetworkManager.is_host()
		if can_manage_customer_orders and daytime_active:
			if active_customer == null:
				customer_spawn_cooldown = maxf(0.0, customer_spawn_cooldown - delta)
				if customer_spawn_cooldown <= 0.0:
					_spawn_customer()
					if active_customer != null:
						_show_message("В сад пришёл новый котик-покупатель!")
			else:
				customer_time_left = maxf(0.0, customer_time_left - delta)
				_update_customer_timer_display()
				if customer_time_left <= 0.0:
					_expire_active_customer()
		if NetworkManager.is_host() and NetworkManager.is_session_active():
			network_customer_sync_accumulator += delta
			if network_customer_sync_accumulator >= 0.75:
				network_customer_sync_accumulator = 0.0
				_publish_network_customer_order_state()
		autosave_time += delta
		if autosave_time >= 45.0:
			autosave_time = 0.0
			_save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_game()
		get_tree().quit()
