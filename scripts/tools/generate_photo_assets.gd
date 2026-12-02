extends SceneTree
## Generates procedural pixel-art assets for Slice 11 photography:
##   target_cat.png      (16x16)  - sitting cat on a ledge
##   target_umbrella.png (32x32)  - street vendor's striped umbrella
##   target_mural.png    (24x24)  - painted brick fragment with abstract motif
##   shutter_button.png  (48x24)  - 2-frame 24x24 camera shutter icon (idle, pressed)
##   sparkle_burst.png   (72x24)  - 3-frame 24x24 discrete expanding capture sparkle
##
## Run headlessly with:
##   godot --headless --path . --script res://scripts/tools/generate_photo_assets.gd

const OUTLINE := Color8(22, 18, 34, 255)


func _init() -> void:
	var dir_err := DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path("res://assets/sprites")
	)
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		push_error("Failed to create assets/sprites directory: %s" % error_string(dir_err))
		quit(1)
		return

	_save_outlined("res://assets/sprites/target_cat.png", 16, 16, _build_cat_grid(), {
		1: Color8(212, 134, 62, 255),  # Warm amber fur
		2: Color8(236, 224, 198, 255), # Cream chest / paws / inner ear
		3: Color8(92, 198, 136, 255),  # Bright green eyes
		4: Color8(62, 78, 108, 255),   # Slate stone ledge
	})

	_save_outlined("res://assets/sprites/target_umbrella.png", 32, 32, _build_umbrella_grid(), {
		1: Color8(198, 92, 52, 255),   # Rust canopy stripe
		2: Color8(236, 226, 204, 255), # Cream canopy stripe
		3: Color8(228, 174, 72, 255),  # Sunlit ochre finial / accent
		4: Color8(62, 78, 108, 255),   # Slate pole & weighted base
	})

	_save_outlined("res://assets/sprites/target_mural.png", 24, 24, _build_mural_grid(), {
		1: Color8(164, 78, 56, 255),   # Terracotta brick
		2: Color8(116, 54, 42, 255),   # Darker brick / mortar
		3: Color8(64, 196, 186, 255),  # Teal geometric splash
		4: Color8(236, 198, 72, 255),  # Gold star / triangle motif
		5: Color8(236, 228, 214, 255), # Warm cream highlight
	})

	_save_outlined("res://assets/sprites/target_mural_wall.png", 32, 64, _build_mural_wall_grid(), {
		1: Color8(164, 78, 56, 255),   # Terracotta brick
		2: Color8(116, 54, 42, 255),   # Brick mortar / weathering
		3: Color8(64, 196, 186, 255),  # Teal geometric mural splash
		4: Color8(236, 198, 72, 255),  # Gold mural motif
		5: Color8(236, 228, 214, 255), # Warm cream mural accent
		6: Color8(82, 92, 118, 255),   # Stone coping / plinth
		7: Color8(52, 114, 58, 255),   # Grass tufts at ground base
	})

	# Slice 13 P2..P4 targets (distinct silhouettes + palette variants, bottom-grounded)
	_save_outlined("res://assets/sprites/target_hydrant.png", 16, 28, _build_hydrant_grid(), {
		1: Color8(206, 48, 48, 255),   # Crimson cast iron body
		2: Color8(146, 30, 34, 255),   # Shaded crimson flank
		3: Color8(236, 198, 72, 255),  # Brass top dome / side caps
		4: Color8(72, 80, 96, 255),    # Stone base plate
	})
	_save_outlined("res://assets/sprites/target_cat_black.png", 16, 16, _build_cat_grid(), {
		1: Color8(48, 44, 68, 255),    # Midnight indigo-black fur
		2: Color8(94, 86, 128, 255),   # Lavender-grey muzzle / paws / chest
		3: Color8(248, 214, 72, 255),  # Bright amber-gold eyes
		4: Color8(72, 82, 98, 255),    # Slate stone curb ledge
	})
	_save_outlined("res://assets/sprites/target_umbrella_blue.png", 32, 48, _build_tall_umbrella_grid(), {
		1: Color8(48, 108, 212, 255),  # Cobalt blue stripe
		2: Color8(236, 238, 244, 255), # Crisp white stripe
		3: Color8(236, 198, 72, 255),  # Brass finial & collar
		4: Color8(62, 74, 96, 255),    # Dark iron pole & base
	})
	_save_outlined("res://assets/sprites/target_mailbox.png", 16, 32, _build_mailbox_grid(), {
		1: Color8(44, 92, 188, 255),   # Royal postal blue body
		2: Color8(30, 62, 134, 255),   # Deep shadow blue / slot recess
		3: Color8(236, 198, 72, 255),  # Gold emblem & pull handle
		4: Color8(76, 84, 100, 255),   # Metal legs & base
	})
	_save_outlined("res://assets/sprites/target_mural_sunset.png", 32, 64, _build_mural_variant_grid(64, "sunset"), {
		1: Color8(224, 206, 176, 255), # Warm cream stucco brick
		2: Color8(186, 164, 134, 255), # Sandstone mortar
		3: Color8(228, 86, 118, 255),  # Coral-magenta sunburst arc
		4: Color8(244, 168, 64, 255),  # Sunlit orange core
		5: Color8(255, 242, 186, 255), # Pale gold horizon stripe
		6: Color8(88, 92, 112, 255),   # Stone coping / plinth
		7: Color8(52, 114, 58, 255),   # Grass tufts
	})
	_save_outlined("res://assets/sprites/target_cat_tuxedo.png", 16, 32, _build_cat_crate_grid(), {
		1: Color8(44, 46, 58, 255),    # Tuxedo black coat
		2: Color8(242, 240, 236, 255), # Crisp white bib / paws / muzzle
		3: Color8(88, 212, 204, 255),  # Cyan-blue eyes
		4: Color8(152, 98, 56, 255),   # Wooden crate planks
		5: Color8(108, 68, 38, 255),   # Crate cross-brace shadow
	})
	_save_outlined("res://assets/sprites/target_sign_post.png", 24, 72, _build_sign_post_grid(), {
		1: Color8(56, 62, 78, 255),    # Cast-iron post & frame
		2: Color8(88, 98, 122, 255),   # Iron highlight & flange
		3: Color8(68, 224, 214, 255),  # Neon cyan coffee steam / crescent
		4: Color8(228, 76, 168, 255),  # Neon magenta signboard face
		5: Color8(255, 244, 214, 255), # Warm cream cup icon
	})
	_save_outlined("res://assets/sprites/target_umbrella_green.png", 32, 48, _build_tall_umbrella_grid(), {
		1: Color8(44, 134, 78, 255),   # Forest green stripe
		2: Color8(236, 202, 96, 255),  # Warm gold stripe
		3: Color8(236, 232, 220, 255), # Cream trim / finial
		4: Color8(62, 74, 96, 255),    # Dark iron pole & base
	})
	_save_outlined("res://assets/sprites/target_mural_cyber.png", 32, 72, _build_mural_variant_grid(72, "cyber"), {
		1: Color8(68, 72, 92, 255),    # Dark basalt brick
		2: Color8(46, 48, 64, 255),    # Charcoal mortar
		3: Color8(136, 236, 82, 255),  # Neon lime spiral / trace
		4: Color8(168, 86, 224, 255),  # Electric violet outer block
		5: Color8(102, 244, 226, 255), # Cyan core node
		6: Color8(88, 96, 118, 255),   # Coping / plinth
		7: Color8(52, 114, 58, 255),   # Grass tufts
	})

	_save_shutter_strip("res://assets/sprites/shutter_button.png")
	_save_sparkle_strip("res://assets/sprites/sparkle_burst.png")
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
	var w := grid[0].size() if h > 0 else 0
	for yy in range(maxi(y0, 0), mini(y1 + 1, h)):
		for xx in range(maxi(x0, 0), mini(x1 + 1, w)):
			grid[yy][xx] = code


func _render_outlined_grid(w: int, h: int, grid: Array[PackedInt32Array], palette: Dictionary) -> Image:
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
	var img := _render_outlined_grid(w, h, grid, palette)
	var err := img.save_png(ProjectSettings.globalize_path(res_path))
	if err != OK:
		push_error("Failed saving %s: %s" % [res_path, error_string(err)])
	else:
		print("Generated photo asset: %s (%dx%d)" % [res_path, w, h])


func _build_cat_grid() -> Array[PackedInt32Array]:
	var g := _make_grid(16, 16)
	# Stone ledge base (bottom-aligned inside 1px outline)
	_fill_rect(g, 1, 13, 14, 14, 4)
	# Cat body sitting neatly centered
	_fill_rect(g, 5, 7, 10, 12, 1)
	_fill_rect(g, 6, 9, 9, 11, 2)  # Cream chest
	_fill_rect(g, 6, 12, 7, 12, 2) # Left paw
	_fill_rect(g, 9, 12, 10, 12, 2)# Right paw
	# Curled tail to the right
	_fill_rect(g, 11, 11, 13, 12, 1)
	_fill_rect(g, 13, 8, 13, 11, 1)
	_fill_rect(g, 12, 8, 13, 8, 2) # Cream tail tip
	# Head & pointed ears
	_fill_rect(g, 5, 3, 10, 6, 1)
	g[2][5] = 1
	g[2][6] = 2
	g[2][9] = 2
	g[2][10] = 1
	# Eyes & nose
	g[4][6] = 3
	g[4][9] = 3
	g[5][7] = 2
	g[5][8] = 2
	return g


func _build_umbrella_grid() -> Array[PackedInt32Array]:
	var g := _make_grid(32, 32)
	# Finial tip
	_fill_rect(g, 15, 2, 16, 3, 3)
	# Scalloped curved striped dome (y = 4..14)
	for y in range(4, 15):
		var dy := float(y - 4) / 10.0
		var half_w := int(round(3.0 + 11.0 * sin(dy * PI * 0.52)))
		var x0 := 15 - half_w
		var x1 := 16 + half_w
		for x in range(x0, x1 + 1):
			var dist_center := x - 15.5
			var stripe := int(floor((dist_center + 14.0) / 4.0))
			if y == 14:
				g[y][x] = 3 if (x % 3 != 0) else 1
			elif stripe % 2 == 0:
				g[y][x] = 1
			else:
				g[y][x] = 2
	# Rib underside shadows & center pole + stand
	_fill_rect(g, 15, 15, 16, 28, 4)
	_fill_rect(g, 11, 28, 20, 30, 4)
	_fill_rect(g, 13, 27, 18, 28, 3)
	return g


func _build_mural_grid() -> Array[PackedInt32Array]:
	var g := _make_grid(24, 24)
	# Irregular fragment of painted brick (2..21 inside outline)
	_fill_rect(g, 2, 3, 21, 20, 1)
	_fill_rect(g, 4, 2, 19, 2, 1)
	_fill_rect(g, 3, 21, 18, 21, 1)
	# Brick mortar lines
	for x in range(2, 22):
		g[8][x] = 2
		g[15][x] = 2
	for y in range(3, 8):
		g[y][9] = 2
		g[y][17] = 2
	for y in range(9, 15):
		g[y][5] = 2
		g[y][13] = 2
	for y in range(16, 21):
		g[y][10] = 2
		g[y][18] = 2
	# Abstract geometric teal diamond + gold sun + cream diagonal accent
	for y in range(5, 19):
		for x in range(5, 19):
			var manhattan := absi(x - 11) + absi(y - 11)
			if manhattan <= 6:
				g[y][x] = 3
			if manhattan <= 3:
				g[y][x] = 4
	_fill_rect(g, 6, 16, 17, 17, 5)
	_fill_rect(g, 11, 10, 12, 12, 5)
	return g


func _build_shutter_frame(pressed: bool) -> Image:
	var g := _make_grid(24, 24)
	# Rounded square button backing: 1=base face, 2=bevel/shadow, 3=camera body, 4=lens cyan, 5=highlight
	_fill_rect(g, 2, 1, 21, 22, 1)
	_fill_rect(g, 1, 2, 22, 21, 1)
	if not pressed:
		_fill_rect(g, 2, 19, 21, 22, 2)
		_fill_rect(g, 20, 2, 22, 21, 2)
	else:
		_fill_rect(g, 2, 1, 21, 4, 2)
		_fill_rect(g, 1, 2, 3, 21, 2)

	var y_off := 1 if pressed else 0
	# Camera top viewfinder bump + body
	_fill_rect(g, 9, 6 + y_off, 14, 7 + y_off, 3)
	_fill_rect(g, 5, 8 + y_off, 18, 16 + y_off, 3)
	# Flash dot top-right of camera body
	_fill_rect(g, 16, 9 + y_off, 17, 10 + y_off, 5)
	# Center circular cyan lens
	_fill_rect(g, 10, 10 + y_off, 13, 14 + y_off, 4)
	_fill_rect(g, 9, 11 + y_off, 14, 13 + y_off, 4)
	g[11 + y_off][11] = 5

	var palette := {
		1: Color8(184, 190, 204, 255) if pressed else Color8(236, 232, 222, 255),
		2: Color8(116, 124, 142, 255) if pressed else Color8(172, 168, 158, 255),
		3: Color8(48, 56, 78, 255),
		4: Color8(102, 255, 230, 255),
		5: Color8(255, 252, 238, 255),
	}
	return _render_outlined_grid(24, 24, g, palette)


func _save_shutter_strip(res_path: String) -> void:
	var strip := Image.create(48, 24, false, Image.FORMAT_RGBA8)
	strip.fill(Color(0, 0, 0, 0))
	strip.blit_rect(_build_shutter_frame(false), Rect2i(0, 0, 24, 24), Vector2i(0, 0))
	strip.blit_rect(_build_shutter_frame(true), Rect2i(0, 0, 24, 24), Vector2i(24, 0))
	var err := strip.save_png(ProjectSettings.globalize_path(res_path))
	if err != OK:
		push_error("Failed saving %s: %s" % [res_path, error_string(err)])
	else:
		print("Generated shutter asset: %s (48x24, 2 frames)" % res_path)


func _build_sparkle_frame(frame_idx: int) -> Image:
	var g := _make_grid(24, 24)
	# 1=bright cyan, 2=warm white core, 3=gold accents
	if frame_idx == 0:
		# Tight inner 4-point star
		_fill_rect(g, 11, 8, 12, 15, 1)
		_fill_rect(g, 8, 11, 15, 12, 1)
		_fill_rect(g, 11, 11, 12, 12, 2)
		g[9][9] = 3
		g[9][14] = 3
		g[14][9] = 3
		g[14][14] = 3
	elif frame_idx == 1:
		# Mid-radius expanding star + diagonal sparks
		_fill_rect(g, 11, 4, 12, 8, 1)
		_fill_rect(g, 11, 15, 12, 19, 1)
		_fill_rect(g, 4, 11, 8, 12, 1)
		_fill_rect(g, 15, 11, 19, 12, 1)
		_fill_rect(g, 6, 6, 7, 7, 3)
		_fill_rect(g, 16, 6, 17, 7, 3)
		_fill_rect(g, 6, 16, 7, 17, 3)
		_fill_rect(g, 16, 16, 17, 17, 3)
		_fill_rect(g, 10, 10, 13, 13, 2)
	else:
		# Outer perimeter crisp sparkle tips
		_fill_rect(g, 11, 2, 12, 4, 3)
		_fill_rect(g, 11, 19, 12, 21, 3)
		_fill_rect(g, 2, 11, 4, 12, 3)
		_fill_rect(g, 19, 11, 21, 12, 3)
		_fill_rect(g, 4, 4, 5, 5, 1)
		_fill_rect(g, 18, 4, 19, 5, 1)
		_fill_rect(g, 4, 18, 5, 19, 1)
		_fill_rect(g, 18, 18, 19, 19, 1)
		g[3][12] = 2
		g[20][11] = 2
		g[11][3] = 2
		g[12][20] = 2

	var palette := {
		1: Color8(102, 255, 230, 255),
		2: Color8(255, 252, 238, 255),
		3: Color8(255, 218, 96, 255),
	}
	return _render_outlined_grid(24, 24, g, palette)


func _save_sparkle_strip(res_path: String) -> void:
	var strip := Image.create(72, 24, false, Image.FORMAT_RGBA8)
	strip.fill(Color(0, 0, 0, 0))
	for i in range(3):
		strip.blit_rect(_build_sparkle_frame(i), Rect2i(0, 0, 24, 24), Vector2i(i * 24, 0))
	var err := strip.save_png(ProjectSettings.globalize_path(res_path))
	if err != OK:
		push_error("Failed saving %s: %s" % [res_path, error_string(err)])
	else:
		print("Generated sparkle asset: %s (72x24, 3 frames)" % res_path)


func _build_mural_wall_grid() -> Array[PackedInt32Array]:
	var g := _make_grid(32, 64)
	# Top stone coping cap (y = 2..5 inside 1px outline)
	_fill_rect(g, 1, 2, 30, 5, 6)
	# Brick wall body (y = 6..57)
	_fill_rect(g, 2, 6, 29, 57, 1)
	# Stone plinth anchored at bottom (y = 58..62, leaving y=63 for bottom outline)
	_fill_rect(g, 1, 58, 30, 62, 6)
	# Ground grass tufts overlapping plinth edges
	_fill_rect(g, 2, 61, 6, 62, 7)
	_fill_rect(g, 13, 61, 17, 62, 7)
	_fill_rect(g, 25, 61, 29, 62, 7)

	# Staggered brick mortar courses
	for row_y in range(10, 58, 6):
		for x in range(2, 30):
			g[row_y][x] = 2
		var offset := 0 if ((row_y / 6) % 2 == 0) else 4
		for vx in range(5 + offset, 29, 8):
			for y in range(maxi(row_y - 5, 6), row_y):
				g[y][vx] = 2

	# Painted mural centered in lower-mid section (cx = 15..16, cy = 42)
	for y in range(32, 53):
		for x in range(6, 26):
			var manhattan := absi(x - 15) + absi(y - 42)
			if manhattan <= 9:
				g[y][x] = 3
			if manhattan <= 5:
				g[y][x] = 4
	_fill_rect(g, 7, 50, 24, 52, 5)
	_fill_rect(g, 14, 40, 17, 43, 5)
	return g


func _build_tall_umbrella_grid() -> Array[PackedInt32Array]:
	var g := _make_grid(32, 48)
	_fill_rect(g, 15, 2, 16, 3, 3)
	for y in range(4, 16):
		var dy := float(y - 4) / 11.0
		var half_w := int(round(3.0 + 11.0 * sin(dy * PI * 0.52)))
		for x in range(15 - half_w, 17 + half_w):
			var stripe := int(floor(((float(x) - 15.5) + 14.0) / 4.0))
			if y == 15:
				g[y][x] = 3 if (x % 3 != 0) else 1
			else:
				g[y][x] = 1 if (stripe % 2 == 0) else 2
	_fill_rect(g, 15, 16, 16, 44, 4)
	_fill_rect(g, 10, 44, 21, 46, 4)
	_fill_rect(g, 13, 42, 18, 44, 3)
	return g


func _build_hydrant_grid() -> Array[PackedInt32Array]:
	var g := _make_grid(16, 28)
	_fill_rect(g, 7, 2, 8, 4, 3)    # Top pentagon nut
	_fill_rect(g, 4, 5, 11, 7, 1)   # Dome cap
	_fill_rect(g, 5, 8, 10, 22, 1)  # Barrel
	_fill_rect(g, 9, 8, 10, 22, 2)  # Shaded right edge
	_fill_rect(g, 3, 10, 4, 13, 3)  # Left brass nozzle
	_fill_rect(g, 11, 10, 12, 13, 3)# Right brass nozzle
	_fill_rect(g, 4, 15, 11, 16, 2) # Waist collar
	_fill_rect(g, 3, 23, 12, 26, 4) # Grounded cast base
	return g


func _build_mailbox_grid() -> Array[PackedInt32Array]:
	var g := _make_grid(16, 32)
	_fill_rect(g, 4, 3, 11, 5, 1)   # Curved dome top
	_fill_rect(g, 3, 6, 12, 22, 1)  # Main dropbox chest
	_fill_rect(g, 11, 6, 12, 22, 2) # Right shadow
	_fill_rect(g, 4, 8, 11, 10, 2)  # Recessed mail chute slot
	_fill_rect(g, 6, 11, 9, 11, 3)  # Pull lip
	_fill_rect(g, 6, 14, 9, 17, 3)  # Gold postal emblem
	_fill_rect(g, 4, 23, 5, 29, 4)  # Left steel leg
	_fill_rect(g, 10, 23, 11, 29, 4)# Right steel leg
	_fill_rect(g, 3, 29, 12, 30, 4) # Ground foot bar
	return g


func _build_cat_crate_grid() -> Array[PackedInt32Array]:
	var g := _make_grid(16, 32)
	# Cat sitting atop y = 2..15 (reuse cat silhouette shifted into top half)
	_fill_rect(g, 5, 7, 10, 14, 1)
	_fill_rect(g, 6, 9, 9, 13, 2)
	_fill_rect(g, 6, 14, 7, 14, 2)
	_fill_rect(g, 9, 14, 10, 14, 2)
	_fill_rect(g, 11, 12, 13, 14, 1)
	_fill_rect(g, 13, 9, 13, 12, 1)
	_fill_rect(g, 12, 9, 13, 9, 2)
	_fill_rect(g, 5, 3, 10, 6, 1)
	g[2][5] = 1
	g[2][6] = 2
	g[2][9] = 2
	g[2][10] = 1
	g[4][6] = 3
	g[4][9] = 3
	g[5][7] = 2
	g[5][8] = 2
	# Grounded wooden street crate (y = 15..30)
	_fill_rect(g, 2, 15, 13, 30, 4)
	_fill_rect(g, 2, 15, 13, 16, 5)
	_fill_rect(g, 2, 29, 13, 30, 5)
	_fill_rect(g, 4, 17, 11, 28, 5)
	_fill_rect(g, 5, 18, 10, 27, 4)
	for i in range(6):
		g[19 + i][5 + i] = 5
		g[19 + i][10 - i] = 5
	return g


func _build_sign_post_grid() -> Array[PackedInt32Array]:
	var g := _make_grid(24, 72)
	# Iron post anchored to y=70
	_fill_rect(g, 4, 6, 6, 67, 1)
	_fill_rect(g, 5, 6, 5, 67, 2)
	_fill_rect(g, 2, 68, 8, 70, 2)
	_fill_rect(g, 3, 66, 7, 68, 1)
	# Top bracket arm extending right to hold neon signboard
	_fill_rect(g, 4, 4, 20, 6, 1)
	_fill_rect(g, 10, 7, 11, 8, 2)
	_fill_rect(g, 17, 7, 18, 8, 2)
	# Hanging signboard (x=8..21, y=9..27)
	_fill_rect(g, 8, 9, 21, 27, 4)
	_fill_rect(g, 9, 10, 20, 26, 1)
	_fill_rect(g, 10, 11, 19, 25, 4)
	# Coffee cup + glowing cyan steam icon inside signboard
	_fill_rect(g, 12, 18, 17, 22, 5)
	_fill_rect(g, 17, 19, 18, 21, 5)
	_fill_rect(g, 11, 23, 18, 23, 3)
	g[13][13] = 3
	g[14][14] = 3
	g[15][13] = 3
	g[13][16] = 3
	g[14][15] = 3
	g[15][16] = 3
	return g


func _build_mural_variant_grid(h: int, style: String) -> Array[PackedInt32Array]:
	var g := _make_grid(32, h)
	_fill_rect(g, 1, 2, 30, 5, 6)
	_fill_rect(g, 2, 6, 29, h - 7, 1)
	_fill_rect(g, 1, h - 6, 30, h - 2, 6)
	_fill_rect(g, 2, h - 3, 6, h - 2, 7)
	_fill_rect(g, 13, h - 3, 17, h - 2, 7)
	_fill_rect(g, 25, h - 3, 29, h - 2, 7)
	for row_y in range(10, h - 6, 6):
		for x in range(2, 30):
			g[row_y][x] = 2
		var off := 0 if ((row_y / 6) % 2 == 0) else 4
		for vx in range(5 + off, 29, 8):
			for y in range(maxi(row_y - 5, 6), row_y):
				g[y][vx] = 2
	var cy := h - 24
	if style == "sunset":
		for y in range(cy - 10, cy + 8):
			for x in range(6, 26):
				var dx := float(x) - 15.5
				var dy := float(y - (cy + 4))
				var r := sqrt(dx * dx + dy * dy)
				if dy <= 1.0 and r <= 9.5:
					g[y][x] = 3
				if dy <= 1.0 and r <= 5.5:
					g[y][x] = 4
		_fill_rect(g, 6, cy + 5, 25, cy + 7, 5)
	else:
		# Cyber spiral/block motif positioned clearly on upper-mid wall
		var cy2 := 26
		for y in range(cy2 - 11, cy2 + 12):
			for x in range(5, 27):
				var manh := absi(x - 15) + absi(y - cy2)
				if manh <= 11 and manh >= 7:
					g[y][x] = 4
				elif manh <= 6 and manh >= 3:
					g[y][x] = 3
		_fill_rect(g, 13, cy2 - 2, 18, cy2 + 2, 5)
	return g
