extends SceneTree
## Generates procedural 32x48 pixel-art character sprite sheets with a 1px dark outline,
## flat colors, and bottom-center pivot alignment (feet flush at y = 47):
##   character_idle.png  (192x48, 6 frames: 0..3 breathing [neutral, lift, neutral, lift], 4..5 blink)
##   character_ready.png (64x48, 2 frames: 0=neutral, 1=anticipation crouch/camera-ready)
##   character_turn.png  (64x48, 2 frames: 0=1px horizontal squash, 1=full-width mid-pivot)
##
## Run headlessly with:
##   godot --headless --path . --script res://scripts/tools/generate_character_sprite.gd

const IDLE_PATH := "res://assets/sprites/character_idle.png"
const READY_PATH := "res://assets/sprites/character_ready.png"
const TURN_PATH := "res://assets/sprites/character_turn.png"
const FRAME_W := 32
const FRAME_H := 48


func _init() -> void:
	var dir_err := DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path("res://assets/sprites")
	)
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		push_error("Failed to create assets/sprites directory: %s" % error_string(dir_err))
		quit(1)
		return

	var idle_frames: Array[Image] = [
		_build_idle_frame(0, 0), # 0: neutral, open eyes
		_build_idle_frame(-1, 0),# 1: 1px torso lift, open eyes
		_build_idle_frame(0, 0), # 2: neutral (identical to 0)
		_build_idle_frame(-1, 0),# 3: 1px torso lift (identical to 1)
		_build_idle_frame(0, 1), # 4: blink frame 0 (1px horizontal eye line)
		_build_idle_frame(0, 2), # 5: blink frame 1 (2px-wide 1px horizontal eye line)
	]
	if not _save_strip(IDLE_PATH, idle_frames):
		quit(1)
		return

	var ready_frames: Array[Image] = [
		_build_idle_frame(0, 0), # 0: neutral idle pose
		_build_ready_crouch_frame(), # 1: anticipation crouch + hands raised
	]
	if not _save_strip(READY_PATH, ready_frames):
		quit(1)
		return

	var turn_frames: Array[Image] = [
		_build_turn_squash_frame(), # 0: 1px horizontal squash
		_build_turn_pivot_frame(),  # 1: full width mid-pivot
	]
	if not _save_strip(TURN_PATH, turn_frames):
		quit(1)
		return

	quit(0)


func _save_strip(res_path: String, frames: Array[Image]) -> bool:
	var strip := Image.create(FRAME_W * frames.size(), FRAME_H, false, Image.FORMAT_RGBA8)
	strip.fill(Color(0, 0, 0, 0))
	for i in range(frames.size()):
		strip.blit_rect(frames[i], Rect2i(0, 0, FRAME_W, FRAME_H), Vector2i(i * FRAME_W, 0))
	var abs_path := ProjectSettings.globalize_path(res_path)
	var err := strip.save_png(abs_path)
	if err != OK:
		push_error("Failed to save character sprite to %s: %s" % [abs_path, error_string(err)])
		return false
	print("Generated character sprite: %s (%dx%d, %d frames)" % [res_path, FRAME_W * frames.size(), FRAME_H, frames.size()])
	return true


func _make_grid() -> Array[PackedInt32Array]:
	var grid: Array[PackedInt32Array] = []
	for _y in range(FRAME_H):
		var row := PackedInt32Array()
		row.resize(FRAME_W)
		row.fill(0)
		grid.append(row)
	return grid


func _fill_rect(grid: Array[PackedInt32Array], x0: int, y0: int, x1: int, y1: int, code: int) -> void:
	for yy in range(maxi(y0, 0), mini(y1 + 1, FRAME_H)):
		for xx in range(maxi(x0, 0), mini(x1 + 1, FRAME_W)):
			grid[yy][xx] = code


func _render_grid(grid: Array[PackedInt32Array]) -> Image:
	var img := Image.create(FRAME_W, FRAME_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var palette := {
		1: Color8(232, 208, 176, 255), # Warm skin / hands
		2: Color8(198, 92, 52, 255),   # Rust cloak / jacket
		3: Color8(62, 78, 108, 255),   # Slate trousers / boots
		4: Color8(22, 18, 34, 255),    # Dark ink eyes
	}
	var outline_col := Color8(22, 18, 34, 255)

	for y in range(FRAME_H):
		for x in range(FRAME_W):
			var code: int = grid[y][x]
			if code != 0:
				img.set_pixel(x, y, palette[code])
			else:
				var touches_body := (
					(x > 0 and grid[y][x - 1] != 0)
					or (x < FRAME_W - 1 and grid[y][x + 1] != 0)
					or (y > 0 and grid[y - 1][x] != 0)
					or (y < FRAME_H - 1 and grid[y + 1][x] != 0)
				)
				if touches_body:
					img.set_pixel(x, y, outline_col)
	return img


func _build_idle_frame(torso_dy: int, blink_stage: int) -> Image:
	var g := _make_grid()

	# Head / hood & face (shifts with torso_dy for breathing)
	_fill_rect(g, 12, 3 + torso_dy, 19, 5 + torso_dy, 2)   # Hood crown
	_fill_rect(g, 11, 6 + torso_dy, 20, 12 + torso_dy, 1)  # Face / head
	_fill_rect(g, 11, 6 + torso_dy, 12, 12 + torso_dy, 2)  # Hood left trim
	_fill_rect(g, 19, 6 + torso_dy, 20, 12 + torso_dy, 2)  # Hood right trim
	_fill_rect(g, 13, 13 + torso_dy, 18, 14 + torso_dy, 1) # Neck / chin

	# Eyes: open (1x2) or blink-closed (1px horizontal line)
	if blink_stage == 0:
		_fill_rect(g, 14, 8 + torso_dy, 14, 9 + torso_dy, 4)
		_fill_rect(g, 17, 8 + torso_dy, 17, 9 + torso_dy, 4)
	elif blink_stage == 1:
		g[9 + torso_dy][14] = 4
		g[9 + torso_dy][17] = 4
	else:
		_fill_rect(g, 13, 9 + torso_dy, 14, 9 + torso_dy, 4)
		_fill_rect(g, 17, 9 + torso_dy, 18, 9 + torso_dy, 4)

	# Cloak / jacket torso + sleeves
	_fill_rect(g, 9, 15 + torso_dy, 22, 18 + torso_dy, 2)  # Shoulders
	_fill_rect(g, 8, 18 + torso_dy, 23, 25 + torso_dy, 2)  # Upper torso & arms
	_fill_rect(g, 10, 26 + torso_dy, 21, 30, 2)            # Lower jacket hem meets waist
	_fill_rect(g, 8, 26 + torso_dy, 10, 28 + torso_dy, 1)  # Left hand
	_fill_rect(g, 21, 26 + torso_dy, 23, 28 + torso_dy, 1) # Right hand

	# Trousers & boots remain grounded at y = 31..46 (outline at y = 47)
	_fill_rect(g, 11, 31, 14, 43, 3) # Left leg
	_fill_rect(g, 17, 31, 20, 43, 3) # Right leg
	_fill_rect(g, 10, 44, 14, 46, 3) # Left boot
	_fill_rect(g, 17, 44, 21, 46, 3) # Right boot

	return _render_grid(g)


func _build_ready_crouch_frame() -> Image:
	var g := _make_grid()
	var dy := 1 # Crouch down 1px

	# Head / hood crouched 1px
	_fill_rect(g, 12, 3 + dy, 19, 5 + dy, 2)
	_fill_rect(g, 11, 6 + dy, 20, 12 + dy, 1)
	_fill_rect(g, 11, 6 + dy, 12, 12 + dy, 2)
	_fill_rect(g, 19, 6 + dy, 20, 12 + dy, 2)
	_fill_rect(g, 13, 13 + dy, 18, 14 + dy, 1)
	# Focused open eyes
	_fill_rect(g, 14, 8 + dy, 14, 9 + dy, 4)
	_fill_rect(g, 17, 8 + dy, 17, 9 + dy, 4)

	# Torso crouched 1px, arms/hands raised forward toward chest/camera level
	_fill_rect(g, 9, 15 + dy, 22, 18 + dy, 2)
	_fill_rect(g, 9, 18 + dy, 22, 26 + dy, 2)
	_fill_rect(g, 10, 27 + dy, 21, 31, 2)
	# Raised forearms & hands holding camera-ready stance
	_fill_rect(g, 8, 20 + dy, 10, 24 + dy, 2)
	_fill_rect(g, 21, 20 + dy, 23, 24 + dy, 2)
	_fill_rect(g, 10, 19 + dy, 12, 21 + dy, 1) # Left hand raised
	_fill_rect(g, 19, 19 + dy, 21, 21 + dy, 1) # Right hand raised
	_fill_rect(g, 13, 19 + dy, 18, 21 + dy, 3) # Camera body held at chest/eye anticipation

	# Slightly bent knees, boots anchored at y = 44..46
	_fill_rect(g, 10, 32, 14, 43, 3)
	_fill_rect(g, 17, 32, 21, 43, 3)
	_fill_rect(g, 9, 44, 14, 46, 3)
	_fill_rect(g, 17, 44, 22, 46, 3)

	return _render_grid(g)


func _build_turn_squash_frame() -> Image:
	var g := _make_grid()

	# 1px horizontal squash toward center X (narrower silhouette)
	_fill_rect(g, 13, 3, 18, 5, 2)   # Narrowed hood crown
	_fill_rect(g, 12, 6, 19, 12, 1)  # Narrowed face
	_fill_rect(g, 12, 6, 13, 12, 2)  # Hood left trim
	_fill_rect(g, 18, 6, 19, 12, 2)  # Hood right trim
	_fill_rect(g, 14, 13, 17, 14, 1) # Neck
	_fill_rect(g, 15, 8, 15, 9, 4)   # Eyes closer together
	_fill_rect(g, 17, 8, 17, 9, 4)

	# Narrowed cloak torso (1px tucked in on both sides)
	_fill_rect(g, 10, 15, 21, 18, 2)
	_fill_rect(g, 10, 18, 21, 26, 2)
	_fill_rect(g, 11, 26, 20, 30, 2)
	_fill_rect(g, 10, 26, 11, 28, 1)
	_fill_rect(g, 20, 26, 21, 28, 1)

	# Narrowed legs/boots
	_fill_rect(g, 12, 31, 15, 43, 3)
	_fill_rect(g, 16, 31, 19, 43, 3)
	_fill_rect(g, 11, 44, 15, 46, 3)
	_fill_rect(g, 16, 44, 20, 46, 3)

	return _render_grid(g)


func _build_turn_pivot_frame() -> Image:
	var g := _make_grid()

	# Full-width mid-pivot 3/4 pose (front-ish turn beat)
	_fill_rect(g, 12, 3, 19, 5, 2)
	_fill_rect(g, 11, 6, 20, 12, 1)
	_fill_rect(g, 11, 6, 12, 12, 2)
	_fill_rect(g, 19, 6, 20, 12, 2)
	_fill_rect(g, 13, 13, 18, 14, 1)
	_fill_rect(g, 14, 8, 14, 9, 4)
	_fill_rect(g, 18, 8, 18, 9, 4)

	# Full-width shoulders & swinging cloak mid-turn
	_fill_rect(g, 9, 15, 22, 18, 2)
	_fill_rect(g, 8, 18, 23, 25, 2)
	_fill_rect(g, 10, 26, 21, 30, 2)
	# Asymmetric arms mid-pivot
	_fill_rect(g, 8, 25, 10, 27, 1)
	_fill_rect(g, 20, 24, 22, 26, 1)

	# Staggered pivot feet
	_fill_rect(g, 11, 31, 14, 43, 3)
	_fill_rect(g, 17, 31, 20, 41, 3)
	_fill_rect(g, 10, 44, 14, 46, 3)
	_fill_rect(g, 17, 42, 21, 45, 3)

	return _render_grid(g)
