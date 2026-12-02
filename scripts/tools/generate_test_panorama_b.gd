extends SceneTree
## Generates a second seamless 2:1 equirectangular test panorama (test_panorama_b.png)
## visually distinct from test_panorama.png for testing two-node corridor transitions.
##
## Run headlessly with:
##   godot --headless --path . --script res://scripts/tools/generate_test_panorama_b.gd

const OUTPUT_PATH := "res://assets/textures/test_panorama_b.png"
const WIDTH := 2048
const HEIGHT := 1024


func _init() -> void:
	var dir_err := DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path("res://assets/textures")
	)
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		push_error("Failed to create assets/textures directory: %s" % error_string(dir_err))
		quit(1)
		return

	var img := _build_panorama_image()
	var abs_path := ProjectSettings.globalize_path(OUTPUT_PATH)
	var save_err := img.save_png(abs_path)
	if save_err != OK:
		push_error("Failed to save test panorama B to %s: %s" % [abs_path, error_string(save_err)])
		quit(1)
		return

	print("Generated equirectangular test panorama B: %s (%dx%d)" % [OUTPUT_PATH, WIDTH, HEIGHT])
	quit(0)


func _build_panorama_image() -> Image:
	var img := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGB8)

	# Cool emerald/midnight palette (distinct from Node A's warm sunset/terracotta)
	var sky_zenith := Color(0.04, 0.08, 0.16)
	var sky_mid := Color(0.10, 0.36, 0.44)
	var sky_horizon := Color(0.32, 0.78, 0.72)

	var ground_horizon := Color(0.18, 0.28, 0.36)
	var ground_mid := Color(0.12, 0.16, 0.24)
	var ground_nadir := Color(0.05, 0.06, 0.10)

	var horizon_color := Color(0.75, 0.98, 0.96)
	var grid_color := Color(0.45, 0.68, 0.84)

	var cardinal_colors := {
		0: Color(0.95, 0.82, 0.18),   # 0 deg: Gold
		2: Color(0.96, 0.42, 0.22),   # 90 deg: Coral-orange
		4: Color(0.92, 0.94, 0.98),   # 180 deg: Ice-white
		6: Color(0.70, 0.34, 0.96),   # 270 deg: Electric violet
	}
	var minor_marker_color := Color(0.48, 0.78, 0.68)

	for y in range(HEIGHT):
		var v := (float(y) + 0.5) / float(HEIGHT)
		var lat := (0.5 - v) * PI

		var base_row_color: Color
		if lat >= 0.0:
			var t := lat / (PI * 0.5)
			if t < 0.32:
				base_row_color = sky_horizon.lerp(sky_mid, t / 0.32)
			else:
				base_row_color = sky_mid.lerp(sky_zenith, (t - 0.32) / 0.68)
		else:
			var t := (-lat) / (PI * 0.5)
			if t < 0.35:
				base_row_color = ground_horizon.lerp(ground_mid, t / 0.35)
			else:
				base_row_color = ground_mid.lerp(ground_nadir, (t - 0.35) / 0.65)

		# Sky guide rings at +18 deg and +40 deg
		if lat > 0.0:
			var ring_dist := minf(
				absf(lat - deg_to_rad(18.0)),
				absf(lat - deg_to_rad(40.0))
			)
			if ring_dist < 0.0045:
				base_row_color = base_row_color.lerp(Color(0.60, 0.95, 0.88), 0.38)

		# Ground latitude rings every 10 deg + alternating stone bands
		if lat < -0.03:
			var lat_deg := absf(rad_to_deg(lat))
			if int(floor(lat_deg / 10.0)) % 2 == 1:
				base_row_color = base_row_color.darkened(0.18)
			var mod_10 := absf(fposmod(lat_deg + 5.0, 10.0) - 5.0)
			if mod_10 < 0.32:
				base_row_color = base_row_color.lerp(grid_color, 0.50)

		for x in range(WIDTH):
			var phi := ((float(x) + 0.5) / float(WIDTH)) * TAU
			var col := base_row_color

			# Ground longitude spokes every 45 deg
			if lat < -0.02:
				var lon_step := TAU / 8.0
				var lon_dist := absf(wrapf(phi, -lon_step * 0.5, lon_step * 0.5))
				var spoke_half_w := 0.007 / maxf(cos(lat), 0.12)
				if lon_dist < spoke_half_w:
					col = col.lerp(grid_color, 0.45)

			if absf(lat) < 0.009:
				col = horizon_color

			# 8 vertical markers (every 45 deg)
			var slot_step := TAU / 8.0
			var idx := posmod(int(round(phi / slot_step)), 8)
			var marker_phi := float(idx) * slot_step
			var d_phi := absf(wrapf(phi - marker_phi, -PI, PI))
			var is_cardinal := idx % 2 == 0
			var half_width := 0.026 if is_cardinal else 0.013
			var top_lat := deg_to_rad(30.0 if is_cardinal else 16.0)
			var bot_lat := deg_to_rad(-26.0 if is_cardinal else -16.0)

			if d_phi < half_width and lat >= bot_lat and lat <= top_lat:
				var marker_col: Color = cardinal_colors.get(idx, minor_marker_color)
				var edge_ratio := d_phi / half_width
				if edge_ratio > 0.78:
					col = marker_col.darkened(0.55)
				else:
					col = marker_col * (1.0 - 0.25 * edge_ratio)
				if is_cardinal and lat > top_lat - deg_to_rad(4.0):
					col = marker_col.lightened(0.35)

			img.set_pixel(x, y, col)

	return img
