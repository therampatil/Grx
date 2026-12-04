extends SceneTree
## Generates procedural pixel-art prop sprites with a 1px dark outline
## matching character_idle.png / character_walk.png, bottom-center aligned:
##   prop_bush.png   (32x16, 2 frames x 16x16 — gentle top-left foliage sway)
##   prop_lamp.png   (16x32, 2 frames x 8x32  — rare dimmed lamp head flicker)
##   prop_marker.png (8x16,  1 frame         — static road bollard)
##
## Run headlessly with:
##   godot --headless --path . --script res://scripts/tools/generate_prop_sprites.gd

const OUTLINE := Color8(22, 18, 34, 255)


func _init() -> void:
	var dir_err := DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path("res://assets/sprites")
	)
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		push_error("Failed to create assets/sprites directory: %s" % error_string(dir_err))
		quit(1)
		return

	_save_strip_2("res://assets/sprites/prop_bush.png", 16, 16,
		_build_bush_grid(0), _build_bush_grid(1), {
		1: Color8(42, 92, 46, 255),  # Dark foliage
		2: Color8(68, 134, 62, 255), # Mid green highlight
	})
	_save_strip_2("res://assets/sprites/prop_lamp.png", 8, 32,
		_build_lamp_grid(0), _build_lamp_grid(1), {
		1: Color8(94, 102, 118, 255),  # Grey metal post
		2: Color8(242, 212, 96, 255),  # Warm yellow lantern head (bright)
		3: Color8(58, 64, 78, 255),    # Dark base/cap
		4: Color8(172, 142, 46, 255),  # Dimmed lantern head (one palette step down)
	})
	_save_outlined("res://assets/sprites/prop_marker.png", 8, 16, _build_marker_grid(), {
		1: Color8(212, 58, 48, 255),   # Red stripe
		2: Color8(236, 232, 224, 255), # Warm white stripe
		3: Color8(62, 70, 86, 255),    # Dark base
	})
	quit(0)


func _make_grid(w: int, h: int) -> Array[PackedInt32Array]:
	var grid: Array[PackedInt32Array] = []
	for _y in range(h):
		var row := PackedInt32Array()
		row.resize(w)
		row.fill(0)
		grid.append(row)
	return grid


func _fill_rect(grid: Array[PackedInt32Array], x0: int, y0: int, x1: int, y1: int, code: int) -> void:
	var h := grid.size()
	var w := grid[0].size()
	for yy in range(maxi(y0, 0), mini(y1 + 1, h)):
		for xx in range(maxi(x0, 0), mini(x1 + 1, w)):
			grid[yy][xx] = code


func _build_bush_grid(frame_idx: int) -> Array[PackedInt32Array]:
	var g := _make_grid(16, 16)
	_fill_rect(g, 3, 6, 12, 14, 1)
	_fill_rect(g, 1, 9, 14, 14, 1)
	# Top-left highlight cluster sways 1px left in frame 1
	var dx := -1 if frame_idx == 1 else 0
	_fill_rect(g, 5 + dx, 3, 10 + dx, 8, 2)
	_fill_rect(g, 3 + dx, 7, 7 + dx, 11, 2)
	_fill_rect(g, 9, 8, 12, 11, 2)
	return g


func _build_lamp_grid(frame_idx: int) -> Array[PackedInt32Array]:
	var g := _make_grid(8, 32)
	_fill_rect(g, 2, 1, 5, 2, 3)   # Top cap
	_fill_rect(g, 1, 3, 6, 7, 4 if frame_idx == 1 else 2) # Dimmed vs bright lamp head
	_fill_rect(g, 2, 8, 5, 9, 3)   # Collar
	_fill_rect(g, 3, 10, 4, 28, 1) # Grey post
	_fill_rect(g, 1, 29, 6, 30, 3) # Base plinth (outline hits y=31)
	return g


func _build_marker_grid() -> Array[PackedInt32Array]:
	var g := _make_grid(8, 16)
	_fill_rect(g, 2, 2, 5, 4, 1)   # Red top
	_fill_rect(g, 2, 5, 5, 7, 2)   # White stripe
	_fill_rect(g, 2, 8, 5, 10, 1)  # Red stripe
	_fill_rect(g, 2, 11, 5, 12, 2) # White stripe
	_fill_rect(g, 1, 13, 6, 14, 3) # Base (outline hits y=15)
	return g


func _render_outlined(w: int, h: int, grid: Array[PackedInt32Array], palette: Dictionary) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(h):
		for x in range(w):
			var code: int = grid[y][x]
			if code != 0:
				img.set_pixel(x, y, palette[code])
			else:
				var touches := (
					(x > 0 and grid[y][x - 1] != 0)
					or (x < w - 1 and grid[y][x + 1] != 0)
					or (y > 0 and grid[y - 1][x] != 0)
					or (y < h - 1 and grid[y + 1][x] != 0)
				)
				if touches:
					img.set_pixel(x, y, OUTLINE)
	return img


func _save_outlined(res_path: String, w: int, h: int, grid: Array[PackedInt32Array], palette: Dictionary) -> void:
	var img := _render_outlined(w, h, grid, palette)
	var err := img.save_png(ProjectSettings.globalize_path(res_path))
	if err != OK:
		push_error("Failed saving %s: %s" % [res_path, error_string(err)])
	else:
		print("Generated prop sprite: %s (%dx%d)" % [res_path, w, h])


func _save_strip_2(res_path: String, w: int, h: int, grid0: Array[PackedInt32Array], grid1: Array[PackedInt32Array], palette: Dictionary) -> void:
	var strip := Image.create(w * 2, h, false, Image.FORMAT_RGBA8)
	strip.fill(Color(0, 0, 0, 0))
	strip.blit_rect(_render_outlined(w, h, grid0, palette), Rect2i(0, 0, w, h), Vector2i(0, 0))
	strip.blit_rect(_render_outlined(w, h, grid1, palette), Rect2i(0, 0, w, h), Vector2i(w, 0))
	var err := strip.save_png(ProjectSettings.globalize_path(res_path))
	if err != OK:
		push_error("Failed saving %s: %s" % [res_path, error_string(err)])
	else:
		print("Generated 2-frame prop strip: %s (%dx%d)" % [res_path, w * 2, h])
