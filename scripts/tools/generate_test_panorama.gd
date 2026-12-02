extends SceneTree
## Generates a seamless 2:1 equirectangular 360-degree test panorama texture
## and saves it to res://assets/textures/test_panorama.png.
##
## Run headlessly with:
##   godot --headless --path . --script res://scripts/tools/generate_test_panorama.gd

const OUTPUT_PATH := "res://assets/textures/test_panorama.png"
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
		push_error("Failed to save test panorama to %s: %s" % [abs_path, error_string(save_err)])
		quit(1)
		return

	print("Generated equirectangular test panorama: %s (%dx%d)" % [OUTPUT_PATH, WIDTH, HEIGHT])
	quit(0)


func _build_panorama_image() -> Image:
	var img := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGB8)

	var sky_zenith := Color(0.06, 0.10, 0.28)
	var sky_mid := Color(0.22, 0.46, 0.80)
	var sky_horizon := Color(0.90, 0.68, 0.45)

	var ground_horizon := Color(0.46, 0.30, 0.20)
	var ground_mid := Color(0.22, 0.15, 0.13)
	var ground_nadir := Color(0.08, 0.07, 0.09)

	var horizon_color := Color(0.98, 0.92, 0.72)
	var grid_color := Color(0.68, 0.50, 0.36)

	var cardinal_colors := {
		0: Color(0.95, 0.22, 0.20),   # 0 deg (wraps across x=0 / x=WIDTH-1 seam)
		3: Color(0.15, 0.85, 0.82),   # 90 deg
		6: Color(0.85, 0.28, 0.88),   # 180 deg
		9: Color(0.32, 0.90, 0.30),   # 270 deg
	}
	var minor_marker_color := Color(0.76, 0.80, 0.85)

	for y in range(HEIGHT):
		# v in (0, 1): 0 = +90 deg zenith, 0.5 = 0 deg horizon, 1 = -90 deg nadir
		var v := (float(y) + 0.5) / float(HEIGHT)
		var lat := (0.5 - v) * PI # +PI/2 at top, -PI/2 at bottom

		var base_row_color: Color
		if lat >= 0.0:
			var t := lat / (PI * 0.5)
			if t < 0.35:
				base_row_color = sky_horizon.lerp(sky_mid, t / 0.35)
			else:
				base_row_color = sky_mid.lerp(sky_zenith, (t - 0.35) / 0.65)
		else:
			var t := (-lat) / (PI * 0.5)
			if t < 0.30:
				base_row_color = ground_horizon.lerp(ground_mid, t / 0.30)
			else:
				base_row_color = ground_mid.lerp(ground_nadir, (t - 0.30) / 0.70)

		# Subtle sky elevation guide rings at +25 deg and +50 deg
		if lat > 0.0:
			var ring_dist := minf(
				absf(lat - deg_to_rad(25.0)),
				absf(lat - deg_to_rad(50.0))
			)
			if ring_dist < 0.0045:
				base_row_color = base_row_color.lerp(Color(0.65, 0.80, 0.96), 0.35)

		# Ground latitude rings every 15 deg so pitch tilt is unmistakable
		if lat < -0.04:
			var lat_deg := absf(rad_to_deg(lat))
			var mod_15 := absf(fposmod(lat_deg + 7.5, 15.0) - 7.5)
			if mod_15 < 0.35:
				base_row_color = base_row_color.lerp(grid_color, 0.45)

		for x in range(WIDTH):
			# phi in (0, TAU), symmetric so x=0 and x=WIDTH-1 meet seamlessly at 0/2*PI
			var phi := ((float(x) + 0.5) / float(WIDTH)) * TAU
			var col := base_row_color

			# Ground longitude spokes every 30 deg
			if lat < -0.02:
				var lon_step := TAU / 12.0
				var lon_dist := absf(wrapf(phi, -lon_step * 0.5, lon_step * 0.5))
				# Compensate horizontal angular width near nadir by cos(lat)
				var spoke_half_w := 0.006 / maxf(cos(lat), 0.12)
				if lon_dist < spoke_half_w:
					col = col.lerp(grid_color, 0.40)

			# Crisp horizon band
			if absf(lat) < 0.008:
				col = horizon_color

			# 12 vertical markers (every 30 degrees) spanning ground-to-sky.
			# Only check the nearest marker slot for fast generation + seamless wrap.
			var slot_step := TAU / 12.0
			var idx := posmod(int(round(phi / slot_step)), 12)
			var marker_phi := float(idx) * slot_step
			var d_phi := absf(wrapf(phi - marker_phi, -PI, PI))
			var is_cardinal := idx % 3 == 0
			var half_width := 0.022 if is_cardinal else 0.011
			var top_lat := deg_to_rad(32.0 if is_cardinal else 18.0)
			var bot_lat := deg_to_rad(-24.0 if is_cardinal else -16.0)

			if d_phi < half_width and lat >= bot_lat and lat <= top_lat:
				var marker_col: Color = cardinal_colors.get(idx, minor_marker_color)
				# Dark outline / shading across pillar width for strong pixel-art readability
				var edge_ratio := d_phi / half_width
				if edge_ratio > 0.78:
					col = marker_col.darkened(0.55)
				else:
					var shade := 1.0 - 0.25 * edge_ratio
					col = marker_col * shade
				# Bright cap near top of cardinal pillars
				if is_cardinal and lat > top_lat - deg_to_rad(4.0):
					col = marker_col.lightened(0.35)

			img.set_pixel(x, y, col)

	return img
