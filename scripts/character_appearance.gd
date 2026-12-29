extends RefCounted

const AVATAR_ANIMATION_SCRIPT: Script = preload("res://scripts/avatar_idle.gd")

const FUR_COLORS: Array[Color] = [
	Color(0.87, 0.48, 0.25),
	Color(0.91, 0.83, 0.68),
	Color(0.43, 0.29, 0.22),
	Color(0.56, 0.60, 0.65),
	Color(0.25, 0.24, 0.28),
	Color(0.82, 0.55, 0.65),
	Color(0.94, 0.92, 0.86),
	Color(0.12, 0.12, 0.15),
	Color(0.72, 0.57, 0.39),
	Color(0.62, 0.54, 0.76),
	Color(0.45, 0.72, 0.66),
	Color(0.48, 0.69, 0.86)
]
const FUR_NAMES: Array[String] = ["Рыжий", "Кремовый", "Шоколадный", "Серый", "Графитовый", "Розовый", "Белый", "Чёрный", "Песочный", "Лавандовый", "Мятный", "Голубой"]
const HAIR_IDS: Array[String] = ["none", "tuft", "swept", "bun", "curls"]
const HAIR_NAMES: Array[String] = ["Без причёски", "Пушистая чёлка", "Чёлка набок", "Пучок", "Кудряшки"]
const ACCESSORY_IDS: Array[String] = ["none", "bow", "glasses", "scarf", "flower"]
const ACCESSORY_NAMES: Array[String] = ["Без аксессуара", "Бантик", "Очки", "Шарфик", "Цветок"]
const OUTFIT_IDS: Array[String] = ["none", "sweater", "apron", "overalls"]
const OUTFIT_NAMES: Array[String] = ["Без одежды", "Свитер", "Фартук", "Комбинезон"]
const FUR_PATTERN_IDS: Array[String] = ["none", "tabby", "spots", "tuxedo", "mask"]
const FUR_PATTERN_NAMES: Array[String] = ["Однотонный", "Полосатый", "Пятнистый", "С белой грудкой", "Тёмная маска"]
const EYE_COLORS: Array[Color] = [Color(0.78, 0.47, 0.18), Color(0.25, 0.62, 0.88), Color(0.30, 0.68, 0.43), Color(0.58, 0.40, 0.83), Color(0.88, 0.45, 0.64), Color(0.64, 0.78, 0.86)]
const EYE_COLOR_NAMES: Array[String] = ["Янтарные", "Голубые", "Зелёные", "Фиолетовые", "Розовые", "Разные глаза"]
const EYE_SHAPE_IDS: Array[String] = ["round", "almond", "sleepy"]
const EYE_SHAPE_NAMES: Array[String] = ["Круглые", "Миндалевидные", "Прищуренные"]
const PUPIL_SHAPE_IDS: Array[String] = ["round", "vertical", "star"]
const PUPIL_SHAPE_NAMES: Array[String] = ["Круглые", "Вертикальные", "Звёздочки"]
const TAIL_STYLE_IDS: Array[String] = ["curved", "fluffy", "short"]
const TAIL_STYLE_NAMES: Array[String] = ["Изогнутый", "Пушистый", "Короткий"]


static func get_fur_names() -> Array[String]:
	return FUR_NAMES.duplicate()


static func get_hair_names() -> Array[String]:
	return HAIR_NAMES.duplicate()


static func get_accessory_names() -> Array[String]:
	return ACCESSORY_NAMES.duplicate()


static func get_outfit_ids() -> Array[String]:
	return OUTFIT_IDS.duplicate()


static func get_outfit_names() -> Array[String]:
	return OUTFIT_NAMES.duplicate()


static func get_fur_pattern_ids() -> Array[String]:
	return FUR_PATTERN_IDS.duplicate()


static func get_fur_pattern_names() -> Array[String]:
	return FUR_PATTERN_NAMES.duplicate()


static func get_eye_color_names() -> Array[String]:
	return EYE_COLOR_NAMES.duplicate()


static func get_eye_shape_ids() -> Array[String]:
	return EYE_SHAPE_IDS.duplicate()


static func get_eye_shape_names() -> Array[String]:
	return EYE_SHAPE_NAMES.duplicate()


static func get_pupil_shape_ids() -> Array[String]:
	return PUPIL_SHAPE_IDS.duplicate()


static func get_pupil_shape_names() -> Array[String]:
	return PUPIL_SHAPE_NAMES.duplicate()


static func get_tail_style_ids() -> Array[String]:
	return TAIL_STYLE_IDS.duplicate()


static func get_tail_style_names() -> Array[String]:
	return TAIL_STYLE_NAMES.duplicate()


static func get_default_appearance() -> Dictionary:
	return {
		"gender": "male",
		"fur_color": 0,
		"hairstyle": "tuft",
		"accessory": "none",
		"outfit": "none",
		"fur_pattern": "none",
		"eye_color": 0,
		"eye_shape": "round",
		"pupil_shape": "vertical",
		"tail_style": "curved"
	}


static func create_character(parent: Node3D, appearance: Dictionary, node_name: String = "CharacterAvatar") -> Node3D:
	var root := Node3D.new()
	root.name = node_name

	var color_index := clampi(int(appearance.get("fur_color", 0)), 0, FUR_COLORS.size() - 1)
	var fur: Color = FUR_COLORS[color_index]
	var fur_light := fur.lightened(0.30)
	var fur_dark := fur.darkened(0.28)
	var body_width := 1.055 if str(appearance.get("gender", "male")) == "male" else 0.965
	var eye_color_index := clampi(int(appearance.get("eye_color", 0)), 0, EYE_COLORS.size() - 1)
	var eye_shape := str(appearance.get("eye_shape", "round"))
	var pupil_shape := str(appearance.get("pupil_shape", "vertical"))

	var body_group := Node3D.new()
	body_group.name = "Body"
	root.add_child(body_group)
	_add_ellipsoid(body_group, "Torso", Vector3(0.0, 0.64, 0.06), Vector3(0.44 * body_width, 0.55, 0.47), fur)
	_add_ellipsoid(body_group, "NeckBlend", Vector3(0.0, 1.00, -0.09), Vector3(0.36, 0.32, 0.36), fur)
	_add_ellipsoid(body_group, "Head", Vector3(0.0, 1.31, -0.19), Vector3(0.525, 0.50, 0.47), fur)

	for side in [-1.0, 1.0]:
		var side_name := "Left" if side < 0.0 else "Right"
		_add_ellipsoid(body_group, "FrontLeg_%s" % side_name, Vector3(side * 0.225, 0.34, -0.27), Vector3(0.155, 0.28, 0.18), fur)
		_add_ellipsoid(body_group, "RearLeg_%s" % side_name, Vector3(side * 0.225, 0.32, 0.26), Vector3(0.17, 0.245, 0.19), fur)
		_add_ellipsoid(body_group, "FrontPaw_%s" % side_name, Vector3(side * 0.225, 0.13, -0.34), Vector3(0.135, 0.075, 0.13), fur_light)
		_add_ellipsoid(body_group, "RearPaw_%s" % side_name, Vector3(side * 0.225, 0.13, 0.20), Vector3(0.14, 0.075, 0.13), fur_light)

	var ears := Node3D.new()
	ears.name = "Ears"
	root.add_child(ears)
	for side in [-1.0, 1.0]:
		_add_ellipsoid(ears, "Ear_%s" % str(side), Vector3(side * 0.335, 1.69, -0.16), Vector3(0.16, 0.215, 0.105), fur)
		_add_ellipsoid(ears, "InnerEar_%s" % str(side), Vector3(side * 0.335, 1.685, -0.252), Vector3(0.083, 0.125, 0.025), Color(0.88, 0.48, 0.53))

	var face := Node3D.new()
	face.name = "Face"
	root.add_child(face)
	for side in [-1.0, 1.0]:
		var side_eye_color: Color = EYE_COLORS[eye_color_index]
		if eye_color_index == EYE_COLORS.size() - 1:
			side_eye_color = EYE_COLORS[1] if side < 0.0 else EYE_COLORS[0]
		var eye_scale := _get_eye_scale(eye_shape)
		_add_ellipsoid(face, "Eye_%s" % str(side), Vector3(side * 0.19, 1.325, -0.635), eye_scale, side_eye_color)
		_add_pupil(face, side, pupil_shape)
		_add_ellipsoid(face, "EyeHighlight_%s" % str(side), Vector3(side * 0.19 - 0.023, 1.37, -0.671), Vector3(0.025, 0.031, 0.014), Color(1.0, 0.97, 0.88))
		_add_ellipsoid(face, "Muzzle_%s" % str(side), Vector3(side * 0.083, 1.115, -0.645), Vector3(0.12, 0.078, 0.052), fur_light)
	_add_ellipsoid(face, "Nose", Vector3(0.0, 1.155, -0.704), Vector3(0.043, 0.031, 0.025), Color(0.88, 0.43, 0.53))
	_add_ellipsoid(face, "MouthDot", Vector3(0.0, 1.095, -0.698), Vector3(0.016, 0.018, 0.012), Color(0.35, 0.22, 0.20))
	_add_capsule(face, "MouthLeft", Vector3(-0.004, 1.085, -0.696), Vector3(-0.045, 1.055, -0.69), 0.009, Color(0.35, 0.22, 0.20))
	_add_capsule(face, "MouthRight", Vector3(0.004, 1.085, -0.696), Vector3(0.045, 1.055, -0.69), 0.009, Color(0.35, 0.22, 0.20))

	if str(appearance.get("gender", "male")) == "female":
		for side in [-1.0, 1.0]:
			for lash_index in range(2):
				_add_capsule(face, "Lash_%s_%d" % [str(side), lash_index],
					Vector3(side * (0.245 + float(lash_index) * 0.018), 1.405 + float(lash_index) * 0.018, -0.646),
					Vector3(side * (0.278 + float(lash_index) * 0.018), 1.445 + float(lash_index) * 0.018, -0.641),
					0.009, Color(0.20, 0.15, 0.15))

	_add_tail(root, fur, str(appearance.get("tail_style", "curved")))
	_add_hairstyle(root, str(appearance.get("hairstyle", "tuft")), fur_dark)
	_add_accessory(root, str(appearance.get("accessory", "none")))
	_add_outfit(root, str(appearance.get("outfit", "none")))
	_add_fur_pattern(root, str(appearance.get("fur_pattern", "none")), fur)
	root.set_script(AVATAR_ANIMATION_SCRIPT)
	parent.add_child(root)
	return root


static func _add_fur_pattern(parent: Node3D, pattern: String, base_fur: Color) -> void:
	if pattern == "none":
		return
	var group := Node3D.new()
	group.name = "FurPattern"
	parent.add_child(group)
	var dark_marking := base_fur.darkened(0.34)
	var light_marking := Color(0.96, 0.91, 0.82)
	match pattern:
		"tabby":
			for side in [-1.0, 1.0]:
				for stripe_index in range(3):
					var stripe_y := 0.58 + float(stripe_index) * 0.17
					_add_capsule(group, "TabbySide_%s_%d" % [str(side), stripe_index],
						Vector3(side * 0.365, stripe_y - 0.075, -0.06 + float(stripe_index) * 0.12),
						Vector3(side * 0.405, stripe_y + 0.055, 0.00 + float(stripe_index) * 0.12), 0.027, dark_marking)
			for stripe_index in range(3):
				_add_capsule(group, "TabbyForehead_%d" % stripe_index,
					Vector3(-0.12 + float(stripe_index) * 0.12, 1.57, -0.625),
					Vector3(-0.08 + float(stripe_index) * 0.12, 1.66, -0.60), 0.022, dark_marking)
		"spots":
			for side in [-1.0, 1.0]:
				for spot_index in range(3):
					var spot_y := 0.52 + float(spot_index % 2) * 0.23
					var spot_z := -0.12 + float(spot_index) * 0.17
					_add_ellipsoid(group, "CoatSpot_%s_%d" % [str(side), spot_index],
						Vector3(side * 0.37, spot_y, spot_z), Vector3(0.055, 0.085, 0.045), dark_marking)
			for side in [-1.0, 1.0]:
				_add_ellipsoid(group, "HeadSpot_%s" % str(side), Vector3(side * 0.39, 1.49, -0.49), Vector3(0.055, 0.065, 0.035), dark_marking)
		"tuxedo":
			_add_ellipsoid(group, "WhiteChest", Vector3(0.0, 0.83, -0.382), Vector3(0.225, 0.30, 0.075), light_marking)
			for side in [-1.0, 1.0]:
				_add_ellipsoid(group, "WhiteFrontPaw_%s" % str(side), Vector3(side * 0.225, 0.135, -0.435), Vector3(0.112, 0.060, 0.055), light_marking)
		"mask":
			_add_ellipsoid(group, "FaceMask", Vector3(0.0, 1.36, -0.632), Vector3(0.385, 0.19, 0.045), dark_marking)


static func _add_outfit(parent: Node3D, outfit: String) -> void:
	if outfit == "none":
		return
	var group := Node3D.new()
	group.name = "Outfit"
	parent.add_child(group)
	var fabric := Color(0.34, 0.55, 0.72)
	var trim := Color(0.92, 0.76, 0.49)
	match outfit:
		"sweater":
			fabric = Color(0.72, 0.36, 0.48)
			trim = Color(0.94, 0.72, 0.73)
			_add_ellipsoid(group, "SweaterBody", Vector3(0.0, 0.66, 0.045), Vector3(0.455, 0.405, 0.485), fabric)
			_add_ellipsoid(group, "SweaterCollar", Vector3(0.0, 1.005, -0.095), Vector3(0.285, 0.105, 0.285), trim)
			for side in [-1.0, 1.0]:
				_add_ellipsoid(group, "SweaterCuff_%s" % str(side), Vector3(side * 0.225, 0.31, -0.27), Vector3(0.16, 0.075, 0.18), trim)
		"apron":
			fabric = Color(0.36, 0.62, 0.53)
			trim = Color(0.95, 0.79, 0.53)
			_add_ellipsoid(group, "ApronBib", Vector3(0.0, 0.78, -0.405), Vector3(0.245, 0.30, 0.055), fabric)
			_add_ellipsoid(group, "ApronPocket", Vector3(0.0, 0.62, -0.466), Vector3(0.13, 0.09, 0.018), trim)
			_add_capsule(group, "ApronStrapLeft", Vector3(-0.20, 0.98, -0.31), Vector3(-0.15, 1.16, -0.40), 0.035, trim)
			_add_capsule(group, "ApronStrapRight", Vector3(0.20, 0.98, -0.31), Vector3(0.15, 1.16, -0.40), 0.035, trim)
		"overalls":
			fabric = Color(0.31, 0.48, 0.70)
			_add_ellipsoid(group, "OverallsBody", Vector3(0.0, 0.64, -0.015), Vector3(0.455, 0.39, 0.475), fabric)
			_add_ellipsoid(group, "OverallsBib", Vector3(0.0, 0.92, -0.395), Vector3(0.235, 0.20, 0.055), fabric.lightened(0.12))
			_add_ellipsoid(group, "OverallsButtonLeft", Vector3(-0.15, 1.08, -0.445), Vector3(0.035, 0.035, 0.02), trim)
			_add_ellipsoid(group, "OverallsButtonRight", Vector3(0.15, 1.08, -0.445), Vector3(0.035, 0.035, 0.02), trim)


static func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.86
	return material


static func _add_ellipsoid(parent: Node3D, object_name: String, position: Vector3, radii: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = object_name
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 32
	sphere.rings = 20
	instance.mesh = sphere
	instance.position = position
	instance.scale = radii
	instance.material_override = _make_material(color)
	parent.add_child(instance)
	return instance


static func _add_capsule(parent: Node3D, object_name: String, start: Vector3, finish: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var direction := finish - start
	var instance := MeshInstance3D.new()
	instance.name = object_name
	var capsule := CapsuleMesh.new()
	capsule.radius = radius
	capsule.height = maxf(direction.length() + radius * 2.0, radius * 3.0)
	capsule.radial_segments = 12
	capsule.rings = 6
	instance.mesh = capsule
	instance.position = (start + finish) * 0.5
	if direction.length_squared() > 0.0001:
		instance.rotation = Quaternion(Vector3.UP, direction.normalized()).get_euler()
	instance.material_override = _make_material(color)
	parent.add_child(instance)
	return instance


static func _get_eye_scale(shape: String) -> Vector3:
	match shape:
		"almond":
			return Vector3(0.095, 0.082, 0.038)
		"sleepy":
			return Vector3(0.096, 0.067, 0.038)
		_:
			return Vector3(0.086, 0.115, 0.038)


static func _add_pupil(parent: Node3D, side: float, shape: String) -> void:
	var center := Vector3(side * 0.19, 1.325, -0.674)
	var pupil_color := Color(0.12, 0.085, 0.10)
	match shape:
		"round":
			_add_ellipsoid(parent, "Pupil_%s" % str(side), center, Vector3(0.030, 0.034, 0.014), pupil_color)
		"star":
			_add_ellipsoid(parent, "Pupil_%s" % str(side), center, Vector3(0.022, 0.022, 0.014), pupil_color)
			for ray_index in range(4):
				var angle := float(ray_index) * PI * 0.5
				var ray := _add_ellipsoid(parent, "PupilRay_%s_%d" % [str(side), ray_index], center + Vector3(cos(angle) * 0.027, sin(angle) * 0.027, -0.001), Vector3(0.012, 0.025, 0.012), pupil_color)
				ray.rotation.z = angle
		_:
			_add_ellipsoid(parent, "Pupil_%s" % str(side), center, Vector3(0.016, 0.056, 0.014), pupil_color)


static func _add_tail(parent: Node3D, fur: Color, style: String = "curved") -> void:
	var tail := Node3D.new()
	tail.name = "Tail"
	parent.add_child(tail)
	var points: Array[Vector3] = [
		Vector3(0.30, 0.61, 0.20),
		Vector3(0.45, 0.72, 0.28),
		Vector3(0.58, 0.88, 0.19),
		Vector3(0.59, 1.02, 0.02),
		Vector3(0.51, 1.07, -0.10),
		Vector3(0.36, 1.00, -0.16),
		Vector3(0.22, 0.83, -0.10)
	]
	if style == "short":
		points = [Vector3(0.30, 0.61, 0.20), Vector3(0.43, 0.67, 0.26), Vector3(0.50, 0.74, 0.19), Vector3(0.43, 0.80, 0.12)]
	var radius := 0.072
	if style == "fluffy":
		radius = 0.092
	for index in range(points.size() - 1):
		_add_capsule(tail, "TailSegment_%d" % index, points[index], points[index + 1], radius, fur)
	if style == "fluffy":
		for index in range(1, points.size() - 1):
			_add_ellipsoid(tail, "TailFluff_%d" % index, points[index], Vector3(0.105, 0.105, 0.105), fur.lightened(0.035))

static func _add_hairstyle(parent: Node3D, style: String, hair_color: Color) -> void:
	if style == "none":
		return
	var hair := Node3D.new()
	hair.name = "Hair"
	parent.add_child(hair)
	_add_ellipsoid(hair, "HairCap", Vector3(0.0, 1.70, -0.17), Vector3(0.405, 0.155, 0.34), hair_color)
	match style:
		"tuft":
			_add_ellipsoid(hair, "FrontFringe", Vector3(0.0, 1.615, -0.535), Vector3(0.34, 0.12, 0.105), hair_color)
			_add_ellipsoid(hair, "TopCurl", Vector3(0.0, 1.835, -0.12), Vector3(0.17, 0.15, 0.17), hair_color)
		"swept":
			var swept := _add_ellipsoid(hair, "SideSweptFringe", Vector3(-0.105, 1.635, -0.55), Vector3(0.30, 0.105, 0.11), hair_color)
			swept.rotation.z = deg_to_rad(-18.0)
			_add_ellipsoid(hair, "SideLock", Vector3(-0.38, 1.46, -0.34), Vector3(0.105, 0.22, 0.13), hair_color)
		"bun":
			_add_ellipsoid(hair, "Bun", Vector3(0.0, 1.86, 0.03), Vector3(0.19, 0.17, 0.19), hair_color)
			_add_ellipsoid(hair, "FrontFringe", Vector3(0.0, 1.62, -0.54), Vector3(0.34, 0.11, 0.10), hair_color)
		"curls":
			for curl_index in range(4):
				var curl_angle := float(curl_index) * TAU / 4.0
				_add_ellipsoid(hair, "Curl_%d" % curl_index,
					Vector3(cos(curl_angle) * 0.25, 1.74 + sin(curl_angle) * 0.07, -0.20 + sin(curl_angle) * 0.10),
					Vector3(0.15, 0.14, 0.14), hair_color)


static func _add_accessory(parent: Node3D, accessory: String) -> void:
	if accessory == "none":
		return
	var group := Node3D.new()
	group.name = "Accessory"
	parent.add_child(group)
	var pink := Color(0.90, 0.43, 0.58)
	var gold := Color(0.92, 0.69, 0.34)
	match accessory:
		"bow":
			# A compact soft bow sits on the upper front of the left ear.
			var bow_left := _add_ellipsoid(group, "BowLeft", Vector3(-0.45, 1.88, -0.30), Vector3(0.115, 0.072, 0.040), pink)
			bow_left.rotation.z = deg_to_rad(24.0)
			var bow_right := _add_ellipsoid(group, "BowRight", Vector3(-0.22, 1.88, -0.30), Vector3(0.115, 0.072, 0.040), pink)
			bow_right.rotation.z = deg_to_rad(-24.0)
			_add_ellipsoid(group, "BowKnot", Vector3(-0.335, 1.88, -0.345), Vector3(0.052, 0.052, 0.038), gold)
		"glasses":
			for side in [-1.0, 1.0]:
				var lens := MeshInstance3D.new()
				lens.name = "GlassesLens_%s" % str(side)
				var torus := TorusMesh.new()
				torus.inner_radius = 0.095
				torus.outer_radius = 0.115
				torus.rings = 20
				torus.ring_segments = 8
				lens.mesh = torus
				lens.position = Vector3(side * 0.19, 1.325, -0.665)
				lens.rotation.x = PI * 0.5
				lens.material_override = _make_material(Color(0.20, 0.16, 0.19))
				group.add_child(lens)
			_add_capsule(group, "GlassesBridge", Vector3(-0.075, 1.325, -0.666), Vector3(0.075, 1.325, -0.666), 0.012, Color(0.20, 0.16, 0.19))
		"scarf":
			# The collar is horizontal around the neck; two short soft ends rest neatly on the chest.
			var collar := MeshInstance3D.new()
			collar.name = "ScarfCollar"
			var collar_mesh := TorusMesh.new()
			collar_mesh.inner_radius = 0.32
			collar_mesh.outer_radius = 0.39
			collar_mesh.rings = 36
			collar_mesh.ring_segments = 18
			collar.mesh = collar_mesh
			collar.position = Vector3(0.0, 1.015, -0.10)
			collar.rotation.x = PI * 0.5
			collar.material_override = _make_material(Color(0.78, 0.40, 0.53))
			group.add_child(collar)
			var scarf_color := Color(0.84, 0.48, 0.58)
			_add_capsule(group, "ScarfEndLeft", Vector3(-0.17, 0.88, -0.43), Vector3(-0.12, 0.57, -0.44), 0.062, scarf_color)
			_add_capsule(group, "ScarfEndRight", Vector3(0.02, 0.88, -0.43), Vector3(0.07, 0.57, -0.44), 0.062, scarf_color)
		"flower":
			for petal_index in range(5):
				var angle := float(petal_index) * TAU / 5.0
				_add_ellipsoid(group, "FlowerPetal_%d" % petal_index,
					Vector3(-0.34 + cos(angle) * 0.095, 1.70 + sin(angle) * 0.095, -0.35),
					Vector3(0.075, 0.075, 0.04), Color(0.95, 0.66, 0.74))
			_add_ellipsoid(group, "FlowerCenter", Vector3(-0.34, 1.70, -0.40), Vector3(0.05, 0.05, 0.035), gold)
