extends Sprite3D
## Ground-anchored 3D pixel-art character with IDLE (2-frame SubViewport-snapped bob)
## and WALKING (4-frame walk cycle with horizontal facing flip) states.

enum State { IDLE, WALKING, TRANSITIONING }

signal edge_crossed(direction: int)

@export_group("Walk Movement")
## Walking speed across the ground plane in world meters per second.
@export_range(0.5, 8.0, 0.1) var walk_speed: float = 2.5
## Distance threshold in meters to snap to the target and return to IDLE.
@export_range(0.02, 1.0, 0.01) var arrival_radius: float = 0.15
## Walk strip playback rate in frames per second (6.0 FPS => 1.67 m/cycle at 2.5 m/s).
@export_range(1.0, 24.0, 0.5) var walk_anim_fps: float = 6.0
## Horizontal X delta threshold before flipping left/right facing.
@export_range(0.0, 1.0, 0.01) var facing_epsilon: float = 0.05

@export_group("Idle Bob")
## Seconds between alternating the 2-frame idle pose.
@export_range(0.05, 5.0, 0.05) var idle_bob_period_seconds: float = 0.6
## Vertical offset on the second idle frame in integer SubViewport pixels (-1 = 1 px down).
@export_range(-8, 8, 1) var idle_bob_pixels: int = -1:
	set(value):
		idle_bob_pixels = value
		_apply_bob_offset()
## Base pivot offset in sprite texels; (0, 24) aligns bottom-center feet of a 32x48 sprite to origin.
@export var base_offset_texels: Vector2 = Vector2(0.0, 24.0):
	set(value):
		base_offset_texels = value
		_apply_bob_offset()

@export_group("Textures")
@export var idle_texture: Texture2D
@export var walk_texture: Texture2D

var state: State = State.IDLE
var _walk_target: Vector3 = Vector3.ZERO
var _bob_timer: float = 0.0
var _bob_active: bool = false
var _walk_anim_timer: float = 0.0

var _camera: Camera3D
var _sub_viewport: SubViewport
var _half_width_m: float = 8.0
var _edge_margin_m: float = 0.5
var _has_forward_exit: bool = false
var _has_back_exit: bool = false


func _ready() -> void:
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	shaded = false
	flip_v = false
	if idle_texture == null:
		idle_texture = texture
	_enter_idle()


func configure_viewport_context(camera: Camera3D, sub_viewport: SubViewport) -> void:
	_camera = camera
	_sub_viewport = sub_viewport
	_apply_bob_offset()


func refresh_bob_scale() -> void:
	_apply_bob_offset()


func set_bob_frame(active: bool) -> void:
	_bob_active = active
	_apply_bob_offset()


func set_walk_target(
	world_target: Vector3,
	ground_y: float,
	half_width_m: float = 8.0,
	edge_margin_m: float = 0.5,
	has_forward_exit: bool = false,
	has_back_exit: bool = false
) -> Vector3:
	if state == State.TRANSITIONING:
		return position

	_half_width_m = half_width_m
	_edge_margin_m = edge_margin_m
	_has_forward_exit = has_forward_exit
	_has_back_exit = has_back_exit

	# Keep existing Z projection behavior; bound world X to ±half_width_m.
	var horiz := Vector2(world_target.x, world_target.z)
	var min_x := -half_width_m if has_back_exit else -(half_width_m - edge_margin_m)
	var max_x := half_width_m if has_forward_exit else (half_width_m - edge_margin_m)
	var clamped_x := clampf(horiz.x, min_x, max_x)
	var clamped_target := Vector3(clamped_x, ground_y, horiz.y)

	# Update horizontal facing only on sideways motion; forward/back keeps current facing.
	if clamped_target.x < position.x - facing_epsilon:
		flip_h = true
	elif clamped_target.x > position.x + facing_epsilon:
		flip_h = false
	flip_v = false

	_walk_target = clamped_target
	if position.distance_to(_walk_target) <= arrival_radius:
		position = _walk_target
		_enter_idle()
	else:
		_enter_walking()
	return _walk_target


func enter_transitioning() -> void:
	state = State.TRANSITIONING
	_walk_anim_timer = 0.0
	# Freeze visibly on a grounded contact frame (0 or 2) for the pre-transition hold beat.
	if hframes == 4 and (frame == 1 or frame == 3):
		frame = (frame + 1) % 4
	offset = base_offset_texels


func prepare_idle_pose_hidden() -> void:
	_bob_timer = 0.0
	_bob_active = false
	frame = 0
	hframes = 1
	if idle_texture != null:
		texture = idle_texture
	offset = base_offset_texels


func finish_transition_at(new_pos: Vector3) -> void:
	visible = true
	position = new_pos
	_walk_target = new_pos
	_enter_idle()


func _process(delta: float) -> void:
	if state == State.TRANSITIONING:
		return
	if state == State.WALKING:
		_process_walking(delta)
	else:
		_process_idle(delta)


func _process_idle(delta: float) -> void:
	if idle_bob_period_seconds <= 0.0:
		return
	_bob_timer += delta
	if _bob_timer >= idle_bob_period_seconds:
		_bob_timer = fmod(_bob_timer, idle_bob_period_seconds)
		_bob_active = not _bob_active
		_apply_bob_offset()


func _process_walking(delta: float) -> void:
	var to_target := _walk_target - position
	var dist := to_target.length()
	var step := walk_speed * delta
	if dist <= arrival_radius or step >= dist:
		position = _walk_target
		_enter_idle()
		return

	position += (to_target / dist) * step

	var right_trigger := _half_width_m - _edge_margin_m
	var left_trigger := -(_half_width_m - _edge_margin_m)
	if _has_forward_exit and _walk_target.x >= right_trigger - 0.001 and position.x >= right_trigger:
		position.x = right_trigger
		enter_transitioning()
		edge_crossed.emit(1)
		return
	if _has_back_exit and _walk_target.x <= left_trigger + 0.001 and position.x <= left_trigger:
		position.x = left_trigger
		enter_transitioning()
		edge_crossed.emit(-1)
		return

	if walk_anim_fps > 0.0 and hframes > 1:
		var frame_duration := 1.0 / walk_anim_fps
		_walk_anim_timer += delta
		while _walk_anim_timer >= frame_duration:
			_walk_anim_timer -= frame_duration
			frame = (frame + 1) % hframes


func _enter_idle() -> void:
	state = State.IDLE
	_bob_timer = 0.0
	_bob_active = false
	frame = 0
	hframes = 1
	if idle_texture != null:
		texture = idle_texture
	_apply_bob_offset()


func _enter_walking() -> void:
	var was_walking := (state == State.WALKING)
	state = State.WALKING
	if not was_walking:
		_walk_anim_timer = 0.0
		frame = 0
	if walk_texture != null:
		texture = walk_texture
	hframes = 4
	offset = base_offset_texels


func _apply_bob_offset() -> void:
	if state != State.IDLE:
		offset = base_offset_texels
		return
	var sv_pixel_offset := idle_bob_pixels if _bob_active else 0
	if sv_pixel_offset == 0 or _camera == null or _sub_viewport == null or pixel_size <= 0.0:
		offset = base_offset_texels
		return

	var dist := maxf(position.distance_to(_camera.position), 0.01)
	var view_height_m := 2.0 * dist * tan(deg_to_rad(_camera.fov) * 0.5)
	var world_per_sv_px := view_height_m / float(maxi(_sub_viewport.size.y, 1))
	var texels_per_sv_px := world_per_sv_px / pixel_size
	offset = base_offset_texels + Vector2(0.0, float(sv_pixel_offset) * texels_per_sv_px)
