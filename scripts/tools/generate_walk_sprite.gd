extends SceneTree
## Generates a 192x48 (6x32x48) 6-frame horizontal walk strip
## using the same palette and 1px dark outline as character_idle.png.
## Frame order:
##   0=contact-left, 1=passing-left, 2=high-left,
##   3=contact-right, 4=passing-right, 5=high-right.
## Right-facing 3/4 silhouette so flip_h=false faces right (+X) and flip_h=true faces left (-X).
##
## Run headlessly with:
##   godot --headless --path . --script res://scripts/tools/generate_walk_sprite.gd

const OUTPUT_PATH := "res://assets/sprites/character_walk.png"
const FRAME_W := 32
const FRAME_H := 48
const FRAME_COUNT := 6


func _init() -> void:
	var dir_err := DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path("res://assets/sprites")
	)
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		push_error("Failed to create assets/sprites directory: %s" % error_string(dir_err))
		quit(1)
		return

	var img := Image.create(FRAME_W * FRAME_COUNT, FRAME_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	for f in range(FRAME_COUNT):
		var frame_img := _build_walk_frame(f)
		img.blit_rect(frame_img, Rect2i(0, 0, FRAME_W, FRAME_H), Vector2i(f * FRAME_W, 0))

	var abs_path := ProjectSettings.globalize_path(OUTPUT_PATH)
	var save_err := img.save_png(abs_path)
	if save_err != OK:
		push_error("Failed to save walk sprite to %s: %s" % [abs_path, error_string(save_err)])
		quit(1)
		return

	print("Generated walk sprite strip: %s (%dx%d, %d frames)" % [OUTPUT_PATH, FRAME_W * FRAME_COUNT, FRAME_H, FRAME_COUNT])
	quit(0)


func _build_walk_frame(frame_idx: int) -> Image:
	var img := Image.create(FRAME_W, FRAME_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	# Codes: 0=empty, 1=skin, 2=cloak/jacket, 3=trousers/boots, 4=eye ink
	var grid: Array[PackedInt32Array] = []
	for _y in range(FRAME_H):
		var row := PackedInt32Array()
		row.resize(FRAME_W)
		row.fill(0)
		grid.append(row)

	var fill_rect := func(x0: int, y0: int, x1: int, y1: int, code: int) -> void:
		for yy in range(maxi(y0, 0), mini(y1 + 1, FRAME_H)):
			for xx in range(maxi(x0, 0), mini(x1 + 1, FRAME_W)):
				grid[yy][xx] = code

	# Contact (0, 3): +1px down; Passing (1, 4): 0px neutral; High (2, 5): -1px peak lift.
	var bob_y := 0
	if frame_idx == 0 or frame_idx == 3:
		bob_y = 1
	elif frame_idx == 2 or frame_idx == 5:
		bob_y = -1

	# Head / hood (right-facing 3/4 profile)
	fill_rect.call(12, 3 + bob_y, 19, 5 + bob_y, 2)    # Hood crown
	fill_rect.call(11, 6 + bob_y, 20, 12 + bob_y, 2)   # Hood back/side
	fill_rect.call(15, 6 + bob_y, 21, 12 + bob_y, 1)   # Face facing right (+X)
	fill_rect.call(13, 13 + bob_y, 18, 14 + bob_y, 1)  # Neck
	fill_rect.call(19, 8 + bob_y, 19, 9 + bob_y, 4)    # Eye

	# Torso (cloak/jacket)
	fill_rect.call(10, 15 + bob_y, 21, 18 + bob_y, 2)  # Shoulders
	fill_rect.call(10, 18 + bob_y, 21, 29 + bob_y, 2)  # Body

	match frame_idx:
		0:
			# Contact-left: left leg forward (+X), right leg trailing (-X)
			fill_rect.call(17, 30 + bob_y, 20, 41, 3)
			fill_rect.call(18, 42, 23, 46, 3)
			fill_rect.call(10, 30 + bob_y, 13, 41, 3)
			fill_rect.call(8, 42, 13, 46, 3)
			fill_rect.call(18, 18 + bob_y, 23, 24 + bob_y, 2)
			fill_rect.call(22, 24 + bob_y, 24, 26 + bob_y, 1)
			fill_rect.call(8, 18 + bob_y, 11, 25 + bob_y, 2)
			fill_rect.call(7, 25 + bob_y, 9, 27 + bob_y, 1)
		1:
			# Passing-left: left leg planted straight under hip, right leg passing (boot at y=41)
			fill_rect.call(14, 30, 17, 43, 3)
			fill_rect.call(14, 43, 19, 46, 3)
			fill_rect.call(15, 30, 19, 36, 3)
			fill_rect.call(18, 36, 21, 41, 3)
			fill_rect.call(13, 18, 17, 27, 2)
			fill_rect.call(14, 27, 17, 29, 1)
		2:
			# High-left: peak lift — push-off leg extended, trailing foot lifted high (boot bottom y=37)
			fill_rect.call(13, 29, 16, 43, 3) # Push-off support leg
			fill_rect.call(12, 43, 17, 46, 3) # Support boot anchored
			fill_rect.call(16, 29, 21, 34, 3) # High knee forward
			fill_rect.call(19, 34, 23, 37, 3) # High lifted boot (higher than passing y=41)
			fill_rect.call(9, 17, 12, 23, 2)  # Back arm swing
			fill_rect.call(8, 23, 10, 25, 1)
			fill_rect.call(19, 17, 22, 22, 2) # Front arm counter-swing
			fill_rect.call(21, 22, 23, 24, 1)
		3:
			# Contact-right: right leg forward (+X), left leg trailing (-X)
			fill_rect.call(16, 30 + bob_y, 20, 41, 3)
			fill_rect.call(17, 42, 22, 46, 3)
			fill_rect.call(11, 30 + bob_y, 14, 41, 3)
			fill_rect.call(9, 42, 13, 46, 3)
			fill_rect.call(8, 19 + bob_y, 12, 25 + bob_y, 2)
			fill_rect.call(7, 25 + bob_y, 9, 27 + bob_y, 1)
			fill_rect.call(19, 18 + bob_y, 22, 23 + bob_y, 2)
			fill_rect.call(21, 23 + bob_y, 23, 25 + bob_y, 1)
		4:
			# Passing-right: right leg planted straight, left leg passing behind (boot at y=41)
			fill_rect.call(14, 30, 17, 43, 3)
			fill_rect.call(14, 43, 19, 46, 3)
			fill_rect.call(12, 30, 15, 37, 3)
			fill_rect.call(10, 36, 13, 41, 3)
			fill_rect.call(12, 18, 16, 26, 2)
			fill_rect.call(13, 26, 15, 28, 1)
		5:
			# High-right: peak lift — right leg pushing off, trailing left foot lifted high (boot bottom y=37)
			fill_rect.call(15, 29, 18, 43, 3) # Support leg
			fill_rect.call(15, 43, 20, 46, 3) # Support boot anchored
			fill_rect.call(10, 29, 15, 34, 3) # Trailing knee lifted high
			fill_rect.call(8, 33, 12, 37, 3)  # High lifted trailing boot (higher than passing y=41)
			fill_rect.call(18, 17, 22, 23, 2) # Forward arm swing
			fill_rect.call(21, 23, 23, 25, 1)
			fill_rect.call(9, 17, 12, 22, 2)  # Back arm swing
			fill_rect.call(8, 22, 10, 24, 1)

	var palette := {
		1: Color8(232, 208, 176, 255), # Warm skin / hands
		2: Color8(198, 92, 52, 255),   # Rust cloak / jacket
		3: Color8(62, 78, 108, 255),   # Slate trousers / boots
		4: Color8(22, 18, 34, 255),    # Dark ink eye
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
