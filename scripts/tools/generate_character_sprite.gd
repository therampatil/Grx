extends SceneTree
## Generates a placeholder 32x48 pixel-art humanoid sprite with a 1px dark outline,
## flat colors, and bottom-center pivot alignment (feet flush at y = 47).
##
## Run headlessly with:
##   godot --headless --path . --script res://scripts/tools/generate_character_sprite.gd

const OUTPUT_PATH := "res://assets/sprites/character_idle.png"
const WIDTH := 32
const HEIGHT := 48


func _init() -> void:
	var dir_err := DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path("res://assets/sprites")
	)
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		push_error("Failed to create assets/sprites directory: %s" % error_string(dir_err))
		quit(1)
		return

	var img := _build_character_image()
	var abs_path := ProjectSettings.globalize_path(OUTPUT_PATH)
	var save_err := img.save_png(abs_path)
	if save_err != OK:
		push_error("Failed to save character sprite to %s: %s" % [abs_path, error_string(save_err)])
		quit(1)
		return

	print("Generated character sprite: %s (%dx%d)" % [OUTPUT_PATH, WIDTH, HEIGHT])
	quit(0)


func _build_character_image() -> Image:
	var img := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	# Fill codes: 0 = transparent, 1 = face/skin, 2 = cloak/jacket, 3 = trousers/boots
	var grid: Array[PackedInt32Array] = []
	for y in range(HEIGHT):
		var row := PackedInt32Array()
		row.resize(WIDTH)
		row.fill(0)
		grid.append(row)

	var fill_rect := func(x0: int, y0: int, x1: int, y1: int, code: int) -> void:
		for yy in range(maxi(y0, 0), mini(y1 + 1, HEIGHT)):
			for xx in range(maxi(x0, 0), mini(x1 + 1, WIDTH)):
				grid[yy][xx] = code

	# Head / hood & face (y = 3..13)
	fill_rect.call(12, 3, 19, 5, 2)   # Hood crown
	fill_rect.call(11, 6, 20, 12, 1)  # Face / head
	fill_rect.call(11, 6, 12, 12, 2)  # Hood left trim
	fill_rect.call(19, 6, 20, 12, 2)  # Hood right trim
	fill_rect.call(13, 13, 18, 14, 1) # Neck / chin

	# Cloak / jacket torso + sleeves (y = 14..30)
	fill_rect.call(9, 15, 22, 18, 2)  # Shoulders
	fill_rect.call(8, 18, 23, 25, 2)  # Upper torso & arms
	fill_rect.call(10, 26, 21, 30, 2) # Lower jacket hem
	fill_rect.call(8, 26, 10, 28, 1)  # Left hand
	fill_rect.call(21, 26, 23, 28, 1) # Right hand

	# Trousers & boots (y = 31..46, leaving y=47 for bottom 1px outline)
	fill_rect.call(11, 31, 14, 43, 3) # Left leg
	fill_rect.call(17, 31, 20, 43, 3) # Right leg
	fill_rect.call(10, 44, 14, 46, 3) # Left boot
	fill_rect.call(17, 44, 21, 46, 3) # Right boot

	var palette := {
		1: Color8(232, 208, 176, 255), # Warm skin / hands
		2: Color8(198, 92, 52, 255),   # Rust cloak / jacket
		3: Color8(62, 78, 108, 255),   # Slate trousers / boots
	}
	var outline_col := Color8(22, 18, 34, 255)

	# Paint fill pixels and 1px 4-connected dark outline around silhouette
	for y in range(HEIGHT):
		for x in range(WIDTH):
			var code: int = grid[y][x]
			if code != 0:
				img.set_pixel(x, y, palette[code])
			else:
				var touches_body := (
					(x > 0 and grid[y][x - 1] != 0)
					or (x < WIDTH - 1 and grid[y][x + 1] != 0)
					or (y > 0 and grid[y - 1][x] != 0)
					or (y < HEIGHT - 1 and grid[y + 1][x] != 0)
				)
				if touches_body:
					img.set_pixel(x, y, outline_col)

	return img
