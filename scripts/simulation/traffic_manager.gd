class_name TrafficManager
extends Node3D
## Simulates 4-way intersection traffic signals and autonomous 3D vehicles
## (sedans, taxis, delivery vans, city buses) driving Main St (E/W) and Oak Ave (N/S),
## respecting red lights, safe following gaps, crosswalk yielding, and night headlights.

enum SignalPhase { EW_GREEN, EW_YELLOW, ALL_RED_1, NS_GREEN, NS_YELLOW, ALL_RED_2 }

@export var ground_y: float = -1.2
@export var green_duration_s: float = 10.0
@export var yellow_duration_s: float = 2.5
@export var all_red_duration_s: float = 1.0

var signal_phase: SignalPhase = SignalPhase.EW_GREEN
var _phase_timer: float = 0.0

var _vehicles: Array[Dictionary] = []
var _signal_nodes: Array[Dictionary] = []
var _active_node: PanoramaNode = null


func _ready() -> void:
	_spawn_default_fleet()
	_build_intersection_signals()


func _spawn_default_fleet() -> void:
	# Eastbound (+X, Z = +1.5) & Westbound (-X, Z = -1.5) on Main St
	# Northbound (-Z, X = +1.5) & Southbound (+Z, X = -1.5) on Oak Ave
	var specs := [
		{"id": "taxi_ew1", "name": "Yellow Taxi", "kind": "taxi", "axis": "X", "dir": 1, "lane": 1.5, "coord": -16.0, "speed": 4.4, "col": Color(0.92, 0.72, 0.14), "len": 2.3},
		{"id": "sedan_ew2", "name": "Blue Sedan", "kind": "sedan", "axis": "X", "dir": -1, "lane": -1.5, "coord": 15.0, "speed": 4.6, "col": Color(0.20, 0.44, 0.78), "len": 2.2},
		{"id": "bus_ew3", "name": "City Bus", "kind": "bus", "axis": "X", "dir": 1, "lane": 1.5, "coord": 4.0, "speed": 3.5, "col": Color(0.22, 0.56, 0.42), "len": 3.6},
		{"id": "van_ns1", "name": "Delivery Van", "kind": "van", "axis": "Z", "dir": 1, "lane": -1.5, "coord": -16.0, "speed": 4.0, "col": Color(0.86, 0.86, 0.88), "len": 2.6},
		{"id": "sedan_ns2", "name": "Red Coupe", "kind": "sedan", "axis": "Z", "dir": -1, "lane": 1.5, "coord": 14.0, "speed": 4.5, "col": Color(0.78, 0.20, 0.18), "len": 2.2},
	]
	for sp in specs:
		var root_node := _create_vehicle_mesh(sp["kind"], sp["col"], float(sp["len"]))
		add_child(root_node)
		var entry := {
			"id": sp["id"],
			"name": sp["name"],
			"kind": sp["kind"],
			"axis": sp["axis"],
			"dir": int(sp["dir"]),
			"lane": float(sp["lane"]),
			"coord": float(sp["coord"]),
			"base_speed": float(sp["speed"]),
			"cur_speed": float(sp["speed"]),
			"length_m": float(sp["len"]),
			"node": root_node,
			"headlights": root_node.get_meta("headlights"),
			"taillights": root_node.get_meta("taillights"),
			"braking": false,
		}
		_vehicles.append(entry)


func _create_vehicle_mesh(kind: String, body_col: Color, len_m: float) -> Node3D:
	var root_n := Node3D.new()
	var body_h := 0.72 if kind == "bus" else (0.62 if kind == "van" else 0.46)
	var body_w := 1.05 if kind == "bus" else 0.94

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = body_col
	body_mat.roughness = 0.7

	var chassis := MeshInstance3D.new()
	var c_mesh := BoxMesh.new()
	c_mesh.size = Vector3(body_w, body_h, len_m)
	chassis.mesh = c_mesh
	chassis.material_override = body_mat
	chassis.position = Vector3(0.0, body_h * 0.5 + 0.18, 0.0)
	root_n.add_child(chassis)

	if kind == "sedan" or kind == "taxi":
		var cab := MeshInstance3D.new()
		var cab_mesh := BoxMesh.new()
		cab_mesh.size = Vector3(body_w * 0.86, 0.42, len_m * 0.52)
		cab.mesh = cab_mesh
		var glass_mat := StandardMaterial3D.new()
		glass_mat.albedo_color = Color(0.32, 0.44, 0.54)
		cab.material_override = glass_mat
		cab.position = Vector3(0.0, body_h + 0.36, -0.05)
		root_n.add_child(cab)

	# 4 Wheels
	var wheel_mat := StandardMaterial3D.new()
	wheel_mat.albedo_color = Color(0.10, 0.10, 0.12)
	for wx in [-body_w * 0.46, body_w * 0.46]:
		for wz in [-len_m * 0.30, len_m * 0.30]:
			var w := MeshInstance3D.new()
			var wm := BoxMesh.new()
			wm.size = Vector3(0.14, 0.34, 0.34)
			w.mesh = wm
			w.material_override = wheel_mat
			w.position = Vector3(wx, 0.17, wz)
			root_n.add_child(w)

	# Headlights (+Z front in local forward if oriented properly; wait: forward is -Z in Godot)
	var hl_mat := StandardMaterial3D.new()
	hl_mat.albedo_color = Color(1.0, 0.95, 0.78)
	hl_mat.emission_enabled = true
	hl_mat.emission = Color(1.0, 0.94, 0.72)
	hl_mat.emission_energy_multiplier = 0.0
	var hl := MeshInstance3D.new()
	var hlm := BoxMesh.new()
	hlm.size = Vector3(body_w * 0.76, 0.12, 0.06)
	hl.mesh = hlm
	hl.material_override = hl_mat
	hl.position = Vector3(0.0, 0.38, -len_m * 0.5 - 0.01)
	root_n.add_child(hl)

	# Taillights (+Z rear)
	var tl_mat := StandardMaterial3D.new()
	tl_mat.albedo_color = Color(0.85, 0.12, 0.12)
	tl_mat.emission_enabled = true
	tl_mat.emission = Color(1.0, 0.15, 0.10)
	tl_mat.emission_energy_multiplier = 0.4
	var tl := MeshInstance3D.new()
	var tlm := BoxMesh.new()
	tlm.size = Vector3(body_w * 0.76, 0.12, 0.06)
	tl.mesh = tlm
	tl.material_override = tl_mat
	tl.position = Vector3(0.0, 0.40, len_m * 0.5 + 0.01)
	root_n.add_child(tl)

	root_n.set_meta("headlights", hl_mat)
	root_n.set_meta("taillights", tl_mat)
	return root_n


func _build_intersection_signals() -> void:
	# 4 corner signal posts on crossroads_main (X/Z = +/-4.4)
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.24, 0.26, 0.30)
	for sx in [-4.4, 4.4]:
		for sz in [-4.4, 4.4]:
			var post := Node3D.new()
			var pole := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.14, 2.8, 0.14)
			pole.mesh = pm
			pole.material_override = pole_mat
			pole.position = Vector3(0.0, 1.4, 0.0)
			post.add_child(pole)

			var ew_lamp := _make_signal_bulb()
			ew_lamp.position = Vector3(0.0, 2.55, 0.12)
			post.add_child(ew_lamp)

			var ns_lamp := _make_signal_bulb()
			ns_lamp.position = Vector3(0.12, 2.55, 0.0)
			post.add_child(ns_lamp)

			add_child(post)
			_signal_nodes.append({
				"root": post,
				"world_pos": Vector3(sx, ground_y, sz),
				"ew_mat": ew_lamp.material_override,
				"ns_mat": ns_lamp.material_override,
			})


func _make_signal_bulb() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 0.22, 0.22)
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color.GREEN
	m.material_override = mat
	return m


func set_active_node(node: PanoramaNode) -> void:
	_active_node = node
	_sync_visual_transforms(false, false)


func is_ew_green() -> bool:
	return signal_phase == SignalPhase.EW_GREEN


func is_ns_green() -> bool:
	return signal_phase == SignalPhase.NS_GREEN


func is_pedestrian_walk_green(exit_type: int) -> bool:
	# N/S exits cross Main St (walk safe when EW is red -> NS_GREEN); E/W exits cross Oak Ave (safe when EW_GREEN)
	if exit_type == 0 or exit_type == 1:
		return signal_phase == SignalPhase.NS_GREEN
	if exit_type == 2 or exit_type == 3:
		return signal_phase == SignalPhase.EW_GREEN
	return true


func step_traffic(delta: float, player_local_pos: Vector3, is_night: bool, is_rain: bool) -> void:
	_step_signal(delta)
	_step_vehicles(delta, player_local_pos, is_rain)
	_sync_visual_transforms(is_night, is_rain)


func _step_signal(delta: float) -> void:
	_phase_timer += delta
	while true:
		var dur := green_duration_s
		if signal_phase == SignalPhase.EW_YELLOW or signal_phase == SignalPhase.NS_YELLOW:
			dur = yellow_duration_s
		elif signal_phase == SignalPhase.ALL_RED_1 or signal_phase == SignalPhase.ALL_RED_2:
			dur = all_red_duration_s
		if _phase_timer < dur:
			break
		_phase_timer -= dur
		signal_phase = ((int(signal_phase) + 1) % 6) as SignalPhase


func _step_vehicles(delta: float, player_local_pos: Vector3, is_rain: bool) -> void:
	var player_world := Vector3.ZERO
	var has_outdoor_player := (_active_node != null and not _active_node.is_indoor)
	if has_outdoor_player:
		player_world = Vector3(_active_node.capture_position_world_m.x + player_local_pos.x, ground_y, _active_node.capture_position_world_m.z + player_local_pos.z)

	var rain_factor := 0.82 if is_rain else 1.0
	for i in range(_vehicles.size()):
		var v: Dictionary = _vehicles[i]
		var axis: String = v["axis"]
		var dir: int = int(v["dir"])
		var coord: float = float(v["coord"])
		var lane: float = float(v["lane"])
		var target_speed: float = float(v["base_speed"]) * rain_factor

		# 1. Traffic signal stop check approaching intersection at coordinate 0
		var dist_to_stop := ( -5.2 - coord) if dir > 0 else (coord - 5.2)
		var green := is_ew_green() if axis == "X" else is_ns_green()
		if not green and dist_to_stop >= 0.0 and dist_to_stop < 5.5:
			target_speed = 0.0

		# 2. Safe following distance from ahead vehicle in same lane
		for j in range(_vehicles.size()):
			if i == j:
				continue
			var other: Dictionary = _vehicles[j]
			if other["axis"] != axis or int(other["dir"]) != dir:
				continue
			var gap := (float(other["coord"]) - coord) * float(dir) - (float(other["length_m"]) * 0.5 + float(v["length_m"]) * 0.5)
			if gap > 0.0 and gap < 3.2:
				target_speed = minf(target_speed, float(other["cur_speed"]) * clampf((gap - 1.0) / 2.2, 0.0, 1.0))

		# 3. Yield to player if standing in vehicle's path
		if has_outdoor_player:
			var v_pos := Vector2(coord, lane) if axis == "X" else Vector2(lane, coord)
			var p_pos := Vector2(player_world.x, player_world.z)
			var fwd := Vector2(float(dir), 0.0) if axis == "X" else Vector2(0.0, float(dir))
			var to_p := p_pos - v_pos
			var ahead := to_p.dot(fwd)
			var lateral := absf(to_p.x * fwd.y - to_p.y * fwd.x)
			if ahead > 0.0 and ahead < 5.5 and lateral < 1.35:
				target_speed = 0.0

		var cur_s := lerpf(float(v["cur_speed"]), target_speed, clampf(delta * 4.5, 0.0, 1.0))
		v["cur_speed"] = cur_s
		v["braking"] = (target_speed < 0.25)

		coord += cur_s * float(dir) * delta
		if coord > 22.0:
			coord = -22.0
		elif coord < -22.0:
			coord = 22.0
		v["coord"] = coord


func _sync_visual_transforms(is_night: bool, is_rain: bool) -> void:
	var show_outdoor := (_active_node != null and not _active_node.is_indoor)
	var node_pos := _active_node.capture_position_world_m if _active_node != null else Vector3.ZERO

	for v in _vehicles:
		var n: Node3D = v["node"]
		if not show_outdoor:
			n.visible = false
			continue
		var coord := float(v["coord"])
		var lane := float(v["lane"])
		var world_p := Vector3(coord, ground_y, lane) if v["axis"] == "X" else Vector3(lane, ground_y, coord)
		var local_p := Vector3(world_p.x - node_pos.x, ground_y, world_p.z - node_pos.z)
		var dist := Vector2(local_p.x, local_p.z).length()
		n.visible = (dist <= 26.0)
		if n.visible:
			n.position = local_p
			var yaw := 0.0
			if v["axis"] == "X":
				yaw = -PI * 0.5 if int(v["dir"]) > 0 else PI * 0.5
			else:
				yaw = PI if int(v["dir"]) > 0 else 0.0
			n.rotation = Vector3(0.0, yaw, 0.0)
			var hl: StandardMaterial3D = v["headlights"]
			var tl: StandardMaterial3D = v["taillights"]
			hl.emission_energy_multiplier = 2.4 if (is_night or is_rain) else 0.0
			tl.emission_energy_multiplier = 2.6 if bool(v["braking"]) else (1.2 if is_night else 0.2)

	var show_signals := (_active_node != null and _active_node.node_id == "crossroads_main")
	var ew_col := _color_for_axis(true)
	var ns_col := _color_for_axis(false)
	for sig in _signal_nodes:
		var root_n: Node3D = sig["root"]
		root_n.visible = show_signals
		if show_signals:
			var wp: Vector3 = sig["world_pos"]
			root_n.position = Vector3(wp.x - node_pos.x, ground_y, wp.z - node_pos.z)
			(sig["ew_mat"] as StandardMaterial3D).albedo_color = ew_col
			(sig["ns_mat"] as StandardMaterial3D).albedo_color = ns_col


func _color_for_axis(is_ew: bool) -> Color:
	if is_ew:
		match signal_phase:
			SignalPhase.EW_GREEN: return Color(0.2, 0.95, 0.35)
			SignalPhase.EW_YELLOW: return Color(1.0, 0.82, 0.15)
			_: return Color(0.95, 0.18, 0.16)
	else:
		match signal_phase:
			SignalPhase.NS_GREEN: return Color(0.2, 0.95, 0.35)
			SignalPhase.NS_YELLOW: return Color(1.0, 0.82, 0.15)
			_: return Color(0.95, 0.18, 0.16)


func get_active_vehicle_boxes_xz() -> Array[Rect2]:
	var boxes: Array[Rect2] = []
	if _active_node == null or _active_node.is_indoor:
		return boxes
	for v in _vehicles:
		var n: Node3D = v["node"]
		if not n.visible:
			continue
		var half_x := float(v["length_m"]) * 0.55 if v["axis"] == "X" else 0.6
		var half_z := 0.6 if v["axis"] == "X" else float(v["length_m"]) * 0.55
		boxes.append(Rect2(n.position.x - half_x, n.position.z - half_z, half_x * 2.0, half_z * 2.0))
	return boxes


func get_photographable_vehicles() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _active_node == null or _active_node.is_indoor:
		return out
	for v in _vehicles:
		var n: Node3D = v["node"]
		if n.visible:
			out.append({
				"id": v["id"],
				"name": v["name"],
				"kind": v["kind"],
				"world_position": n.global_position + Vector3(0.0, 0.5, 0.0),
			})
	return out
