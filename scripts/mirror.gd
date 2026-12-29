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
	# The camera faces the character directly; flip the resulting image like a mirror.
	mirror_material.uv1_scale = Vector3(-1.0, 1.0, 1.0)
	mirror_material.uv1_offset = Vector3(1.0, 0.0, 0.0)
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
	# Keep the reflection camera directly inside the mirror, facing the room.
	# Reflecting it behind the wall made the wall occlude the character image.
	var plane_normal := reflection_surface.global_transform.basis.z.normalized()
	var plane_point := reflection_surface.global_position
	var signed_distance := (source_camera.global_position - plane_point).dot(plane_normal)
	if absf(signed_distance) < 0.01:
		return
	var viewer_normal := plane_normal if signed_distance > 0.0 else -plane_normal
	var camera_position := plane_point + viewer_normal * 0.075
	# Aim at the player's full 3D avatar rather than the first-person camera.
	var player_root := source_camera.get_parent().get_parent() as Node3D
	if player_root == null:
		return
	var avatar := player_root.get_node_or_null("CharacterAvatar") as Node3D
	var target_position := player_root.global_position + Vector3.UP * 1.0
	if avatar != null:
		target_position = avatar.global_position + Vector3.UP * 1.0
	var view_distance := camera_position.distance_to(target_position)
	if view_distance < 0.1:
		return
	reflection_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	reflection_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	reflection_camera.near = 0.03
	reflection_camera.far = maxf(80.0, source_camera.far)
	reflection_camera.cull_mask = 3
	# Fit the whole avatar vertically in the portrait-shaped mirror.
	var desired_view_height := 2.85
	reflection_camera.fov = clampf(rad_to_deg(2.0 * atan(desired_view_height / (2.0 * view_distance))), 20.0, 68.0)
	reflection_camera.global_position = camera_position
	reflection_camera.look_at(target_position, Vector3.UP)
	reflection_camera.make_current()
	_last_source_camera_instance_id = source_camera.get_instance_id()
	_last_reflection_side = signf(signed_distance)

func _reflect_direction(direction: Vector3, normal: Vector3) -> Vector3:
	return direction - 2.0 * normal * direction.dot(normal)


func get_reflected_camera_position(_source_camera: Camera3D = null) -> Vector3:
	if reflection_camera != null and is_instance_valid(reflection_camera):
		return reflection_camera.global_position
	return Vector3.ZERO

func get_reflected_camera_forward(_source_camera: Camera3D = null) -> Vector3:
	if reflection_camera != null and is_instance_valid(reflection_camera):
		return -reflection_camera.global_transform.basis.z.normalized()
	return Vector3.ZERO

func get_reflected_camera_up(_source_camera: Camera3D = null) -> Vector3:
	if reflection_camera != null and is_instance_valid(reflection_camera):
		return reflection_camera.global_transform.basis.y.normalized()
	return Vector3.ZERO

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
