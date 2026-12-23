extends Node3D

const PLAYER_SCENE: PackedScene = preload("res://scenes/player.tscn")
const LOCKED_DOOR_SCRIPT: Script = preload("res://scripts/locked_door.gd")
const MIRROR_SCRIPT: Script = preload("res://scripts/mirror.gd")

var player: CharacterBody3D
var prompt_label: Label
var message_label: Label
var inventory_panel: PanelContainer
var pause_panel: PanelContainer
var inventory_open: bool = false
var message_time_left: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input_map()
	_build_environment()
	_build_workshop()
	_spawn_player()
	_build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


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
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.73, 0.82, 0.88)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(1.0, 0.91, 0.79)
	environment.ambient_light_energy = 0.8
	world_environment.environment = environment
	add_child(world_environment)

	var sunlight := DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sunlight.light_energy = 0.72
	sunlight.shadow_enabled = true
	add_child(sunlight)

	var warm_light := OmniLight3D.new()
	warm_light.position = Vector3(0.0, 3.65, 0.0)
	warm_light.light_color = Color(1.0, 0.79, 0.58)
	warm_light.light_energy = 1.3
	warm_light.omni_range = 11.0
	add_child(warm_light)


func _build_workshop() -> void:
	# A simple, enclosed 18 x 14 m workshop blockout.
	_add_box(self, "Wooden floor", Vector3(0, -0.2, 0), Vector3(18, 0.4, 14), Color(0.66, 0.48, 0.34))
	_add_box(self, "Ceiling", Vector3(0, 4.65, 0), Vector3(18, 0.3, 14), Color(0.92, 0.85, 0.75))
	_add_box(self, "Left wall", Vector3(-9, 2.25, 0), Vector3(0.35, 4.5, 14), Color(0.91, 0.78, 0.72))
	_add_box(self, "Right wall", Vector3(9, 2.25, 0), Vector3(0.35, 4.5, 14), Color(0.91, 0.78, 0.72))
	_add_box(self, "Front wall", Vector3(0, 2.25, 7), Vector3(18, 4.5, 0.35), Color(0.94, 0.84, 0.75))

	# The central opening is reserved for the future yarn warehouse.
	_add_box(self, "Back wall left", Vector3(-5.35, 2.25, -7), Vector3(7.3, 4.5, 0.35), Color(0.94, 0.84, 0.75))
	_add_box(self, "Back wall right", Vector3(5.35, 2.25, -7), Vector3(7.3, 4.5, 0.35), Color(0.94, 0.84, 0.75))
	_add_box(self, "Back wall above door", Vector3(0, 4.1, -7), Vector3(3.4, 0.8, 0.35), Color(0.94, 0.84, 0.75))

	# Door is intentionally staged: the warehouse is added in milestone 2.
	var warehouse_door := _add_box(self, "Warehouse door", Vector3(0, 1.62, -6.78), Vector3(2.8, 3.2, 0.22), Color(0.43, 0.26, 0.22))
	warehouse_door.set_script(LOCKED_DOOR_SCRIPT)
	warehouse_door.add_to_group("interactable")
	_add_box(self, "Door frame left", Vector3(-1.58, 1.65, -6.76), Vector3(0.18, 3.35, 0.38), Color(0.36, 0.22, 0.18))
	_add_box(self, "Door frame right", Vector3(1.58, 1.65, -6.76), Vector3(0.18, 3.35, 0.38), Color(0.36, 0.22, 0.18))
	_add_box(self, "Door frame top", Vector3(0, 3.32, -6.76), Vector3(3.35, 0.18, 0.38), Color(0.36, 0.22, 0.18))

	var sign := Label3D.new()
	sign.text = "МУР-МОТОК"
	sign.position = Vector3(0, 3.65, -6.72)
	sign.font_size = 64
	sign.outline_size = 10
	sign.modulate = Color(1.0, 0.84, 0.54)
	sign.outline_modulate = Color(0.27, 0.16, 0.13)
	add_child(sign)

	# Workbench and its legs.
	_add_box(self, "Workbench top", Vector3(0.2, 1.0, -1.0), Vector3(3.8, 0.22, 1.35), Color(0.48, 0.29, 0.2))
	for x in [-1.45, 1.85]:
		for z in [-1.48, -0.52]:
			_add_box(self, "Workbench leg", Vector3(x, 0.48, z), Vector3(0.22, 1.0, 0.22), Color(0.34, 0.21, 0.16))
	_add_box(self, "Pastel work mat", Vector3(0.2, 1.125, -1.0), Vector3(2.0, 0.035, 0.82), Color(0.89, 0.67, 0.66))

	# Shelves on the right wall, with decorative yarn balls.
	_add_box(self, "Shelf support", Vector3(8.15, 1.85, -1.0), Vector3(0.45, 3.3, 3.8), Color(0.55, 0.35, 0.25))
	for shelf_y in [0.75, 1.85, 2.95]:
		_add_box(self, "Shelf board", Vector3(7.72, shelf_y, -1.0), Vector3(1.05, 0.13, 3.8), Color(0.69, 0.47, 0.32))
	_add_yarn_ball(Vector3(7.55, 1.2, -2.25), 0.34, Color(0.92, 0.44, 0.47))
	_add_yarn_ball(Vector3(7.55, 1.22, -1.35), 0.34, Color(0.95, 0.72, 0.38))
	_add_yarn_ball(Vector3(7.55, 1.2, -0.45), 0.34, Color(0.45, 0.68, 0.69))
	_add_yarn_ball(Vector3(7.55, 2.3, -1.95), 0.34, Color(0.68, 0.56, 0.77))
	_add_yarn_ball(Vector3(7.55, 2.3, -0.95), 0.34, Color(0.94, 0.83, 0.72))

	# A tall mirror prop on the left wall.
	var mirror := _add_box(self, "Workshop mirror", Vector3(-8.72, 1.72, -1.6), Vector3(0.13, 2.55, 1.45), Color(0.48, 0.68, 0.73))
	mirror.set_script(MIRROR_SCRIPT)
	mirror.add_to_group("interactable")
	_add_box(self, "Mirror frame top", Vector3(-8.62, 3.08, -1.6), Vector3(0.26, 0.14, 1.65), Color(0.57, 0.34, 0.23))
	_add_box(self, "Mirror frame bottom", Vector3(-8.62, 0.36, -1.6), Vector3(0.26, 0.14, 1.65), Color(0.57, 0.34, 0.23))
	_add_box(self, "Mirror frame side A", Vector3(-8.62, 1.72, -2.39), Vector3(0.26, 2.8, 0.14), Color(0.57, 0.34, 0.23))
	_add_box(self, "Mirror frame side B", Vector3(-8.62, 1.72, -0.81), Vector3(0.26, 2.8, 0.14), Color(0.57, 0.34, 0.23))

	# Small storage cabinet and a few soft decorative details.
	_add_box(self, "Storage cabinet", Vector3(-5.9, 0.72, 3.7), Vector3(2.1, 1.45, 0.8), Color(0.71, 0.52, 0.39))
	_add_box(self, "Cabinet top", Vector3(-5.9, 1.48, 3.7), Vector3(2.2, 0.12, 0.9), Color(0.83, 0.66, 0.49))
	_add_box(self, "Welcome rug", Vector3(0, 0.015, 4.6), Vector3(4.2, 0.04, 1.25), Color(0.78, 0.55, 0.58))
	_add_yarn_ball(Vector3(-0.8, 1.32, -1.0), 0.19, Color(0.95, 0.74, 0.39))
	_add_yarn_ball(Vector3(-0.35, 1.32, -1.0), 0.19, Color(0.47, 0.69, 0.68))
	_add_yarn_ball(Vector3(0.1, 1.32, -1.0), 0.19, Color(0.86, 0.55, 0.63))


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


func _add_yarn_ball(ball_position: Vector3, radius: float, color: Color) -> void:
	var ball := MeshInstance3D.new()
	ball.name = "Decorative yarn ball"
	ball.position = ball_position
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 24
	sphere.rings = 12
	ball.mesh = sphere
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	ball.material_override = material
	add_child(ball)

	# A few raised rings hint at wound yarn without expensive thread simulation.
	for index in range(3):
		var groove := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = radius * 0.87
		torus.outer_radius = radius * 0.96
		torus.ring_segments = 16
		torus.rings = 8
		groove.mesh = torus
		groove.position = ball_position
		groove.rotation_degrees = Vector3(42.0 + index * 42.0, 15.0 + index * 31.0, 18.0)
		var groove_material := StandardMaterial3D.new()
		groove_material.albedo_color = color.darkened(0.12)
		groove_material.roughness = 1.0
		groove.material_override = groove_material
		add_child(groove)


func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate() as CharacterBody3D
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.position = Vector3(0, 0.04, 4.7)
	add_child(player)
	player.connect("prompt_changed", _on_prompt_changed)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "HUD"
	add_child(canvas)

	var title := Label.new()
	title.text = "YARN & PAWS  •  ПРОТОТИП"
	title.position = Vector2(22, 18)
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color(1.0, 0.93, 0.82))
	title.add_theme_color_override("font_shadow_color", Color(0.15, 0.1, 0.1, 0.7))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 2)
	canvas.add_child(title)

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

	var controls := Label.new()
	controls.text = "WASD — ходьба   Shift — бег   Space — прыжок   Ctrl — присесть\nПКМ — взаимодействие   E — инвентарь   Esc — меню"
	controls.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	controls.position = Vector2(22, -78)
	controls.add_theme_font_size_override("font_size", 14)
	controls.add_theme_color_override("font_color", Color(1.0, 0.93, 0.84))
	canvas.add_child(controls)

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
		"Пока здесь пусто.\nНа следующем этапе добавим слоты, предметы и мотки пряжи.",
		Vector2(390, 230)
	)

	pause_panel = PanelContainer.new()
	pause_panel.name = "PausePanel"
	pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	pause_panel.position = Vector2(-170, -150)
	pause_panel.custom_minimum_size = Vector2(340, 300)
	pause_panel.visible = false
	pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.add_theme_stylebox_override("panel", _make_panel_style())
	canvas.add_child(pause_panel)

	var pause_box := VBoxContainer.new()
	pause_box.add_theme_constant_override("separation", 14)
	pause_panel.add_child(pause_box)

	var pause_title := Label.new()
	pause_title.text = "ПАУЗА"
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_title.add_theme_font_size_override("font_size", 28)
	pause_box.add_child(pause_title)

	var resume_button := Button.new()
	resume_button.text = "Продолжить"
	resume_button.pressed.connect(_toggle_pause)
	pause_box.add_child(resume_button)

	var quit_button := Button.new()
	quit_button.text = "Выйти из игры"
	quit_button.pressed.connect(func() -> void: get_tree().quit())
	pause_box.add_child(quit_button)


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
	box.add_theme_constant_override("separation", 18)
	panel.add_child(box)

	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 25)
	box.add_child(title)

	var body := Label.new()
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
			_show_message(str(player.call("try_interact")))
			get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not get_tree().paused and not inventory_open:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _toggle_inventory() -> void:
	inventory_open = not inventory_open
	inventory_panel.visible = inventory_open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if inventory_open else Input.MOUSE_MODE_CAPTURED


func _toggle_pause() -> void:
	var should_pause := not get_tree().paused
	get_tree().paused = should_pause
	pause_panel.visible = should_pause
	if should_pause:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_prompt_changed(text: String) -> void:
	prompt_label.text = text


func _show_message(text: String) -> void:
	message_label.text = text
	message_label.visible = true
	message_time_left = 3.2


func _process(delta: float) -> void:
	if message_time_left > 0.0:
		message_time_left -= delta
		if message_time_left <= 0.0:
			message_label.visible = false
