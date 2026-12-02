extends Node
## Slice 1 foundation controller:
## - Wires the 320x180 SubViewport into the full-screen CanvasLayer TextureRect.
## - Rotates Camera3D at the origin using smooth yaw/pitch Euler angles (zero roll).
## - Exposes all camera and pixel-art shader tuning parameters as exported vars.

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

@onready var sub_viewport: SubViewport = $SubViewport
@onready var look_camera: Camera3D = $SubViewport/LookCamera
@onready var character_sprite: Sprite3D = $SubViewport/CharacterSprite
@onready var viewport_display: TextureRect = $DisplayLayer/ViewportDisplay

var _target_yaw: float = 0.0
var _target_pitch: float = 0.0
var _current_yaw: float = 0.0
var _current_pitch: float = 0.0

var _is_mouse_dragging: bool = false
var _active_touch_index: int = -1


func _ready() -> void:
	# Enforce fixed 320x180 nearest-neighbour SubViewport and covered upscale on TextureRect.
	sub_viewport.size = Vector2i(320, 180)
	sub_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	sub_viewport.msaa_3d = Viewport.MSAA_DISABLED
	sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	viewport_display.texture = sub_viewport.get_texture()
	viewport_display.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	viewport_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	look_camera.position = Vector3.ZERO
	look_camera.rotation_order = EULER_ORDER_YXZ
	_sync_camera_fov()
	if character_sprite.has_method("configure_viewport_context"):
		character_sprite.configure_viewport_context(look_camera, sub_viewport)

	var max_pitch_rad := deg_to_rad(max_pitch_degrees)
	_target_yaw = deg_to_rad(initial_yaw_degrees)
	_target_pitch = clampf(deg_to_rad(initial_pitch_degrees), -max_pitch_rad, max_pitch_rad)
	_current_yaw = _target_yaw
	_current_pitch = _target_pitch
	_apply_camera_rotation()
	_sync_shader_params()


func _process(delta: float) -> void:
	var weight := 1.0 - exp(-look_smoothing * delta)
	_current_yaw = lerpf(_current_yaw, _target_yaw, weight)
	_current_pitch = lerpf(_current_pitch, _target_pitch, weight)
	_apply_camera_rotation()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch_event := event as InputEventScreenTouch
		if touch_event.pressed:
			if _active_touch_index == -1:
				_active_touch_index = touch_event.index
		elif touch_event.index == _active_touch_index:
			_active_touch_index = -1
	elif event is InputEventScreenDrag:
		var drag_event := event as InputEventScreenDrag
		if _active_touch_index == -1:
			_active_touch_index = drag_event.index
		if drag_event.index == _active_touch_index:
			_apply_look_drag(drag_event.relative)
	elif event is InputEventMouseButton:
		var mouse_btn := event as InputEventMouseButton
		if mouse_btn.device != InputEvent.DEVICE_ID_EMULATION and mouse_btn.button_index == MOUSE_BUTTON_LEFT:
			_is_mouse_dragging = mouse_btn.pressed
	elif event is InputEventMouseMotion:
		var mouse_motion := event as InputEventMouseMotion
		if mouse_motion.device != InputEvent.DEVICE_ID_EMULATION and (_is_mouse_dragging or (mouse_motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0):
			_apply_look_drag(mouse_motion.relative)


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


func _sync_shader_params() -> void:
	if not is_node_ready():
		return
	var mat := viewport_display.material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("palette_levels", palette_levels)
	mat.set_shader_parameter("dither_strength", dither_strength)
