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
	mirror_viewport.size = Vector2i(650, 1200)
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
	if not _reflection_initialized or reflection_camera == null or not is_instance_valid(reflection_camera) or reflection_surface == null:
		return
	var main_viewport := get_viewport()
	if main_viewport == null:
		return
	var source_camera := main_viewport.get_camera_3d()
	if source_camera == null or source_camera == reflection_camera:
		return

	# The mirror's front points into the workshop. Keep the reflected view active only from that side.
	var plane_transform := reflection_surface.global_transform
	var plane_normal := plane_transform.basis.z.normalized()
	var plane_point := reflection_surface.global_position
	var source_position := source_camera.global_position
	var signed_distance := (source_position - plane_point).dot(plane_normal)
	if signed_distance <= 0.02:
		return

	# Reflect the camera position and its complete orientation across the glass plane.
	var reflected_position := source_position - 2.0 * signed_distance * plane_normal
	var source_basis := source_camera.global_transform.basis.orthonormalized()
	var reflected_right := _reflect_direction(source_basis.x, plane_normal)
	var reflected_up := _reflect_direction(source_basis.y, plane_normal)
	var reflected_back := _reflect_direction(source_basis.z, plane_normal)
	if reflected_right.length_squared() < 0.0001 or reflected_up.length_squared() < 0.0001 or reflected_back.length_squared() < 0.0001:
		return

	# A reflection reverses handedness. Flip the camera's right axis to build a valid camera basis,
	# while preserving the mirrored look direction (the image is naturally reversed like a mirror).
	var reflected_basis := Basis(-reflected_right.normalized(), reflected_up.normalized(), reflected_back.normalized()).orthonormalized()
	reflection_camera.projection = source_camera.projection
	reflection_camera.fov = source_camera.fov
	reflection_camera.size = source_camera.size
	reflection_camera.keep_aspect = source_camera.keep_aspect
	reflection_camera.frustum_offset = source_camera.frustum_offset
	reflection_camera.h_offset = source_camera.h_offset
	reflection_camera.v_offset = source_camera.v_offset
	reflection_camera.near = maxf(0.03, source_camera.near)
	reflection_camera.far = source_camera.far
	reflection_camera.global_transform = Transform3D(reflected_basis, reflected_position)


func _reflect_direction(direction: Vector3, normal: Vector3) -> Vector3:
	return direction - 2.0 * normal * direction.dot(normal)


func get_reflected_camera_position(source_camera: Camera3D = null) -> Vector3:
	var source := source_camera
	if source == null and get_viewport() != null:
		source = get_viewport().get_camera_3d()
	if source == null or reflection_surface == null:
		return Vector3.ZERO
	var normal := reflection_surface.global_transform.basis.z.normalized()
	var point := reflection_surface.global_position
	var distance := (source.global_position - point).dot(normal)
	return source.global_position - 2.0 * distance * normal


func get_reflected_camera_forward(source_camera: Camera3D = null) -> Vector3:
	var source := source_camera
	if source == null and get_viewport() != null:
		source = get_viewport().get_camera_3d()
	if source == null or reflection_surface == null:
		return Vector3.ZERO
	var normal := reflection_surface.global_transform.basis.z.normalized()
	return _reflect_direction(-source.global_transform.basis.z.normalized(), normal).normalized()


func is_reflection_active() -> bool:
	return _reflection_initialized and mirror_viewport != null and reflection_camera != null and reflection_surface != null and reflection_camera.current


func get_interaction_text() -> String:
	return "ПКМ — изменить внешность"


func interact() -> String:
	if shop_owner != null and is_instance_valid(shop_owner) and shop_owner.has_method("open_character_editor_from_mirror"):
		shop_owner.call("open_character_editor_from_mirror")
		return "Открылся редактор персонажа."
	return "Зеркало мастерской пока не настроено."
