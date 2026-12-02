extends SceneTree
## Generates three procedural pixel-art prop sprites with a 1px dark outline
## matching character_idle.png / character_walk.png, bottom-center aligned:
##   prop_bush.png   (16x16, dark green foliage)
##   prop_lamp.png   (8x32, grey post + warm-yellow lamp head)
##   prop_marker.png (8x16, alternating red/white road bollard)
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

	_save_outlined("res://assets/sprites/prop_bush.png", 16, 16, _build_bush_grid(), {
		1: Color8(42, 92, 46, 255),  # Dark foliage
		2: Color8(68, 134, 62, 255), # Mid green highlight
	})
	_save_outlined("res://assets/sprites/prop_lamp.png", 8, 32, _build_lamp_grid(), {
		1: Color8(94, 102, 118, 255),  # Grey metal post
		2: Color8(242, 212, 96, 255),  # Warm yellow lantern head
		3: Color8(58, 64, 78, 255),    # Dark base/cap
	})
	_save_outlined("res://assets/sprites/prop_marker.png", 8, 16, _build_marker_grid(), {
		1: Color8(212, 58, 48, 255),   # Red stripe
		2: Color8(236, 232, 224, 255), # Warm white stripe
		3: Color8(62, 70, 86, 255),    # Dark base
	})
	quit(0)


func _make_grid(w: int, h: int) -> Array[PackedInt32Array]:
	var grid: Array[PackedInt32Array] = []
	for y in range(h):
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


func _build_bush_grid() -> Array[PackedInt32Array]:
	var g := _make_grid(16, 16)
	_fill_rect(g, 3, 6, 12, 14, 1)
	_fill_rect(g, 1, 9, 14, 14, 1)
	_fill_rect(g, 5, 3, 10, 8, 2)
	_fill_rect(g, 3, 7, 7, 11, 2)
	_fill_rect(g, 9, 8, 12, 11, 2)
	return g


func _build_lamp_grid() -> Array[PackedInt32Array]:
	var g := _make_grid(8, 32)
	_fill_rect(g, 2, 1, 5, 2, 3)   # Top cap
	_fill_rect(g, 1, 3, 6, 7, 2)   # Warm yellow lamp head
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


func _save_outlined(res_path: String, w: int, h: int, grid: Array[PackedInt32Array], palette: Dictionary) -> void:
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
	var err := img.save_png(ProjectSettings.globalize_path(res_path))
	if err != OK:
		push_error("Failed saving %s: %s" % [res_path, error_string(err)])
	else:
		print("Generated prop sprite: %s (%dx%d)" % [res_path, w, h])
