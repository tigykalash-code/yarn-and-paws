extends StaticBody3D

var shop_owner: Node
var mirror_viewport: SubViewport
var reflection_camera: Camera3D
var reflection_surface: MeshInstance3D
var _reflection_initialized: bool = false
var _last_source_camera_instance_id: int = 0
var _last_reflection_side: float = 0.0


func initialize_reflection() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _reflection_initialized:
		return
	if not is_inside_tree() or get_viewport() == null or get_viewport().world_3d == null:
		call_deferred("initialize_reflection")
		return
	_reflection_initialized = true

	mirror_viewport = SubViewport.new()
	mirror_viewport.name = "MirrorReflectionViewport"
	mirror_viewport.size = Vector2i(780, 1440)
	mirror_viewport.world_3d = get_viewport().world_3d
	mirror_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	mirror_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	mirror_viewport.gui_disable_input = true
	mirror_viewport.handle_input_locally = false
	add_child(mirror_viewport)

	reflection_camera = Camera3D.new()
	reflection_camera.name = "MirrorReflectionCamera"
	reflection_camera.cull_mask = 3 # Room geometry + the player's dedicated avatar layer.
	reflection_camera.near = 0.03
	reflection_camera.far = 180.0
	reflection_camera.current = true
	reflection_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	reflection_camera.process_priority = -100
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
	mirror_material.albedo_color = Color.WHITE
	mirror_material.metallic = 0.0
	mirror_material.roughness = 0.0
	reflection_surface.material_override = mirror_material
	reflection_surface.extra_cull_margin = 1.0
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

	# The plane is the visible glass quad. Its local +Z axis is the side facing into the room.
	var plane_normal := reflection_surface.global_transform.basis.z.normalized()
	var plane_point := reflection_surface.global_position
	var source_position := source_camera.global_position
	var signed_distance := (source_position - plane_point).dot(plane_normal)
	if absf(signed_distance) < 0.01:
		return

	# Reflect the camera's position and all three orientation axes around the glass plane.
	var reflected_position := source_position - 2.0 * signed_distance * plane_normal
	var source_basis := source_camera.global_transform.basis.orthonormalized()
	var reflected_forward := _reflect_direction(-source_basis.z, plane_normal).normalized()
	var reflected_up := _reflect_direction(source_basis.y, plane_normal).normalized()
	if reflected_forward.length_squared() < 0.0001 or reflected_up.length_squared() < 0.0001:
		return

	# A plane reflection reverses handedness. Rebuild the basis from forward and up,
	# explicitly reversing the horizontal axis like a real mirror while preserving roll.
	reflected_up = (reflected_up - reflected_forward * reflected_up.dot(reflected_forward)).normalized()
	var reflected_right := reflected_up.cross(reflected_forward).normalized()
	if reflected_right.length_squared() < 0.0001 or reflected_up.length_squared() < 0.0001:
		return
	var reflected_basis := Basis(
		reflected_right,
		reflected_up,
		-reflected_forward
	).orthonormalized()

	# Match the source camera's lens settings while letting the mirror's tall viewport
	# determine the narrower horizontal field of view of the actual glass.
	reflection_camera.projection = source_camera.projection
	reflection_camera.fov = source_camera.fov
	reflection_camera.size = source_camera.size
	reflection_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	reflection_camera.frustum_offset = source_camera.frustum_offset
	reflection_camera.h_offset = source_camera.h_offset
	reflection_camera.v_offset = source_camera.v_offset
	reflection_camera.near = maxf(0.03, source_camera.near)
	reflection_camera.far = source_camera.far
	reflection_camera.cull_mask = 3
	reflection_camera.global_transform = Transform3D(reflected_basis, reflected_position)
	reflection_camera.make_current()
	_last_source_camera_instance_id = source_camera.get_instance_id()
	_last_reflection_side = signf(signed_distance)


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
	var source_forward := -source.global_transform.basis.z.normalized()
	return _reflect_direction(source_forward, normal).normalized()


func get_reflected_camera_up(source_camera: Camera3D = null) -> Vector3:
	var source := source_camera
	if source == null and get_viewport() != null:
		source = get_viewport().get_camera_3d()
	if source == null or reflection_surface == null:
		return Vector3.ZERO
	var normal := reflection_surface.global_transform.basis.z.normalized()
	return _reflect_direction(source.global_transform.basis.y.normalized(), normal).normalized()


func get_mirror_plane_normal() -> Vector3:
	if reflection_surface == null:
		return Vector3.ZERO
	return reflection_surface.global_transform.basis.z.normalized()


func is_tracking_camera() -> bool:
	return reflection_camera != null and is_instance_valid(reflection_camera) and _last_source_camera_instance_id != 0 and reflection_camera.current


func get_tracked_camera_instance_id() -> int:
	return _last_source_camera_instance_id


func get_reflection_camera() -> Camera3D:
	return reflection_camera if reflection_camera != null and is_instance_valid(reflection_camera) else null

func is_reflection_active() -> bool:
	# The mirror is created before the player. Force a first sync when queried so the
	# first visible frame already uses the active player's camera instead of waiting
	# for the mirror's next _process tick.
	if _reflection_initialized:
		_sync_reflection_camera()
	return _reflection_initialized and mirror_viewport != null and reflection_camera != null and reflection_surface != null and reflection_camera.current and is_tracking_camera()


func get_interaction_text() -> String:
	return "ПКМ — изменить внешность"


func interact() -> String:
	AudioManager.play_sound("mirror_shimmer", "Effects", -6.0)
	if shop_owner != null and is_instance_valid(shop_owner) and shop_owner.has_method("open_character_editor_from_mirror"):
		shop_owner.call("open_character_editor_from_mirror")
		return "Открылся редактор персонажа."
	return "Зеркало мастерской пока не настроено."
