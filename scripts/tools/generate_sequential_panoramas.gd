extends SceneTree
## Generates two sequential 2:1 equirectangular test panoramas (test_panorama_a2.png
## and test_panorama_b2.png) simulating a 2m forward step with identical sky, horizon,
## and ground grid, and 3 tall colored landmark poles shifted by parallax:
##   A2: -30 deg, +10 deg, +50 deg
##   B2: -27 deg, +12 deg, +54 deg
##
## Run headlessly with:
##   godot --headless --path . --script res://scripts/tools/generate_sequential_panoramas.gd

const OUTPUT_A2 := "res://assets/textures/test_panorama_a2.png"
const OUTPUT_B2 := "res://assets/textures/test_panorama_b2.png"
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

	var poles_a2 := [
		{ "deg": -30.0, "color": Color(0.95, 0.22, 0.20) }, # Red landmark
		{ "deg": 10.0,  "color": Color(0.96, 0.80, 0.16) }, # Gold landmark
		{ "deg": 50.0,  "color": Color(0.14, 0.86, 0.90) }, # Cyan landmark
	]
	var poles_b2 := [
		{ "deg": -27.0, "color": Color(0.95, 0.22, 0.20) },
		{ "deg": 12.0,  "color": Color(0.96, 0.80, 0.16) },
		{ "deg": 54.0,  "color": Color(0.14, 0.86, 0.90) },
	]

	var img_a2 := _build_sequential_image(poles_a2)
	var img_b2 := _build_sequential_image(poles_b2)

	var err_a := img_a2.save_png(ProjectSettings.globalize_path(OUTPUT_A2))
	var err_b := img_b2.save_png(ProjectSettings.globalize_path(OUTPUT_B2))
	if err_a != OK or err_b != OK:
		push_error("Failed saving A2/B2 panoramas (%s, %s)" % [error_string(err_a), error_string(err_b)])
		quit(1)
		return

	print("Generated sequential panoramas: %s and %s (%dx%d)" % [OUTPUT_A2, OUTPUT_B2, WIDTH, HEIGHT])
	quit(0)


func _build_sequential_image(poles: Array) -> Image:
	var img := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGB8)

	var sky_zenith := Color(0.06, 0.10, 0.28)
	var sky_mid := Color(0.22, 0.46, 0.80)
	var sky_horizon := Color(0.90, 0.68, 0.45)

	var ground_horizon := Color(0.46, 0.30, 0.20)
	var ground_mid := Color(0.22, 0.15, 0.13)
	var ground_nadir := Color(0.08, 0.07, 0.09)

	var horizon_color := Color(0.98, 0.92, 0.72)
	var grid_color := Color(0.68, 0.50, 0.36)

	var pole_half_width := 0.026
	var pole_top_lat := deg_to_rad(38.0)
	var pole_bot_lat := deg_to_rad(-28.0)

	for y in range(HEIGHT):
		var v := (float(y) + 0.5) / float(HEIGHT)
		var lat := (0.5 - v) * PI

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

		if lat > 0.0:
			var ring_dist := minf(
				absf(lat - deg_to_rad(25.0)),
				absf(lat - deg_to_rad(50.0))
			)
			if ring_dist < 0.0045:
				base_row_color = base_row_color.lerp(Color(0.65, 0.80, 0.96), 0.35)

		if lat < -0.04:
			var lat_deg := absf(rad_to_deg(lat))
			var mod_15 := absf(fposmod(lat_deg + 7.5, 15.0) - 7.5)
			if mod_15 < 0.35:
				base_row_color = base_row_color.lerp(grid_color, 0.45)

		for x in range(WIDTH):
			# phi in (-PI, +PI) centered at x=0 (0 deg) so -30, +10, +50 match camera yaw=0 forward.
			var phi := wrapf(((float(x) + 0.5) / float(WIDTH)) * TAU, -PI, PI)
			var col := base_row_color

			if lat < -0.02:
				var lon_step := TAU / 12.0
				var lon_dist := absf(wrapf(phi, -lon_step * 0.5, lon_step * 0.5))
				var spoke_half_w := 0.006 / maxf(cos(lat), 0.12)
				if lon_dist < spoke_half_w:
					col = col.lerp(grid_color, 0.40)

			if absf(lat) < 0.008:
				col = horizon_color

			# Draw the 3 distinctive landmark poles (A2: -30/+10/+50, B2: -27/+12/+54)
			if lat >= pole_bot_lat and lat <= pole_top_lat:
				for p in poles:
					var pole_phi := deg_to_rad(p["deg"])
					var d_phi := absf(wrapf(phi - pole_phi, -PI, PI))
					if d_phi < pole_half_width:
						var pole_col: Color = p["color"]
						var edge_ratio := d_phi / pole_half_width
						if edge_ratio > 0.78:
							col = pole_col.darkened(0.55)
						else:
							col = pole_col * (1.0 - 0.22 * edge_ratio)
						if lat > pole_top_lat - deg_to_rad(4.5):
							col = pole_col.lightened(0.35)
						break

			img.set_pixel(x, y, col)

	return img
