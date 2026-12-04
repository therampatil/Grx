extends Sprite3D
## Ground-anchored 3D pixel-art character with:
## - IDLE: 4-frame breathing loop (0..3) + SubViewport-snapped bob + periodic 2-frame blink (4..5)
## - READY: 2-frame anticipation loop while a photo target is locked on
## - WALKING: 6-frame walk cycle (9 fps default, 1.67 m/cycle stride) + 2-frame turn pivot on flip_h change
## - SHUTTER RECOIL: 1-frame +1 SubViewport px vertical jolt layered across states

enum State { IDLE, WALKING, TRANSITIONING }

signal edge_crossed(direction: int)
signal exit_triggered(exit_res: NodeExit)
signal blink_triggered(timestamp_s: float)

@export_group("Walk Movement")
## Walking speed across the ground plane in world meters per second.
@export_range(0.5, 8.0, 0.1) var walk_speed: float = 2.5
## Distance threshold in meters to snap to the target and return to IDLE.
@export_range(0.02, 1.0, 0.01) var arrival_radius: float = 0.15
## Walk strip playback rate in frames per second (9.0 FPS with 6 frames => 0.667 s/cycle, 1.67 m stride at 2.5 m/s).
@export_range(1.0, 24.0, 0.5) var walk_anim_fps: float = 9.0
## Horizontal X delta threshold before flipping left/right facing.
@export_range(0.0, 1.0, 0.01) var facing_epsilon: float = 0.05
## Seconds per frame of the 2-frame turn pivot when flip_h changes.
@export_range(0.01, 0.5, 0.01) var turn_pivot_frame_seconds: float = 0.05

@export_group("Idle Breathing & Bob")
## Seconds per frame for the 4-frame idle breathing cycle (frames 0..3).
@export_range(0.1, 3.0, 0.05) var idle_breathing_frame_seconds: float = 0.9
## Seconds between alternating the 2-frame idle bob offset.
@export_range(0.05, 5.0, 0.05) var idle_bob_period_seconds: float = 0.6
## Vertical offset on the second idle bob beat in integer SubViewport pixels (-1 = 1 px down).
@export_range(-8, 8, 1) var idle_bob_pixels: int = -1:
	set(value):
		idle_bob_pixels = value
		_apply_offset()
## Base pivot offset in sprite texels; (0, 24) aligns bottom-center feet of a 32x48 sprite to origin.
@export var base_offset_texels: Vector2 = Vector2(0.0, 24.0):
	set(value):
		base_offset_texels = value
		_apply_offset()

@export_group("Idle Blink")
## Minimum randomized delay (seconds) between idle blinks.
@export_range(0.5, 15.0, 0.1) var blink_interval_min_seconds: float = 3.0
## Maximum randomized delay (seconds) between idle blinks.
@export_range(0.5, 15.0, 0.1) var blink_interval_max_seconds: float = 5.0
## Duration of each of the 2 blink frames (seconds).
@export_range(0.02, 0.5, 0.01) var blink_frame_seconds: float = 0.1

@export_group("Ready & Shutter Recoil")
## Seconds per frame for the 2-frame locked-on ready anticipation loop.
@export_range(0.05, 2.0, 0.05) var ready_pose_frame_seconds: float = 0.3
## Vertical offset shift in SubViewport pixels applied on shutter press (+1 = +1 SV px).
@export_range(-4, 4, 1) var shutter_recoil_pixels: int = 1
## Number of rendered frames the shutter recoil remains active.
@export_range(1, 10, 1) var shutter_recoil_frames: int = 1

@export_group("Textures")
@export var idle_texture: Texture2D
@export var walk_texture: Texture2D
@export var ready_texture: Texture2D
@export var turn_texture: Texture2D

var state: State = State.IDLE
var _walk_target: Vector3 = Vector3.ZERO
var _bob_timer: float = 0.0
var _bob_active: bool = false
var _breath_timer: float = 0.0
var _breath_frame: int = 0
var _walk_anim_timer: float = 0.0

var _blink_rng := RandomNumberGenerator.new()
var _blink_cooldown: float = 4.0
var _blinking: bool = false
var _blink_stage: int = 0
var _blink_timer: float = 0.0
var _elapsed_time_s: float = 0.0
var blink_timestamps: Array[float] = []

var _ready_locked_on: bool = false
var _ready_timer: float = 0.0
var _ready_frame: int = 0

var _turning: bool = false
var _turn_timer: float = 0.0

var _recoil_active: bool = false
var _recoil_frames_left: int = 0

var _camera: Camera3D
var _sub_viewport: SubViewport
var _half_width_m: float = 8.0
var _edge_margin_m: float = 0.5
var _has_forward_exit: bool = false
var _has_back_exit: bool = false
var _use_bounds_xz: bool = false
var _walkable_bounds_xz: Rect2 = Rect2(-3.2, -6.8, 6.4, 5.6)
var _obstacle_boxes_xz: Array[Rect2] = []
var _node_exits: Array[NodeExit] = []
var _suppressed_exits: Array[NodeExit] = []
var _virtual_viewport_height: float = 180.0


func _ready() -> void:
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	shaded = false
	flip_v = false
	_blink_rng.randomize()
	if idle_texture == null:
		idle_texture = texture
	_schedule_next_blink()
	_enter_idle()


func configure_viewport_context(camera: Camera3D, sub_viewport: SubViewport, virtual_height_px: float = 180.0) -> void:
	_camera = camera
	_sub_viewport = sub_viewport
	_virtual_viewport_height = maxf(virtual_height_px, 1.0)
	_apply_offset()


func configure_node_navigation(bounds_xz: Rect2, obstacles_xz: Array[Rect2], exits: Array[NodeExit]) -> void:
	_use_bounds_xz = true
	_walkable_bounds_xz = bounds_xz
	_obstacle_boxes_xz = obstacles_xz
	_node_exits = exits


func update_dynamic_obstacles(obstacles_xz: Array[Rect2]) -> void:
	_obstacle_boxes_xz = obstacles_xz


func refresh_bob_scale() -> void:
	_apply_offset()


func set_bob_frame(active: bool) -> void:
	_bob_active = active
	_apply_offset()


func set_ready_locked_on(locked: bool) -> void:
	if _ready_locked_on == locked:
		return
	_ready_locked_on = locked
	if state == State.IDLE and not _turning:
		_sync_idle_or_ready_visuals(true)


func trigger_shutter_recoil() -> void:
	if state == State.TRANSITIONING or shutter_recoil_frames <= 0 or shutter_recoil_pixels == 0:
		return
	_recoil_active = true
	_recoil_frames_left = shutter_recoil_frames
	_apply_offset()


func is_turning() -> bool:
	return _turning


func is_blinking() -> bool:
	return _blinking


func is_ready_pose_active() -> bool:
	return state == State.IDLE and not _turning and _ready_locked_on and ready_texture != null


func is_recoil_active() -> bool:
	return _recoil_active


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

	# Keep existing Z projection behavior for legacy linear mode, or use full 2D XZ bounds in graph mode.
	var horiz := Vector2(world_target.x, world_target.z)
	var clamped_target: Vector3
	if _use_bounds_xz:
		var cx := clampf(horiz.x, _walkable_bounds_xz.position.x, _walkable_bounds_xz.position.x + _walkable_bounds_xz.size.x)
		var cz := clampf(horiz.y, _walkable_bounds_xz.position.y, _walkable_bounds_xz.position.y + _walkable_bounds_xz.size.y)
		var resolved := _resolve_obstacles_xz(Vector2(cx, cz), Vector2(position.x, position.z))
		clamped_target = Vector3(resolved.x, ground_y, resolved.y)
	else:
		var min_x := -half_width_m if has_back_exit else -(half_width_m - edge_margin_m)
		var max_x := half_width_m if has_forward_exit else (half_width_m - edge_margin_m)
		var clamped_x := clampf(horiz.x, min_x, max_x)
		clamped_target = Vector3(clamped_x, ground_y, horiz.y)

	# Update horizontal facing only on sideways motion; forward/back keeps current facing.
	var next_flip := flip_h
	if clamped_target.x < position.x - facing_epsilon:
		next_flip = true
	elif clamped_target.x > position.x + facing_epsilon:
		next_flip = false
	var flip_changed := (next_flip != flip_h)
	flip_h = next_flip
	flip_v = false

	_walk_target = clamped_target
	if position.distance_to(_walk_target) <= arrival_radius:
		position = _walk_target
		_enter_idle()
	elif flip_changed and turn_texture != null and turn_pivot_frame_seconds > 0.0:
		_enter_turn_then_walk()
	else:
		_enter_walking()
	return _walk_target


func enter_transitioning() -> void:
	state = State.TRANSITIONING
	_walk_anim_timer = 0.0
	_turning = false
	_turn_timer = 0.0
	_blinking = false
	_recoil_active = false
	_recoil_frames_left = 0
	# Freeze visibly on a grounded contact frame (0 or 3 in 6-frame walk; 0 or 2 in 4-frame).
	if hframes == 6:
		if frame == 1 or frame == 2:
			frame = 3
		elif frame == 4 or frame == 5:
			frame = 0
	elif hframes == 4 and (frame == 1 or frame == 3):
		frame = (frame + 1) % 4
	offset = base_offset_texels


func prepare_idle_pose_hidden() -> void:
	_bob_timer = 0.0
	_bob_active = false
	_breath_timer = 0.0
	_breath_frame = 0
	_blinking = false
	_turning = false
	_recoil_active = false
	_recoil_frames_left = 0
	if idle_texture != null:
		texture = idle_texture
	hframes = _get_idle_hframes()
	frame = 0
	offset = base_offset_texels


func finish_transition_at(new_pos: Vector3) -> void:
	visible = true
	position = new_pos
	_walk_target = new_pos
	_suppressed_exits.clear()
	var pos2 := Vector2(new_pos.x, new_pos.z)
	for ex in _node_exits:
		if ex != null and pos2.distance_to(Vector2(ex.trigger_position_local.x, ex.trigger_position_local.z)) <= ex.trigger_radius_m + 0.15:
			_suppressed_exits.append(ex)
	_enter_idle()


func _process(delta: float) -> void:
	_elapsed_time_s += delta
	_process_recoil()
	if state == State.TRANSITIONING:
		return
	if state == State.WALKING:
		_process_walking(delta)
	else:
		_process_idle(delta)


func _process_recoil() -> void:
	if _recoil_frames_left > 0:
		_recoil_frames_left -= 1
	elif _recoil_active:
		_recoil_active = false
		_apply_offset()


func _process_idle(delta: float) -> void:
	if idle_bob_period_seconds > 0.0:
		_bob_timer += delta
		if _bob_timer >= idle_bob_period_seconds:
			_bob_timer = fmod(_bob_timer, idle_bob_period_seconds)
			_bob_active = not _bob_active
			_apply_offset()

	if _ready_locked_on and ready_texture != null:
		_blinking = false
		if texture != ready_texture:
			_sync_idle_or_ready_visuals(true)
		if ready_pose_frame_seconds > 0.0:
			_ready_timer += delta
			while _ready_timer >= ready_pose_frame_seconds:
				_ready_timer -= ready_pose_frame_seconds
				_ready_frame = (_ready_frame + 1) % _get_tex_hframes(ready_texture, 2)
				frame = _ready_frame
		return

	if texture != idle_texture and idle_texture != null:
		_sync_idle_or_ready_visuals(false)

	# Breathing cycle (frames 0..3)
	var breath_count := mini(_get_idle_hframes(), 4)
	if idle_breathing_frame_seconds > 0.0 and breath_count > 1:
		_breath_timer += delta
		while _breath_timer >= idle_breathing_frame_seconds:
			_breath_timer -= idle_breathing_frame_seconds
			_breath_frame = (_breath_frame + 1) % breath_count
			if not _blinking:
				frame = _breath_frame

	# Periodic blink (frames 4..5) while IDLE and not locked on
	if _get_idle_hframes() >= 6:
		if _blinking:
			_blink_timer += delta
			var bdur := maxf(blink_frame_seconds, 0.01)
			if _blink_stage == 0 and _blink_timer >= bdur:
				_blink_stage = 1
				frame = 5
			elif _blink_stage == 1 and _blink_timer >= bdur * 2.0:
				_blinking = false
				_blink_stage = 0
				_blink_timer = 0.0
				frame = _breath_frame
				_schedule_next_blink()
		else:
			_blink_cooldown -= delta
			if _blink_cooldown <= 0.0:
				_blinking = true
				_blink_stage = 0
				_blink_timer = 0.0
				frame = 4
				blink_timestamps.append(_elapsed_time_s)
				blink_triggered.emit(_elapsed_time_s)


func _process_walking(delta: float) -> void:
	if _turning:
		_turn_timer += delta
		var pivot_dur := maxf(turn_pivot_frame_seconds, 0.01)
		if _turn_timer < pivot_dur:
			frame = 0
			return
		elif _turn_timer < pivot_dur * 2.0:
			frame = mini(1, hframes - 1)
			return
		else:
			_turning = false
			_turn_timer = 0.0
			if walk_texture != null:
				texture = walk_texture
			hframes = _get_tex_hframes(walk_texture, 6)
			frame = 0
			_walk_anim_timer = 0.0
			_apply_offset()

	var to_target := _walk_target - position
	var dist := to_target.length()
	var step := walk_speed * delta
	if dist <= arrival_radius or step >= dist:
		position = _walk_target
		_enter_idle()
		return

	var next_pos := position + (to_target / dist) * step
	if _use_bounds_xz and _is_inside_obstacle(Vector2(next_pos.x, next_pos.z)):
		# Yield/pause briefly when a moving vehicle occupies the path ahead without cancelling destination
		return
	position = next_pos

	if _use_bounds_xz and not _node_exits.is_empty():
		var pos2 := Vector2(position.x, position.z)
		for ex in _node_exits:
			if ex == null:
				continue
			var trig2 := Vector2(ex.trigger_position_local.x, ex.trigger_position_local.z)
			var dist_ex := pos2.distance_to(trig2)
			if ex in _suppressed_exits:
				if dist_ex > ex.trigger_radius_m + 0.25:
					_suppressed_exits.erase(ex)
				continue
			if dist_ex <= ex.trigger_radius_m:
				enter_transitioning()
				exit_triggered.emit(ex)
				return
	else:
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
	_turning = false
	_turn_timer = 0.0
	_bob_timer = 0.0
	_bob_active = false
	_breath_timer = 0.0
	_breath_frame = 0
	_blinking = false
	_blink_stage = 0
	_blink_timer = 0.0
	_ready_timer = 0.0
	_ready_frame = 0
	_schedule_next_blink()
	_sync_idle_or_ready_visuals(true)
	_apply_offset()


func _enter_walking() -> void:
	var was_walking := (state == State.WALKING) and not _turning
	state = State.WALKING
	_turning = false
	_blinking = false
	if not was_walking:
		_walk_anim_timer = 0.0
		frame = 0
	if walk_texture != null:
		texture = walk_texture
	hframes = _get_tex_hframes(walk_texture, 6)
	_apply_offset()


func _enter_turn_then_walk() -> void:
	state = State.WALKING
	_turning = true
	_turn_timer = 0.0
	_blinking = false
	_walk_anim_timer = 0.0
	if turn_texture != null:
		texture = turn_texture
	hframes = _get_tex_hframes(turn_texture, 2)
	frame = 0
	_apply_offset()


func _sync_idle_or_ready_visuals(reset_timer: bool) -> void:
	if _ready_locked_on and ready_texture != null:
		texture = ready_texture
		hframes = _get_tex_hframes(ready_texture, 2)
		if reset_timer:
			_ready_timer = 0.0
			_ready_frame = 0
		frame = clampi(_ready_frame, 0, hframes - 1)
	else:
		if idle_texture != null:
			texture = idle_texture
		hframes = _get_idle_hframes()
		if reset_timer:
			_breath_timer = 0.0
			_breath_frame = 0
		frame = clampi(_breath_frame, 0, hframes - 1)


func _schedule_next_blink() -> void:
	var lo := minf(blink_interval_min_seconds, blink_interval_max_seconds)
	var hi := maxf(blink_interval_min_seconds, blink_interval_max_seconds)
	_blink_cooldown = _blink_rng.randf_range(maxf(lo, 0.1), maxf(hi, 0.1))


func _get_idle_hframes() -> int:
	return _get_tex_hframes(idle_texture, 6)


func _get_tex_hframes(tex: Texture2D, fallback: int) -> int:
	if tex == null:
		return 1
	var w := tex.get_width()
	if w >= 32 and w % 32 == 0:
		return maxi(w / 32, 1)
	return fallback


func _apply_offset() -> void:
	if state == State.TRANSITIONING:
		offset = base_offset_texels
		return
	var sv_pixel_offset := 0
	if state == State.IDLE and not _turning and _bob_active:
		sv_pixel_offset += idle_bob_pixels
	if _recoil_active:
		sv_pixel_offset += shutter_recoil_pixels
	if sv_pixel_offset == 0 or _camera == null or _sub_viewport == null or pixel_size <= 0.0:
		offset = base_offset_texels
		return

	var dist := maxf(position.distance_to(_camera.position), 0.01)
	var view_height_m := 2.0 * dist * tan(deg_to_rad(_camera.fov) * 0.5)
	var denom := minf(float(maxi(_sub_viewport.size.y, 1)), _virtual_viewport_height)
	var world_per_sv_px := view_height_m / denom
	var texels_per_sv_px := world_per_sv_px / pixel_size
	offset = base_offset_texels + Vector2(0.0, float(sv_pixel_offset) * texels_per_sv_px)


func _is_inside_obstacle(pt: Vector2) -> bool:
	var pad := 0.28
	for r in _obstacle_boxes_xz:
		var expanded := r.grow(pad)
		if expanded.has_point(pt):
			return true
	return false


func _resolve_obstacles_xz(target_pt: Vector2, from_pt: Vector2) -> Vector2:
	if not _is_inside_obstacle(target_pt):
		return target_pt
	var dir := target_pt - from_pt
	var steps := 8
	for s in range(steps - 1, 0, -1):
		var candidate := from_pt + dir * (float(s) / float(steps))
		if not _is_inside_obstacle(candidate):
			return candidate
	return from_pt
