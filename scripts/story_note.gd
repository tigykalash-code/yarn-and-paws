extends StaticBody3D

var story_owner: Node
var note_id: String = ""
var note_title: String = ""


func configure(owner: Node, id: String, title: String) -> void:
	story_owner = owner
	note_id = id
	note_title = title
	collision_layer = 2
	collision_mask = 0
	add_to_group("interactable")
	add_to_group("story_notes")

	var collision := CollisionShape3D.new()
	collision.name = "StoryNoteCollider"
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.66, 0.56, 0.12)
	collision.shape = shape
	add_child(collision)

	var board := MeshInstance3D.new()
	board.name = "StoryNoteBoard"
	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(0.68, 0.58, 0.08)
	board.mesh = board_mesh
	var board_material := StandardMaterial3D.new()
	board_material.albedo_color = Color(0.36, 0.23, 0.17)
	board_material.roughness = 0.95
	board.material_override = board_material
	add_child(board)

	var paper := MeshInstance3D.new()
	paper.name = "StoryNotePaper"
	var paper_mesh := BoxMesh.new()
	paper_mesh.size = Vector3(0.56, 0.46, 0.025)
	paper.mesh = paper_mesh
	paper.position.z = 0.052
	var paper_material := StandardMaterial3D.new()
	paper_material.albedo_color = Color(0.91, 0.83, 0.66)
	paper_material.roughness = 1.0
	paper.material_override = paper_material
	add_child(paper)

	var heading := Label3D.new()
	heading.name = "StoryNoteHeading"
	heading.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	heading.text = "✦\nЗАПИСКА"
	heading.position = Vector3(0.0, 0.015, 0.075)
	heading.font_size = 22
	heading.outline_size = 4
	heading.modulate = Color(0.28, 0.18, 0.14)
	heading.outline_modulate = Color(0.96, 0.88, 0.72)
	add_child(heading)


func get_interaction_text() -> String:
	if story_owner == null or not is_instance_valid(story_owner):
		return "Старая записка"
	if not story_owner.has_method("is_story_note_available"):
		return "Старая записка"
	if not bool(story_owner.call("is_story_note_available", note_id)):
		return "ПКМ — осмотреть старую записку"
	return "ПКМ — прочитать: %s" % note_title


func interact_by(reader: Node) -> String:
	if story_owner == null or not is_instance_valid(story_owner):
		return "Эта записка слишком старая, чтобы разобрать текст."
	if story_owner.has_method("read_story_note"):
		return str(story_owner.call("read_story_note", note_id, reader))
	return "Пока не получается прочитать записку."
