extends Sprite3D
## Discrete 2-frame idle bob for a stationary 3D pixel-art character.
## Snaps vertically by integer SubViewport pixel units (never smooth float lerp).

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

var _timer: float = 0.0
var _bob_active: bool = false
var _camera: Camera3D
var _sub_viewport: SubViewport


func _ready() -> void:
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	shaded = false
	_apply_bob_offset()


func configure_viewport_context(camera: Camera3D, sub_viewport: SubViewport) -> void:
	_camera = camera
	_sub_viewport = sub_viewport
	_apply_bob_offset()


func refresh_bob_scale() -> void:
	_apply_bob_offset()


func set_bob_frame(active: bool) -> void:
	_bob_active = active
	_apply_bob_offset()


func _process(delta: float) -> void:
	if idle_bob_period_seconds <= 0.0:
		return
	_timer += delta
	if _timer >= idle_bob_period_seconds:
		_timer = fmod(_timer, idle_bob_period_seconds)
		_bob_active = not _bob_active
		_apply_bob_offset()


func _apply_bob_offset() -> void:
	var sv_pixel_offset := idle_bob_pixels if _bob_active else 0
	if sv_pixel_offset == 0 or _camera == null or _sub_viewport == null or pixel_size <= 0.0:
		offset = base_offset_texels
		return

	var dist := maxf(position.distance_to(_camera.position), 0.01)
	var view_height_m := 2.0 * dist * tan(deg_to_rad(_camera.fov) * 0.5)
	var world_per_sv_px := view_height_m / float(maxi(_sub_viewport.size.y, 1))
	var texels_per_sv_px := world_per_sv_px / pixel_size
	offset = base_offset_texels + Vector2(0.0, float(sv_pixel_offset) * texels_per_sv_px)
