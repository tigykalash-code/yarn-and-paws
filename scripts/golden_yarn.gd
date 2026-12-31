extends StaticBody3D

var story_owner: Node
var yarn_index: int = 0


func configure(owner: Node, item_index: int = 0) -> void:
	story_owner = owner
	yarn_index = clampi(item_index, 0, 4)
	collision_layer = 2
	collision_mask = 0
	add_to_group("interactable")
	add_to_group("golden_story_item")
	var collider := CollisionShape3D.new()
	collider.name = "GoldenYarnCollider"
	var shape := SphereShape3D.new()
	shape.radius = 0.34
	collider.shape = shape
	collider.position.y = 0.30
	add_child(collider)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.68, 0.13)
	gold.metallic = 0.3
	gold.roughness = 0.34
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.44, 0.035)
	gold.emission_energy_multiplier = 1.4
	var bright := StandardMaterial3D.new()
	bright.albedo_color = Color(1.0, 0.89, 0.43)
	bright.emission_enabled = true
	bright.emission = Color(1.0, 0.72, 0.18)
	bright.emission_energy_multiplier = 1.9
	var core := MeshInstance3D.new()
	core.name = "GoldenYarnCore"
	var sphere := SphereMesh.new()
	sphere.radius = 0.25
	sphere.height = 0.50
	core.mesh = sphere
	core.position.y = 0.30
	core.scale = Vector3(1.0, 0.88, 0.94)
	core.material_override = gold
	add_child(core)
	for index in range(5):
		var strand := MeshInstance3D.new()
		strand.name = "GoldenYarnStrand_%d" % index
		var torus := TorusMesh.new()
		torus.inner_radius = 0.195
		torus.outer_radius = 0.226
		strand.mesh = torus
		strand.position.y = 0.30
		strand.rotation = Vector3(deg_to_rad(float(index) * 31.0 + 22.0), deg_to_rad(float(index) * 67.0), deg_to_rad(float(index) * 39.0))
		strand.scale = Vector3(1.0, 0.88, 0.94)
		strand.material_override = bright if index % 2 == 0 else gold
		add_child(strand)
	var loose := MeshInstance3D.new()
	loose.name = "GoldenYarnLooseEnd"
	var loose_mesh := CapsuleMesh.new()
	loose_mesh.radius = 0.018
	loose_mesh.height = 0.28
	loose.mesh = loose_mesh
	loose.position = Vector3(0.22, 0.18, 0.02)
	loose.rotation.z = deg_to_rad(-48.0)
	loose.material_override = bright
	add_child(loose)
	var glow := OmniLight3D.new()
	glow.name = "GoldenYarnGlow"
	glow.position = Vector3(0.0, 0.46, 0.0)
	glow.light_color = Color(1.0, 0.67, 0.16)
	glow.light_energy = 1.6
	glow.omni_range = 3.2
	glow.light_cull_mask = 7
	add_child(glow)


func get_interaction_text() -> String:
	return "ПКМ — взять золотой моток"


func interact() -> String:
	if story_owner == null or not is_instance_valid(story_owner):
		return "Золотой моток тихо мерцает."
	return str(story_owner.call("collect_golden_yarn", yarn_index))
