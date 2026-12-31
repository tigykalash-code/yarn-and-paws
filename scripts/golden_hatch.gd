extends StaticBody3D

var story_owner: Node
var is_open: bool = false
var story_unlocked: bool = false
var lid_pivot: Node3D
var lid_collider: CollisionShape3D
var exit_collider: CollisionShape3D


func configure(owner: Node) -> void:
	story_owner = owner
	collision_layer = 1
	collision_mask = 1
	add_to_group("interactable")
	add_to_group("golden_hatch")
	var dark_material := StandardMaterial3D.new()
	dark_material.albedo_color = Color(0.035, 0.025, 0.022)
	var opening := MeshInstance3D.new()
	opening.name = "HatchShaftDarkness"
	var opening_mesh := BoxMesh.new()
	opening_mesh.size = Vector3(1.78, 0.10, 1.48)
	opening.mesh = opening_mesh
	opening.position = Vector3(0.0, -0.38, 0.0)
	opening.material_override = dark_material
	add_child(opening)

	var rim_material := StandardMaterial3D.new()
	rim_material.albedo_color = Color(0.35, 0.23, 0.14)
	rim_material.metallic = 0.42
	rim_material.roughness = 0.48
	for edge in [-1.0, 1.0]:
		var rim := MeshInstance3D.new()
		rim.name = "HatchRim"
		var mesh := BoxMesh.new()
		mesh.size = Vector3(2.12, 0.16, 0.15)
		rim.mesh = mesh
		rim.position = Vector3(0.0, 0.075, edge * 0.80)
		rim.material_override = rim_material
		add_child(rim)
	for edge in [-1.0, 1.0]:
		var rim := MeshInstance3D.new()
		rim.name = "HatchSideRim"
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.15, 0.16, 1.48)
		rim.mesh = mesh
		rim.position = Vector3(edge * 0.985, 0.075, 0.0)
		rim.material_override = rim_material
		add_child(rim)

	lid_pivot = Node3D.new()
	lid_pivot.name = "HatchLidPivot"
	lid_pivot.position = Vector3(0.0, 0.12, -0.72)
	add_child(lid_pivot)
	var lid := MeshInstance3D.new()
	lid.name = "HatchLid"
	var lid_mesh := BoxMesh.new()
	lid_mesh.size = Vector3(1.88, 0.14, 1.48)
	lid.mesh = lid_mesh
	lid.position = Vector3(0.0, 0.0, 0.72)
	lid.material_override = rim_material
	lid_pivot.add_child(lid)

	var inlay := MeshInstance3D.new()
	inlay.name = "HatchLidWoodInlay"
	var inlay_mesh := BoxMesh.new()
	inlay_mesh.size = Vector3(1.65, 0.025, 1.22)
	inlay.mesh = inlay_mesh
	inlay.position = Vector3(0.0, 0.083, 0.72)
	var wood_material := StandardMaterial3D.new()
	wood_material.albedo_color = Color(0.48, 0.31, 0.19)
	inlay.material_override = wood_material
	lid_pivot.add_child(inlay)

	var star := Label3D.new()
	star.name = "HatchStarMark"
	star.text = "✦"
	star.position = Vector3(0.0, 0.105, 0.72)
	star.font_size = 64
	star.outline_size = 9
	star.modulate = Color(1.0, 0.83, 0.39)
	star.outline_modulate = Color(0.23, 0.14, 0.08)
	lid_pivot.add_child(star)

	lid_collider = CollisionShape3D.new()
	lid_collider.name = "HatchLidCollision"
	var lid_shape := BoxShape3D.new()
	lid_shape.size = Vector3(1.9, 0.17, 1.5)
	lid_collider.shape = lid_shape
	lid_collider.position = Vector3(0.0, 0.11, 0.0)
	add_child(lid_collider)

	exit_collider = CollisionShape3D.new()
	exit_collider.name = "HatchCellarExitCollider"
	var exit_shape := BoxShape3D.new()
	exit_shape.size = Vector3(1.55, 1.35, 0.20)
	exit_collider.shape = exit_shape
	exit_collider.position = Vector3(0.0, -2.55, 2.8)
	exit_collider.disabled = true
	add_child(exit_collider)
	var exit_label := Label3D.new()
	exit_label.name = "HatchCellarExitLabel"
	exit_label.text = "ЛЮК НАВЕРХ  •  ПКМ"
	exit_label.position = Vector3(0.0, -2.05, 2.78)
	exit_label.font_size = 22
	exit_label.outline_size = 5
	exit_label.modulate = Color(1.0, 0.86, 0.61)
	exit_label.outline_modulate = Color(0.20, 0.13, 0.10)
	add_child(exit_label)


func set_story_unlocked(unlocked: bool) -> void:
	story_unlocked = unlocked
	visible = unlocked
	collision_layer = 3 if unlocked else 0
	if not unlocked:
		set_open(false, false)


func get_interaction_text() -> String:
	if story_owner == null or not is_instance_valid(story_owner):
		return "Старый люк"
	var actor := story_owner.get("player") as Node3D
	if is_open and actor != null and actor.global_position.y < -1.0:
		return "ПКМ — подняться обратно в ангар"
	if not story_unlocked:
		var note_ids: Variant = story_owner.get("story_notes_found")
		var rumor_records: Variant = story_owner.get("story_rumors_heard")
		var note_count: int = note_ids.size() if note_ids is Array else 0
		var rumor_count: int = rumor_records.size() if rumor_records is Array else 0
		return "Люк заперт • Записки %d/2 • Слухи %d/2" % [mini(note_count, 2), mini(rumor_count, 2)]
	if is_open:
		return "Люк открыт — спускайся за золотыми мотками"
	return "ПКМ — открыть тайный люк"


func interact_by(reader: Node) -> String:
	if story_owner == null or not is_instance_valid(story_owner):
		return "Люк не поддаётся."
	var actor := reader as Node3D
	if is_open and actor != null and actor.global_position.y < -1.0:
		return str(story_owner.call("exit_golden_hideout"))
	if not story_unlocked:
		return "Сначала поговори с двумя разными котиками и прочитай обе записки."
	return str(story_owner.call("open_golden_hatch"))


func interact() -> String:
	if story_owner == null or not is_instance_valid(story_owner):
		return "Люк не поддаётся."
	var actor := story_owner.get("player") as Node
	return interact_by(actor)


func set_open(opened: bool, animate: bool = false) -> void:
	is_open = opened
	if lid_collider != null:
		lid_collider.set_deferred("disabled", opened)
	if exit_collider != null:
		exit_collider.set_deferred("disabled", not opened)
	if lid_pivot == null:
		return
	var target := -deg_to_rad(104.0) if opened else 0.0
	if animate:
		var tween := create_tween()
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_property(lid_pivot, "rotation:x", target, 0.62).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		lid_pivot.rotation.x = target
