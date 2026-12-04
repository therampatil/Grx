extends Node
## Main controller for Grx — Hybrid High-Res 360° Real-World Living City Simulation:
## - WorldViewport (1280x720+) renders 360° depth-layered panoramas with day/night & weather shaders,
##   3D traffic, rain particles, and TEXTURE_FILTER_NEAREST pixel-art sprites sharing the 3D Z-buffer.
## - HudSubViewport (320x180) renders crisp pixel-art HUD, viewfinder, minimap, and photo album overlay.

enum TransitionStyle { FLASH, CROSSFADE }
enum MotionCueMode { UNIFORM_SPHERE, DEPTH_LAYERED }

@export_group("Camera Look & Optical Zoom")
@export_range(40.0, 100.0, 0.5) var camera_fov: float = 75.0:
	set(value):
		camera_fov = value
		_sync_camera_fov()
@export_range(0.1, 10.0, 0.1) var drag_sensitivity: float = 2.2
@export_range(1.0, 89.0, 0.5) var max_pitch_degrees: float = 60.0
@export_range(1.0, 40.0, 0.5) var look_smoothing: float = 14.0
@export_range(-180.0, 180.0, 1.0) var initial_yaw_degrees: float = 0.0
@export_range(-60.0, 60.0, 1.0) var initial_pitch_degrees: float = 0.0
@export var invert_drag_x: bool = false
@export var invert_drag_y: bool = false
@export_range(1.0, 4.0, 0.5) var current_zoom: float = 1.0

@export_group("Pixel Art & Hybrid Shader")
## Optional retro world quantization (false = crisp high-res 360° world with pixel-art character & HUD).
@export var retro_world_quantize: bool = false:
	set(value):
		retro_world_quantize = value
		_sync_shader_params()
@export_range(2, 32, 1) var palette_levels: int = 5:
	set(value):
		palette_levels = value
		_sync_shader_params()
@export_range(0.0, 1.0, 0.01) var dither_strength: float = 0.45:
	set(value):
		dither_strength = value
		_sync_shader_params()

@export_group("Ground & Input")
@export var ground_y: float = -1.2:
	set(value):
		ground_y = value
		_sync_ground_y()
@export_range(1.0, 64.0, 0.5) var tap_max_distance_px: float = 10.0
@export_range(50, 1000, 10) var tap_max_duration_ms: int = 200

@export_group("Neighborhood & Transitions")
@export_range(1.0, 30.0, 0.5) var walkable_half_width_m: float = 3.2:
	set(value):
		walkable_half_width_m = value
		_sync_node_half_widths()
@export_range(0.1, 3.0, 0.05) var edge_trigger_margin_m: float = 0.5
@export_range(50.0, 2000.0, 10.0) var transition_total_ms: float = 300.0
@export_range(0.0, 500.0, 5.0) var pre_transition_hold_ms: float = 80.0
@export_range(1, 30, 1) var flash_hold_frames: int = 3
@export var transition_style: TransitionStyle = TransitionStyle.FLASH
@export var corridor_nodes: Array[PanoramaNode] = []
@export var starting_node_index: int = 1

@export_group("Depth-Layered Sphere & Follow Camera")
@export var motion_cue_mode: MotionCueMode = MotionCueMode.DEPTH_LAYERED:
	set(value):
		motion_cue_mode = value
		if is_node_ready():
			_apply_motion_cue_mode()
@export_range(0.5, 5.0, 0.1) var camera_height_offset: float = 1.5:
	set(value):
		camera_height_offset = value
		if is_node_ready():
			_update_camera_follow()
@export_range(1.0, 12.0, 0.1) var camera_distance_behind: float = 4.0:
	set(value):
		camera_distance_behind = value
		if is_node_ready():
			_update_camera_follow()
@export_range(5.0, 200.0, 1.0) var panorama_sphere_radius: float = 30.0:
	set(value):
		panorama_sphere_radius = value
		if is_node_ready():
			_sync_layer_radii()
@export_range(2.0, 30.0, 0.5) var near_layer_radius: float = 10.0:
	set(value):
		near_layer_radius = value
		if is_node_ready():
			_sync_layer_radii()
@export_range(5.0, 60.0, 0.5) var mid_layer_radius: float = 22.0:
	set(value):
		mid_layer_radius = value
		if is_node_ready():
			_sync_layer_radii()
@export_range(10.0, 200.0, 1.0) var far_layer_radius: float = 44.0:
	set(value):
		far_layer_radius = value
		if is_node_ready():
			_sync_layer_radii()
@export_range(50.0, 500.0, 5.0) var backstop_layer_radius: float = 100.0:
	set(value):
		backstop_layer_radius = value
		if is_node_ready():
			_sync_layer_radii()
@export_range(0.0, 0.2, 0.005) var depth_range_overlap: float = 0.03:
	set(value):
		depth_range_overlap = value
		if is_node_ready():
			_apply_node_visuals(_get_current_node())
@export var enable_backstop: bool = true:
	set(value):
		enable_backstop = value
		if is_node_ready():
			_apply_node_visuals(_get_current_node())

@export_group("Photography")
@export var photo_targets: Array[PhotoTarget] = []:
	set(value):
		photo_targets = value
		if is_node_ready():
			_rebuild_photo_target_sprites()
			_refresh_photo_targets_visibility()
			_update_photo_hud()
@export_range(1.0, 45.0, 0.5) var photo_capture_angle_degrees: float = 15.0
@export var enable_depth_occlusion: bool = true
@export_range(100.0, 2000.0, 25.0) var sparkle_total_ms: float = 500.0
@export_range(250.0, 5000.0, 100.0) var completion_display_ms: float = 2000.0
@export_range(250.0, 5000.0, 100.0) var node_banner_display_ms: float = 1800.0
@export_range(250.0, 5000.0, 100.0) var node_complete_display_ms: float = 2000.0
@export_range(500.0, 5000.0, 100.0) var corridor_complete_display_ms: float = 3000.0
@export var reset_progress_on_start: bool = false

@export_group("Save & Title")
@export var save_path: String = "user://grx_save.json"
@export var save_on_capture: bool = true
@export var autoload_on_start: bool = true
@export var show_title_on_start: bool = true

@export_group("Audio")
@export var lockon_chirp_enabled: bool = true
@export_range(-40.0, 6.0, 0.5) var lockon_chirp_volume_db: float = -18.0:
	set(value):
		lockon_chirp_volume_db = value
		_sync_audio_volumes()
@export_range(-40.0, 6.0, 0.5) var shutter_click_volume_db: float = -6.0:
	set(value):
		shutter_click_volume_db = value
		_sync_audio_volumes()
@export_range(-40.0, 6.0, 0.5) var capture_chime_volume_db: float = -3.0:
	set(value):
		capture_chime_volume_db = value
		_sync_audio_volumes()
@export_range(-40.0, 6.0, 0.5) var completion_jingle_volume_db: float = -3.0:
	set(value):
		completion_jingle_volume_db = value
		_sync_audio_volumes()
@export_range(-40.0, 6.0, 0.5) var corridor_complete_jingle_volume_db: float = -3.0:
	set(value):
		corridor_complete_jingle_volume_db = value
		_sync_audio_volumes()
@export_range(-40.0, 6.0, 0.5) var master_audio_volume_db: float = -6.0:
	set(value):
		master_audio_volume_db = value
		_sync_audio_volumes()

@export_group("Detail Animation Polish")
@export_range(0.1, 10.0, 0.1) var target_idle_frame_seconds: float = 1.5
@export_range(0.5, 20.0, 0.5) var neon_flicker_interval_seconds: float = 4.0
@export_range(0.05, 1.0, 0.05) var neon_flicker_duration_seconds: float = 0.15
@export_range(0.1, 10.0, 0.1) var bush_sway_frame_seconds: float = 1.8
@export_range(0.1, 10.0, 0.1) var lamp_flicker_frame_seconds: float = 2.5
@export_range(0.5, 20.0, 0.5) var lamp_flicker_min_seconds: float = 2.0
@export_range(0.5, 20.0, 0.5) var lamp_flicker_max_seconds: float = 6.0
@export_range(0.0, 1.0, 0.05) var lamp_flicker_probability: float = 0.2
@export_range(0.01, 0.5, 0.01) var hud_pop_frame_seconds: float = 0.05
@export_range(0.05, 1.0, 0.05) var bracket_pulse_frame_seconds: float = 0.2
@export_range(1, 10, 1) var shutter_press_min_frames: int = 2

@onready var world_simulation: WorldSimulation = $WorldSimulation
@onready var sub_viewport: SubViewport = $SubViewport
@onready var hud_sub_viewport: SubViewport = $HudSubViewport
@onready var world_environment: WorldEnvironment = $SubViewport/WorldEnvironment
@onready var directional_light: DirectionalLight3D = $SubViewport/DirectionalLight3D
@onready var near_layer: MeshInstance3D = $SubViewport/NearLayer
@onready var mid_layer: MeshInstance3D = $SubViewport/MidLayer
@onready var far_layer: MeshInstance3D = $SubViewport/FarLayer
@onready var backstop_layer: MeshInstance3D = $SubViewport/BackstopLayer
@onready var look_camera: Camera3D = $SubViewport/LookCamera
@onready var character_sprite: Sprite3D = $SubViewport/CharacterSprite
@onready var photo_targets_root: Node3D = $SubViewport/PhotoTargets
@onready var ambient_props_root: Node3D = $SubViewport/AmbientProps
@onready var exit_markers_root: Node3D = $SubViewport/ExitMarkers
@onready var traffic_manager: TrafficManager = $SubViewport/TrafficManager
@onready var npc_manager: NpcManager = $SubViewport/NpcManager
@onready var weather_particles: GPUParticles3D = $SubViewport/WeatherParticles

@onready var crosshair_sprite: Sprite2D = $HudSubViewport/Crosshair
@onready var lockon_brackets: Sprite2D = $HudSubViewport/LockonBrackets
@onready var capture_sparkle: Sprite2D = $HudSubViewport/CaptureSparkle
@onready var corridor_sparkle_grid: Node2D = $HudSubViewport/CorridorSparkleGrid
@onready var photo_hud: Sprite2D = $HudSubViewport/PhotoHud
@onready var node_hud: Sprite2D = $HudSubViewport/NodeHud
@onready var sim_status_hud: Sprite2D = $HudSubViewport/SimStatusHud
@onready var minimap_hud: Sprite2D = $HudSubViewport/MinimapHud
@onready var dialog_banner: Sprite2D = $HudSubViewport/DialogBanner
@onready var zoom_button: Sprite2D = $HudSubViewport/ZoomButton
@onready var album_button: Sprite2D = $HudSubViewport/AlbumButton
@onready var shutter_button: Sprite2D = $HudSubViewport/ShutterButton
@onready var album_overlay: Control = $HudSubViewport/AlbumOverlay
@onready var album_content: Node2D = $HudSubViewport/AlbumOverlay/AlbumContent
@onready var flash_rect: ColorRect = $HudSubViewport/FlashRect
@onready var transition_rect: ColorRect = $HudSubViewport/TransitionRect
@onready var title_layer: Control = $HudSubViewport/TitleLayer
@onready var title_logo: Sprite2D = $HudSubViewport/TitleLayer/TitleLogo
@onready var title_play_button: Sprite2D = $HudSubViewport/TitleLayer/PlayButton
@onready var title_continue_button: Sprite2D = $HudSubViewport/TitleLayer/ContinueButton
@onready var title_new_game_button: Sprite2D = $HudSubViewport/TitleLayer/NewGameButton
@onready var title_confirm_row: Node2D = $HudSubViewport/TitleLayer/ConfirmRow
@onready var title_confirm_label: Sprite2D = $HudSubViewport/TitleLayer/ConfirmRow/ConfirmLabel
@onready var title_confirm_yes_button: Sprite2D = $HudSubViewport/TitleLayer/ConfirmRow/ConfirmYesButton
@onready var title_confirm_no_button: Sprite2D = $HudSubViewport/TitleLayer/ConfirmRow/ConfirmNoButton
@onready var viewport_display: TextureRect = $DisplayLayer/ViewportDisplay
@onready var hud_display: TextureRect = $DisplayLayer/HudDisplay
@onready var shutter_audio_player: AudioStreamPlayer = $ShutterAudioPlayer
@onready var capture_audio_player: AudioStreamPlayer = $CaptureAudioPlayer
@onready var completion_audio_player: AudioStreamPlayer = $CompletionAudioPlayer
@onready var lockon_audio_player: AudioStreamPlayer = $LockonAudioPlayer
@onready var corridor_completion_audio_player: AudioStreamPlayer = $CorridorCompletionAudioPlayer

var captured_target_ids: Dictionary = {}
var photo_album := PhotoAlbum.new()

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
var _hud_pressed_button: String = ""

var _nodes: Array[PanoramaNode] = []
var _node_index_by_id: Dictionary = {}
var _current_node_idx: int = 0
var _transition_active: bool = false
var _transition_elapsed: float = 0.0
var _transition_phase: int = 0
var _transition_dir: int = 1
var _transition_target_node_idx: int = -1
var _transition_pending_exit: NodeExit = null
var _transition_reset_spawn: bool = false
var _transition_force_flash: bool = false
var _transition_frames: int = 0
var _prev_snapshot_tex: ImageTexture
var _title_confirm_active: bool = false
var _title_pressed_button: String = ""

var _photo_target_entries: Array[Dictionary] = []
var _ambient_prop_entries: Array[Dictionary] = []
var _exit_marker_entries: Array[Dictionary] = []
var _anim_rng := RandomNumberGenerator.new()
var _shutter_flash_frames_left: int = 0
var _shutter_press_frames_left: int = 0
var _hud_pop_active: bool = false
var _hud_pop_elapsed_s: float = 0.0
var _last_hud_captured_count: int = 0
var _bracket_pulse_timer: float = 0.0
var _bracket_pulse_dim: bool = false
var _sparkle_active: bool = false
var _sparkle_elapsed_s: float = 0.0
var _sparkle_grid_active: bool = false
var _sparkle_grid_elapsed_s: float = 0.0
var _completion_remaining_s: float = 0.0
var _banner_mode: int = 0
var _node_banner_remaining_s: float = 0.0
var _dialog_remaining_s: float = 0.0
var _hud_text_current: String = ""
var _node_hud_text_current: String = ""
var _sim_hud_text_current: String = ""
var _sim_hud_refresh_timer: float = 0.0
var _minimap_refresh_timer: float = 0.0
var _crosshair_tex_cyan: ImageTexture
var _crosshair_tex_yellow: ImageTexture
var _crosshair_tex_blocked: ImageTexture
var _locked_target_ids: Array[String] = []
var _locked_dynamic_subject: Dictionary = {}
var _is_locked_on: bool = false
var _is_aim_blocked: bool = false

var _quantize_mat_cache: ShaderMaterial

var lockon_entered_count: int = 0
var shutter_played_count: int = 0
var capture_chime_played_count: int = 0
var completion_jingle_played_count: int = 0
var corridor_complete_jingle_played_count: int = 0


func _ready() -> void:
	# High-res 3D world SubViewport (1280x720) + crisp 320x180 transparent pixel-art HUD SubViewport.
	sub_viewport.size = Vector2i(1280, 720)
	sub_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	sub_viewport.msaa_3d = Viewport.MSAA_DISABLED
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	hud_sub_viewport.size = Vector2i(320, 180)
	hud_sub_viewport.transparent_bg = true
	hud_sub_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	hud_sub_viewport.msaa_3d = Viewport.MSAA_DISABLED
	hud_sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	viewport_display.texture = sub_viewport.get_texture()
	viewport_display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	viewport_display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_quantize_mat_cache = viewport_display.material as ShaderMaterial

	hud_display.texture = hud_sub_viewport.get_texture()
	hud_display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hud_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	look_camera.rotation_order = EULER_ORDER_YXZ
	_sync_camera_fov()
	_sync_ground_y()
	if character_sprite.has_method("configure_viewport_context"):
		character_sprite.configure_viewport_context(look_camera, sub_viewport, 180.0)

	var max_pitch_rad := deg_to_rad(max_pitch_degrees)
	_target_yaw = deg_to_rad(initial_yaw_degrees)
	_target_pitch = clampf(deg_to_rad(initial_pitch_degrees), -max_pitch_rad, max_pitch_rad)
	_current_yaw = _target_yaw
	_current_pitch = _target_pitch
	_apply_camera_rotation()
	_sync_shader_params()
	_setup_corridor_nodes()
	_setup_photography()
	_setup_title_screen()
	_apply_motion_cue_mode()
	_set_transition_overlay(0, null)

	if character_sprite.has_signal("edge_crossed"):
		character_sprite.edge_crossed.connect(_on_character_edge_crossed)
	if character_sprite.has_signal("exit_triggered"):
		character_sprite.exit_triggered.connect(_on_character_exit_triggered)


func _process(delta: float) -> void:
	_process_photography_feedback(delta)
	_process_detail_animations(delta)
	if _dialog_remaining_s > 0.0:
		_dialog_remaining_s = maxf(_dialog_remaining_s - delta, 0.0)
		if is_zero_approx(_dialog_remaining_s) and dialog_banner != null:
			dialog_banner.visible = false

	if not is_title_visible() and not _is_album_open():
		_step_world_simulation(delta)

	if _transition_active:
		_process_transition(delta)
		_update_lockon_state()
		return

	var target_fov := clampf(camera_fov / maxf(current_zoom, 1.0), 15.0, 100.0)
	if look_camera != null and not is_equal_approx(look_camera.fov, target_fov):
		look_camera.fov = lerpf(look_camera.fov, target_fov, clampf(delta * 12.0, 0.0, 1.0))

	var weight := 1.0 - exp(-look_smoothing * delta)
	_current_yaw = lerpf(_current_yaw, _target_yaw, weight)
	_current_pitch = lerpf(_current_pitch, _target_pitch, weight)
	_apply_camera_rotation()
	_update_camera_follow()
	_update_lockon_state()


func _step_world_simulation(delta: float) -> void:
	if world_simulation == null:
		return
	world_simulation.step_simulation(delta)
	var cur_node := _get_current_node()
	var is_indoor := cur_node != null and cur_node.is_indoor
	var is_night := world_simulation.is_night()
	var is_rain := (world_simulation.current_weather == WorldSimulation.Weather.RAIN)

	for layer in [near_layer, mid_layer, far_layer, backstop_layer]:
		world_simulation.apply_to_sphere_material(_layer_material(layer), is_indoor)

	if directional_light != null:
		var sun_angle := (world_simulation.time_of_day_hours - 6.0) / 12.0 * PI
		directional_light.rotation = Vector3(-clampf(sin(sun_angle), 0.15, 1.3), -0.45, 0.0)
		directional_light.light_color = world_simulation.sun_tint
		directional_light.light_energy = 0.85 if is_indoor else clampf(world_simulation.ambient_brightness * 1.15, 0.25, 1.2)

	if world_environment != null and world_environment.environment != null:
		world_environment.environment.ambient_light_color = world_simulation.sun_tint
		world_environment.environment.ambient_light_energy = 0.85 if is_indoor else clampf(world_simulation.ambient_brightness * 0.9, 0.3, 0.95)

	world_simulation.update_weather_particles(weather_particles, look_camera, is_indoor)

	var sprite_mod := world_simulation.get_sprite_ambient_modulate(is_indoor)
	if character_sprite != null:
		character_sprite.modulate = sprite_mod
	for entry in _photo_target_entries:
		(entry["sprite"] as Sprite3D).modulate = sprite_mod
	for prop in _ambient_prop_entries:
		(prop["sprite"] as Sprite3D).modulate = sprite_mod

	if traffic_manager != null:
		traffic_manager.step_traffic(delta, character_sprite.position, is_night, is_rain)
		if cur_node != null and character_sprite.has_method("update_dynamic_obstacles"):
			var combined: Array[Rect2] = []
			for r in cur_node.obstacle_boxes_xz:
				combined.append(r)
			for v_box in traffic_manager.get_active_vehicle_boxes_xz():
				combined.append(v_box)
			character_sprite.update_dynamic_obstacles(combined)

	if npc_manager != null:
		npc_manager.step_npcs(delta, world_simulation.time_of_day_hours, is_rain, traffic_manager, sprite_mod)

	_sim_hud_refresh_timer += delta
	if _sim_hud_refresh_timer >= 0.4:
		_sim_hud_refresh_timer = 0.0
		_update_sim_status_hud()
	_minimap_refresh_timer += delta
	if _minimap_refresh_timer >= 0.5:
		_minimap_refresh_timer = 0.0
		_update_minimap_hud()


func _unhandled_input(event: InputEvent) -> void:
	if is_title_visible():
		_gesture_active = false
		_gesture_is_drag = false
		_gesture_touch_index = -1
		_shutter_pressed_active = false
		_handle_title_input(event)
		return
	if _is_album_open():
		if (event is InputEventScreenTouch and not event.pressed) or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed):
			_set_album_open(false)
		return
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
	_hud_pressed_button = ""
	_shutter_pressed_active = get_shutter_hit_rect_screen().has_point(pos)
	if _shutter_pressed_active and shutter_button != null:
		shutter_button.frame = 1
	elif get_zoom_hit_rect_screen().has_point(pos):
		_hud_pressed_button = "zoom"
	elif get_album_hit_rect_screen().has_point(pos):
		_hud_pressed_button = "album"


func _update_gesture_motion(pos: Vector2, relative_px: Vector2) -> void:
	if _shutter_pressed_active:
		if shutter_button != null:
			shutter_button.frame = 1 if get_shutter_hit_rect_screen().has_point(pos) else 0
		return
	if not _hud_pressed_button.is_empty():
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
		_gesture_active = false
		_gesture_is_drag = false
		_gesture_touch_index = -1
		if released_inside:
			_on_shutter_pressed()
		elif shutter_button != null:
			shutter_button.frame = 0
		return

	if not _hud_pressed_button.is_empty():
		var btn := _hud_pressed_button
		_hud_pressed_button = ""
		_gesture_active = false
		_gesture_is_drag = false
		_gesture_touch_index = -1
		if btn == "zoom" and get_zoom_hit_rect_screen().has_point(pos):
			cycle_camera_zoom()
		elif btn == "album" and get_album_hit_rect_screen().has_point(pos):
			_set_album_open(true)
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
		_handle_world_tap_at_screen_pos(pos)


func _handle_world_tap_at_screen_pos(screen_pos: Vector2) -> void:
	var sv_pos := _screen_to_subviewport_pos(screen_pos)
	var ray_origin := look_camera.project_ray_origin(sv_pos)
	var ray_dir := look_camera.project_ray_normal(sv_pos)

	# 1. Check NPC interaction tap (Maya / Leo)
	if npc_manager != null:
		var speech := npc_manager.try_interact_at_world_ray(ray_origin, ray_dir)
		if not speech.is_empty():
			_show_dialog_banner(speech, 3.5)
			return

	# 2. Check world exit beacon tap -> walk straight to exit portal
	for em in _exit_marker_entries:
		var sp: Sprite3D = em["sprite"]
		var ex: NodeExit = em["exit"]
		if not sp.visible:
			continue
		var center := sp.global_position
		var to_c := center - ray_origin
		var proj := to_c.dot(ray_dir)
		if proj > 0.2 and proj < 14.0:
			var perp := (ray_origin + ray_dir * proj - center).length()
			if perp < 0.85:
				_try_command_walk_world_point(ex.trigger_position_local)
				return

	# 3. Walk to tapped ground position
	_try_command_walk_at_screen_pos(screen_pos)


func _try_command_walk_at_screen_pos(screen_pos: Vector2) -> bool:
	if _transition_active or character_sprite.state == character_sprite.State.TRANSITIONING:
		return false
	var sv_pos := _screen_to_subviewport_pos(screen_pos)
	var ray_origin := look_camera.project_ray_origin(sv_pos)
	var ray_dir := look_camera.project_ray_normal(sv_pos)
	if ray_dir.y >= -0.001:
		return false
	var ground_plane := Plane(Vector3.UP, ground_y)
	var hit: Variant = ground_plane.intersects_ray(ray_origin, ray_dir)
	if hit == null:
		return false
	return _try_command_walk_world_point(hit as Vector3)


func _try_command_walk_world_point(target_point: Vector3) -> bool:
	var cur_node := _get_current_node()
	if cur_node != null and not cur_node.exits.is_empty():
		var combined_obs: Array[Rect2] = []
		for r in cur_node.obstacle_boxes_xz:
			combined_obs.append(r)
		if traffic_manager != null:
			for vb in traffic_manager.get_active_vehicle_boxes_xz():
				combined_obs.append(vb)
		character_sprite.configure_node_navigation(cur_node.walkable_bounds_xz, combined_obs, cur_node.exits)
		character_sprite.set_walk_target(target_point, ground_y, _get_active_half_width_m(), edge_trigger_margin_m, true, true)
		return true

	target_point.z = character_sprite.position.z
	var half_w := _get_active_half_width_m()
	var has_fwd := _current_node_idx + 1 < _nodes.size()
	var has_back := _current_node_idx - 1 >= 0
	character_sprite.set_walk_target(target_point, ground_y, half_w, edge_trigger_margin_m, has_fwd, has_back)
	return true


func _screen_to_hud_pos(screen_pos: Vector2) -> Vector2:
	var rect_size := hud_display.size if hud_display != null else viewport_display.size
	var vp_size := Vector2(hud_sub_viewport.size) if hud_sub_viewport != null else Vector2(320.0, 180.0)
	if rect_size.x <= 0.0 or rect_size.y <= 0.0:
		return vp_size * 0.5
	var scale_factor := maxf(rect_size.x / vp_size.x, rect_size.y / vp_size.y)
	var crop_offset := (vp_size * scale_factor - rect_size) * 0.5
	var origin := hud_display.global_position if hud_display != null else viewport_display.global_position
	return (screen_pos - origin + crop_offset) / scale_factor


func _screen_to_subviewport_pos(screen_pos: Vector2) -> Vector2:
	var rect_size := viewport_display.size
	var vp_size := Vector2(sub_viewport.size)
	if rect_size.x <= 0.0 or rect_size.y <= 0.0:
		return vp_size * 0.5
	var scale_factor := maxf(rect_size.x / vp_size.x, rect_size.y / vp_size.y)
	var scaled_vp := vp_size * scale_factor
	var crop_offset := (scaled_vp - rect_size) * 0.5
	return (screen_pos - viewport_display.global_position + crop_offset) / scale_factor


func _apply_look_drag(relative_px: Vector2) -> void:
	var vp_height := maxf(get_viewport().get_visible_rect().size.y, 1.0)
	var zoom_scale := 1.0 / maxf(current_zoom, 1.0)
	var norm_delta := (relative_px / vp_height) * zoom_scale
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
	look_camera.rotation = Vector3(_current_pitch, _current_yaw, 0.0)


func _sync_camera_fov() -> void:
	if not is_node_ready():
		return
	look_camera.fov = camera_fov / maxf(current_zoom, 1.0)
	if character_sprite != null and character_sprite.has_method("refresh_bob_scale"):
		character_sprite.refresh_bob_scale()


func cycle_camera_zoom() -> void:
	if is_equal_approx(current_zoom, 1.0):
		current_zoom = 2.0
	elif is_equal_approx(current_zoom, 2.0):
		current_zoom = 3.0
	else:
		current_zoom = 1.0
	_update_zoom_button_texture()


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


static func compute_yaw_offset_degrees(from_node: PanoramaNode, to_node: PanoramaNode) -> float:
	if from_node == null or to_node == null:
		return 0.0
	return wrapf(to_node.capture_heading_degrees - from_node.capture_heading_degrees, -180.0, 180.0)


func _setup_corridor_nodes() -> void:
	_nodes.clear()
	_node_index_by_id.clear()
	for node in corridor_nodes:
		if node != null:
			_nodes.append(node)

	for i in range(_nodes.size()):
		var n := _nodes[i]
		if n.node_id.is_empty():
			n.node_id = "node_%03d" % i
		if n.display_name.is_empty():
			n.display_name = n.node_id
		_node_index_by_id[n.node_id] = i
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
	photo_album.invalidate_depth_cache()
	var use_depth := (motion_cue_mode == MotionCueMode.DEPTH_LAYERED) and (node.depth_map != null)
	var use_emissive := (node.emissive_mask != null)

	for layer in [near_layer, mid_layer, far_layer, backstop_layer]:
		var mat := _layer_material(layer)
		if mat != null:
			mat.set_shader_parameter("panorama_tex", node.panorama_texture)
			mat.set_shader_parameter("depth_map", node.depth_map)
			mat.set_shader_parameter("emissive_mask", node.emissive_mask)
			mat.set_shader_parameter("use_emissive", use_emissive)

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

	if character_sprite != null and not node.exits.is_empty():
		character_sprite.configure_node_navigation(node.walkable_bounds_xz, node.obstacle_boxes_xz, node.exits)
	if traffic_manager != null:
		traffic_manager.set_active_node(node)
	if npc_manager != null and world_simulation != null:
		npc_manager.set_active_node(node, world_simulation.get_sprite_ambient_modulate(node.is_indoor))

	_sync_layer_radii()
	_rebuild_exit_markers()
	_refresh_photo_targets_visibility()
	_refresh_ambient_props_visibility()
	_update_photo_hud()
	_update_sim_status_hud()
	_update_minimap_hud()
	_update_lockon_state()


func _on_character_edge_crossed(direction: int) -> void:
	if _transition_active:
		return
	var next_idx := _current_node_idx + direction
	if next_idx < 0 or next_idx >= _nodes.size():
		return
	_begin_node_transition(next_idx, direction, null)


func _on_character_exit_triggered(exit_res: NodeExit) -> void:
	if _transition_active or exit_res == null:
		return
	if not _node_index_by_id.has(exit_res.target_node_id):
		return
	var target_idx := int(_node_index_by_id[exit_res.target_node_id])
	if exit_res.requires_walk_signal and traffic_manager != null and not traffic_manager.is_pedestrian_walk_green(exit_res.exit_type):
		_show_dialog_banner("Crosswalk Signal: Caution (Red)!", 2.0)
	_begin_node_transition(target_idx, 1, exit_res)


func _begin_node_transition(target_idx: int, direction: int, exit_res: NodeExit) -> void:
	_transition_active = true
	_transition_elapsed = 0.0
	_transition_phase = 0
	_transition_dir = direction
	_transition_target_node_idx = target_idx
	_transition_pending_exit = exit_res
	_transition_reset_spawn = false
	_transition_force_flash = false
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
	character_sprite.visible = true
	_set_transition_overlay(0, null)


func _process_transition(delta: float) -> void:
	_transition_elapsed += delta
	var total_s := maxf(transition_total_ms, 50.0) / 1000.0
	var pre_hold_s := clampf(pre_transition_hold_ms / 1000.0, 0.0, total_s * 0.8)

	if _transition_force_flash or transition_style == TransitionStyle.FLASH:
		if _transition_phase == 0:
			if _transition_elapsed >= pre_hold_s:
				_transition_phase = 1
				_transition_frames = 0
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
	if _transition_target_node_idx >= 0:
		_current_node_idx = clampi(_transition_target_node_idx, 0, _nodes.size() - 1)
		_transition_target_node_idx = -1
	else:
		_current_node_idx = clampi(_current_node_idx + _transition_dir, 0, _nodes.size() - 1)
	var next_node := _get_current_node()
	if next_node == null:
		return

	var did_reset_spawn := _transition_reset_spawn
	var pending_exit := _transition_pending_exit
	_transition_reset_spawn = false
	_transition_pending_exit = null

	_apply_node_visuals(next_node)
	_trigger_node_entry_banner()

	var new_pos: Vector3
	if did_reset_spawn:
		new_pos = Vector3(0.0, ground_y, -4.0)
	elif pending_exit != null:
		new_pos = Vector3(pending_exit.spawn_position_local.x, ground_y, pending_exit.spawn_position_local.z)
	else:
		var entry_x := -float(_transition_dir) * (next_node.walkable_half_width_m - edge_trigger_margin_m)
		new_pos = Vector3(entry_x, ground_y, character_sprite.position.z)

	character_sprite.position = new_pos
	_update_camera_follow()

	if did_reset_spawn:
		var max_pitch_rad := deg_to_rad(max_pitch_degrees)
		_target_yaw = deg_to_rad(initial_yaw_degrees)
		_target_pitch = clampf(deg_to_rad(initial_pitch_degrees), -max_pitch_rad, max_pitch_rad)
		_current_yaw = _target_yaw
		_current_pitch = _target_pitch
		_apply_camera_rotation()
	elif pending_exit != null and not is_zero_approx(pending_exit.yaw_offset_degrees):
		var yaw_delta := deg_to_rad(pending_exit.yaw_offset_degrees)
		_target_yaw += yaw_delta
		_current_yaw = _target_yaw
		_apply_camera_rotation()
	else:
		var yaw_offset_deg := compute_yaw_offset_degrees(prev_node, next_node)
		if not is_zero_approx(yaw_offset_deg):
			var yaw_delta := deg_to_rad(yaw_offset_deg)
			_target_yaw += yaw_delta
			_current_yaw = _target_yaw
			_apply_camera_rotation()


func _finish_transition() -> void:
	_transition_active = false
	_transition_force_flash = false
	_transition_reset_spawn = false
	_transition_target_node_idx = -1
	_transition_pending_exit = null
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
	mat.set_shader_parameter("virtual_resolution", Vector2(hud_sub_viewport.size if hud_sub_viewport != null else Vector2i(320, 180)))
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
	if not is_node_ready() or viewport_display == null:
		return
	if retro_world_quantize:
		if _quantize_mat_cache != null:
			viewport_display.material = _quantize_mat_cache
			_quantize_mat_cache.set_shader_parameter("palette_levels", palette_levels)
			_quantize_mat_cache.set_shader_parameter("dither_strength", dither_strength)
		viewport_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	else:
		viewport_display.material = null
		viewport_display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


const _HUD_GLYPHS_3X5: Dictionary = {
	"A": ["010", "101", "111", "101", "101"],
	"B": ["110", "101", "110", "101", "110"],
	"C": ["111", "100", "100", "100", "111"],
	"D": ["110", "101", "101", "101", "110"],
	"E": ["111", "100", "110", "100", "111"],
	"F": ["111", "100", "110", "100", "100"],
	"G": ["111", "100", "101", "101", "111"],
	"H": ["101", "101", "111", "101", "101"],
	"I": ["111", "010", "010", "010", "111"],
	"J": ["001", "001", "001", "101", "111"],
	"K": ["101", "101", "110", "101", "101"],
	"L": ["100", "100", "100", "100", "111"],
	"M": ["101", "111", "111", "101", "101"],
	"N": ["101", "111", "111", "101", "101"],
	"O": ["111", "101", "101", "101", "111"],
	"P": ["111", "101", "111", "100", "100"],
	"Q": ["111", "101", "101", "111", "001"],
	"R": ["110", "101", "110", "101", "101"],
	"S": ["111", "100", "111", "001", "111"],
	"T": ["111", "010", "010", "010", "010"],
	"U": ["101", "101", "101", "101", "111"],
	"V": ["101", "101", "101", "101", "010"],
	"W": ["101", "101", "111", "111", "101"],
	"X": ["101", "101", "010", "101", "101"],
	"Y": ["101", "101", "010", "010", "010"],
	"Z": ["111", "001", "010", "100", "111"],
	"a": ["000", "111", "011", "101", "111"],
	"b": ["100", "100", "111", "101", "111"],
	"c": ["000", "111", "100", "100", "111"],
	"d": ["001", "001", "111", "101", "111"],
	"e": ["000", "111", "110", "100", "111"],
	"f": ["011", "010", "111", "010", "010"],
	"g": ["000", "111", "101", "011", "110"],
	"h": ["100", "100", "111", "101", "101"],
	"i": ["010", "000", "010", "010", "010"],
	"j": ["001", "000", "001", "101", "111"],
	"k": ["100", "101", "110", "101", "101"],
	"l": ["110", "010", "010", "010", "111"],
	"m": ["000", "111", "111", "101", "101"],
	"n": ["000", "111", "101", "101", "101"],
	"o": ["000", "111", "101", "101", "111"],
	"p": ["000", "111", "101", "111", "100"],
	"q": ["000", "111", "101", "111", "001"],
	"r": ["000", "011", "100", "100", "100"],
	"s": ["000", "011", "110", "011", "110"],
	"t": ["010", "111", "010", "010", "011"],
	"u": ["000", "101", "101", "101", "111"],
	"v": ["000", "101", "101", "101", "010"],
	"w": ["000", "101", "101", "111", "101"],
	"x": ["000", "101", "010", "010", "101"],
	"y": ["000", "101", "101", "011", "110"],
	"z": ["000", "111", "001", "100", "111"],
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
	":": ["000", "010", "000", "010", "000"],
	"/": ["001", "001", "010", "100", "100"],
	"-": ["000", "000", "111", "000", "000"],
	"+": ["000", "010", "111", "010", "000"],
	".": ["000", "000", "000", "000", "010"],
	",": ["000", "000", "000", "010", "100"],
	"&": ["010", "101", "010", "101", "011"],
	"(": ["001", "010", "010", "010", "001"],
	")": ["100", "010", "010", "010", "100"],
	"[": ["110", "100", "100", "100", "110"],
	"]": ["011", "001", "001", "001", "011"],
	"|": ["010", "010", "010", "010", "010"],
	"?": ["111", "001", "010", "000", "010"],
	"!": ["010", "010", "010", "000", "010"],
	" ": ["000", "000", "000", "000", "000"],
}


func _setup_photography() -> void:
	if reset_progress_on_start:
		captured_target_ids.clear()
		photo_album.clear()
	elif autoload_on_start:
		_load_save()
	else:
		captured_target_ids.clear()
		photo_album.clear()

	_anim_rng.randomize()
	_crosshair_tex_cyan = _build_crosshair_texture(Color(0.4, 1.0, 0.9, 1.0))
	_crosshair_tex_yellow = _build_crosshair_texture(Color(1.0, 0.9, 0.3, 1.0))
	_crosshair_tex_blocked = _build_crosshair_texture(Color(1.0, 0.32, 0.28, 1.0))

	if crosshair_sprite != null:
		crosshair_sprite.centered = false
		crosshair_sprite.position = Vector2(158.0, 88.0)
		crosshair_sprite.texture = _crosshair_tex_cyan
	if lockon_brackets != null:
		lockon_brackets.centered = false
		lockon_brackets.position = Vector2(155.0, 85.0)
		lockon_brackets.texture = _build_lockon_brackets_texture()
		lockon_brackets.modulate = Color(1.0, 0.9, 0.3, 1.0)
		lockon_brackets.visible = false
	if shutter_button != null:
		shutter_button.frame = 0
	_shutter_press_frames_left = 0
	_hud_pop_active = false
	_hud_pop_elapsed_s = 0.0
	if photo_hud != null:
		photo_hud.scale = Vector2.ONE
	_bracket_pulse_timer = 0.0
	_bracket_pulse_dim = false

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
	if album_overlay != null:
		album_overlay.visible = false
	if zoom_button != null:
		zoom_button.centered = false
	if album_button != null:
		album_button.centered = false
	if dialog_banner != null:
		dialog_banner.centered = false
		dialog_banner.visible = false

	_locked_target_ids.clear()
	_locked_dynamic_subject.clear()
	_is_locked_on = false
	_is_aim_blocked = false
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
	_last_hud_captured_count = _get_photography_progress().x
	_rebuild_photo_target_sprites()
	_setup_ambient_prop_animations()
	_rebuild_exit_markers()
	_refresh_photo_targets_visibility()
	_refresh_ambient_props_visibility()
	_update_zoom_button_texture()
	_update_album_button_texture()
	_update_sim_status_hud()
	_update_minimap_hud()

	if not show_title_on_start:
		_trigger_node_entry_banner()
	else:
		_update_photo_hud()
	_update_lockon_state()
	_sync_ui_safe_positions()
	if hud_display != null and not hud_display.resized.is_connected(_sync_ui_safe_positions):
		hud_display.resized.connect(_sync_ui_safe_positions)


func _sync_ui_safe_positions() -> void:
	if hud_display == null or hud_sub_viewport == null:
		return
	var rect_size := hud_display.size
	var vp_size := Vector2(hud_sub_viewport.size)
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
	if sim_status_hud != null:
		var sim_w := float(sim_status_hud.texture.get_width()) if sim_status_hud.texture != null else 108.0
		sim_status_hud.position = Vector2(floorf(vis_right - sim_w - 6.0), ceilf(vis_top + 6.0))
	if minimap_hud != null:
		var mm_w := float(minimap_hud.texture.get_width()) if minimap_hud.texture != null else 46.0
		minimap_hud.position = Vector2(floorf(vis_right - mm_w - 6.0), ceilf(vis_top + 16.0))
	if shutter_button != null:
		shutter_button.position = Vector2(
			clampf(floorf(vis_right - 18.0), vis_left + 16.0, vp_size.x - 16.0),
			clampf(floorf(vis_bottom - 18.0), vis_top + 16.0, vp_size.y - 16.0)
		)
	if zoom_button != null and shutter_button != null:
		var zw := float(zoom_button.texture.get_width()) if zoom_button.texture != null else 18.0
		var zh := float(zoom_button.texture.get_height()) if zoom_button.texture != null else 7.0
		zoom_button.position = Vector2(floorf(shutter_button.position.x - 18.0 - zw), floorf(shutter_button.position.y - zh * 0.5))
	if album_button != null:
		var ah := float(album_button.texture.get_height()) if album_button.texture != null else 7.0
		album_button.position = Vector2(ceilf(vis_left + 6.0), floorf(vis_bottom - ah - 6.0))
	if dialog_banner != null:
		var dw := float(dialog_banner.texture.get_width()) if dialog_banner.texture != null else 64.0
		var dh := float(dialog_banner.texture.get_height()) if dialog_banner.texture != null else 7.0
		dialog_banner.position = Vector2(floorf((vp_size.x - dw) * 0.5), floorf(vis_bottom - dh - 8.0))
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


func _build_crosshair_texture(cross_color: Color) -> ImageTexture:
	var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	for i in range(5):
		img.set_pixel(i, 2, cross_color)
		img.set_pixel(2, i, cross_color)
	return ImageTexture.create_from_image(img)


func _build_lockon_brackets_texture() -> ImageTexture:
	var img := Image.create(11, 11, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var white := Color(1.0, 1.0, 1.0, 1.0)
	for pt in [
		Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2),
		Vector2i(9, 1), Vector2i(8, 1), Vector2i(9, 2),
		Vector2i(1, 9), Vector2i(2, 9), Vector2i(1, 8),
		Vector2i(9, 9), Vector2i(8, 9), Vector2i(9, 8),
	]:
		img.set_pixel(pt.x, pt.y, white)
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
	if _is_aim_blocked:
		return Color(1.0, 0.32, 0.28, 1.0)
	return Color(1.0, 0.9, 0.3, 1.0) if _is_locked_on else Color(0.4, 1.0, 0.9, 1.0)


func _on_lockon_entered() -> void:
	lockon_entered_count += 1
	if lockon_chirp_enabled and lockon_audio_player != null:
		lockon_audio_player.play()


func _update_lockon_state() -> void:
	var now_locked: Array[String] = []
	var best_dynamic := {}
	var any_blocked := false
	var cur_node := _get_current_node()
	var vehicle_boxes: Array[Rect2] = traffic_manager.get_active_vehicle_boxes_xz() if traffic_manager != null else []

	if not is_title_visible() and not _is_album_open() and not _transition_active and cur_node != null and look_camera != null:
		var forward := (-look_camera.global_transform.basis.z).normalized()
		var max_angle_rad := deg_to_rad(photo_capture_angle_degrees / maxf(current_zoom * 0.85, 1.0))

		# 1. Core PhotoTargets (with true depth_map + vehicle occlusion!)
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
				if enable_depth_occlusion and photo_album.is_target_occluded(look_camera.global_position, sprite.global_position, cur_node, vehicle_boxes):
					any_blocked = true
				else:
					now_locked.append(target.target_id)

		# 2. Living-world dynamic subjects (Vehicles & Scheduled NPCs)
		if now_locked.is_empty():
			var dyn_candidates: Array[Dictionary] = []
			if traffic_manager != null:
				for v in traffic_manager.get_photographable_vehicles():
					v["subject_kind"] = "vehicle"
					dyn_candidates.append(v)
			if npc_manager != null:
				for npc in npc_manager.get_photographable_npcs():
					npc["subject_kind"] = "npc"
					dyn_candidates.append(npc)
			var best_ang := max_angle_rad
			for cand in dyn_candidates:
				var wpos: Vector3 = cand["world_position"]
				var delta_vec := wpos - look_camera.global_position
				var dist := delta_vec.length()
				if dist <= 0.1 or dist > 24.0:
					continue
				var ang := forward.angle_to(delta_vec / dist)
				if ang < best_ang:
					if enable_depth_occlusion and photo_album.is_target_occluded(look_camera.global_position, wpos, cur_node, []):
						any_blocked = true
					else:
						best_ang = ang
						best_dynamic = cand

	for tid in now_locked:
		if tid not in _locked_target_ids:
			_on_lockon_entered()
	if not best_dynamic.is_empty() and _locked_dynamic_subject.get("id", "") != best_dynamic.get("id", ""):
		_on_lockon_entered()

	var was_locked := _is_locked_on
	_locked_target_ids = now_locked
	_locked_dynamic_subject = best_dynamic
	_is_locked_on = (not now_locked.is_empty()) or (not best_dynamic.is_empty())
	_is_aim_blocked = (not _is_locked_on) and any_blocked

	if crosshair_sprite != null:
		if _is_locked_on:
			crosshair_sprite.texture = _crosshair_tex_yellow
		elif _is_aim_blocked:
			crosshair_sprite.texture = _crosshair_tex_blocked
		else:
			crosshair_sprite.texture = _crosshair_tex_cyan
	if lockon_brackets != null:
		lockon_brackets.visible = _is_locked_on
		if _is_locked_on and not was_locked:
			_bracket_pulse_timer = 0.0
			_bracket_pulse_dim = false
			lockon_brackets.modulate = Color(1.0, 0.9, 0.3, 1.0)
	if character_sprite != null and character_sprite.has_method("set_ready_locked_on"):
		character_sprite.set_ready_locked_on(_is_locked_on)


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
		var is_two_frame := (target.texture != null and target.texture.resource_path.begins_with("res://assets/sprites/target_"))
		sprite.hframes = 2 if is_two_frame else 1
		sprite.frame = 0
		sprite.position = target.world_position
		sprite.centered = true
		sprite.pixel_size = 0.044
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.shaded = false
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		photo_targets_root.add_child(sprite)
		_photo_target_entries.append({
			"target": target,
			"sprite": sprite,
			"timer": 0.0,
			"is_neon": (target.target_id == "neon_sign"),
			"flicker_active": false,
		})


func _rebuild_exit_markers() -> void:
	_exit_marker_entries.clear()
	if exit_markers_root == null:
		return
	for child in exit_markers_root.get_children():
		exit_markers_root.remove_child(child)
		child.queue_free()
	var cur_node := _get_current_node()
	if cur_node == null or cur_node.exits.is_empty():
		return

	for ex in cur_node.exits:
		if ex == null:
			continue
		var sp := Sprite3D.new()
		var is_door := (ex.exit_type == NodeExit.ExitType.DOOR_PORTAL)
		sp.texture = _build_exit_chevron_texture(is_door)
		sp.pixel_size = 0.042
		sp.position = Vector3(ex.trigger_position_local.x, ground_y + 0.35, ex.trigger_position_local.z)
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.shaded = false
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		exit_markers_root.add_child(sp)
		_exit_marker_entries.append({"sprite": sp, "exit": ex, "base_y": ground_y + 0.35, "t": randf() * TAU})


func _build_exit_chevron_texture(is_door: bool) -> ImageTexture:
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var border := Color8(22, 18, 34, 255)
	var fill := Color8(255, 206, 82, 255) if is_door else Color8(88, 240, 224, 255)
	for y in range(1, 11):
		for x in range(1, 11):
			var d := absi(x - 5) + absi(y - 5)
			if d <= 3:
				img.set_pixel(x, y, fill)
			elif d == 4:
				img.set_pixel(x, y, border)
	return ImageTexture.create_from_image(img)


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


func _refresh_ambient_props_visibility() -> void:
	if ambient_props_root == null:
		return
	var cur_node := _get_current_node()
	var active_node_id := cur_node.node_id if cur_node != null else ""
	for child in ambient_props_root.get_children():
		if child is Node3D:
			var prop_node_id := str(child.get_meta("node_id", ""))
			child.visible = (active_node_id != "") and (prop_node_id == active_node_id)


func _get_viewport_screen_metrics() -> Dictionary:
	var target_disp := hud_display if hud_display != null else viewport_display
	var target_vp := hud_sub_viewport if hud_sub_viewport != null else sub_viewport
	if target_disp == null or target_vp == null:
		return {"scale": 1.0, "crop": Vector2.ZERO, "origin": Vector2.ZERO}
	var rect_size := target_disp.size
	var vp_size := Vector2(target_vp.size)
	var scale_factor := 1.0
	var crop_offset := Vector2.ZERO
	if rect_size.x > 0.0 and rect_size.y > 0.0 and vp_size.x > 0.0 and vp_size.y > 0.0:
		scale_factor = maxf(rect_size.x / vp_size.x, rect_size.y / vp_size.y)
		crop_offset = (vp_size * scale_factor - rect_size) * 0.5
	return {"scale": scale_factor, "crop": crop_offset, "origin": target_disp.global_position}


func _subviewport_pos_to_screen(sv_pos: Vector2) -> Vector2:
	var m := _get_viewport_screen_metrics()
	return Vector2(m["origin"]) + sv_pos * float(m["scale"]) - Vector2(m["crop"])


func get_shutter_hit_rect_screen() -> Rect2:
	if shutter_button == null:
		return Rect2()
	var m := _get_viewport_screen_metrics()
	var scale_factor := float(m["scale"])
	var center_screen := _subviewport_pos_to_screen(shutter_button.position)
	var hit_side_px := maxf(24.0 * scale_factor + 8.0, 48.0)
	return Rect2(center_screen - Vector2.ONE * (hit_side_px * 0.5), Vector2.ONE * hit_side_px)


func get_zoom_hit_rect_screen() -> Rect2:
	if zoom_button == null or not zoom_button.visible:
		return Rect2()
	var scale_factor := float(_get_viewport_screen_metrics()["scale"])
	var tex_sz := Vector2(zoom_button.texture.get_width(), zoom_button.texture.get_height()) if zoom_button.texture != null else Vector2(18.0, 7.0)
	var center_screen := _subviewport_pos_to_screen(zoom_button.position + tex_sz * 0.5)
	var hit_size := Vector2(26.0 * scale_factor, 20.0 * scale_factor)
	return Rect2(center_screen - hit_size * 0.5, hit_size)


func get_album_hit_rect_screen() -> Rect2:
	if album_button == null or not album_button.visible:
		return Rect2()
	var scale_factor := float(_get_viewport_screen_metrics()["scale"])
	var tex_sz := Vector2(album_button.texture.get_width(), album_button.texture.get_height()) if album_button.texture != null else Vector2(32.0, 7.0)
	var center_screen := _subviewport_pos_to_screen(album_button.position + tex_sz * 0.5)
	var hit_size := Vector2(44.0 * scale_factor, 20.0 * scale_factor)
	return Rect2(center_screen - hit_size * 0.5, hit_size)


func _on_shutter_pressed() -> Array[String]:
	var captured_now: Array[String] = []
	if _transition_active:
		return captured_now

	if flash_rect != null:
		flash_rect.visible = true
		_shutter_flash_frames_left = 1
	if shutter_button != null:
		shutter_button.frame = 1
		_shutter_press_frames_left = maxi(shutter_press_min_frames, 1)
	if character_sprite != null and character_sprite.has_method("trigger_shutter_recoil"):
		character_sprite.trigger_shutter_recoil()
	shutter_played_count += 1
	if shutter_audio_player != null:
		shutter_audio_player.play()

	var cur_node := _get_current_node()
	if cur_node == null or look_camera == null:
		return captured_now

	var vehicle_boxes: Array[Rect2] = traffic_manager.get_active_vehicle_boxes_xz() if traffic_manager != null else []
	var forward := (-look_camera.global_transform.basis.z).normalized()
	var max_angle_rad := deg_to_rad(photo_capture_angle_degrees / maxf(current_zoom * 0.85, 1.0))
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
		if forward.angle_to(delta_vec / dist) < max_angle_rad:
			if enable_depth_occlusion and photo_album.is_target_occluded(look_camera.global_position, sprite.global_position, cur_node, vehicle_boxes):
				continue
			matched.append({"target": target, "sprite": sprite, "dist": dist})

	var time_str := world_simulation.formatted_time() if world_simulation != null else "10:30 AM"
	var weather_str := world_simulation.weather_name() if world_simulation != null else "Clear"
	var is_night := world_simulation.is_night() if world_simulation != null else false
	var is_rain := (world_simulation != null and world_simulation.current_weather == WorldSimulation.Weather.RAIN)

	if matched.is_empty():
		# Check if locked onto a moving vehicle or scheduled NPC!
		if not _locked_dynamic_subject.is_empty():
			var rec := photo_album.record_capture(
				sub_viewport,
				str(_locked_dynamic_subject.get("id", "dynamic")),
				str(_locked_dynamic_subject.get("name", "Street Subject")),
				cur_node, time_str, weather_str, current_zoom, is_night, is_rain,
				str(_locked_dynamic_subject.get("subject_kind", "dynamic"))
			)
			capture_chime_played_count += 1
			if capture_audio_player != null:
				capture_audio_player.play()
			_update_album_button_texture()
			var label := str(rec.get("subject_name", "Captured!"))
			if not str(rec.get("mission_tag", "")).is_empty():
				label += " [" + str(rec["mission_tag"]) + "]"
			_show_dialog_banner(label, 2.5)
			if save_on_capture:
				save_progress()
		elif _is_aim_blocked:
			_show_dialog_banner("Shot Blocked by Obstacle!", 1.8)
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

	var nt: PhotoTarget = nearest_entry["target"]
	var alb_rec := photo_album.record_capture(
		sub_viewport, nt.target_id, nt.target_id.capitalize().replace("_", " "),
		cur_node, time_str, weather_str, current_zoom, is_night, is_rain, "target"
	)
	_update_album_button_texture()
	if not str(alb_rec.get("mission_tag", "")).is_empty():
		_show_dialog_banner("Mission: " + str(alb_rec["mission_tag"]) + "!", 2.5)

	if save_on_capture:
		save_progress()

	if capture_sparkle != null:
		var nearest_sprite: Sprite3D = nearest_entry["sprite"]
		var projected := look_camera.unproject_position(nearest_sprite.global_position)
		var hud_scale := Vector2(hud_sub_viewport.size) / Vector2(maxi(sub_viewport.size.x, 1), maxi(sub_viewport.size.y, 1))
		var hud_proj := projected * hud_scale
		var vp_size := Vector2(hud_sub_viewport.size)
		capture_sparkle.position = Vector2(
			clampf(roundf(hud_proj.x), 8.0, vp_size.x - 8.0),
			clampf(roundf(hud_proj.y), 8.0, vp_size.y - 8.0)
		)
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
	_update_minimap_hud()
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


func _show_dialog_banner(text: String, duration_s: float) -> void:
	if dialog_banner == null:
		return
	dialog_banner.texture = _build_bitmap_text_texture(text, Color8(255, 246, 200, 255))
	dialog_banner.visible = true
	_dialog_remaining_s = duration_s
	_sync_ui_safe_positions()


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


func _setup_ambient_prop_animations() -> void:
	_ambient_prop_entries.clear()
	if ambient_props_root == null:
		return
	var lo := minf(lamp_flicker_min_seconds, lamp_flicker_max_seconds)
	var hi := maxf(lamp_flicker_min_seconds, lamp_flicker_max_seconds)
	for child in ambient_props_root.get_children():
		if not (child is Sprite3D):
			continue
		var sp := child as Sprite3D
		var tex_path := sp.texture.resource_path if sp.texture != null else ""
		var kind := "marker"
		if tex_path.ends_with("prop_bush.png") or sp.name.contains("Bush"):
			kind = "bush"
			sp.hframes = 2
			sp.frame = 0
		elif tex_path.ends_with("prop_lamp.png") or sp.name.contains("Lamp"):
			kind = "lamp"
			sp.hframes = 2
			sp.frame = 0
		else:
			sp.hframes = 1
			sp.frame = 0
		_ambient_prop_entries.append({
			"sprite": sp,
			"kind": kind,
			"timer": 0.0,
			"cooldown": _anim_rng.randf_range(maxf(lo, 0.1), maxf(hi, 0.1)),
			"flickering": false,
		})


func _process_detail_animations(delta: float) -> void:
	if shutter_button != null and shutter_button.frame == 1 and not _shutter_pressed_active:
		if _shutter_press_frames_left > 0:
			_shutter_press_frames_left -= 1
		else:
			shutter_button.frame = 0

	if is_title_visible():
		return

	if photo_hud != null:
		if _completion_remaining_s > 0.0:
			_hud_pop_active = false
			photo_hud.scale = Vector2.ONE
		elif _hud_pop_active:
			var fdur := maxf(hud_pop_frame_seconds, 0.01)
			_hud_pop_elapsed_s += delta
			if _hud_pop_elapsed_s < fdur:
				photo_hud.scale = Vector2.ONE
			elif _hud_pop_elapsed_s < fdur * 2.0:
				photo_hud.scale = Vector2(1.25, 1.25)
			elif _hud_pop_elapsed_s < fdur * 3.0:
				photo_hud.scale = Vector2.ONE
			else:
				_hud_pop_active = false
				photo_hud.scale = Vector2.ONE

	if lockon_brackets != null and lockon_brackets.visible:
		var bdur := maxf(bracket_pulse_frame_seconds, 0.02)
		_bracket_pulse_timer += delta
		if _bracket_pulse_timer >= bdur:
			_bracket_pulse_timer = fmod(_bracket_pulse_timer, bdur)
			_bracket_pulse_dim = not _bracket_pulse_dim
			lockon_brackets.modulate = Color(1.0, 0.7, 0.2, 1.0) if _bracket_pulse_dim else Color(1.0, 0.9, 0.3, 1.0)

	# Bob exit beacons gently
	for em in _exit_marker_entries:
		var sp: Sprite3D = em["sprite"]
		if sp.visible:
			var t := float(em["t"]) + delta * 3.0
			em["t"] = t
			sp.position.y = float(em["base_y"]) + sin(t) * 0.06

	if _transition_active:
		return

	var wind_mult := world_simulation.wind_strength if (world_simulation != null and not (_get_current_node() != null and _get_current_node().is_indoor)) else 1.0
	var target_dur := maxf(target_idle_frame_seconds / wind_mult, 0.2)
	var neon_int := maxf(neon_flicker_interval_seconds, 0.1)
	var neon_dur := maxf(neon_flicker_duration_seconds, 0.02)
	for entry in _photo_target_entries:
		var sprite: Sprite3D = entry["sprite"]
		if not sprite.visible or sprite.hframes < 2:
			continue
		var t := float(entry["timer"]) + delta
		if bool(entry["is_neon"]):
			if bool(entry["flicker_active"]):
				if t >= neon_dur:
					entry["flicker_active"] = false
					entry["timer"] = 0.0
					sprite.frame = 0
				else:
					entry["timer"] = t
			else:
				if t >= neon_int:
					entry["flicker_active"] = true
					entry["timer"] = 0.0
					sprite.frame = 1
				else:
					entry["timer"] = t
		else:
			if t >= target_dur:
				t = fmod(t, target_dur)
				sprite.frame = (sprite.frame + 1) % sprite.hframes
			entry["timer"] = t

	var bush_dur := maxf(bush_sway_frame_seconds / wind_mult, 0.25)
	var lamp_dur := maxf(lamp_flicker_frame_seconds, 0.05)
	var lo := minf(lamp_flicker_min_seconds, lamp_flicker_max_seconds)
	var hi := maxf(lamp_flicker_min_seconds, lamp_flicker_max_seconds)
	for prop in _ambient_prop_entries:
		var sp: Sprite3D = prop["sprite"]
		if not sp.visible or sp.hframes < 2:
			continue
		var kind: String = prop["kind"]
		if kind == "bush":
			var pt := float(prop["timer"]) + delta
			if pt >= bush_dur:
				pt = fmod(pt, bush_dur)
				sp.frame = (sp.frame + 1) % sp.hframes
			prop["timer"] = pt
		elif kind == "lamp":
			if bool(prop["flickering"]):
				var lt := float(prop["timer"]) + delta
				if lt >= lamp_dur:
					prop["flickering"] = false
					prop["timer"] = 0.0
					sp.frame = 0
					prop["cooldown"] = _anim_rng.randf_range(maxf(lo, 0.1), maxf(hi, 0.1))
				else:
					prop["timer"] = lt
			else:
				var cd := float(prop["cooldown"]) - delta
				if cd <= 0.0:
					if _anim_rng.randf() < lamp_flicker_probability:
						prop["flickering"] = true
						prop["timer"] = 0.0
						sp.frame = 1
					else:
						prop["cooldown"] = _anim_rng.randf_range(maxf(lo, 0.1), maxf(hi, 0.1))
				else:
					prop["cooldown"] = cd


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
		if counts.x > _last_hud_captured_count and _completion_remaining_s <= 0.0:
			_hud_pop_active = true
			_hud_pop_elapsed_s = 0.0
			photo_hud.scale = Vector2.ONE
		elif counts.x < _last_hud_captured_count:
			_hud_pop_active = false
			photo_hud.scale = Vector2.ONE
		_last_hud_captured_count = counts.x

		var text := "Photos: %d/%d" % [counts.x, counts.y]
		var fg := Color8(255, 252, 238, 255)
		if _completion_remaining_s > 0.0:
			_hud_pop_active = false
			photo_hud.scale = Vector2.ONE
			if _banner_mode == 2:
				text = "District Complete!"
				fg = Color8(255, 224, 96, 255)
			elif _banner_mode == 1:
				text = "Area Complete!"
				fg = Color8(102, 255, 230, 255)
		if text != _hud_text_current or photo_hud.texture == null:
			_hud_text_current = text
			photo_hud.texture = _build_bitmap_text_texture(text, fg)

	if node_hud != null:
		var cur_node := _get_current_node()
		if _node_banner_remaining_s > 0.0 and cur_node != null and not _nodes.is_empty():
			var node_counts := _get_node_photography_progress(cur_node.node_id)
			var ntext := "%s (%d/%d)" % [cur_node.display_name, node_counts.x, node_counts.y]
			if ntext != _node_hud_text_current or node_hud.texture == null:
				_node_hud_text_current = ntext
				node_hud.texture = _build_bitmap_text_texture(ntext, Color8(224, 236, 255, 255))
			node_hud.visible = true
		else:
			node_hud.visible = false
			_node_hud_text_current = ""


func _update_sim_status_hud() -> void:
	if sim_status_hud == null or world_simulation == null:
		return
	var cur := _get_current_node()
	var loc := cur.street_name if (cur != null and not cur.street_name.is_empty()) else (cur.display_name if cur != null else "City")
	var txt := "%s | %s | %s" % [world_simulation.formatted_time(), world_simulation.weather_name(), loc]
	if txt != _sim_hud_text_current or sim_status_hud.texture == null:
		_sim_hud_text_current = txt
		sim_status_hud.texture = _build_bitmap_text_texture(txt, Color8(255, 248, 222, 255))
		_sync_ui_safe_positions()


func _update_zoom_button_texture() -> void:
	if zoom_button == null:
		return
	zoom_button.texture = _build_bitmap_text_texture("[%dX]" % int(round(current_zoom)), Color8(168, 255, 235, 255))
	_sync_ui_safe_positions()


func _update_album_button_texture() -> void:
	if album_button == null:
		return
	album_button.texture = _build_bitmap_text_texture("ALBUM:%d" % photo_album.entries.size(), Color8(255, 236, 178, 255))
	_sync_ui_safe_positions()


func _update_minimap_hud() -> void:
	if minimap_hud == null or _nodes.is_empty():
		return
	var w := 48
	var h := 44
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color8(14, 16, 24, 185))
	# Border
	for x in range(w):
		img.set_pixel(x, 0, Color8(72, 82, 108, 255))
		img.set_pixel(x, h - 1, Color8(72, 82, 108, 255))
	for y in range(h):
		img.set_pixel(0, y, Color8(72, 82, 108, 255))
		img.set_pixel(w - 1, y, Color8(72, 82, 108, 255))

	# Map world coordinates X in [-16..+28], Z in [-16..+28] into minimap
	var to_px := func(wp: Vector3) -> Vector2i:
		var mx := clampi(int(round(remap(wp.x, -16.0, 28.0, 5.0, float(w - 6)))), 3, w - 4)
		var my := clampi(int(round(remap(wp.z, -16.0, 28.0, 5.0, float(h - 6)))), 3, h - 4)
		return Vector2i(mx, my)

	# Draw street connections
	for n in _nodes:
		var p0: Vector2i = to_px.call(n.capture_position_world_m)
		for ex in n.exits:
			if ex == null or not _node_index_by_id.has(ex.target_node_id):
				continue
			var dst := _nodes[int(_node_index_by_id[ex.target_node_id])]
			var p1: Vector2i = to_px.call(dst.capture_position_world_m)
			var steps := maxi(absi(p1.x - p0.x), absi(p1.y - p0.y))
			for s in range(steps + 1):
				var t := float(s) / float(maxi(steps, 1))
				var lx := int(round(lerpf(float(p0.x), float(p1.x), t)))
				var ly := int(round(lerpf(float(p0.y), float(p1.y), t)))
				img.set_pixel(lx, ly, Color8(74, 86, 110, 255))

	# Draw nodes
	var cur := _get_current_node()
	for n in _nodes:
		var pt: Vector2i = to_px.call(n.capture_position_world_m)
		var nc := _get_node_photography_progress(n.node_id)
		var col := Color8(130, 148, 178, 255)
		if cur != null and n.node_id == cur.node_id:
			col = Color8(102, 255, 230, 255)
		elif nc.y > 0 and nc.x < nc.y:
			col = Color8(255, 210, 88, 255)
		elif n.is_indoor:
			col = Color8(224, 158, 96, 255)
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				img.set_pixel(pt.x + dx, pt.y + dy, col)

	minimap_hud.texture = ImageTexture.create_from_image(img)
	_sync_ui_safe_positions()


func _is_album_open() -> bool:
	return album_overlay != null and album_overlay.visible


func _set_album_open(open: bool) -> void:
	if album_overlay == null:
		return
	album_overlay.visible = open
	if open:
		if flash_rect != null:
			flash_rect.visible = false
			_shutter_flash_frames_left = 0
		_rebuild_album_overlay_ui()


func _rebuild_album_overlay_ui() -> void:
	if album_content == null:
		return
	for ch in album_content.get_children():
		album_content.remove_child(ch)
		ch.queue_free()

	var vp_size := Vector2(hud_sub_viewport.size) if hud_sub_viewport != null else Vector2(320.0, 180.0)
	var rect_size := hud_display.size if hud_display != null else vp_size
	var vis_left := 0.0
	var vis_top := 0.0
	if rect_size.x > 0.0 and rect_size.y > 0.0:
		var scale_factor := maxf(rect_size.x / vp_size.x, rect_size.y / vp_size.y)
		var crop_offset := (vp_size * scale_factor - rect_size) * 0.5
		vis_left = clampf(crop_offset.x / scale_factor, 0.0, vp_size.x * 0.45)
		vis_top = clampf(crop_offset.y / scale_factor, 0.0, vp_size.y * 0.45)
	var vis_right := vp_size.x - vis_left
	var vis_bottom := vp_size.y - vis_top

	var title_sp := Sprite2D.new()
	title_sp.centered = false
	title_sp.texture = _build_bitmap_text_texture("PHOTO ALBUM & MISSIONS (TAP TO CLOSE)", Color8(255, 236, 168, 255))
	title_sp.position = Vector2(floorf((vp_size.x - float(title_sp.texture.get_width())) * 0.5), ceilf(vis_top + 6.0))
	album_content.add_child(title_sp)

	var row_y := ceilf(vis_top + 38.0)
	var lbl_y := row_y + 24.0
	# Show last 4 saved snapshots across top row
	var total := photo_album.entries.size()
	var start_idx := maxi(total - 4, 0)
	var col_i := 0
	for i in range(start_idx, total):
		var ent: Dictionary = photo_album.entries[i]
		var x_pos := floorf(lerpf(vis_left + 44.0, vis_right - 44.0, float(col_i) / 3.0))
		var fpath := ProjectSettings.globalize_path(str(ent.get("file_path", "")))
		if FileAccess.file_exists(fpath):
			var img := Image.new()
			if img.load(fpath) == OK:
				var tex := ImageTexture.create_from_image(img)
				var sp := Sprite2D.new()
				sp.texture = tex
				sp.scale = Vector2(0.36, 0.36)
				sp.position = Vector2(x_pos, row_y)
				album_content.add_child(sp)
		var cap_lbl := Sprite2D.new()
		cap_lbl.centered = false
		cap_lbl.texture = _build_bitmap_text_texture(str(ent.get("subject_name", "Shot")).substr(0, 12), Color8(236, 244, 255, 255))
		cap_lbl.position = Vector2(floorf(x_pos - float(cap_lbl.texture.get_width()) * 0.5), lbl_y)
		album_content.add_child(cap_lbl)
		col_i += 1

	if total == 0:
		var empty_lbl := Sprite2D.new()
		empty_lbl.centered = false
		empty_lbl.texture = _build_bitmap_text_texture("No photos yet - snap targets, buses, or NPCs!", Color8(186, 198, 224, 255))
		empty_lbl.position = Vector2(floorf((vp_size.x - float(empty_lbl.texture.get_width())) * 0.5), row_y)
		album_content.add_child(empty_lbl)

	# Mission checklist positioned cleanly inside vis_bottom
	var missions := photo_album.get_mission_summary()
	var m_start_y := minf(lbl_y + 14.0, floorf(vis_bottom - float(missions.size()) * 11.0 - 6.0))
	for mi in range(missions.size()):
		var m: Dictionary = missions[mi]
		var mark := "[X] " if bool(m["done"]) else "[ ] "
		var col := Color8(108, 255, 180, 255) if bool(m["done"]) else Color8(220, 224, 236, 255)
		var m_sp := Sprite2D.new()
		m_sp.centered = false
		m_sp.texture = _build_bitmap_text_texture(mark + str(m["title"]), col)
		m_sp.position = Vector2(ceilf(vis_left + 16.0), m_start_y + float(mi) * 11.0)
		album_content.add_child(m_sp)


func _build_bitmap_text_texture(text: String, fg_color: Color, pixel_scale: int = 1) -> ImageTexture:
	if text.is_empty():
		return null
	var ps := maxi(pixel_scale, 1)
	var char_count := text.length()
	var advance := 4
	if ps == 1 and hud_display != null and hud_sub_viewport != null and hud_display.size.x > 0.0:
		var scale_factor := maxf(hud_display.size.x / float(hud_sub_viewport.size.x), hud_display.size.y / float(hud_sub_viewport.size.y))
		var vis_w := hud_display.size.x / scale_factor
		if float(char_count * 4 + 1) > vis_w - 8.0:
			advance = 3
	var inner_w := (char_count - 1) * advance + 3
	var w := inner_w * ps + 2
	var h := 5 * ps + 2
	var fg_mask := Image.create(w, h, false, Image.FORMAT_RGBA8)
	fg_mask.fill(Color(0, 0, 0, 0))
	var outline_col := Color8(22, 18, 34, 255)

	for i in range(char_count):
		var ch := text.substr(i, 1)
		var rows: Array = _HUD_GLYPHS_3X5.get(ch, _HUD_GLYPHS_3X5[" "])
		var x0 := i * advance
		for ry in range(5):
			var row_str: String = rows[ry]
			for rx in range(3):
				if row_str.substr(rx, 1) == "1":
					for sy in range(ps):
						for sx in range(ps):
							fg_mask.set_pixel(1 + (x0 + rx) * ps + sx, 1 + ry * ps + sy, fg_color)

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


func _serialize_captured_targets() -> Dictionary:
	var out := {}
	for node_key in captured_target_ids.keys():
		var arr: Array = captured_target_ids[node_key]
		var ids: Array[String] = []
		for item in arr:
			ids.append(str(item))
		out[str(node_key)] = ids
	return out


func save_progress() -> bool:
	if save_path.is_empty():
		push_error("Save failed: save_path is empty.")
		return false
	var cur := _get_current_node()
	var payload := {
		"version": 2,
		"captured": _serialize_captured_targets(),
		"album": photo_album.serialize(),
		"time_hours": world_simulation.time_of_day_hours if world_simulation != null else 10.5,
		"weather": int(world_simulation.current_weather) if world_simulation != null else 0,
		"current_node_id": cur.node_id if cur != null else "",
	}
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_error("Failed to open save file for writing (%s): %s" % [save_path, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify(payload))
	file.flush()
	file.close()
	return true


func _delete_save_file() -> void:
	if save_path.is_empty() or not FileAccess.file_exists(save_path):
		return
	var abs_path := ProjectSettings.globalize_path(save_path)
	var err := DirAccess.remove_absolute(abs_path)
	if err != OK:
		push_error("Failed deleting save file %s: %s" % [save_path, error_string(err)])


func _try_parse_save_dict() -> Dictionary:
	if save_path.is_empty() or not FileAccess.file_exists(save_path):
		return {}
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		push_error("Failed reading save file %s: %s" % [save_path, error_string(FileAccess.get_open_error())])
		_delete_save_file()
		return {}
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		_delete_save_file()
		return {}
	var data: Dictionary = json.data
	var ver_val = data.get("version", null)
	if not ((ver_val is int or ver_val is float) and (is_equal_approx(float(ver_val), 1.0) or is_equal_approx(float(ver_val), 2.0))):
		_delete_save_file()
		return {}
	var cap_val = data.get("captured", null)
	if not (cap_val is Dictionary):
		_delete_save_file()
		return {}
	var parsed_captured := {}
	for k in (cap_val as Dictionary).keys():
		if not (k is String) or not (cap_val[k] is Array):
			_delete_save_file()
			return {}
		var clean_ids: Array[String] = []
		for elem in cap_val[k]:
			if not (elem is String):
				_delete_save_file()
				return {}
			clean_ids.append(elem)
		parsed_captured[k] = clean_ids
	return {
		"version": int(ver_val),
		"captured": parsed_captured,
		"album": data.get("album", {}) if data.get("album", {}) is Dictionary else {},
		"time_hours": float(data.get("time_hours", 10.5)),
		"weather": int(data.get("weather", 0)),
		"current_node_id": str(data.get("current_node_id", "")),
	}


func has_valid_save() -> bool:
	return not _try_parse_save_dict().is_empty()


func _load_save() -> bool:
	var parsed := _try_parse_save_dict()
	if parsed.is_empty():
		captured_target_ids.clear()
		photo_album.clear()
		_last_hud_captured_count = 0
		return false
	captured_target_ids = parsed["captured"]
	photo_album.deserialize(parsed["album"])
	if world_simulation != null and int(parsed["version"]) >= 2:
		world_simulation.set_time_hours(float(parsed["time_hours"]))
		world_simulation.set_weather(clampi(int(parsed["weather"]), 0, 3) as WorldSimulation.Weather, true)
	_last_hud_captured_count = _get_photography_progress().x
	_update_album_button_texture()
	return true


func _get_resume_node_index() -> int:
	if _nodes.is_empty():
		return 0
	var parsed := _try_parse_save_dict()
	var saved_nid := str(parsed.get("current_node_id", ""))
	if not saved_nid.is_empty() and _node_index_by_id.has(saved_nid):
		return int(_node_index_by_id[saved_nid])
	var base_idx := clampi(starting_node_index, 0, _nodes.size() - 1)
	var highest_idx := -1
	for i in range(_nodes.size()):
		var nid := _nodes[i].node_id
		if captured_target_ids.has(nid) and (captured_target_ids[nid] as Array).size() > 0:
			highest_idx = i
	return highest_idx if highest_idx >= 0 else base_idx


func reset_progress() -> void:
	captured_target_ids.clear()
	photo_album.clear()
	_delete_save_file()
	_locked_target_ids.clear()
	_locked_dynamic_subject.clear()
	_is_locked_on = false
	_banner_mode = 0
	_completion_remaining_s = 0.0
	_sparkle_active = false
	_sparkle_grid_active = false
	_sparkle_elapsed_s = 0.0
	_sparkle_grid_elapsed_s = 0.0
	current_zoom = 1.0
	_update_zoom_button_texture()
	_update_album_button_texture()
	if world_simulation != null:
		world_simulation.set_time_hours(world_simulation.start_hour)
		world_simulation.set_weather(WorldSimulation.Weather.CLEAR, true)
	if capture_sparkle != null:
		capture_sparkle.visible = false
		capture_sparkle.frame = 0
	if corridor_sparkle_grid != null:
		for child in corridor_sparkle_grid.get_children():
			if child is Sprite2D:
				child.visible = false
				child.frame = 0
	if _nodes.is_empty():
		_refresh_photo_targets_visibility()
		_refresh_ambient_props_visibility()
		_update_photo_hud()
		_update_lockon_state()
		return

	var target_idx := clampi(starting_node_index, 0, _nodes.size() - 1)
	_refresh_photo_targets_visibility()
	_refresh_ambient_props_visibility()
	_update_photo_hud()
	_update_lockon_state()

	_transition_active = true
	_transition_elapsed = 0.0
	_transition_phase = 0
	_transition_dir = -1
	_transition_target_node_idx = target_idx
	_transition_reset_spawn = true
	_transition_force_flash = true
	_transition_frames = 0
	_prev_snapshot_tex = null
	_gesture_active = false
	_gesture_is_drag = false
	_gesture_touch_index = -1
	_shutter_pressed_active = false
	if shutter_button != null:
		shutter_button.frame = 0
	if character_sprite != null:
		character_sprite.state = character_sprite.State.TRANSITIONING
		character_sprite.visible = true
	_set_transition_overlay(0, null)


func is_title_visible() -> bool:
	return title_layer != null and title_layer.visible


func _setup_title_screen() -> void:
	if title_logo != null:
		if title_logo.texture == null:
			title_logo.texture = _build_bitmap_text_texture("GRX CITY", Color8(255, 252, 238, 255), 3)
		if title_logo.texture != null:
			title_logo.centered = false
			title_logo.position = Vector2(
				floorf((320.0 - float(title_logo.texture.get_width())) * 0.5),
				floorf(52.0 - float(title_logo.texture.get_height()) * 0.5)
			)
	if title_confirm_label != null:
		if title_confirm_label.texture == null:
			title_confirm_label.texture = _build_bitmap_text_texture("Erase save?", Color8(255, 252, 238, 255), 1)
		if title_confirm_label.texture != null:
			title_confirm_label.centered = false
			title_confirm_label.position = Vector2(
				floorf((320.0 - float(title_confirm_label.texture.get_width())) * 0.5),
				floorf(92.0 - float(title_confirm_label.texture.get_height()) * 0.5)
			)
	_title_confirm_active = false
	_title_pressed_button = ""
	if title_layer != null:
		title_layer.visible = show_title_on_start
	_refresh_title_buttons()


func _refresh_title_buttons() -> void:
	if title_layer == null or not title_layer.visible:
		return
	var save_exists := has_valid_save()
	if _title_confirm_active:
		if title_play_button != null:
			title_play_button.visible = false
		if title_continue_button != null:
			title_continue_button.visible = false
		if title_new_game_button != null:
			title_new_game_button.visible = false
		if title_confirm_row != null:
			title_confirm_row.visible = true
	else:
		if title_confirm_row != null:
			title_confirm_row.visible = false
		if title_play_button != null:
			title_play_button.visible = true
		if title_continue_button != null:
			title_continue_button.visible = save_exists
		if title_new_game_button != null:
			title_new_game_button.visible = save_exists


func _dismiss_title_screen() -> void:
	_title_confirm_active = false
	_title_pressed_button = ""
	if title_layer != null:
		title_layer.visible = false
	_trigger_node_entry_banner()
	_update_lockon_state()


func _enter_game_at_node(node_idx: int) -> void:
	if not _nodes.is_empty():
		_current_node_idx = clampi(node_idx, 0, _nodes.size() - 1)
		var node := _get_current_node()
		if node != null:
			_apply_node_visuals(node)
			if character_sprite != null:
				character_sprite.position = Vector3(0.0, ground_y, -4.0)
				_update_camera_follow()
	_dismiss_title_screen()


func _on_title_button_activated(button_name: String) -> void:
	match button_name:
		"play":
			if has_valid_save() and _load_save():
				_enter_game_at_node(_get_resume_node_index())
			else:
				captured_target_ids.clear()
				photo_album.clear()
				_enter_game_at_node(starting_node_index)
		"continue":
			if _load_save():
				_enter_game_at_node(_get_resume_node_index())
			else:
				_refresh_title_buttons()
		"new_game":
			_title_confirm_active = true
			_refresh_title_buttons()
		"confirm_yes":
			reset_progress()
			_dismiss_title_screen()
		"confirm_no":
			_title_confirm_active = false
			_refresh_title_buttons()


func _title_button_sprite_for_name(button_name: String) -> Sprite2D:
	match button_name:
		"play": return title_play_button
		"continue": return title_continue_button
		"new_game": return title_new_game_button
		"confirm_yes": return title_confirm_yes_button
		"confirm_no": return title_confirm_no_button
	return null


func get_title_button_hit_rect_screen(button_name: String) -> Rect2:
	var btn := _title_button_sprite_for_name(button_name)
	if btn == null or not is_title_visible() or not btn.is_visible_in_tree():
		return Rect2()
	var scale_factor := float(_get_viewport_screen_metrics()["scale"])
	var tex_w := float(btn.texture.get_width()) if btn.texture != null else 48.0
	var center_screen := _subviewport_pos_to_screen(btn.position)
	var hit_size := Vector2(maxf(tex_w + 8.0, 48.0) * scale_factor, 24.0 * scale_factor)
	return Rect2(center_screen - hit_size * 0.5, hit_size)


func _hit_test_title_button(screen_pos: Vector2) -> String:
	var candidates := ["confirm_yes", "confirm_no"] if _title_confirm_active else ["play", "continue", "new_game"]
	for name in candidates:
		if get_title_button_hit_rect_screen(name).has_point(screen_pos):
			return name
	return ""


func _handle_title_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch_event := event as InputEventScreenTouch
		if touch_event.pressed:
			_title_pressed_button = _hit_test_title_button(touch_event.position)
		elif not _title_pressed_button.is_empty():
			var released := _hit_test_title_button(touch_event.position)
			var target_btn := _title_pressed_button
			_title_pressed_button = ""
			if released == target_btn:
				_on_title_button_activated(target_btn)
	elif event is InputEventMouseButton:
		var mouse_btn := event as InputEventMouseButton
		if mouse_btn.device != InputEvent.DEVICE_ID_EMULATION and mouse_btn.button_index == MOUSE_BUTTON_LEFT:
			if mouse_btn.pressed:
				_title_pressed_button = _hit_test_title_button(mouse_btn.position)
			elif not _title_pressed_button.is_empty():
				var released := _hit_test_title_button(mouse_btn.position)
				var target_btn := _title_pressed_button
				_title_pressed_button = ""
				if released == target_btn:
					_on_title_button_activated(target_btn)
