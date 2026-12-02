extends SceneTree
## Generates 4 sequential equirectangular street corridor panoramas (street_p1.png .. street_p4.png)
## at 2048x1024 representing camera positions 4.0 m apart along X (-6, -2, +2, +6),
## each containing baked 3D-projected midground objects:
##   1. Painted white crosswalk stripes on asphalt + center dashed lane line
##   2. Parked cars (body, cabin glass, wheels)
##   3. Shopfront building facades with doorways, windows, and awnings
##   4. Street trees (trunks + layered canopies)
##   5. Road signs on posts (red octagonal STOP / yellow warning diamond)
##
## Run headlessly with:
##   godot --headless --path . --script res://scripts/tools/generate_street_corridor.gd

const WIDTH := 2048
const HEIGHT := 1024
const GROUND_Y := -1.2
const OUTPUT_DIR := "res://assets/textures"
const CAM_POSITIONS_X: Array[float] = [-6.0, -2.0, 2.0, 6.0]
const LINEAR_MAX_DEPTH_M := 20.0
const INF_DEPTH := 1000000.0


func _init() -> void:
	var dir_err := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		push_error("Failed to create %s: %s" % [OUTPUT_DIR, error_string(dir_err)])
		quit(1)
		return

	for i in range(CAM_POSITIONS_X.size()):
		var cam_x := CAM_POSITIONS_X[i]
		var out_path := OUTPUT_DIR.path_join("street_p%d.png" % (i + 1))
		var depth_path := OUTPUT_DIR.path_join("street_p%d_depth.png" % (i + 1))
		var rendered := _render_street_panorama(cam_x)
		var img: Image = rendered["image"]
		var depth_buf: PackedFloat32Array = rendered["depth"]
		var err := img.save_png(ProjectSettings.globalize_path(out_path))
		if err != OK:
			push_error("Failed saving %s: %s" % [out_path, error_string(err)])
			quit(1)
			return
		var d_err := _save_depth_16bit_png(ProjectSettings.globalize_path(depth_path), depth_buf)
		if d_err != OK:
			push_error("Failed saving %s: %s" % [depth_path, error_string(d_err)])
			quit(1)
			return
		print("Generated %s + %s (%dx%d) at cam_x=%.1f m" % [out_path, depth_path, WIDTH, HEIGHT, cam_x])

	quit(0)


func _render_street_panorama(cam_x: float) -> Dictionary:
	var img := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGB8)
	var depth_buf := PackedFloat32Array()
	depth_buf.resize(WIDTH * HEIGHT)
	depth_buf.fill(INF_DEPTH)

	var sky_zenith := Color(0.14, 0.30, 0.58)
	var sky_mid := Color(0.38, 0.62, 0.88)
	var sky_horizon := Color(0.84, 0.86, 0.90)
	var ground_far := Color(0.24, 0.25, 0.28)
	var asphalt_dark := Color(0.16, 0.17, 0.20)
	var asphalt_light := Color(0.21, 0.22, 0.25)
	var curb_col := Color(0.62, 0.61, 0.58)
	var sidewalk_a := Color(0.50, 0.49, 0.46)
	var sidewalk_b := Color(0.45, 0.44, 0.41)
	var paint_white := Color(0.92, 0.93, 0.90)
	var paint_yellow := Color(0.92, 0.74, 0.20)
	var south_grass := Color(0.24, 0.36, 0.20)

	# Precompute trig per column and per row for fast rendering.
	var cos_phi := PackedFloat32Array()
	var sin_phi := PackedFloat32Array()
	cos_phi.resize(WIDTH)
	sin_phi.resize(WIDTH)
	for x in range(WIDTH):
		var phi := wrapf(((float(x) + 0.5) / float(WIDTH)) * TAU, -PI, PI)
		cos_phi[x] = cos(phi)
		sin_phi[x] = sin(phi)

	# Pass 1: Sky, ground (road + crosswalks + sidewalk), and far north building facades (Z = -11.0).
	for y in range(HEIGHT):
		var v := (float(y) + 0.5) / float(HEIGHT)
		var lat := (0.5 - v) * PI
		var sin_lat := sin(lat)
		var cos_lat := cos(lat)

		var row_sky: Color
		if lat >= 0.0:
			var t := lat / (PI * 0.5)
			row_sky = sky_horizon.lerp(sky_mid, minf(t / 0.32, 1.0)) if t < 0.32 else sky_mid.lerp(sky_zenith, (t - 0.32) / 0.68)
		else:
			row_sky = ground_far

		for x in range(WIDTH):
			var dx := cos_lat * sin_phi[x]
			var dy := sin_lat
			var dz := -cos_lat * cos_phi[x]

			var col := row_sky
			var best_t := INF_DEPTH

			# Ground plane y = GROUND_Y (-1.2)
			if dy < -0.008:
				var t_g := GROUND_Y / dy
				if t_g < 140.0:
					var wx := cam_x + dx * t_g
					var wz := dz * t_g
					col = _sample_ground(wx, wz, asphalt_dark, asphalt_light, curb_col, sidewalk_a, sidewalk_b, paint_white, paint_yellow, south_grass)
					var fog := clampf((t_g - 24.0) / 110.0, 0.0, 0.65)
					col = col.lerp(ground_far, fog)
					best_t = t_g
			elif absf(lat) <= 0.012:
				col = sky_horizon.lerp(ground_far, 0.45)

			# North street shopfront facades at Z = -11.2
			if dz < -0.05:
				var t_w := -11.2 / dz
				var wx_w := cam_x + dx * t_w
				var wy_w := dy * t_w
				var b_col := _sample_building_wall(wx_w, wy_w)
				if b_col.a > 0.5 and t_w < best_t:
					var fog_w := clampf((t_w - 24.0) / 110.0, 0.0, 0.55)
					col = Color(b_col.r, b_col.g, b_col.b).lerp(sky_horizon, fog_w)
					best_t = t_w

			# South low garden fence at Z = +9.5 so rear view also shows spatial depth
			elif dz > 0.05:
				var t_s := 9.5 / dz
				var wx_s := cam_x + dx * t_s
				var wy_s := dy * t_s
				if wy_s >= GROUND_Y and wy_s <= GROUND_Y + 1.1 and t_s < best_t:
					var post := absf(fposmod(wx_s + 0.1, 2.5) - 0.1) < 0.12
					col = Color(0.28, 0.22, 0.18) if post or wy_s > GROUND_Y + 0.9 else Color(0.38, 0.31, 0.25)
					best_t = t_s

			img.set_pixel(x, y, col)
			depth_buf[y * WIDTH + x] = best_t

	# Pass 2: Distinct midground 3D street objects (trees, road signs, parked cars) painted back-to-front.
	# Trees at Z = -9.4
	for tx in [-11.5, -4.0, 4.0, 11.5]:
		_draw_tree(img, depth_buf, cam_x, tx, -9.4)

	# Road signs on posts at Z = -8.6
	_draw_road_sign(img, depth_buf, cam_x, -7.2, -8.6, true)   # Red STOP sign
	_draw_road_sign(img, depth_buf, cam_x, 0.8, -8.6, false)   # Yellow crossing warning sign
	_draw_road_sign(img, depth_buf, cam_x, 7.6, -8.6, true)    # Red STOP sign

	# Parked cars along road shoulder Z = -7.3 (drawn closest last)
	_draw_car(img, depth_buf, cam_x, -8.8, -7.3, Color(0.78, 0.18, 0.16)) # Red sedan
	_draw_car(img, depth_buf, cam_x, -0.8, -7.3, Color(0.18, 0.42, 0.78)) # Blue hatchback
	_draw_car(img, depth_buf, cam_x, 6.4, -7.3, Color(0.84, 0.64, 0.16))  # Yellow cab

	return {"image": img, "depth": depth_buf}


func _sample_ground(wx: float, wz: float, asphalt_dark: Color, asphalt_light: Color, curb_col: Color,
		sidewalk_a: Color, sidewalk_b: Color, paint_white: Color, paint_yellow: Color, grass: Color) -> Color:
	# Sidewalk on north side (-11.2 <= Z < -8.2)
	if wz <= -8.2 and wz >= -11.3:
		if wz > -8.5:
			return curb_col
		var tx := floori(wx * 0.8)
		var tz := floori(wz * 0.8)
		var joint := absf(fposmod(wx * 0.8, 1.0)) < 0.05 or absf(fposmod(wz * 0.8, 1.0)) < 0.05
		if joint:
			return sidewalk_b.darkened(0.2)
		return sidewalk_a if (tx + tz) % 2 == 0 else sidewalk_b

	# Asphalt street (-8.2 < Z <= -1.2)
	if wz > -8.2 and wz <= -1.2:
		var col := asphalt_dark if (floori((wx + 0.13) * 2.0) + floori(wz * 2.0)) % 2 == 0 else asphalt_light
		# Painted white crosswalks at X in [-6.8..-5.0], [+1.2..+3.0], [+9.2..+11.0]
		for cx in [-5.9, 2.1, 10.1]:
			if absf(wx - cx) < 0.95 and wz > -7.8 and wz < -1.6:
				var stripe := fposmod(wz + 8.0, 0.9)
				if stripe < 0.48:
					return paint_white
		# Dashed yellow street centerline at Z = -4.7
		if absf(wz + 4.7) < 0.10 and fposmod(wx + 40.0, 2.4) < 1.1:
			return paint_yellow
		# White edge shoulder line
		if absf(wz + 7.9) < 0.07:
			return paint_white.darkened(0.1)
		return col

	# South grassy verge (Z > -1.2)
	var speck := (posmod(floori((wx + 0.23) * 1.5) * 7 + floori((wz + 0.23) * 1.5) * 13, 3))
	return grass.lightened(0.06 * float(speck))


func _sample_building_wall(wx: float, wy: float) -> Color:
	if wy < GROUND_Y:
		return Color(0, 0, 0, 0)
	var block_idx := floori((wx + 100.37) / 5.2)
	var local_x := fposmod(wx + 100.37, 5.2)
	var height := 3.6 + float(posmod(block_idx * 3, 3)) * 1.1
	if wy > GROUND_Y + height:
		return Color(0, 0, 0, 0)

	var facades := [
		Color(0.68, 0.34, 0.26), # Brick cafe
		Color(0.76, 0.70, 0.56), # Cream bakery
		Color(0.42, 0.52, 0.62), # Slate hardware store
		Color(0.62, 0.48, 0.34), # Tan bookshop
	]
	var base: Color = facades[posmod(block_idx, facades.size())]

	# Roof cornice band
	if wy > GROUND_Y + height - 0.28:
		return base.darkened(0.35)
	# Party wall divider
	if local_x < 0.14 or local_x > 5.06:
		return base.darkened(0.32)

	# Doorway at local_x in [0.7, 1.6], wy in [GROUND_Y, GROUND_Y + 2.05]
	var h_rel := wy - GROUND_Y
	if local_x >= 0.7 and local_x <= 1.6 and h_rel <= 2.05:
		if local_x < 0.8 or local_x > 1.5 or h_rel > 1.95:
			return Color(0.24, 0.16, 0.12)
		if h_rel > 1.1 and h_rel < 1.8 and local_x > 0.92 and local_x < 1.38:
			return Color(0.92, 0.84, 0.56) # Lit glass upper door pane
		return Color(0.36, 0.22, 0.14)

	# Striped awning above shop window
	if local_x >= 1.95 and local_x <= 4.55 and h_rel >= 1.95 and h_rel <= 2.30:
		var stripe := posmod(floori(local_x * 4.0), 2)
		var awn_a: Color = base.lightened(0.25) if posmod(block_idx, 2) == 0 else Color(0.78, 0.22, 0.18)
		return awn_a if stripe == 0 else Color(0.94, 0.92, 0.86)

	# Large ground-floor shopfront window
	if local_x >= 2.05 and local_x <= 4.45 and h_rel >= 0.55 and h_rel <= 1.90:
		if local_x < 2.13 or local_x > 4.37 or h_rel < 0.63:
			return Color(0.20, 0.22, 0.25)
		return Color(0.94, 0.86, 0.58) if h_rel < 1.35 else Color(0.62, 0.78, 0.88)

	# Upper floor apartment windows (on taller buildings)
	if height > 4.2 and h_rel >= 2.8 and h_rel <= 3.7:
		if (local_x >= 1.0 and local_x <= 1.85) or (local_x >= 3.1 and local_x <= 3.95):
			return Color(0.22, 0.28, 0.36) if h_rel > 3.25 else Color(0.86, 0.78, 0.52)

	return base


func _draw_box_projected(img: Image, depth_buf: PackedFloat32Array, cam_x: float, center: Vector3, half_size: Vector3, color: Color, outline: bool = true) -> void:
	var min_x := center.x - cam_x - half_size.x
	var max_x := center.x - cam_x + half_size.x
	var min_y := center.y - half_size.y
	var max_y := center.y + half_size.y
	var min_z := center.z - half_size.z
	var max_z := center.z + half_size.z

	# Find conservative angular bounds from 8 corners.
	var phis: Array[float] = []
	var lat_min := PI * 0.5
	var lat_max := -PI * 0.5
	for ix in [min_x, max_x]:
		for iy in [min_y, max_y]:
			for iz in [min_z, max_z]:
				var r_xz := sqrt(ix * ix + iz * iz)
				var phi := atan2(ix, -iz)
				var lat := atan2(iy, maxf(r_xz, 0.001))
				phis.append(phi)
				lat_min = minf(lat_min, lat)
				lat_max = maxf(lat_max, lat)

	var ref_phi := phis[0]
	var min_dp := 0.0
	var max_dp := 0.0
	for p in phis:
		var dp := wrapf(p - ref_phi, -PI, PI)
		min_dp = minf(min_dp, dp)
		max_dp = maxf(max_dp, dp)

	var phi_lo := ref_phi + min_dp
	var phi_hi := ref_phi + max_dp
	if phi_hi - phi_lo > PI:
		return

	var y_top := clampi(floori((0.5 - lat_max / PI) * float(HEIGHT)) - 1, 0, HEIGHT - 1)
	var y_bot := clampi(ceili((0.5 - lat_min / PI) * float(HEIGHT)) + 1, 0, HEIGHT - 1)
	var px_lo := floori((wrapf(phi_lo, 0.0, TAU) / TAU) * float(WIDTH)) - 1
	var px_hi := ceili((wrapf(phi_lo, 0.0, TAU) / TAU + (phi_hi - phi_lo) / TAU) * float(WIDTH)) + 1

	var outline_col := color.darkened(0.65)
	for py in range(y_top, y_bot + 1):
		var v := (float(py) + 0.5) / float(HEIGHT)
		var lat := (0.5 - v) * PI
		var sin_lat := sin(lat)
		var cos_lat := cos(lat)
		for px_raw in range(px_lo, px_hi + 1):
			var px := posmod(px_raw, WIDTH)
			var phi := wrapf(((float(px) + 0.5) / float(WIDTH)) * TAU, -PI, PI)
			var d := Vector3(cos_lat * sin(phi), sin_lat, -cos_lat * cos(phi))
			var t := _intersect_aabb(Vector3.ZERO, d, Vector3(min_x, min_y, min_z), Vector3(max_x, max_y, max_z))
			var d_idx := py * WIDTH + px
			if t > 0.0 and t <= depth_buf[d_idx]:
				depth_buf[d_idx] = t
				var hit := d * t
				var shaded := color
				if outline:
					var edge_x := absf(absf(hit.x - (center.x - cam_x)) - half_size.x) < 0.04
					var edge_y := absf(absf(hit.y - center.y) - half_size.y) < 0.04
					if edge_x or edge_y:
						shaded = outline_col
				if hit.y > center.y + half_size.y * 0.6:
					shaded = shaded.lightened(0.12)
				img.set_pixel(px, py, shaded)


func _intersect_aabb(ro: Vector3, rd: Vector3, bmin: Vector3, bmax: Vector3) -> float:
	var tmin := 0.001
	var tmax := 200.0
	for axis in range(3):
		var o := ro[axis]
		var d := rd[axis]
		if absf(d) < 1e-6:
			if o < bmin[axis] or o > bmax[axis]:
				return -1.0
		else:
			var inv_d := 1.0 / d
			var t1 := (bmin[axis] - o) * inv_d
			var t2 := (bmax[axis] - o) * inv_d
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			tmin = maxf(tmin, t1)
			tmax = minf(tmax, t2)
			if tmin > tmax:
				return -1.0
	return tmin


func _draw_car(img: Image, depth_buf: PackedFloat32Array, cam_x: float, wx: float, wz: float, body_col: Color) -> void:
	# Lower chassis
	_draw_box_projected(img, depth_buf, cam_x, Vector3(wx, GROUND_Y + 0.42, wz), Vector3(1.15, 0.28, 0.48), body_col)
	# Upper cabin
	_draw_box_projected(img, depth_buf, cam_x, Vector3(wx - 0.05, GROUND_Y + 0.85, wz), Vector3(0.62, 0.22, 0.42), Color(0.68, 0.80, 0.88))
	# Wheels
	_draw_box_projected(img, depth_buf, cam_x, Vector3(wx - 0.68, GROUND_Y + 0.18, wz + 0.04), Vector3(0.20, 0.18, 0.48), Color(0.12, 0.12, 0.14))
	_draw_box_projected(img, depth_buf, cam_x, Vector3(wx + 0.68, GROUND_Y + 0.18, wz + 0.04), Vector3(0.20, 0.18, 0.48), Color(0.12, 0.12, 0.14))


func _draw_tree(img: Image, depth_buf: PackedFloat32Array, cam_x: float, wx: float, wz: float) -> void:
	# Trunk
	_draw_box_projected(img, depth_buf, cam_x, Vector3(wx, GROUND_Y + 0.85, wz), Vector3(0.16, 0.85, 0.16), Color(0.36, 0.24, 0.14))
	# Two-tier foliage canopy
	_draw_box_projected(img, depth_buf, cam_x, Vector3(wx, GROUND_Y + 2.05, wz), Vector3(0.92, 0.62, 0.72), Color(0.18, 0.44, 0.20))
	_draw_box_projected(img, depth_buf, cam_x, Vector3(wx, GROUND_Y + 2.72, wz), Vector3(0.64, 0.42, 0.56), Color(0.24, 0.54, 0.24))


func _draw_road_sign(img: Image, depth_buf: PackedFloat32Array, cam_x: float, wx: float, wz: float, is_stop: bool) -> void:
	# Steel post
	_draw_box_projected(img, depth_buf, cam_x, Vector3(wx, GROUND_Y + 0.95, wz), Vector3(0.05, 0.95, 0.05), Color(0.56, 0.58, 0.62))
	# Signboard face
	var face_col := Color(0.84, 0.16, 0.16) if is_stop else Color(0.94, 0.78, 0.16)
	_draw_box_projected(img, depth_buf, cam_x, Vector3(wx, GROUND_Y + 1.85, wz + 0.04), Vector3(0.30, 0.30, 0.04), face_col)
	# White/dark inner emblem bar
	var bar_col := Color(0.95, 0.95, 0.95) if is_stop else Color(0.14, 0.14, 0.14)
	_draw_box_projected(img, depth_buf, cam_x, Vector3(wx, GROUND_Y + 1.85, wz + 0.07), Vector3(0.18, 0.05, 0.02), bar_col, false)


## Encodes a linear 16-bit grayscale PNG (color_type=0, bit_depth=16):
##   pixel 0 = infinitely far (>= LINEAR_MAX_DEPTH_M or sky)
##   pixel 65535 = 0 m from capture point
func _save_depth_16bit_png(abs_path: String, depth_buf: PackedFloat32Array) -> int:
	var stride := 1 + WIDTH * 2
	var raw := PackedByteArray()
	raw.resize(HEIGHT * stride)
	for y in range(HEIGHT):
		var row_off := y * stride
		raw[row_off] = 0 # Filter None
		for x in range(WIDTH):
			var dist := depth_buf[y * WIDTH + x]
			var u16 := 0
			if dist < LINEAR_MAX_DEPTH_M:
				u16 = clampi(roundi((1.0 - dist / LINEAR_MAX_DEPTH_M) * 65535.0), 0, 65535)
			var p_off := row_off + 1 + x * 2
			raw[p_off] = (u16 >> 8) & 0xFF
			raw[p_off + 1] = u16 & 0xFF

	var compressed := raw.compress(FileAccess.COMPRESSION_DEFLATE)

	var ihdr := PackedByteArray()
	ihdr.resize(13)
	ihdr.encode_u32(0, _bswap32(WIDTH))
	ihdr.encode_u32(4, _bswap32(HEIGHT))
	ihdr[8] = 16 # bit depth
	ihdr[9] = 0  # grayscale
	ihdr[10] = 0
	ihdr[11] = 0
	ihdr[12] = 0

	var out := PackedByteArray([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
	out.append_array(_png_chunk("IHDR".to_ascii_buffer(), ihdr))
	out.append_array(_png_chunk("IDAT".to_ascii_buffer(), compressed))
	out.append_array(_png_chunk("IEND".to_ascii_buffer(), PackedByteArray()))

	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(out)
	f.close()
	return OK


func _bswap32(v: int) -> int:
	return ((v & 0xFF) << 24) | ((v & 0xFF00) << 8) | ((v >> 8) & 0xFF00) | ((v >> 24) & 0xFF)


func _png_chunk(tag: PackedByteArray, data: PackedByteArray) -> PackedByteArray:
	var buf := PackedByteArray()
	buf.resize(4)
	buf.encode_u32(0, _bswap32(data.size()))
	buf.append_array(tag)
	buf.append_array(data)
	var crc_input := PackedByteArray()
	crc_input.append_array(tag)
	crc_input.append_array(data)
	var crc := _crc32(crc_input)
	var crc_buf := PackedByteArray()
	crc_buf.resize(4)
	crc_buf.encode_u32(0, _bswap32(crc))
	buf.append_array(crc_buf)
	return buf


func _crc32(data: PackedByteArray) -> int:
	var crc := 0xFFFFFFFF
	for b in data:
		crc ^= b
		for _bit in range(8):
			if (crc & 1) != 0:
				crc = (crc >> 1) ^ 0xEDB88320
			else:
				crc >>= 1
	return crc ^ 0xFFFFFFFF
