extends SceneTree
## Generates a 10-node interconnected 2x2 block real-world-style city neighborhood
## with 2048x1024 equirectangular panoramas, 16-bit linear depth maps,
## 1024x512 night emissive masks, and PanoramaNode .tres resources wired with NodeExits.
##
## Run headlessly with:
##   godot --headless --path . --script res://scripts/tools/generate_neighborhood_panoramas.gd

const WIDTH := 2048
const HEIGHT := 1024
const EMISSIVE_W := 1024
const EMISSIVE_H := 512
const CAM_Y := 0.3
const GROUND_Y := -1.2
const LINEAR_MAX_DEPTH_M := 20.0
const INF_DEPTH := 1000000.0
const OUT_DIR := "res://assets/textures/neighborhood"

const NODE_SPECS := [
	{
		"id": "street_w1",
		"name": "Main St — West",
		"street": "Main St",
		"env": 0, # OUTDOOR_STREET
		"indoor": false,
		"pos": Vector3(-12.0, 0.0, 0.0),
		"heading": 0.0,
		"bounds": Rect2(-3.2, -6.8, 6.4, 5.6),
		"obstacles": [Rect2(-2.2, -6.8, 2.0, 0.9)], # Parked sedan along north curb
		"exits": [
			{"target": "crossroads_main", "label": "East — Main & Oak", "type": 2, "trig": Vector3(2.8, -1.2, -4.0), "spawn": Vector3(-1.4, -1.2, -4.0), "walk_sig": false},
		],
	},
	{
		"id": "crossroads_main",
		"name": "Main St & Oak Ave",
		"street": "Main & Oak",
		"env": 1, # INTERSECTION
		"indoor": false,
		"pos": Vector3(0.0, 0.0, 0.0),
		"heading": 0.0,
		"bounds": Rect2(-3.2, -6.8, 6.4, 5.6),
		"obstacles": [],
		"exits": [
			{"target": "street_w1", "label": "West — Main St", "type": 3, "trig": Vector3(-2.8, -1.2, -4.0), "spawn": Vector3(1.5, -1.2, -4.0), "walk_sig": true},
			{"target": "street_e1", "label": "East — Main St", "type": 2, "trig": Vector3(2.8, -1.2, -4.0), "spawn": Vector3(-1.5, -1.2, -4.0), "walk_sig": true},
			{"target": "oak_north", "label": "North — Oak Ave", "type": 0, "trig": Vector3(0.0, -1.2, -6.3), "spawn": Vector3(0.0, -1.2, -3.0), "walk_sig": true},
			{"target": "market_south", "label": "South — Oak Ave", "type": 1, "trig": Vector3(0.0, -1.2, -1.7), "spawn": Vector3(0.0, -1.2, -5.0), "walk_sig": true},
		],
	},
	{
		"id": "street_e1",
		"name": "Main St — East",
		"street": "Main St",
		"env": 0,
		"indoor": false,
		"pos": Vector3(12.0, 0.0, 0.0),
		"heading": 0.0,
		"bounds": Rect2(-3.2, -6.8, 6.4, 5.6),
		"obstacles": [Rect2(0.8, -6.8, 2.0, 0.9)],
		"exits": [
			{"target": "crossroads_main", "label": "West — Main & Oak", "type": 3, "trig": Vector3(-2.8, -1.2, -4.0), "spawn": Vector3(1.5, -1.2, -4.0), "walk_sig": false},
			{"target": "plaza_east", "label": "East — Harbor Plaza", "type": 2, "trig": Vector3(2.8, -1.2, -4.0), "spawn": Vector3(-1.5, -1.2, -4.0), "walk_sig": false},
		],
	},
	{
		"id": "plaza_east",
		"name": "Harbor View Plaza",
		"street": "Harbor Plaza",
		"env": 3, # PARK_PLAZA
		"indoor": false,
		"pos": Vector3(24.0, 0.0, 0.0),
		"heading": 0.0,
		"bounds": Rect2(-3.2, -6.8, 6.4, 5.6),
		"obstacles": [Rect2(-0.7, -4.6, 1.4, 1.2)], # Stone plaza fountain
		"exits": [
			{"target": "street_e1", "label": "West — Main St", "type": 3, "trig": Vector3(-2.8, -1.2, -4.0), "spawn": Vector3(1.5, -1.2, -4.0), "walk_sig": false},
			{"target": "alley_neon", "label": "South — Lantern Alley", "type": 1, "trig": Vector3(0.0, -1.2, -1.7), "spawn": Vector3(0.0, -1.2, -5.0), "walk_sig": false},
		],
	},
	{
		"id": "oak_north",
		"name": "Oak Ave — North",
		"street": "Oak Ave",
		"env": 2, # SIDEWALK
		"indoor": false,
		"pos": Vector3(0.0, 0.0, -12.0),
		"heading": 0.0,
		"bounds": Rect2(-3.2, -6.8, 6.4, 5.6),
		"obstacles": [],
		"exits": [
			{"target": "crossroads_main", "label": "South — Main & Oak", "type": 1, "trig": Vector3(0.0, -1.2, -1.7), "spawn": Vector3(0.0, -1.2, -5.0), "walk_sig": false},
			{"target": "cafe_interior", "label": "Enter Corner Cafe", "type": 4, "trig": Vector3(-2.7, -1.2, -4.4), "spawn": Vector3(1.3, -1.2, -4.0), "walk_sig": false},
		],
	},
	{
		"id": "cafe_interior",
		"name": "Corner Cafe — Inside",
		"street": "Corner Cafe",
		"env": 4, # INDOOR_ROOM
		"indoor": true,
		"pos": Vector3(-6.0, 0.0, -12.0),
		"heading": 0.0,
		"bounds": Rect2(-2.8, -6.4, 5.6, 4.8),
		"obstacles": [Rect2(-2.6, -6.4, 2.2, 1.4)], # Espresso counter
		"exits": [
			{"target": "oak_north", "label": "Exit to Oak Ave", "type": 4, "trig": Vector3(2.4, -1.2, -4.0), "spawn": Vector3(-1.3, -1.2, -4.4), "walk_sig": false},
		],
	},
	{
		"id": "market_south",
		"name": "Oak Ave — South",
		"street": "Oak Ave",
		"env": 2,
		"indoor": false,
		"pos": Vector3(0.0, 0.0, 12.0),
		"heading": 0.0,
		"bounds": Rect2(-3.2, -6.8, 6.4, 5.6),
		"obstacles": [],
		"exits": [
			{"target": "crossroads_main", "label": "North — Main & Oak", "type": 0, "trig": Vector3(0.0, -1.2, -6.3), "spawn": Vector3(0.0, -1.2, -3.0), "walk_sig": false},
			{"target": "park_plaza", "label": "South — Elm Park", "type": 1, "trig": Vector3(0.0, -1.2, -1.7), "spawn": Vector3(0.0, -1.2, -5.0), "walk_sig": false},
			{"target": "alley_neon", "label": "East — Lantern Alley", "type": 2, "trig": Vector3(2.8, -1.2, -4.0), "spawn": Vector3(-1.5, -1.2, -4.0), "walk_sig": false},
			{"target": "gallery_interior", "label": "Enter Bookshop", "type": 4, "trig": Vector3(-2.7, -1.2, -4.2), "spawn": Vector3(1.3, -1.2, -4.0), "walk_sig": false},
		],
	},
	{
		"id": "gallery_interior",
		"name": "Oak Bookshop & Gallery",
		"street": "Oak Gallery",
		"env": 4,
		"indoor": true,
		"pos": Vector3(-6.0, 0.0, 12.0),
		"heading": 0.0,
		"bounds": Rect2(-2.8, -6.4, 5.6, 4.8),
		"obstacles": [Rect2(-2.2, -5.0, 1.4, 1.4)], # Center display table
		"exits": [
			{"target": "market_south", "label": "Exit to Oak Ave", "type": 4, "trig": Vector3(2.4, -1.2, -4.0), "spawn": Vector3(-1.3, -1.2, -4.2), "walk_sig": false},
		],
	},
	{
		"id": "park_plaza",
		"name": "Elm Pocket Park",
		"street": "Elm Park",
		"env": 3,
		"indoor": false,
		"pos": Vector3(0.0, 0.0, 24.0),
		"heading": 0.0,
		"bounds": Rect2(-3.2, -6.8, 6.4, 5.6),
		"obstacles": [Rect2(1.0, -5.0, 1.4, 1.2)], # Park pond/bench planter
		"exits": [
			{"target": "market_south", "label": "North — Oak Ave South", "type": 0, "trig": Vector3(0.0, -1.2, -6.3), "spawn": Vector3(0.0, -1.2, -3.0), "walk_sig": false},
		],
	},
	{
		"id": "alley_neon",
		"name": "Lantern Alley",
		"street": "Lantern Alley",
		"env": 2,
		"indoor": false,
		"pos": Vector3(12.0, 0.0, 12.0),
		"heading": 0.0,
		"bounds": Rect2(-3.2, -6.8, 6.4, 5.6),
		"obstacles": [],
		"exits": [
			{"target": "market_south", "label": "West — Oak Ave South", "type": 3, "trig": Vector3(-2.8, -1.2, -4.0), "spawn": Vector3(1.5, -1.2, -4.0), "walk_sig": false},
			{"target": "plaza_east", "label": "North — Harbor Plaza", "type": 0, "trig": Vector3(0.0, -1.2, -6.3), "spawn": Vector3(0.0, -1.2, -3.0), "walk_sig": false},
		],
	},
]

var _cos_phi := PackedFloat32Array()
var _sin_phi := PackedFloat32Array()


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_cos_phi.resize(WIDTH)
	_sin_phi.resize(WIDTH)
	for x in range(WIDTH):
		var phi := wrapf(((float(x) + 0.5) / float(WIDTH)) * TAU, -PI, PI)
		_cos_phi[x] = cos(phi)
		_sin_phi[x] = sin(phi)

	var tres_only := ("--tres-only" in OS.get_cmdline_user_args())
	for spec in NODE_SPECS:
		var node_id: String = spec["id"]
		var is_indoor: bool = bool(spec["indoor"])
		var cam_pos: Vector3 = spec["pos"]

		var png_res := OUT_DIR.path_join("%s.png" % node_id)
		var depth_res := OUT_DIR.path_join("%s_depth.png" % node_id)
		var em_res := OUT_DIR.path_join("%s_emissive.png" % node_id)
		var tres_res := OUT_DIR.path_join("%s.tres" % node_id)

		if not tres_only:
			var res := _render_indoor_room(node_id) if is_indoor else _render_outdoor_city(node_id, cam_pos)
			var img: Image = res["image"]
			var depth_buf: PackedFloat32Array = res["depth"]
			var em_img: Image = res["emissive"]
			img.save_png(ProjectSettings.globalize_path(png_res))
			_save_depth_16bit_png(ProjectSettings.globalize_path(depth_res), depth_buf)
			em_img.save_png(ProjectSettings.globalize_path(em_res))
			_write_import(ProjectSettings.globalize_path(png_res), false)
			_write_import(ProjectSettings.globalize_path(depth_res), true)
			_write_import(ProjectSettings.globalize_path(em_res), false)

		_write_node_tres(spec, png_res, depth_res, em_res, tres_res)
		print("Generated neighborhood node: %s -> %s" % [node_id, tres_res])

	print("SUCCESS: Generated %d neighborhood nodes in %s" % [NODE_SPECS.size(), OUT_DIR])
	quit(0)


func _render_outdoor_city(node_id: String, cam_pos: Vector3) -> Dictionary:
	var img := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGB8)
	var em := Image.create(EMISSIVE_W, EMISSIVE_H, false, Image.FORMAT_L8)
	em.fill(Color(0, 0, 0))
	var depth_buf := PackedFloat32Array()
	depth_buf.resize(WIDTH * HEIGHT)
	depth_buf.fill(INF_DEPTH)

	var sky_zenith := Color(0.14, 0.34, 0.68)
	var sky_mid := Color(0.42, 0.66, 0.90)
	var sky_horizon := Color(0.84, 0.89, 0.94)
	var skyline_col := Color(0.54, 0.60, 0.68)

	# City blocks (4 quadrants separated by Main St Z in [-4..+4] and Oak Ave X in [-4..+4])
	# Plus Harbor Plaza (X > 18) and Elm Park (Z > 18).
	var buildings := [
		# NW Block (Corner Cafe at X=[-16..-5.2], Z=[-18..-5.2])
		{"min": Vector3(-18.0, GROUND_Y, -18.0), "max": Vector3(-5.2, GROUND_Y + 5.2, -5.2), "col": Color(0.74, 0.36, 0.28), "style": 0},
		# NE Block (North of Main St, East of Oak Ave)
		{"min": Vector3(5.2, GROUND_Y, -18.0), "max": Vector3(17.5, GROUND_Y + 5.6, -5.2), "col": Color(0.76, 0.70, 0.56), "style": 1},
		# SW Block (Bookshop & Gallery at X=[-18..-5.2], Z=[5.2..18.0])
		{"min": Vector3(-18.0, GROUND_Y, 5.2), "max": Vector3(-5.2, GROUND_Y + 5.0, 18.0), "col": Color(0.38, 0.48, 0.60), "style": 2},
		# SE Block (Brick buildings framing Lantern Alley around X=6..18, Z=6..18)
		{"min": Vector3(5.2, GROUND_Y, 5.2), "max": Vector3(10.0, GROUND_Y + 4.8, 18.0), "col": Color(0.60, 0.46, 0.34), "style": 3},
		{"min": Vector3(14.2, GROUND_Y, 5.2), "max": Vector3(19.0, GROUND_Y + 5.4, 18.0), "col": Color(0.44, 0.38, 0.52), "style": 3},
		# West street buildings
		{"min": Vector3(-28.0, GROUND_Y, -18.0), "max": Vector3(-20.0, GROUND_Y + 4.8, -5.2), "col": Color(0.52, 0.60, 0.56), "style": 1},
	]

	for y in range(HEIGHT):
		var v := (float(y) + 0.5) / float(HEIGHT)
		var lat := (0.5 - v) * PI
		var sin_lat := sin(lat)
		var cos_lat := cos(lat)

		var row_sky: Color
		if lat >= 0.0:
			var t := lat / (PI * 0.5)
			row_sky = sky_horizon.lerp(sky_mid, minf(t / 0.34, 1.0)) if t < 0.34 else sky_mid.lerp(sky_zenith, (t - 0.34) / 0.66)
		else:
			row_sky = Color(0.24, 0.26, 0.30)

		for x in range(WIDTH):
			var dx := cos_lat * _sin_phi[x]
			var dy := sin_lat
			var dz := -cos_lat * _cos_phi[x]

			var col := row_sky
			var em_val := 0.0
			var best_t := INF_DEPTH

			# Soft clouds in upper sky
			if dy > 0.08:
				var cloud := sin(dx * 5.2 + dz * 3.1) * cos(dx * 2.7 - dz * 4.4)
				if cloud > 0.32:
					col = col.lerp(Color(0.96, 0.97, 0.99), clampf((cloud - 0.32) * 1.1, 0.0, 0.55))

			# Distant city skyline / harbor silhouette at horizon
			if dy >= -0.01 and dy < 0.14:
				var ang := atan2(dx, -dz)
				var h_sky := 0.03 + 0.045 * maxf(sin(ang * 11.0 + 0.7), 0.0) + 0.035 * maxf(cos(ang * 19.0), 0.0)
				if dy < h_sky:
					col = skyline_col.lerp(sky_horizon, 0.35)
					# Harbor water shimmer to the East (+X)
					if dx > 0.45 and dy < 0.015:
						col = Color(0.32, 0.54, 0.72)

			# Ground plane (y = GROUND_Y relative to CAM_Y => -1.5m below camera)
			if dy < -0.008:
				var t_g := (GROUND_Y - CAM_Y) / dy
				if t_g > 0.1 and t_g < 140.0:
					var wx := cam_pos.x + dx * t_g
					var wz := cam_pos.z + dz * t_g
					col = _sample_city_ground(wx, wz)
					var fog := clampf((t_g - 28.0) / 110.0, 0.0, 0.65)
					col = col.lerp(sky_horizon, fog)
					best_t = t_g

			# Test building AABBs
			var dir_v := Vector3(dx, dy, dz)
			for b in buildings:
				var bmin: Vector3 = b["min"]
				var bmax: Vector3 = b["max"]
				var t_b := _intersect_aabb(Vector3(cam_pos.x, CAM_Y, cam_pos.z), dir_v, bmin, bmax)
				if t_b > 0.2 and t_b < best_t:
					best_t = t_b
					var hit := Vector3(cam_pos.x, CAM_Y, cam_pos.z) + dir_v * t_b
					var sampled := _sample_city_facade(hit, bmin, bmax, b["col"], int(b["style"]))
					col = sampled["color"]
					em_val = sampled["emissive"]
					var fog_b := clampf((t_b - 28.0) / 110.0, 0.0, 0.50)
					col = col.lerp(sky_horizon, fog_b)

			img.set_pixel(x, y, col)
			depth_buf[y * WIDTH + x] = best_t
			if em_val > 0.05 and (x % 2 == 0) and (y % 2 == 0):
				em.set_pixel(x / 2, y / 2, Color(em_val, em_val, em_val))

	# Paint outdoor street furniture (trees, benches, fountain, parked cars, signs) back-to-front
	var props := [
		{"kind": "tree", "pos": Vector3(-7.0, GROUND_Y, -4.6)},
		{"kind": "tree", "pos": Vector3(7.0, GROUND_Y, -4.6)},
		{"kind": "tree", "pos": Vector3(-3.5, GROUND_Y, 21.0)},
		{"kind": "tree", "pos": Vector3(3.5, GROUND_Y, 21.0)},
		{"kind": "tree", "pos": Vector3(22.0, GROUND_Y, -4.5)},
		{"kind": "tree", "pos": Vector3(22.0, GROUND_Y, 4.5)},
		{"kind": "car", "pos": Vector3(-13.2, GROUND_Y, -2.8), "col": Color(0.76, 0.20, 0.18)},
		{"kind": "car", "pos": Vector3(13.8, GROUND_Y, -2.8), "col": Color(0.20, 0.42, 0.76)},
		{"kind": "fountain", "pos": Vector3(24.0, GROUND_Y, 0.0)},
		{"kind": "fountain", "pos": Vector3(1.5, GROUND_Y, 23.0)},
	]
	for p in props:
		var ppos: Vector3 = p["pos"]
		if ppos.distance_to(Vector3(cam_pos.x, GROUND_Y, cam_pos.z)) > 36.0:
			continue
		if p["kind"] == "tree":
			_draw_tree_at(img, em, depth_buf, cam_pos, ppos.x, ppos.z)
		elif p["kind"] == "car":
			_draw_car_at(img, em, depth_buf, cam_pos, ppos.x, ppos.z, p["col"])
		elif p["kind"] == "fountain":
			_draw_fountain_at(img, depth_buf, cam_pos, ppos.x, ppos.z)

	if node_id == "alley_neon":
		# Add glowing overhead neon banners across Lantern Alley
		_draw_box_world(img, em, depth_buf, cam_pos, Vector3(12.0, GROUND_Y + 2.9, 9.5), Vector3(1.4, 0.32, 0.08), Color(0.95, 0.28, 0.65), 1.0)
		_draw_box_world(img, em, depth_buf, cam_pos, Vector3(12.0, GROUND_Y + 3.1, 14.5), Vector3(1.4, 0.32, 0.08), Color(0.22, 0.88, 0.85), 1.0)

	return {"image": img, "depth": depth_buf, "emissive": em}


func _render_indoor_room(node_id: String) -> Dictionary:
	var img := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGB8)
	var em := Image.create(EMISSIVE_W, EMISSIVE_H, false, Image.FORMAT_L8)
	em.fill(Color(0, 0, 0))
	var depth_buf := PackedFloat32Array()
	depth_buf.resize(WIDTH * HEIGHT)
	depth_buf.fill(INF_DEPTH)

	var is_cafe := (node_id == "cafe_interior")
	var rmin := Vector3(-4.2, GROUND_Y, -4.2)
	var rmax := Vector3(4.2, GROUND_Y + 3.4, 4.2)

	for y in range(HEIGHT):
		var v := (float(y) + 0.5) / float(HEIGHT)
		var lat := (0.5 - v) * PI
		var sin_lat := sin(lat)
		var cos_lat := cos(lat)

		for x in range(WIDTH):
			var dx := cos_lat * _sin_phi[x]
			var dy := sin_lat
			var dz := -cos_lat * _cos_phi[x]
			var ro := Vector3(0.0, CAM_Y, 0.0)
			var rd := Vector3(dx, dy, dz)

			# Ray-box interior intersection (min positive distance to 6 room planes)
			var best_t := INF_DEPTH
			var hit_face := 0 # 0=floor, 1=ceiling, 2=wall
			for axis in range(3):
				if absf(rd[axis]) < 1e-6:
					continue
				var t1 := (rmin[axis] - ro[axis]) / rd[axis]
				var t2 := (rmax[axis] - ro[axis]) / rd[axis]
				var t_hit := t1 if t1 > 0.05 else t2
				if t_hit > 0.05 and t_hit < best_t:
					best_t = t_hit
					hit_face = axis # 1 = Y (floor/ceiling)

			var hit := ro + rd * best_t
			var col := Color(0.5, 0.4, 0.3)
			var em_val := 0.0

			if absf(hit.y - rmin.y) < 0.03:
				# Floor: warm oak floorboards or checkerboard cafe tile
				var plank := floori((hit.x + 10.0) * 2.5) + floori((hit.z + 10.0) * 1.2)
				col = Color(0.56, 0.38, 0.24) if (plank % 2 == 0) else Color(0.48, 0.32, 0.20)
				if is_cafe and (floori(hit.x * 2.0) + floori(hit.z * 2.0)) % 2 == 0:
					col = col.lerp(Color(0.82, 0.78, 0.70), 0.35)
			elif absf(hit.y - rmax.y) < 0.03:
				# Ceiling + warm pendant lights
				col = Color(0.84, 0.80, 0.74) if is_cafe else Color(0.76, 0.76, 0.78)
				if absf(hit.x) < 0.35 and (absf(hit.z + 1.5) < 0.35 or absf(hit.z - 1.5) < 0.35):
					col = Color(1.0, 0.92, 0.72)
					em_val = 1.0
			else:
				# Walls
				var wall_base := Color(0.78, 0.66, 0.52) if is_cafe else Color(0.88, 0.86, 0.82)
				col = wall_base
				# Wainscoting lower trim
				if hit.y < GROUND_Y + 0.95:
					col = Color(0.36, 0.24, 0.16)
				# East exit door back to Oak Ave (+X wall)
				if hit.x > rmax.x - 0.05 and absf(hit.z) < 0.95 and hit.y < GROUND_Y + 2.2:
					if hit.y > GROUND_Y + 1.1 and absf(hit.z) < 0.6:
						col = Color(0.68, 0.84, 0.95) # Glass door window looking outside
						em_val = 0.6
					else:
						col = Color(0.42, 0.26, 0.16)
				# Street-facing picture window on North/East wall
				elif hit.z < rmin.z + 0.05 and absf(hit.x) < 1.8 and hit.y > GROUND_Y + 0.95 and hit.y < GROUND_Y + 2.4:
					col = Color(0.74, 0.86, 0.96)
					em_val = 0.55
				# Gallery framed art prints on walls in gallery_interior
				elif not is_cafe and hit.y > GROUND_Y + 1.2 and hit.y < GROUND_Y + 2.4:
					if absf(fposmod(hit.x + hit.z + 10.0, 2.2) - 1.1) < 0.45:
						col = Color(0.24, 0.48, 0.64) if int(floor(hit.x + hit.z)) % 2 == 0 else Color(0.82, 0.46, 0.32)

			img.set_pixel(x, y, col)
			depth_buf[y * WIDTH + x] = best_t
			if em_val > 0.05 and (x % 2 == 0) and (y % 2 == 0):
				em.set_pixel(x / 2, y / 2, Color(em_val, em_val, em_val))

	# Interior counter / table props
	if is_cafe:
		_draw_box_world(img, em, depth_buf, Vector3.ZERO, Vector3(-1.8, GROUND_Y + 0.55, -1.8), Vector3(1.1, 0.55, 0.55), Color(0.46, 0.28, 0.16), 0.0)
	else:
		_draw_box_world(img, em, depth_buf, Vector3.ZERO, Vector3(-1.5, GROUND_Y + 0.45, -0.5), Vector3(0.65, 0.45, 0.65), Color(0.54, 0.36, 0.22), 0.0)

	return {"image": img, "depth": depth_buf, "emissive": em}


func _sample_city_ground(wx: float, wz: float) -> Color:
	var asphalt_dark := Color(0.17, 0.18, 0.21)
	var asphalt_light := Color(0.21, 0.22, 0.25)
	var sidewalk_a := Color(0.56, 0.54, 0.50)
	var sidewalk_b := Color(0.50, 0.48, 0.44)
	var paint_white := Color(0.92, 0.93, 0.90)
	var paint_yellow := Color(0.92, 0.74, 0.22)
	var grass := Color(0.26, 0.46, 0.22)
	var plaza_tile := Color(0.64, 0.60, 0.54)

	# Elm Pocket Park (Z > 18)
	if wz > 18.0:
		if absf(wx) < 1.8:
			return plaza_tile # Gravel path
		var speck := posmod(floori(wx * 2.0) * 5 + floori(wz * 2.0) * 11, 3)
		return grass.lightened(0.05 * float(speck))

	# Harbor View Plaza (X > 18)
	if wx > 18.0:
		var checker := (floori(wx * 0.9) + floori(wz * 0.9)) % 2 == 0
		return plaza_tile if checker else plaza_tile.darkened(0.10)

	# Lantern Alley pedestrian brick (X in [9.5..14.5], Z > 4.2)
	if wx >= 9.5 and wx <= 14.5 and wz >= 4.2:
		return Color(0.48, 0.30, 0.26) if (floori(wx * 2.0) + floori(wz * 2.0)) % 2 == 0 else Color(0.42, 0.26, 0.22)

	# Main St East-West Roadway (Z in [-3.4..+3.4], X <= 18.0)
	var on_main_road := (absf(wz) <= 3.4 and wx <= 18.0)
	# Oak Ave North-South Roadway (X in [-3.4..+3.4], Z <= 18.0)
	var on_oak_road := (absf(wx) <= 3.4 and wz <= 18.0)

	if on_main_road or on_oak_road:
		# 4-way crosswalks around crossroads_main (X/Z ~ +/-3.4..5.0)
		if absf(wx) <= 3.2 and absf(absf(wz) - 4.2) < 0.85:
			if fposmod(wx + 20.0, 0.9) < 0.48:
				return paint_white
		if absf(wz) <= 3.2 and absf(absf(wx) - 4.2) < 0.85:
			if fposmod(wz + 20.0, 0.9) < 0.48:
				return paint_white
		# Additional mid-block crosswalks at X = +/-12
		if absf(wz) <= 3.1 and (absf(wx + 12.0) < 0.85 or absf(wx - 12.0) < 0.85):
			if fposmod(wz + 20.0, 0.9) < 0.48:
				return paint_white
		# Center yellow dashed lines
		if on_main_road and not on_oak_road and absf(wz) < 0.10 and fposmod(wx + 40.0, 2.2) < 1.0:
			return paint_yellow
		if on_oak_road and not on_main_road and absf(wx) < 0.10 and fposmod(wz + 40.0, 2.2) < 1.0:
			return paint_yellow
		return asphalt_dark if (floori((wx + 0.13) * 2.0) + floori(wz * 2.0)) % 2 == 0 else asphalt_light

	# Sidewalks & curbs bordering roads
	var joint := absf(fposmod(wx * 0.8, 1.0)) < 0.05 or absf(fposmod(wz * 0.8, 1.0)) < 0.05
	if joint:
		return sidewalk_b.darkened(0.22)
	return sidewalk_a if (floori(wx * 0.8) + floori(wz * 0.8)) % 2 == 0 else sidewalk_b


func _sample_city_facade(hit: Vector3, bmin: Vector3, bmax: Vector3, base: Color, style: int) -> Dictionary:
	var h_rel := hit.y - GROUND_Y
	var height := bmax.y - bmin.y
	if h_rel > height - 0.30:
		return {"color": base.darkened(0.35), "emissive": 0.0}

	var u_wall := (hit.x + hit.z) * 0.5
	var local := fposmod(u_wall + 100.0, 4.0)
	if local < 0.14 or local > 3.86:
		return {"color": base.darkened(0.28), "emissive": 0.0}

	# Ground-floor shopfront windows (warm emissive glow at night!)
	if h_rel >= 0.60 and h_rel <= 2.15 and local >= 0.70 and local <= 3.30:
		if h_rel >= 1.95:
			# Striped awning
			var stripe := posmod(floori(local * 4.0), 2)
			var awn := Color(0.80, 0.22, 0.18) if style % 2 == 0 else Color(0.20, 0.52, 0.38)
			return {"color": awn if stripe == 0 else Color(0.95, 0.93, 0.88), "emissive": 0.0}
		if local >= 0.85 and local <= 1.55 and h_rel <= 1.90:
			# Doorway
			return {"color": Color(0.32, 0.20, 0.14), "emissive": 0.35 if h_rel > 1.1 else 0.0}
		# Lit glass window
		return {"color": Color(0.95, 0.86, 0.58) if h_rel < 1.4 else Color(0.64, 0.78, 0.88), "emissive": 0.85}

	# Upper story windows
	if h_rel >= 2.85 and h_rel <= 4.05 and ((local >= 0.7 and local <= 1.5) or (local >= 2.5 and local <= 3.3)):
		var lit := (posmod(floori(u_wall) + floori(hit.y), 3) != 0)
		return {"color": Color(0.94, 0.84, 0.52) if lit else Color(0.24, 0.30, 0.38), "emissive": 0.75 if lit else 0.0}

	return {"color": base, "emissive": 0.0}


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


func _draw_box_world(img: Image, em: Image, depth_buf: PackedFloat32Array, cam_pos: Vector3, center: Vector3, half_size: Vector3, color: Color, emissive_val: float) -> void:
	var rel := center - Vector3(cam_pos.x, 0.0, cam_pos.z)
	var min_x := rel.x - half_size.x
	var max_x := rel.x + half_size.x
	var min_y := (rel.y - CAM_Y) - half_size.y
	var max_y := (rel.y - CAM_Y) + half_size.y
	var min_z := rel.z - half_size.z
	var max_z := rel.z + half_size.z

	var phis: Array[float] = []
	var lat_min := PI * 0.5
	var lat_max := -PI * 0.5
	for ix in [min_x, max_x]:
		for iy in [min_y, max_y]:
			for iz in [min_z, max_z]:
				var r_xz := sqrt(ix * ix + iz * iz)
				phis.append(atan2(ix, -iz))
				var lat := atan2(iy, maxf(r_xz, 0.001))
				lat_min = minf(lat_min, lat)
				lat_max = maxf(lat_max, lat)

	var ref_phi := phis[0]
	var min_dp := 0.0
	var max_dp := 0.0
	for p in phis:
		var dp := wrapf(p - ref_phi, -PI, PI)
		min_dp = minf(min_dp, dp)
		max_dp = maxf(max_dp, dp)
	if max_dp - min_dp > PI:
		return

	var y_top := clampi(floori((0.5 - lat_max / PI) * float(HEIGHT)) - 1, 0, HEIGHT - 1)
	var y_bot := clampi(ceili((0.5 - lat_min / PI) * float(HEIGHT)) + 1, 0, HEIGHT - 1)
	var px_lo := floori((wrapf(ref_phi + min_dp, 0.0, TAU) / TAU) * float(WIDTH)) - 1
	var px_hi := ceili((wrapf(ref_phi + min_dp, 0.0, TAU) / TAU + (max_dp - min_dp) / TAU) * float(WIDTH)) + 1

	var outline_col := color.darkened(0.60)
	for py in range(y_top, y_bot + 1):
		var v := (float(py) + 0.5) / float(HEIGHT)
		var lat := (0.5 - v) * PI
		var sin_lat := sin(lat)
		var cos_lat := cos(lat)
		for px_raw in range(px_lo, px_hi + 1):
			var px := posmod(px_raw, WIDTH)
			var d := Vector3(cos_lat * _sin_phi[px], sin_lat, -cos_lat * _cos_phi[px])
			var t := _intersect_aabb(Vector3.ZERO, d, Vector3(min_x, min_y, min_z), Vector3(max_x, max_y, max_z))
			var d_idx := py * WIDTH + px
			if t > 0.15 and t <= depth_buf[d_idx]:
				depth_buf[d_idx] = t
				var hit := d * t
				var shaded := color
				if absf(absf(hit.x - rel.x) - half_size.x) < 0.04 or absf(absf(hit.y - (rel.y - CAM_Y)) - half_size.y) < 0.04:
					shaded = outline_col
				img.set_pixel(px, py, shaded)
				if emissive_val > 0.05 and (px % 2 == 0) and (py % 2 == 0):
					em.set_pixel(px / 2, py / 2, Color(emissive_val, emissive_val, emissive_val))


func _draw_car_at(img: Image, em: Image, depth_buf: PackedFloat32Array, cam_pos: Vector3, wx: float, wz: float, body_col: Color) -> void:
	_draw_box_world(img, em, depth_buf, cam_pos, Vector3(wx, GROUND_Y + 0.42, wz), Vector3(1.1, 0.28, 0.46), body_col, 0.0)
	_draw_box_world(img, em, depth_buf, cam_pos, Vector3(wx, GROUND_Y + 0.84, wz), Vector3(0.60, 0.22, 0.40), Color(0.68, 0.80, 0.88), 0.0)
	_draw_box_world(img, em, depth_buf, cam_pos, Vector3(wx - 0.65, GROUND_Y + 0.18, wz + 0.03), Vector3(0.18, 0.18, 0.46), Color(0.12, 0.12, 0.14), 0.0)
	_draw_box_world(img, em, depth_buf, cam_pos, Vector3(wx + 0.65, GROUND_Y + 0.18, wz + 0.03), Vector3(0.18, 0.18, 0.46), Color(0.12, 0.12, 0.14), 0.0)


func _draw_tree_at(img: Image, em: Image, depth_buf: PackedFloat32Array, cam_pos: Vector3, wx: float, wz: float) -> void:
	_draw_box_world(img, em, depth_buf, cam_pos, Vector3(wx, GROUND_Y + 0.85, wz), Vector3(0.16, 0.85, 0.16), Color(0.36, 0.24, 0.14), 0.0)
	_draw_box_world(img, em, depth_buf, cam_pos, Vector3(wx, GROUND_Y + 2.05, wz), Vector3(0.90, 0.60, 0.72), Color(0.18, 0.46, 0.20), 0.0)
	_draw_box_world(img, em, depth_buf, cam_pos, Vector3(wx, GROUND_Y + 2.70, wz), Vector3(0.62, 0.40, 0.54), Color(0.25, 0.56, 0.25), 0.0)


func _draw_fountain_at(img: Image, depth_buf: PackedFloat32Array, cam_pos: Vector3, wx: float, wz: float) -> void:
	var em_dummy := Image.create(1, 1, false, Image.FORMAT_L8)
	_draw_box_world(img, em_dummy, depth_buf, cam_pos, Vector3(wx, GROUND_Y + 0.30, wz), Vector3(0.75, 0.30, 0.75), Color(0.62, 0.64, 0.68), 0.0)
	_draw_box_world(img, em_dummy, depth_buf, cam_pos, Vector3(wx, GROUND_Y + 0.65, wz), Vector3(0.45, 0.12, 0.45), Color(0.32, 0.68, 0.88), 0.0)


func _write_import(abs_png: String, is_depth: bool) -> void:
	var lines := PackedStringArray([
		"[remap]", "", "importer=\"texture\"", "type=\"CompressedTexture2D\"", "",
		"[deps]", "", "source_file=\"%s\"" % ProjectSettings.localize_path(abs_png), "",
		"[params]", "",
		"compress/mode=0",
		"mipmaps/generate=false",
		"detect_3d/compress_to=0",
		"process/hdr_as_srgb=false",
	])
	if is_depth:
		lines.append("process/fix_alpha_border=false")
	var f := FileAccess.open(abs_png + ".import", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines) + "\n")
		f.close()


func _write_node_tres(spec: Dictionary, png_res: String, depth_res: String, em_res: String, tres_res: String) -> void:
	var exits_arr: Array = spec["exits"]
	var obstacles_arr: Array = spec["obstacles"]
	var lines := PackedStringArray([
		"[gd_resource type=\"Resource\" script_class=\"PanoramaNode\" load_steps=6 format=3]",
		"",
		"[ext_resource type=\"Script\" path=\"res://scripts/panorama_node.gd\" id=\"1_pnode\"]",
		"[ext_resource type=\"Script\" path=\"res://scripts/node_exit.gd\" id=\"2_nexit\"]",
		"[ext_resource type=\"Texture2D\" path=\"%s\" id=\"3_pano\"]" % png_res,
		"[ext_resource type=\"Texture2D\" path=\"%s\" id=\"4_depth\"]" % depth_res,
		"[ext_resource type=\"Texture2D\" path=\"%s\" id=\"5_emissive\"]" % em_res,
		"",
	])

	var sub_ids := PackedStringArray()
	for ei in range(exits_arr.size()):
		var ex: Dictionary = exits_arr[ei]
		var sid := "NodeExit_%d" % ei
		sub_ids.append("SubResource(\"%s\")" % sid)
		var trig: Vector3 = ex["trig"]
		var spw: Vector3 = ex["spawn"]
		lines.append("[sub_resource type=\"Resource\" id=\"%s\"]" % sid)
		lines.append("script = ExtResource(\"2_nexit\")")
		lines.append("target_node_id = \"%s\"" % ex["target"])
		lines.append("direction_label = \"%s\"" % ex["label"])
		lines.append("exit_type = %d" % int(ex["type"]))
		lines.append("trigger_position_local = Vector3(%s, %s, %s)" % [trig.x, trig.y, trig.z])
		lines.append("trigger_radius_m = 0.65")
		lines.append("spawn_position_local = Vector3(%s, %s, %s)" % [spw.x, spw.y, spw.z])
		lines.append("requires_walk_signal = %s" % ("true" if bool(ex["walk_sig"]) else "false"))
		lines.append("")

	var pos: Vector3 = spec["pos"]
	var b: Rect2 = spec["bounds"]
	var obs_strs := PackedStringArray()
	for ob in obstacles_arr:
		var r: Rect2 = ob
		obs_strs.append("Rect2(%s, %s, %s, %s)" % [r.position.x, r.position.y, r.size.x, r.size.y])

	var gps_lat := 37.774900 + (-pos.z / 111320.0)
	var gps_lon := -122.419400 + (pos.x / (111320.0 * cos(deg_to_rad(37.7749))))

	lines.append("[resource]")
	lines.append("script = ExtResource(\"1_pnode\")")
	lines.append("node_id = \"%s\"" % spec["id"])
	lines.append("display_name = \"%s\"" % spec["name"])
	lines.append("street_name = \"%s\"" % spec["street"])
	lines.append("environment_type = %d" % int(spec["env"]))
	lines.append("is_indoor = %s" % ("true" if bool(spec["indoor"]) else "false"))
	lines.append("panorama_texture = ExtResource(\"3_pano\")")
	lines.append("depth_map = ExtResource(\"4_depth\")")
	lines.append("emissive_mask = ExtResource(\"5_emissive\")")
	lines.append("near_max_depth = 0.32")
	lines.append("mid_max_depth = 0.96")
	lines.append("capture_position_world_m = Vector3(%s, %s, %s)" % [pos.x, pos.y, pos.z])
	lines.append("capture_heading_degrees = %s" % float(spec["heading"]))
	lines.append("gps_lat = %s" % snappedf(gps_lat, 0.000001))
	lines.append("gps_lon = %s" % snappedf(gps_lon, 0.000001))
	lines.append("walkable_bounds_xz = Rect2(%s, %s, %s, %s)" % [b.position.x, b.position.y, b.size.x, b.size.y])
	lines.append("obstacle_boxes_xz = Array[Rect2]([%s])" % ", ".join(obs_strs))
	lines.append("exits = Array[ExtResource(\"2_nexit\")]([%s])" % ", ".join(sub_ids))
	lines.append("walkable_half_width_m = 3.2")

	var f := FileAccess.open(ProjectSettings.globalize_path(tres_res), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines) + "\n")
		f.close()


func _save_depth_16bit_png(abs_path: String, depth_buf: PackedFloat32Array) -> int:
	var stride := 1 + WIDTH * 2
	var raw := PackedByteArray()
	raw.resize(HEIGHT * stride)
	for y in range(HEIGHT):
		var row_off := y * stride
		raw[row_off] = 0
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
	ihdr[8] = 16
	ihdr[9] = 0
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
