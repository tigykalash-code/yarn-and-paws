extends StaticBody3D

var shop_owner: Node
var mirror_viewport: SubViewport
var reflection_camera: Camera3D
var reflection_surface: MeshInstance3D
var _reflection_initialized: bool = false


func initialize_reflection() -> void:
	if _reflection_initialized:
		return
	if not is_inside_tree() or get_viewport() == null or get_viewport().world_3d == null:
		call_deferred("initialize_reflection")
		return
	_reflection_initialized = true

	mirror_viewport = SubViewport.new()
	mirror_viewport.name = "MirrorReflectionViewport"
	mirror_viewport.size = Vector2i(768, 1280)
	mirror_viewport.world_3d = get_viewport().world_3d
	mirror_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	mirror_viewport.gui_disable_input = true
	add_child(mirror_viewport)

	reflection_camera = Camera3D.new()
	reflection_camera.name = "MirrorReflectionCamera"
	reflection_camera.cull_mask = 3
	reflection_camera.near = 0.05
	reflection_camera.far = 180.0
	mirror_viewport.add_child(reflection_camera)
	reflection_camera.make_current()

	for child in get_children():
		if child is MeshInstance3D:
			reflection_surface = child as MeshInstance3D
			break
	if reflection_surface == null:
		reflection_surface = MeshInstance3D.new()
		reflection_surface.name = "MirrorReflectiveSurface"
		add_child(reflection_surface)
	else:
		reflection_surface.name = "MirrorReflectiveSurface"

	var mirror_quad := QuadMesh.new()
	mirror_quad.size = Vector2(1.30, 2.40)
	reflection_surface.mesh = mirror_quad
	reflection_surface.position = Vector3(0.065, 0.0, 0.0)
	reflection_surface.rotation = Vector3(0.0, PI * 0.5, 0.0)
	# Keep the mirror panel out of both the player's view and its own reflection render.
	reflection_surface.layers = 4
	reflection_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mirror_material := StandardMaterial3D.new()
	mirror_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mirror_material.albedo_texture = mirror_viewport.get_texture()
	mirror_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	mirror_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mirror_material.metallic = 0.18
	mirror_material.roughness = 0.12
	reflection_surface.material_override = mirror_material
	_sync_reflection_camera()


func _process(_delta: float) -> void:
	_sync_reflection_camera()


func _sync_reflection_camera() -> void:
	if not _reflection_initialized or reflection_camera == null or not is_instance_valid(reflection_camera):
		return
	var source_camera := get_viewport().get_camera_3d()
	if source_camera == null:
		return

	# Reflect from the exact plane of the visible quad, not the center of its collision box.
	var plane_normal := reflection_surface.global_transform.basis.z.normalized()
	var plane_point := reflection_surface.global_position
	var source_position := source_camera.global_position
	var reflected_position := source_position - 2.0 * plane_normal * (source_position - plane_point).dot(plane_normal)
	var source_forward := -source_camera.global_transform.basis.z.normalized()
	var source_up := source_camera.global_transform.basis.y.normalized()
	var reflected_forward := source_forward - 2.0 * plane_normal * source_forward.dot(plane_normal)
	var reflected_up := source_up - 2.0 * plane_normal * source_up.dot(plane_normal)
	if reflected_forward.length_squared() < 0.0001 or reflected_up.length_squared() < 0.0001:
		return

	reflection_camera.projection = source_camera.projection
	reflection_camera.fov = source_camera.fov
	reflection_camera.size = source_camera.size
	reflection_camera.keep_aspect = source_camera.keep_aspect
	reflection_camera.frustum_offset = source_camera.frustum_offset
	reflection_camera.near = source_camera.near
	reflection_camera.far = source_camera.far
	reflection_camera.look_at_from_position(
		reflected_position,
		reflected_position + reflected_forward.normalized(),
		reflected_up.normalized()
	)


func is_reflection_active() -> bool:
	return _reflection_initialized and mirror_viewport != null and reflection_camera != null and reflection_surface != null


func get_interaction_text() -> String:
	return "ПКМ — изменить внешность"


func interact() -> String:
	if shop_owner != null and is_instance_valid(shop_owner) and shop_owner.has_method("open_character_editor_from_mirror"):
		shop_owner.call("open_character_editor_from_mirror")
		return "Открылся редактор персонажа."
	return "Зеркало мастерской пока не настроено."
