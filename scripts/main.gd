extends Node
## Slice 1 foundation controller:
## - Wires the 320x180 SubViewport into the full-screen CanvasLayer TextureRect.
## - Rotates Camera3D at the origin using smooth yaw/pitch Euler angles (zero roll).
## - Exposes all camera and pixel-art shader tuning parameters as exported vars.

enum TransitionStyle { FLASH, CROSSFADE }
enum MotionCueMode { UNIFORM_SPHERE, DEPTH_LAYERED }

@export_group("Camera Look")
## Camera vertical field of view in degrees.
@export_range(40.0, 100.0, 0.5) var camera_fov: float = 75.0:
	set(value):
		camera_fov = value
		_sync_camera_fov()
## Radians of rotation per full viewport-height drag (DPI-independent).
@export_range(0.1, 10.0, 0.1) var drag_sensitivity: float = 2.2
## Maximum pitch angle above and below the horizon in degrees.
@export_range(1.0, 89.0, 0.5) var max_pitch_degrees: float = 60.0
## Exponential smoothing speed toward the target yaw/pitch (higher = snappier).
@export_range(1.0, 40.0, 0.5) var look_smoothing: float = 14.0
## Initial horizontal facing angle in degrees.
@export_range(-180.0, 180.0, 1.0) var initial_yaw_degrees: float = 0.0
## Initial vertical pitch angle in degrees.
@export_range(-60.0, 60.0, 1.0) var initial_pitch_degrees: float = 0.0
## Reverse horizontal drag direction (false = drag-the-world panning).
@export var invert_drag_x: bool = false
## Reverse vertical drag direction (false = drag-the-world panning).
@export var invert_drag_y: bool = false

@export_group("Pixel Art Shader")
## Number of discrete color levels per RGB channel in the post-SubViewport pass.
@export_range(2, 32, 1) var palette_levels: int = 5:
	set(value):
		palette_levels = value
		_sync_shader_params()
## Strength of the 4x4 Bayer ordered dither relative to one quantization step.
@export_range(0.0, 1.0, 0.01) var dither_strength: float = 0.45:
	set(value):
		dither_strength = value
		_sync_shader_params()

@export_group("Ground & Input")
## World Y coordinate of the logical walkable ground plane.
@export var ground_y: float = -1.2:
	set(value):
		ground_y = value
		_sync_ground_y()
## Maximum pointer travel in screen pixels for a gesture to qualify as a tap.
@export_range(1.0, 64.0, 0.5) var tap_max_distance_px: float = 10.0
## Maximum gesture duration in milliseconds for a touch/click to qualify as a tap.
@export_range(50, 1000, 10) var tap_max_duration_ms: int = 200

@export_group("Corridor & Transitions")
## Half-width of each node's walkable world-X corridor in meters.
@export_range(1.0, 30.0, 0.5) var walkable_half_width_m: float = 2.0:
	set(value):
		walkable_half_width_m = value
		_sync_node_half_widths()
## Distance inside ±walkable_half_width_m where edge transition triggers.
@export_range(0.1, 3.0, 0.05) var edge_trigger_margin_m: float = 0.5
## Total transition duration in milliseconds.
@export_range(50.0, 2000.0, 10.0) var transition_total_ms: float = 300.0
## Brief edge-hold pause before flash/blend begins so the player sees the character reach the edge.
@export_range(0.0, 500.0, 5.0) var pre_transition_hold_ms: float = 80.0
## Number of solid-black frames held at the peak of FLASH while swapping nodes.
@export_range(1, 30, 1) var flash_hold_frames: int = 3
## Transition style. Defaults to FLASH because CROSSFADE blends a snapshot containing
## the baked-in character sprite, which creates a double-character ghost across edges.
@export var transition_style: TransitionStyle = TransitionStyle.FLASH
## Ordered linear list of panorama nodes forming the walkable street corridor.
@export var corridor_nodes: Array[PanoramaNode] = []
## Index into corridor_nodes where the player spawns on scene start.
@export var starting_node_index: int = 0

@export_group("Depth-Layered Sphere & Follow Camera")
## UNIFORM_SPHERE renders a single 30m sphere (fallback for nodes with depth_map == null);
## DEPTH_LAYERED renders concentric Near (8m), Mid (20m), Far (40m) spheres using PanoramaNode.depth_map.
@export var motion_cue_mode: MotionCueMode = MotionCueMode.DEPTH_LAYERED:
	set(value):
		motion_cue_mode = value
		if is_node_ready():
			_apply_motion_cue_mode()
## Camera vertical offset above the character's ground Y.
@export_range(0.5, 5.0, 0.1) var camera_height_offset: float = 1.5:
	set(value):
		camera_height_offset = value
		if is_node_ready():
			_update_camera_follow()
## Camera distance behind the character along +Z.
@export_range(1.0, 12.0, 0.1) var camera_distance_behind: float = 4.0:
	set(value):
		camera_distance_behind = value
		if is_node_ready():
			_update_camera_follow()
## Radius of the fallback uniform sphere used when UNIFORM_SPHERE is active or depth_map == null.
@export_range(5.0, 200.0, 1.0) var panorama_sphere_radius: float = 30.0:
	set(value):
		panorama_sphere_radius = value
		if is_node_ready():
			_sync_layer_radii()
## Concentric sphere radii for DEPTH_LAYERED mode.
@export_range(2.0, 30.0, 0.5) var near_layer_radius: float = 8.0:
	set(value):
		near_layer_radius = value
		if is_node_ready():
			_sync_layer_radii()
@export_range(5.0, 60.0, 0.5) var mid_layer_radius: float = 20.0:
	set(value):
		mid_layer_radius = value
		if is_node_ready():
			_sync_layer_radii()
@export_range(10.0, 200.0, 1.0) var far_layer_radius: float = 40.0:
	set(value):
		far_layer_radius = value
		if is_node_ready():
			_sync_layer_radii()
## Radius of the unmasked BackstopLayer safety sphere rendered behind Near/Mid/Far layers.
@export_range(50.0, 500.0, 5.0) var backstop_layer_radius: float = 100.0:
	set(value):
		backstop_layer_radius = value
		if is_node_ready():
			_sync_layer_radii()
## Depth range overlap applied symmetrically around near_max_depth / mid_max_depth to prevent shell gaps.
@export_range(0.0, 0.2, 0.005) var depth_range_overlap: float = 0.03:
	set(value):
		depth_range_overlap = value
		if is_node_ready():
			_apply_node_visuals(_get_current_node())
## Toggle the BackstopLayer safety net (disable to test uncovered shell-gap control).
@export var enable_backstop: bool = true:
	set(value):
		enable_backstop = value
		if is_node_ready():
			_apply_node_visuals(_get_current_node())

@export_group("Photography")
## Photographable subject definitions rendered inside matching corridor nodes.
@export var photo_targets: Array[PhotoTarget] = []:
	set(value):
		photo_targets = value
		if is_node_ready():
			_rebuild_photo_target_sprites()
			_refresh_photo_targets_visibility()
			_update_photo_hud()
## Maximum angular offset (degrees) from camera forward vector required to capture a target.
@export_range(1.0, 45.0, 0.5) var photo_capture_angle_degrees: float = 15.0
## Total duration of the discrete 3-frame sparkle burst in milliseconds.
@export_range(100.0, 2000.0, 25.0) var sparkle_total_ms: float = 500.0
## Duration in milliseconds that "Complete!" displays when all node targets are captured.
@export_range(250.0, 5000.0, 100.0) var completion_display_ms: float = 2000.0
## Duration in milliseconds that the secondary "Node Y/4: Z/3" line displays on node entry.
@export_range(250.0, 5000.0, 100.0) var node_banner_display_ms: float = 1500.0
## Duration in milliseconds that "Node Complete!" displays upon finishing one node's 3 targets.
@export_range(250.0, 5000.0, 100.0) var node_complete_display_ms: float = 2000.0
## Duration in milliseconds that "Corridor Complete!" displays upon finishing all 12 targets.
@export_range(500.0, 5000.0, 100.0) var corridor_complete_display_ms: float = 3000.0
## Clears captured_target_ids on _ready() so each session begins uncaptured.
@export var reset_progress_on_start: bool = true

@export_group("Audio")
## Enables the procedural 8-bit chirp played once when a target enters the lock-on cone.
@export var lockon_chirp_enabled: bool = true
## Volume (dB) of the lock-on chirp sound effect.
@export_range(-40.0, 6.0, 0.5) var lockon_chirp_volume_db: float = -18.0:
	set(value):
		lockon_chirp_volume_db = value
		_sync_audio_volumes()
## Volume (dB) of the shutter click sound effect.
@export_range(-40.0, 6.0, 0.5) var shutter_click_volume_db: float = -6.0:
	set(value):
		shutter_click_volume_db = value
		_sync_audio_volumes()
## Volume (dB) of the two-note capture chime sound effect.
@export_range(-40.0, 6.0, 0.5) var capture_chime_volume_db: float = -3.0:
	set(value):
		capture_chime_volume_db = value
		_sync_audio_volumes()
## Volume (dB) of the 3-note completion jingle sound effect.
@export_range(-40.0, 6.0, 0.5) var completion_jingle_volume_db: float = -3.0:
	set(value):
		completion_jingle_volume_db = value
		_sync_audio_volumes()
## Volume (dB) of the 5-note corridor-complete celebration jingle.
@export_range(-40.0, 6.0, 0.5) var corridor_complete_jingle_volume_db: float = -3.0:
	set(value):
		corridor_complete_jingle_volume_db = value
		_sync_audio_volumes()
## Global master bus volume offset in dB.
@export_range(-40.0, 6.0, 0.5) var master_audio_volume_db: float = -6.0:
	set(value):
		master_audio_volume_db = value
		_sync_audio_volumes()

@onready var sub_viewport: SubViewport = $SubViewport
@onready var world_environment: WorldEnvironment = $SubViewport/WorldEnvironment
@onready var near_layer: MeshInstance3D = $SubViewport/NearLayer
@onready var mid_layer: MeshInstance3D = $SubViewport/MidLayer
@onready var far_layer: MeshInstance3D = $SubViewport/FarLayer
@onready var backstop_layer: MeshInstance3D = $SubViewport/BackstopLayer
@onready var look_camera: Camera3D = $SubViewport/LookCamera
@onready var character_sprite: Sprite3D = $SubViewport/CharacterSprite
@onready var photo_targets_root: Node3D = $SubViewport/PhotoTargets
@onready var crosshair_sprite: Sprite2D = $SubViewport/Crosshair
@onready var lockon_brackets: Sprite2D = $SubViewport/LockonBrackets
@onready var capture_sparkle: Sprite2D = $SubViewport/CaptureSparkle
@onready var corridor_sparkle_grid: Node2D = $SubViewport/CorridorSparkleGrid
@onready var photo_hud: Sprite2D = $SubViewport/PhotoHud
@onready var node_hud: Sprite2D = $SubViewport/NodeHud
@onready var shutter_button: Sprite2D = $SubViewport/ShutterButton
@onready var flash_rect: ColorRect = $SubViewport/FlashRect
@onready var transition_rect: ColorRect = $SubViewport/TransitionRect
@onready var viewport_display: TextureRect = $DisplayLayer/ViewportDisplay
@onready var shutter_audio_player: AudioStreamPlayer = $ShutterAudioPlayer
@onready var capture_audio_player: AudioStreamPlayer = $CaptureAudioPlayer
@onready var completion_audio_player: AudioStreamPlayer = $CompletionAudioPlayer
@onready var lockon_audio_player: AudioStreamPlayer = $LockonAudioPlayer
@onready var corridor_completion_audio_player: AudioStreamPlayer = $CorridorCompletionAudioPlayer

var captured_target_ids: Dictionary = {}

var _target_yaw: float = 0.0
var _target_pitch: float = 0.0
var _current_yaw: float = 0.0
var _current_pitch: float = 0.0

var _gesture_active: bool = false
var _gesture_is_drag: bool = false
var _gesture_is_touch: bool = false
var _gesture_touch_index: int = -1
var _gesture_start_pos: Vector2 = Vector2.ZERO
var _gesture_start_ms: int = 0
var _gesture_max_dist: float = 0.0
var _shutter_pressed_active: bool = false

var _nodes: Array[PanoramaNode] = []
var _current_node_idx: int = 0
var _transition_active: bool = false
var _transition_elapsed: float = 0.0
var _transition_phase: int = 0
var _transition_dir: int = 1
var _transition_frames: int = 0
var _prev_snapshot_tex: ImageTexture

var _photo_target_entries: Array[Dictionary] = []
var _shutter_flash_frames_left: int = 0
var _sparkle_active: bool = false
var _sparkle_elapsed_s: float = 0.0
var _sparkle_grid_active: bool = false
var _sparkle_grid_elapsed_s: float = 0.0
var _completion_remaining_s: float = 0.0
var _banner_mode: int = 0
var _node_banner_remaining_s: float = 0.0
var _hud_text_current: String = ""
var _node_hud_text_current: String = ""
var _crosshair_tex_cyan: ImageTexture
var _crosshair_tex_yellow: ImageTexture
var _locked_target_ids: Array[String] = []
var _is_locked_on: bool = false

var lockon_entered_count: int = 0
var shutter_played_count: int = 0
var capture_chime_played_count: int = 0
var completion_jingle_played_count: int = 0
var corridor_complete_jingle_played_count: int = 0


func _ready() -> void:
	# Enforce fixed 320x180 nearest-neighbour SubViewport and covered upscale on TextureRect.
	sub_viewport.size = Vector2i(320, 180)
	sub_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	sub_viewport.msaa_3d = Viewport.MSAA_DISABLED
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	viewport_display.texture = sub_viewport.get_texture()
	viewport_display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	viewport_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	look_camera.rotation_order = EULER_ORDER_YXZ
	_sync_camera_fov()
	_sync_ground_y()
	if character_sprite.has_method("configure_viewport_context"):
		character_sprite.configure_viewport_context(look_camera, sub_viewport)

	var max_pitch_rad := deg_to_rad(max_pitch_degrees)
	_target_yaw = deg_to_rad(initial_yaw_degrees)
	_target_pitch = clampf(deg_to_rad(initial_pitch_degrees), -max_pitch_rad, max_pitch_rad)
	_current_yaw = _target_yaw
	_current_pitch = _target_pitch
	_apply_camera_rotation()
	_sync_shader_params()
	_setup_corridor_nodes()
	_setup_photography()
	_apply_motion_cue_mode()
	_set_transition_overlay(0, null)
	if character_sprite.has_signal("edge_crossed"):
		character_sprite.edge_crossed.connect(_on_character_edge_crossed)


func _process(delta: float) -> void:
	_process_photography_feedback(delta)
	if _transition_active:
		_process_transition(delta)
		_update_lockon_state()
		return
	var weight := 1.0 - exp(-look_smoothing * delta)
	_current_yaw = lerpf(_current_yaw, _target_yaw, weight)
	_current_pitch = lerpf(_current_pitch, _target_pitch, weight)
	_apply_camera_rotation()
	_update_camera_follow()
	_update_lockon_state()


func _unhandled_input(event: InputEvent) -> void:
	if _transition_active or character_sprite.state == character_sprite.State.TRANSITIONING:
		_gesture_active = false
		_gesture_is_drag = false
		_gesture_touch_index = -1
		return
	if event is InputEventScreenTouch:
		var touch_event := event as InputEventScreenTouch
		if touch_event.pressed:
			if not _gesture_active:
				_begin_gesture(touch_event.position, true, touch_event.index)
		elif _gesture_active and _gesture_is_touch and touch_event.index == _gesture_touch_index:
			_end_gesture(touch_event.position)
	elif event is InputEventScreenDrag:
		var drag_event := event as InputEventScreenDrag
		if not _gesture_active:
			_begin_gesture(drag_event.position, true, drag_event.index)
		if _gesture_active and _gesture_is_touch and drag_event.index == _gesture_touch_index:
			_update_gesture_motion(drag_event.position, drag_event.relative)
	elif event is InputEventMouseButton:
		var mouse_btn := event as InputEventMouseButton
		if mouse_btn.device != InputEvent.DEVICE_ID_EMULATION and mouse_btn.button_index == MOUSE_BUTTON_LEFT:
			if mouse_btn.pressed:
				if not _gesture_active:
					_begin_gesture(mouse_btn.position, false, -1)
			elif _gesture_active and not _gesture_is_touch:
				_end_gesture(mouse_btn.position)
	elif event is InputEventMouseMotion:
		var mouse_motion := event as InputEventMouseMotion
		if mouse_motion.device != InputEvent.DEVICE_ID_EMULATION and _gesture_active and not _gesture_is_touch:
			if (mouse_motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
				_update_gesture_motion(mouse_motion.position, mouse_motion.relative)


func _begin_gesture(pos: Vector2, is_touch: bool, touch_index: int) -> void:
	_gesture_active = true
	_gesture_is_drag = false
	_gesture_is_touch = is_touch
	_gesture_touch_index = touch_index
	_gesture_start_pos = pos
	_gesture_start_ms = Time.get_ticks_msec()
	_gesture_max_dist = 0.0
	_shutter_pressed_active = get_shutter_hit_rect_screen().has_point(pos)
	if _shutter_pressed_active and shutter_button != null:
		shutter_button.frame = 1


func _update_gesture_motion(pos: Vector2, relative_px: Vector2) -> void:
	if _shutter_pressed_active:
		if shutter_button != null:
			shutter_button.frame = 1 if get_shutter_hit_rect_screen().has_point(pos) else 0
		return
	_gesture_max_dist = maxf(_gesture_max_dist, pos.distance_to(_gesture_start_pos))
	if not _gesture_is_drag:
		var elapsed_ms := Time.get_ticks_msec() - _gesture_start_ms
		if _gesture_max_dist > tap_max_distance_px or elapsed_ms > tap_max_duration_ms:
			_gesture_is_drag = true
	if _gesture_is_drag:
		_apply_look_drag(relative_px)


func _end_gesture(pos: Vector2) -> void:
	if _shutter_pressed_active:
		var released_inside := get_shutter_hit_rect_screen().has_point(pos)
		_shutter_pressed_active = false
		if shutter_button != null:
			shutter_button.frame = 0
		_gesture_active = false
		_gesture_is_drag = false
		_gesture_touch_index = -1
		if released_inside:
			_on_shutter_pressed()
		return
	_gesture_max_dist = maxf(_gesture_max_dist, pos.distance_to(_gesture_start_pos))
	var elapsed_ms := Time.get_ticks_msec() - _gesture_start_ms
	var was_tap := (
		not _gesture_is_drag
		and elapsed_ms <= tap_max_duration_ms
		and _gesture_max_dist <= tap_max_distance_px
	)
	_gesture_active = false
	_gesture_is_drag = false
	_gesture_touch_index = -1
	if was_tap:
		_try_command_walk_at_screen_pos(pos)


func _try_command_walk_at_screen_pos(screen_pos: Vector2) -> bool:
	if _transition_active or character_sprite.state == character_sprite.State.TRANSITIONING:
		return false
	var sv_pos := _screen_to_subviewport_pos(screen_pos)
	var ray_origin := look_camera.project_ray_origin(sv_pos)
	var ray_dir := look_camera.project_ray_normal(sv_pos)
	# Ignore taps on or above the horizon (sky).
	if ray_dir.y >= -0.001:
		return false
	var ground_plane := Plane(Vector3.UP, ground_y)
	var hit: Variant = ground_plane.intersects_ray(ray_origin, ray_dir)
	if hit == null:
		return false
	var target_point := hit as Vector3
	target_point.z = character_sprite.position.z
	var half_w := _get_active_half_width_m()
	var has_fwd := _current_node_idx + 1 < _nodes.size()
	var has_back := _current_node_idx - 1 >= 0
	character_sprite.set_walk_target(target_point, ground_y, half_w, edge_trigger_margin_m, has_fwd, has_back)
	return true


func _screen_to_subviewport_pos(screen_pos: Vector2) -> Vector2:
	var rect_size := viewport_display.size
	var vp_size := Vector2(sub_viewport.size)
	if rect_size.x <= 0.0 or rect_size.y <= 0.0:
		return vp_size * 0.5
	# Invert STRETCH_KEEP_ASPECT_COVERED scale + centered crop back into 320x180 SubViewport coords.
	var scale_factor := maxf(rect_size.x / vp_size.x, rect_size.y / vp_size.y)
	var scaled_vp := vp_size * scale_factor
	var crop_offset := (scaled_vp - rect_size) * 0.5
	return (screen_pos - viewport_display.global_position + crop_offset) / scale_factor


func _apply_look_drag(relative_px: Vector2) -> void:
	var vp_height := maxf(get_viewport().get_visible_rect().size.y, 1.0)
	var norm_delta := relative_px / vp_height
	var sign_x := -1.0 if invert_drag_x else 1.0
	var sign_y := -1.0 if invert_drag_y else 1.0

	_target_yaw += norm_delta.x * drag_sensitivity * sign_x
	var max_pitch_rad := deg_to_rad(max_pitch_degrees)
	_target_pitch = clampf(
		_target_pitch + norm_delta.y * drag_sensitivity * sign_y,
		-max_pitch_rad,
		max_pitch_rad
	)


func _apply_camera_rotation() -> void:
	# Yaw (Y) then Pitch (X), with Roll (Z) strictly locked to 0.0.
	look_camera.rotation = Vector3(_current_pitch, _current_yaw, 0.0)


func _sync_camera_fov() -> void:
	if not is_node_ready():
		return
	look_camera.fov = camera_fov
	if character_sprite != null and character_sprite.has_method("refresh_bob_scale"):
		character_sprite.refresh_bob_scale()


func _sync_ground_y() -> void:
	if not is_node_ready() or character_sprite == null:
		return
	character_sprite.position.y = ground_y
	_update_camera_follow()


func _get_active_half_width_m() -> float:
	var cur_node := _get_current_node()
	if cur_node != null:
		return cur_node.walkable_half_width_m
	return walkable_half_width_m


func _sync_node_half_widths() -> void:
	for n in _nodes:
		n.walkable_half_width_m = walkable_half_width_m


## Derives the relative camera yaw change (degrees) between adjacent nodes from their
## recorded capture headings, wrapped cleanly to [-180, 180).
static func compute_yaw_offset_degrees(from_node: PanoramaNode, to_node: PanoramaNode) -> float:
	if from_node == null or to_node == null:
		return 0.0
	return wrapf(to_node.capture_heading_degrees - from_node.capture_heading_degrees, -180.0, 180.0)


func _setup_corridor_nodes() -> void:
	_nodes.clear()
	for node in corridor_nodes:
		if node != null:
			_nodes.append(node)

	for i in range(_nodes.size()):
		var n := _nodes[i]
		if n.node_id.is_empty():
			n.node_id = "node_%03d" % i
		if n.display_name.is_empty():
			n.display_name = n.node_id
		n.exit_back_texture = _nodes[i - 1].panorama_texture if i > 0 else null
		n.exit_forward_texture = _nodes[i + 1].panorama_texture if i + 1 < _nodes.size() else null

	if _nodes.is_empty():
		_current_node_idx = 0
		return

	_current_node_idx = clampi(starting_node_index, 0, _nodes.size() - 1)
	var start_node := _get_current_node()
	if start_node != null:
		_apply_node_visuals(start_node)


func _get_current_node() -> PanoramaNode:
	if _current_node_idx >= 0 and _current_node_idx < _nodes.size():
		return _nodes[_current_node_idx]
	return null


func _layer_material(layer: MeshInstance3D) -> ShaderMaterial:
	if layer == null:
		return null
	var mat := layer.material_override as ShaderMaterial
	if mat == null:
		mat = layer.get_surface_override_material(0) as ShaderMaterial
	if mat == null and layer.mesh != null:
		mat = layer.mesh.surface_get_material(0) as ShaderMaterial
	return mat


func _apply_node_visuals(node: PanoramaNode) -> void:
	if node == null or not is_node_ready():
		return
	var use_depth := (motion_cue_mode == MotionCueMode.DEPTH_LAYERED) and (node.depth_map != null)

	for layer in [near_layer, mid_layer, far_layer, backstop_layer]:
		var mat := _layer_material(layer)
		if mat != null:
			mat.set_shader_parameter("panorama_tex", node.panorama_texture)
			mat.set_shader_parameter("depth_map", node.depth_map)

	if use_depth:
		var overlap := maxf(depth_range_overlap, 0.0)
		var near_top := clampf(node.near_max_depth + overlap, 0.0, 1.0)
		var mid_bot := clampf(node.near_max_depth - overlap, 0.0, 1.0)
		var mid_top := clampf(node.mid_max_depth + overlap, 0.0, 1.0)
		var far_bot := clampf(node.mid_max_depth - overlap, 0.0, 1.0)

		if near_layer != null:
			near_layer.visible = true
			var m_near := _layer_material(near_layer)
			if m_near != null:
				m_near.set_shader_parameter("use_depth", true)
				m_near.set_shader_parameter("depth_min", 0.0)
				m_near.set_shader_parameter("depth_max", near_top)
				m_near.set_shader_parameter("inclusive_max", false)
		if mid_layer != null:
			mid_layer.visible = true
			var m_mid := _layer_material(mid_layer)
			if m_mid != null:
				m_mid.set_shader_parameter("use_depth", true)
				m_mid.set_shader_parameter("depth_min", mid_bot)
				m_mid.set_shader_parameter("depth_max", mid_top)
				m_mid.set_shader_parameter("inclusive_max", false)
		if far_layer != null:
			far_layer.visible = true
			var m_far := _layer_material(far_layer)
			if m_far != null:
				m_far.set_shader_parameter("use_depth", true)
				m_far.set_shader_parameter("depth_min", far_bot)
				m_far.set_shader_parameter("depth_max", 2.0)
				m_far.set_shader_parameter("inclusive_max", true)
		if backstop_layer != null:
			backstop_layer.visible = enable_backstop
			var m_back := _layer_material(backstop_layer)
			if m_back != null:
				m_back.render_priority = -1
				m_back.set_shader_parameter("use_depth", false)
	else:
		# Fallback when depth_map == null or mode == UNIFORM_SPHERE: ignore threshold uniforms
		# and render only FarLayer at panorama_sphere_radius matching Slice 8 Variant B.
		if near_layer != null:
			near_layer.visible = false
		if mid_layer != null:
			mid_layer.visible = false
		if backstop_layer != null:
			backstop_layer.visible = false
		if far_layer != null:
			far_layer.visible = true
			var m_fallback := _layer_material(far_layer)
			if m_fallback != null:
				m_fallback.set_shader_parameter("use_depth", false)

	_sync_layer_radii()
	_refresh_photo_targets_visibility()
	_update_photo_hud()
	_update_lockon_state()


func _on_character_edge_crossed(direction: int) -> void:
	if _transition_active:
		return
	var next_idx := _current_node_idx + direction
	if next_idx < 0 or next_idx >= _nodes.size():
		return

	_transition_active = true
	_transition_elapsed = 0.0
	_transition_phase = 0
	_transition_dir = direction
	_transition_frames = 0
	_prev_snapshot_tex = null
	_gesture_active = false
	_gesture_is_drag = false
	_gesture_touch_index = -1
	_shutter_pressed_active = false
	if shutter_button != null:
		shutter_button.frame = 0
	_sparkle_active = false
	if capture_sparkle != null:
		capture_sparkle.visible = false

	# Phase 0 (pre_transition_hold_ms): character stays visible & frozen on a contact frame at edge.
	character_sprite.visible = true
	_set_transition_overlay(0, null)


func _process_transition(delta: float) -> void:
	_transition_elapsed += delta
	var total_s := maxf(transition_total_ms, 50.0) / 1000.0
	var pre_hold_s := clampf(pre_transition_hold_ms / 1000.0, 0.0, total_s * 0.8)

	if transition_style == TransitionStyle.FLASH:
		if _transition_phase == 0:
			if _transition_elapsed >= pre_hold_s:
				_transition_phase = 1
				_transition_frames = 0
				# Hide character and cover with solid black before swapping panorama & position.
				character_sprite.visible = false
				_set_transition_overlay(1, null)
				_perform_node_swap()
				character_sprite.prepare_idle_pose_hidden()
		elif _transition_phase == 1:
			_transition_frames += 1
			if _transition_frames >= maxi(flash_hold_frames, 1):
				_transition_phase = 2
				_set_transition_overlay(0, null)
				character_sprite.visible = true
		if _transition_phase == 2 and _transition_elapsed >= total_s:
			_finish_transition()
	else:
		# Non-default CROSSFADE: snapshot_a has the character baked in, so 50/50 shows a ghost.
		var rem_s := maxf(total_s - pre_hold_s, 0.02)
		var step_s := rem_s * 0.5
		if _transition_phase == 0:
			if _transition_elapsed >= pre_hold_s:
				if DisplayServer.get_name() != "headless":
					var vp_img := sub_viewport.get_texture().get_image()
					if vp_img != null and not vp_img.is_empty():
						_prev_snapshot_tex = ImageTexture.create_from_image(vp_img)
				_transition_phase = 1
				_perform_node_swap()
				character_sprite.prepare_idle_pose_hidden()
				if _prev_snapshot_tex != null:
					_set_transition_overlay(2, _prev_snapshot_tex)
				else:
					_set_transition_overlay(1, null)
		elif _transition_phase == 1:
			if _transition_elapsed >= pre_hold_s + step_s:
				_transition_phase = 2
				_set_transition_overlay(0, null)
		if _transition_phase == 2 and _transition_elapsed >= total_s:
			_finish_transition()


func _perform_node_swap() -> void:
	var prev_node := _get_current_node()
	_current_node_idx = clampi(_current_node_idx + _transition_dir, 0, _nodes.size() - 1)
	var next_node := _get_current_node()
	if next_node == null:
		return

	_apply_node_visuals(next_node)
	_trigger_node_entry_banner()

	var entry_x := -float(_transition_dir) * (next_node.walkable_half_width_m - edge_trigger_margin_m)
	var new_pos := Vector3(entry_x, ground_y, character_sprite.position.z)
	character_sprite.position = new_pos
	_update_camera_follow()

	# Applied here during Phase 1 (solid-black flash in FLASH mode, or 50/50 swap in CROSSFADE)
	# so camera yaw/pitch never visibly jump while a single panorama is on screen.
	var yaw_offset_deg := compute_yaw_offset_degrees(prev_node, next_node)
	if not is_zero_approx(yaw_offset_deg):
		var yaw_delta := deg_to_rad(yaw_offset_deg)
		_target_yaw += yaw_delta
		_current_yaw = _target_yaw
		_apply_camera_rotation()


func _finish_transition() -> void:
	_transition_active = false
	_set_transition_overlay(0, null)
	_prev_snapshot_tex = null
	character_sprite.finish_transition_at(character_sprite.position)


func _set_transition_overlay(overlay_mode: int, prev_tex: Texture2D) -> void:
	if transition_rect == null:
		return
	transition_rect.visible = (overlay_mode != 0)
	var mat := transition_rect.material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("mode", overlay_mode)
	mat.set_shader_parameter("virtual_resolution", Vector2(sub_viewport.size))
	if prev_tex != null:
		mat.set_shader_parameter("prev_frame", prev_tex)


func _update_camera_follow() -> void:
	if not is_node_ready() or look_camera == null or character_sprite == null:
		return
	look_camera.position = character_sprite.position + Vector3(0.0, camera_height_offset, camera_distance_behind)


func _sync_layer_radii() -> void:
	if not is_node_ready():
		return
	var cur_node := _get_current_node()
	var use_depth := (motion_cue_mode == MotionCueMode.DEPTH_LAYERED) and (cur_node != null) and (cur_node.depth_map != null)
	if near_layer != null:
		near_layer.scale = Vector3.ONE * near_layer_radius
	if mid_layer != null:
		mid_layer.scale = Vector3.ONE * mid_layer_radius
	if far_layer != null:
		var r := far_layer_radius if use_depth else panorama_sphere_radius
		far_layer.scale = Vector3.ONE * r
	if backstop_layer != null:
		backstop_layer.scale = Vector3.ONE * backstop_layer_radius


func _apply_motion_cue_mode() -> void:
	if not is_node_ready():
		return
	if world_environment != null and world_environment.environment != null:
		world_environment.environment.background_mode = Environment.BG_COLOR
		world_environment.environment.background_color = Color.BLACK

	var cur_node := _get_current_node()
	if cur_node != null:
		_apply_node_visuals(cur_node)
	else:
		_sync_layer_radii()
	_refresh_photo_targets_visibility()
	_update_photo_hud()
	_update_camera_follow()
	if character_sprite != null and character_sprite.has_method("refresh_bob_scale"):
		character_sprite.refresh_bob_scale()


func _sync_shader_params() -> void:
	if not is_node_ready():
		return
	var mat := viewport_display.material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("palette_levels", palette_levels)
	mat.set_shader_parameter("dither_strength", dither_strength)


const _HUD_GLYPHS_3X5: Dictionary = {
	"P": ["111", "101", "111", "100", "100"],
	"h": ["100", "100", "111", "101", "101"],
	"o": ["000", "111", "101", "101", "111"],
	"t": ["010", "111", "010", "010", "011"],
	"s": ["000", "011", "110", "011", "110"],
	":": ["000", "010", "000", "010", "000"],
	"/": ["001", "001", "010", "100", "100"],
	"0": ["111", "101", "101", "101", "111"],
	"1": ["010", "110", "010", "010", "111"],
	"2": ["111", "001", "111", "100", "111"],
	"3": ["111", "001", "111", "001", "111"],
	"4": ["101", "101", "111", "001", "001"],
	"5": ["111", "100", "111", "001", "111"],
	"6": ["111", "100", "111", "101", "111"],
	"7": ["111", "001", "001", "010", "010"],
	"8": ["111", "101", "111", "101", "111"],
	"9": ["111", "101", "111", "001", "111"],
	"C": ["111", "100", "100", "100", "111"],
	"N": ["101", "111", "111", "101", "101"],
	"d": ["001", "001", "111", "101", "111"],
	"r": ["000", "011", "100", "100", "100"],
	"i": ["010", "000", "010", "010", "010"],
	"m": ["000", "111", "111", "101", "101"],
	"p": ["000", "111", "101", "111", "100"],
	"l": ["110", "010", "010", "010", "111"],
	"e": ["000", "111", "110", "100", "111"],
	"!": ["010", "010", "010", "000", "010"],
	" ": ["000", "000", "000", "000", "000"],
}


func _setup_photography() -> void:
	if reset_progress_on_start:
		captured_target_ids.clear()
	_crosshair_tex_cyan = _build_crosshair_texture(Color(0.4, 1.0, 0.9, 1.0))
	_crosshair_tex_yellow = _build_crosshair_texture(Color(1.0, 0.9, 0.3, 1.0))
	if crosshair_sprite != null:
		crosshair_sprite.centered = false
		crosshair_sprite.position = Vector2(158.0, 88.0)
		crosshair_sprite.texture = _crosshair_tex_cyan
	if lockon_brackets != null:
		lockon_brackets.centered = false
		lockon_brackets.position = Vector2(155.0, 85.0)
		lockon_brackets.texture = _build_lockon_brackets_texture()
		lockon_brackets.visible = false
	if shutter_button != null:
		shutter_button.frame = 0
	if capture_sparkle != null:
		capture_sparkle.visible = false
		capture_sparkle.frame = 0
	if corridor_sparkle_grid != null:
		for child in corridor_sparkle_grid.get_children():
			if child is Sprite2D:
				child.visible = false
				child.frame = 0
	if flash_rect != null:
		flash_rect.visible = false
	_locked_target_ids.clear()
	_is_locked_on = false
	_sparkle_grid_active = false
	_sparkle_grid_elapsed_s = 0.0
	_completion_remaining_s = 0.0
	_banner_mode = 0
	lockon_entered_count = 0
	shutter_played_count = 0
	capture_chime_played_count = 0
	completion_jingle_played_count = 0
	corridor_complete_jingle_played_count = 0
	_sync_audio_volumes()
	_rebuild_photo_target_sprites()
	_refresh_photo_targets_visibility()
	_trigger_node_entry_banner()
	_update_lockon_state()
	_sync_ui_safe_positions()
	if viewport_display != null and not viewport_display.resized.is_connected(_sync_ui_safe_positions):
		viewport_display.resized.connect(_sync_ui_safe_positions)


func _sync_ui_safe_positions() -> void:
	if viewport_display == null or sub_viewport == null:
		return
	var rect_size := viewport_display.size
	var vp_size := Vector2(sub_viewport.size)
	if rect_size.x <= 0.0 or rect_size.y <= 0.0 or vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return
	var scale_factor := maxf(rect_size.x / vp_size.x, rect_size.y / vp_size.y)
	var crop_offset := (vp_size * scale_factor - rect_size) * 0.5
	var vis_left := clampf(crop_offset.x / scale_factor, 0.0, vp_size.x * 0.45)
	var vis_top := clampf(crop_offset.y / scale_factor, 0.0, vp_size.y * 0.45)
	var vis_right := vp_size.x - vis_left
	var vis_bottom := vp_size.y - vis_top
	if photo_hud != null:
		photo_hud.position = Vector2(ceilf(vis_left + 6.0), ceilf(vis_top + 6.0))
	if node_hud != null and photo_hud != null:
		node_hud.position = photo_hud.position + Vector2(0.0, 9.0)
	if corridor_sparkle_grid != null:
		var gx0 := vis_left + 28.0
		var gx1 := vis_right - 28.0
		var gy0 := vis_top + 42.0
		var gy1 := vis_bottom - 42.0
		var children := corridor_sparkle_grid.get_children()
		for i in range(mini(children.size(), 8)):
			var sp := children[i] as Sprite2D
			if sp != null:
				var col := i % 4
				var row := i / 4
				sp.position = Vector2(
					roundf(lerpf(gx0, gx1, float(col) / 3.0)),
					roundf(gy0 if row == 0 else gy1)
				)
	if shutter_button != null:
		shutter_button.position = Vector2(
			clampf(floorf(vis_right - 18.0), vis_left + 16.0, vp_size.x - 16.0),
			clampf(floorf(vis_bottom - 18.0), vis_top + 16.0, vp_size.y - 16.0)
		)


func _build_crosshair_texture(cross_color: Color = Color(0.4, 1.0, 0.9, 1.0)) -> ImageTexture:
	var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for i in range(5):
		img.set_pixel(i, 2, cross_color)
		img.set_pixel(2, i, cross_color)
	return ImageTexture.create_from_image(img)


func _build_lockon_brackets_texture() -> ImageTexture:
	var img := Image.create(11, 11, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var yellow := Color(1.0, 0.9, 0.3, 1.0)
	for pt in [
		Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2),
		Vector2i(9, 1), Vector2i(8, 1), Vector2i(9, 2),
		Vector2i(1, 9), Vector2i(2, 9), Vector2i(1, 8),
		Vector2i(9, 9), Vector2i(8, 9), Vector2i(9, 8),
	]:
		img.set_pixel(pt.x, pt.y, yellow)
	return ImageTexture.create_from_image(img)


func _sync_audio_volumes() -> void:
	AudioServer.set_bus_volume_db(0, master_audio_volume_db)
	if not is_node_ready():
		return
	if shutter_audio_player != null:
		shutter_audio_player.volume_db = shutter_click_volume_db
	if capture_audio_player != null:
		capture_audio_player.volume_db = capture_chime_volume_db
	if completion_audio_player != null:
		completion_audio_player.volume_db = completion_jingle_volume_db
	if corridor_completion_audio_player != null:
		corridor_completion_audio_player.volume_db = corridor_complete_jingle_volume_db
	if lockon_audio_player != null:
		lockon_audio_player.volume_db = lockon_chirp_volume_db


func is_crosshair_locked_on() -> bool:
	return _is_locked_on


func get_crosshair_color() -> Color:
	return Color(1.0, 0.9, 0.3, 1.0) if _is_locked_on else Color(0.4, 1.0, 0.9, 1.0)


func _on_lockon_entered() -> void:
	lockon_entered_count += 1
	if lockon_chirp_enabled and lockon_audio_player != null:
		lockon_audio_player.play()


func _update_lockon_state() -> void:
	var now_locked: Array[String] = []
	var cur_node := _get_current_node()
	if not _transition_active and cur_node != null and look_camera != null:
		var forward := (-look_camera.global_transform.basis.z).normalized()
		var max_angle_rad := deg_to_rad(photo_capture_angle_degrees)
		for entry in _photo_target_entries:
			var target: PhotoTarget = entry["target"]
			var sprite: Sprite3D = entry["sprite"]
			if target.node_id != cur_node.node_id:
				continue
			if not sprite.visible or _is_target_captured(target.node_id, target.target_id):
				continue
			var delta_vec := sprite.global_position - look_camera.global_position
			var dist := delta_vec.length()
			if dist <= 0.0001:
				continue
			if forward.angle_to(delta_vec / dist) < max_angle_rad:
				now_locked.append(target.target_id)

	for tid in now_locked:
		if tid not in _locked_target_ids:
			_on_lockon_entered()

	_locked_target_ids = now_locked
	_is_locked_on = not now_locked.is_empty()
	if crosshair_sprite != null:
		crosshair_sprite.texture = _crosshair_tex_yellow if _is_locked_on else _crosshair_tex_cyan
	if lockon_brackets != null:
		lockon_brackets.visible = _is_locked_on


func _rebuild_photo_target_sprites() -> void:
	_photo_target_entries.clear()
	if photo_targets_root == null:
		return
	for child in photo_targets_root.get_children():
		photo_targets_root.remove_child(child)
		child.queue_free()
	for target in photo_targets:
		if target == null:
			continue
		var sprite := Sprite3D.new()
		sprite.name = "PhotoTarget_%s" % target.target_id
		sprite.texture = target.texture
		sprite.position = target.world_position
		sprite.centered = true
		sprite.pixel_size = 0.044
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.shaded = false
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		photo_targets_root.add_child(sprite)
		_photo_target_entries.append({"target": target, "sprite": sprite})


func _is_target_captured(node_id: String, target_id: String) -> bool:
	if not captured_target_ids.has(node_id):
		return false
	var list: Array = captured_target_ids[node_id]
	return target_id in list


func _mark_target_captured(node_id: String, target_id: String) -> void:
	var list: Array = captured_target_ids.get(node_id, [])
	if target_id not in list:
		list.append(target_id)
		captured_target_ids[node_id] = list


func _refresh_photo_targets_visibility() -> void:
	var cur_node := _get_current_node()
	var active_node_id := cur_node.node_id if cur_node != null else ""
	for entry in _photo_target_entries:
		var target: PhotoTarget = entry["target"]
		var sprite: Sprite3D = entry["sprite"]
		var matches_node := (active_node_id != "") and (target.node_id == active_node_id)
		var already_found := _is_target_captured(target.node_id, target.target_id)
		sprite.visible = matches_node and (not already_found)


func get_shutter_hit_rect_screen() -> Rect2:
	if shutter_button == null or viewport_display == null or sub_viewport == null:
		return Rect2()
	var rect_size := viewport_display.size
	var vp_size := Vector2(sub_viewport.size)
	var scale_factor := 1.0
	var crop_offset := Vector2.ZERO
	if rect_size.x > 0.0 and rect_size.y > 0.0 and vp_size.x > 0.0 and vp_size.y > 0.0:
		scale_factor = maxf(rect_size.x / vp_size.x, rect_size.y / vp_size.y)
		var scaled_vp := vp_size * scale_factor
		crop_offset = (scaled_vp - rect_size) * 0.5
	var center_screen := viewport_display.global_position + shutter_button.position * scale_factor - crop_offset
	var hit_side_px := maxf(24.0 * scale_factor + 8.0, 48.0)
	return Rect2(center_screen - Vector2.ONE * (hit_side_px * 0.5), Vector2.ONE * hit_side_px)


func _on_shutter_pressed() -> Array[String]:
	var captured_now: Array[String] = []
	if _transition_active:
		return captured_now

	if flash_rect != null:
		flash_rect.visible = true
		_shutter_flash_frames_left = 1
	shutter_played_count += 1
	if shutter_audio_player != null:
		shutter_audio_player.play()

	var cur_node := _get_current_node()
	if cur_node == null or look_camera == null:
		return captured_now

	# TODO: occlusion via depth_map raycast in slice 12+
	var forward := (-look_camera.global_transform.basis.z).normalized()
	var max_angle_rad := deg_to_rad(photo_capture_angle_degrees)
	var matched: Array[Dictionary] = []

	for entry in _photo_target_entries:
		var target: PhotoTarget = entry["target"]
		var sprite: Sprite3D = entry["sprite"]
		if target.node_id != cur_node.node_id:
			continue
		if not sprite.visible or _is_target_captured(target.node_id, target.target_id):
			continue
		var delta_vec := sprite.global_position - look_camera.global_position
		var dist := delta_vec.length()
		if dist <= 0.0001:
			continue
		var angle := forward.angle_to(delta_vec / dist)
		if angle < max_angle_rad:
			matched.append({"target": target, "sprite": sprite, "dist": dist})

	if matched.is_empty():
		return captured_now

	var nearest_entry: Dictionary = matched[0]
	for item in matched:
		var t: PhotoTarget = item["target"]
		var s: Sprite3D = item["sprite"]
		_mark_target_captured(t.node_id, t.target_id)
		captured_now.append(t.target_id)
		s.visible = false
		if float(item["dist"]) < float(nearest_entry["dist"]):
			nearest_entry = item

	if capture_sparkle != null:
		var nearest_sprite: Sprite3D = nearest_entry["sprite"]
		var projected := look_camera.unproject_position(nearest_sprite.global_position)
		var vp_size := Vector2(sub_viewport.size)
		var snapped := Vector2(
			clampf(roundf(projected.x), 8.0, vp_size.x - 8.0),
			clampf(roundf(projected.y), 8.0, vp_size.y - 8.0)
		)
		capture_sparkle.position = snapped
		capture_sparkle.frame = 0
		capture_sparkle.visible = true
		_sparkle_active = true
		_sparkle_elapsed_s = 0.0

	capture_chime_played_count += 1
	if capture_audio_player != null:
		capture_audio_player.play()

	var counts := _get_photography_progress()
	var node_counts := _get_node_photography_progress(cur_node.node_id)
	if counts.y > 0 and counts.x >= counts.y:
		_banner_mode = 2
		_completion_remaining_s = corridor_complete_display_ms / 1000.0
		corridor_complete_jingle_played_count += 1
		if corridor_completion_audio_player != null:
			corridor_completion_audio_player.play()
		_start_corridor_sparkle_grid()
	elif node_counts.y > 0 and node_counts.x >= node_counts.y:
		_banner_mode = 1
		_completion_remaining_s = node_complete_display_ms / 1000.0
		completion_jingle_played_count += 1
		if completion_audio_player != null:
			completion_audio_player.play()
	_update_photo_hud()
	_update_lockon_state()
	return captured_now


func _start_corridor_sparkle_grid() -> void:
	_sparkle_grid_active = true
	_sparkle_grid_elapsed_s = 0.0
	if corridor_sparkle_grid != null:
		for child in corridor_sparkle_grid.get_children():
			if child is Sprite2D:
				child.visible = false
				child.frame = 0


func _trigger_node_entry_banner() -> void:
	_node_banner_remaining_s = node_banner_display_ms / 1000.0
	_update_photo_hud()


func _process_photography_feedback(delta: float) -> void:
	if flash_rect != null and flash_rect.visible:
		if _shutter_flash_frames_left > 0:
			_shutter_flash_frames_left -= 1
		else:
			flash_rect.visible = false

	var burst_dur_s := maxf(sparkle_total_ms / 1000.0, 0.05)
	if _sparkle_active and capture_sparkle != null:
		_sparkle_elapsed_s += delta
		if _sparkle_elapsed_s >= burst_dur_s:
			_sparkle_active = false
			capture_sparkle.visible = false
			capture_sparkle.frame = 0
		else:
			capture_sparkle.frame = clampi(int(floor((_sparkle_elapsed_s / burst_dur_s) * 3.0)), 0, 2)

	if _sparkle_grid_active and corridor_sparkle_grid != null:
		_sparkle_grid_elapsed_s += delta
		var stagger_s := 0.080
		var children := corridor_sparkle_grid.get_children()
		var any_active := false
		for i in range(mini(children.size(), 8)):
			var sp := children[i] as Sprite2D
			if sp == null:
				continue
			var local_t := _sparkle_grid_elapsed_s - float(i) * stagger_s
			if local_t < 0.0 or local_t >= burst_dur_s:
				sp.visible = false
				sp.frame = 0
			else:
				sp.visible = true
				sp.frame = clampi(int(floor((local_t / burst_dur_s) * 3.0)), 0, 2)
				any_active = true
		if not any_active and _sparkle_grid_elapsed_s >= float(mini(children.size(), 8) - 1) * stagger_s + burst_dur_s:
			_sparkle_grid_active = false

	var hud_dirty := false
	if _completion_remaining_s > 0.0:
		_completion_remaining_s = maxf(_completion_remaining_s - delta, 0.0)
		if is_zero_approx(_completion_remaining_s):
			_banner_mode = 0
			hud_dirty = true
	if _node_banner_remaining_s > 0.0:
		_node_banner_remaining_s = maxf(_node_banner_remaining_s - delta, 0.0)
		if is_zero_approx(_node_banner_remaining_s):
			hud_dirty = true
	if hud_dirty:
		_update_photo_hud()


func _get_photography_progress() -> Vector2i:
	var total := 0
	var found := 0
	for target in photo_targets:
		if target == null:
			continue
		total += 1
		if _is_target_captured(target.node_id, target.target_id):
			found += 1
	return Vector2i(found, total)


func _get_node_photography_progress(node_id: String) -> Vector2i:
	var total := 0
	var found := 0
	for target in photo_targets:
		if target == null or target.node_id != node_id:
			continue
		total += 1
		if _is_target_captured(target.node_id, target.target_id):
			found += 1
	return Vector2i(found, total)


func get_hud_text() -> String:
	return _hud_text_current


func get_node_hud_text() -> String:
	return _node_hud_text_current


func is_node_hud_visible() -> bool:
	return node_hud != null and node_hud.visible


func _update_photo_hud() -> void:
	if photo_hud != null:
		var counts := _get_photography_progress()
		var text := "Photos: %d/%d" % [counts.x, counts.y]
		var fg := Color8(255, 252, 238, 255)
		if _completion_remaining_s > 0.0:
			if _banner_mode == 2:
				text = "Corridor Complete!"
				fg = Color8(255, 224, 96, 255)
			elif _banner_mode == 1:
				text = "Node Complete!"
				fg = Color8(102, 255, 230, 255)
		if text != _hud_text_current or photo_hud.texture == null:
			_hud_text_current = text
			photo_hud.texture = _build_bitmap_text_texture(text, fg)

	if node_hud != null:
		var cur_node := _get_current_node()
		if _node_banner_remaining_s > 0.0 and cur_node != null and not _nodes.is_empty():
			var node_counts := _get_node_photography_progress(cur_node.node_id)
			var ntext := "Node %d/%d: %d/%d" % [_current_node_idx + 1, _nodes.size(), node_counts.x, node_counts.y]
			if ntext != _node_hud_text_current or node_hud.texture == null:
				_node_hud_text_current = ntext
				node_hud.texture = _build_bitmap_text_texture(ntext, Color8(224, 236, 255, 255))
			node_hud.visible = true
		else:
			node_hud.visible = false
			_node_hud_text_current = ""


func _build_bitmap_text_texture(text: String, fg_color: Color) -> ImageTexture:
	if text.is_empty():
		return null
	var char_count := text.length()
	var advance := 4
	if viewport_display != null and sub_viewport != null and viewport_display.size.x > 0.0:
		var scale_factor := maxf(viewport_display.size.x / float(sub_viewport.size.x), viewport_display.size.y / float(sub_viewport.size.y))
		var vis_w := viewport_display.size.x / scale_factor
		if float(char_count * 4 + 1) > vis_w - 8.0:
			advance = 3
	var w := (char_count - 1) * advance + 3 + 2
	var h := 7
	var fg_mask := Image.create(w, h, false, Image.FORMAT_RGBA8)
	fg_mask.fill(Color(0, 0, 0, 0))
	var outline_col := Color8(22, 18, 34, 255)

	for i in range(char_count):
		var ch := text.substr(i, 1)
		var rows: Array = _HUD_GLYPHS_3X5.get(ch, _HUD_GLYPHS_3X5[" "])
		var x0 := 1 + i * advance
		for ry in range(5):
			var row_str: String = rows[ry]
			for rx in range(3):
				if row_str.substr(rx, 1) == "1":
					fg_mask.set_pixel(x0 + rx, 1 + ry, fg_color)

	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	for y in range(h):
		for x in range(w):
			var c := fg_mask.get_pixel(x, y)
			if c.a > 0.5:
				out.set_pixel(x, y, c)
			else:
				var touches := (
					(x > 0 and fg_mask.get_pixel(x - 1, y).a > 0.5)
					or (x < w - 1 and fg_mask.get_pixel(x + 1, y).a > 0.5)
					or (y > 0 and fg_mask.get_pixel(x, y - 1).a > 0.5)
					or (y < h - 1 and fg_mask.get_pixel(x, y + 1).a > 0.5)
				)
				if touches:
					out.set_pixel(x, y, outline_col)
	return ImageTexture.create_from_image(out)
