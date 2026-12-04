class_name NpcManager
extends Node3D
## Manages autonomous sidewalk pedestrians (with crosswalk waiting and rain umbrellas)
## plus named NPCs (Maya the Barista, Leo the Street Artist) following 24h schedules
## and reacting to weather across the branching neighborhood graph.

@export var ground_y: float = -1.2
@export var idle_texture: Texture2D
@export var walk_texture: Texture2D
@export var umbrella_texture: Texture2D

var _pedestrians: Array[Dictionary] = []
var _named_npcs: Array[Dictionary] = []
var _active_node: PanoramaNode = null
var _ambient_modulate: Color = Color.WHITE


func _ready() -> void:
	if idle_texture == null:
		idle_texture = load("res://assets/sprites/character_idle.png")
	if walk_texture == null:
		walk_texture = load("res://assets/sprites/character_walk.png")
	if umbrella_texture == null:
		umbrella_texture = load("res://assets/sprites/target_umbrella_blue.png")
	_spawn_pedestrians()
	_spawn_named_npcs()


func _spawn_pedestrians() -> void:
	var configs := [
		{"id": "ped_1", "name": "Morning Commuter", "axis": "X", "lane_offset": -4.6, "min_c": -15.0, "max_c": 15.0, "coord": -10.0, "dir": 1, "speed": 1.4, "tint": Color(0.75, 0.90, 1.0)},
		{"id": "ped_2", "name": "Shopper", "axis": "X", "lane_offset": 4.6, "min_c": -15.0, "max_c": 15.0, "coord": 8.0, "dir": -1, "speed": 1.25, "tint": Color(1.0, 0.85, 0.78)},
		{"id": "ped_3", "name": "Jogger", "axis": "Z", "lane_offset": -4.6, "min_c": -15.0, "max_c": 15.0, "coord": -8.0, "dir": 1, "speed": 1.85, "tint": Color(0.82, 1.0, 0.84)},
		{"id": "ped_4", "name": "Bookworm", "axis": "Z", "lane_offset": 4.6, "min_c": -15.0, "max_c": 15.0, "coord": 9.0, "dir": -1, "speed": 1.2, "tint": Color(0.95, 0.88, 1.0)},
		{"id": "ped_5", "name": "Plaza Stroller", "node": "plaza_east", "local": Vector3(0.8, ground_y, -5.2), "range_x": 1.6, "speed": 1.0, "tint": Color(1.0, 0.96, 0.76)},
		{"id": "ped_6", "name": "Park Walker", "node": "park_plaza", "local": Vector3(-1.0, ground_y, -4.6), "range_x": 1.8, "speed": 1.1, "tint": Color(0.82, 0.95, 0.92)},
	]
	for cfg in configs:
		var sp := _make_citizen_sprite(cfg["tint"])
		var umb := _make_rain_umbrella()
		sp.add_child(umb)
		add_child(sp)
		var entry: Dictionary = cfg.duplicate()
		entry["sprite"] = sp
		entry["umbrella"] = umb
		entry["anim_t"] = randf() * 2.0
		entry["waiting"] = false
		_pedestrians.append(entry)


func _spawn_named_npcs() -> void:
	var maya := _make_citizen_sprite(Color(0.86, 1.0, 0.90))
	add_child(maya)
	_named_npcs.append({
		"id": "npc_maya",
		"name": "Maya (Barista)",
		"sprite": maya,
		"current_node": "cafe_interior",
		"local_pos": Vector3(-1.4, ground_y, -5.5),
		"speech": "Maya: The Neon Coffee Sign glows brightest after 7 PM!",
		"anim_t": 0.0,
	})

	var leo := _make_citizen_sprite(Color(1.0, 0.88, 0.74))
	add_child(leo)
	_named_npcs.append({
		"id": "npc_leo",
		"name": "Leo (Artist)",
		"sprite": leo,
		"current_node": "plaza_east",
		"local_pos": Vector3(1.4, ground_y, -4.5),
		"speech": "Leo: Catch the City Bus crossing Main & Oak, or visit Elm Park!",
		"anim_t": 0.0,
	})


func _make_citizen_sprite(tint: Color) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture = walk_texture
	sp.hframes = 6
	sp.frame = 0
	sp.offset = Vector2(0.0, 24.0)
	sp.pixel_size = 0.044
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.set_meta("base_tint", tint)
	return sp


func _make_rain_umbrella() -> Sprite3D:
	var u := Sprite3D.new()
	u.texture = umbrella_texture
	u.hframes = 2
	u.frame = 0
	u.pixel_size = 0.022
	u.position = Vector3(0.0, 1.95, 0.0)
	u.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	u.shaded = false
	u.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	u.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	u.visible = false
	return u


func set_active_node(node: PanoramaNode, ambient_modulate: Color) -> void:
	_active_node = node
	_ambient_modulate = ambient_modulate


func step_npcs(delta: float, hours: float, is_rain: bool, traffic: TrafficManager, ambient_modulate: Color) -> void:
	_ambient_modulate = ambient_modulate
	_update_named_schedules(delta, hours, is_rain)
	_update_pedestrians(delta, is_rain, traffic)


func _update_named_schedules(delta: float, hours: float, is_rain: bool) -> void:
	for npc in _named_npcs:
		var nid: String = npc["id"]
		if nid == "npc_maya":
			if hours >= 7.0 and hours < 8.5:
				npc["current_node"] = "oak_north"
				npc["local_pos"] = Vector3(-1.8, ground_y, -5.0)
			elif hours >= 8.5 and hours < 17.5:
				npc["current_node"] = "cafe_interior"
				npc["local_pos"] = Vector3(-1.3, ground_y, -5.3)
			elif hours >= 17.5 and hours < 21.5:
				npc["current_node"] = "park_plaza"
				npc["local_pos"] = Vector3(0.9, ground_y, -4.4)
			else:
				npc["current_node"] = "" # Off-duty overnight
		elif nid == "npc_leo":
			if hours >= 9.0 and hours < 18.5:
				if is_rain:
					npc["current_node"] = "gallery_interior"
					npc["local_pos"] = Vector3(-0.6, ground_y, -4.3)
				else:
					npc["current_node"] = "plaza_east"
					npc["local_pos"] = Vector3(1.5, ground_y, -4.5)
			elif hours >= 18.5 and hours < 23.0:
				npc["current_node"] = "alley_neon"
				npc["local_pos"] = Vector3(0.9, ground_y, -4.0)
			else:
				npc["current_node"] = ""

		var sp: Sprite3D = npc["sprite"]
		var matches: bool = (_active_node != null and str(npc["current_node"]) == _active_node.node_id)
		sp.visible = matches
		if matches:
			sp.position = npc["local_pos"]
			sp.texture = idle_texture
			sp.hframes = 6
			var t := float(npc["anim_t"]) + delta
			npc["anim_t"] = t
			sp.frame = int(floor(t / 0.9)) % 4
			var base_tint: Color = sp.get_meta("base_tint")
			sp.modulate = base_tint * _ambient_modulate


func _update_pedestrians(delta: float, is_rain: bool, traffic: TrafficManager) -> void:
	var active_id := _active_node.node_id if _active_node != null else ""
	var is_indoor := _active_node != null and _active_node.is_indoor
	var node_pos := _active_node.capture_position_world_m if _active_node != null else Vector3.ZERO

	for ped in _pedestrians:
		var sp: Sprite3D = ped["sprite"]
		var umb: Sprite3D = ped["umbrella"]
		if _active_node == null or is_indoor:
			sp.visible = false
			continue

		if ped.has("node"):
			# Node-local strolling citizen (plaza/park)
			if ped["node"] != active_id:
				sp.visible = false
				continue
			var dir := int(ped.get("dir", 1))
			var base_l: Vector3 = ped["local"]
			var cur_x := float(ped.get("cur_x", base_l.x))
			cur_x += float(ped["speed"]) * float(dir) * delta
			var rx := float(ped["range_x"])
			if cur_x > base_l.x + rx:
				cur_x = base_l.x + rx
				dir = -1
			elif cur_x < base_l.x - rx:
				cur_x = base_l.x - rx
				dir = 1
			ped["cur_x"] = cur_x
			ped["dir"] = dir
			sp.visible = true
			sp.position = Vector3(cur_x, ground_y, base_l.z)
			sp.flip_h = (dir < 0)
			sp.texture = walk_texture
			sp.hframes = 6
			var at := float(ped["anim_t"]) + delta
			ped["anim_t"] = at
			sp.frame = int(floor(at * 8.0)) % 6
		else:
			# Neighborhood sidewalk walker along Main St (X) or Oak Ave (Z)
			var axis: String = ped["axis"]
			var dir := int(ped["dir"])
			var coord := float(ped["coord"])
			var lane_off := float(ped["lane_offset"])
			var waiting := false
			# Wait at crosswalk edges (+/-4.5m) if traffic signal is red for pedestrian
			if traffic != null:
				var near_crosswalk := (dir > 0 and coord > -5.2 and coord < -3.6) or (dir < 0 and coord < 5.2 and coord > 3.6)
				if near_crosswalk:
					var exit_type := 2 if axis == "X" else 0
					if not traffic.is_pedestrian_walk_green(exit_type):
						waiting = true
			if not waiting:
				coord += float(ped["speed"]) * float(dir) * delta
				if coord > float(ped["max_c"]):
					coord = float(ped["max_c"])
					dir = -1
				elif coord < float(ped["min_c"]):
					coord = float(ped["min_c"])
					dir = 1
				ped["coord"] = coord
				ped["dir"] = dir

			var world_p := Vector3(coord, ground_y, lane_off) if axis == "X" else Vector3(lane_off, ground_y, coord)
			var local_p := Vector3(world_p.x - node_pos.x, ground_y, world_p.z - node_pos.z)
			sp.visible = (Vector2(local_p.x, local_p.z).length() <= 20.0)
			if sp.visible:
				sp.position = local_p
				sp.flip_h = (dir < 0) if axis == "X" else false
				var at := float(ped["anim_t"]) + delta
				ped["anim_t"] = at
				if waiting:
					sp.texture = idle_texture
					sp.hframes = 6
					sp.frame = int(floor(at / 0.9)) % 4
				else:
					sp.texture = walk_texture
					sp.hframes = 6
					sp.frame = int(floor(at * 8.0)) % 6

		if sp.visible:
			var base_tint: Color = sp.get_meta("base_tint")
			sp.modulate = base_tint * _ambient_modulate
			umb.visible = is_rain
			umb.modulate = _ambient_modulate


func get_npc_position(npc_id: String) -> Dictionary:
	for npc in _named_npcs:
		if npc["id"] == npc_id:
			return {"node_id": npc["current_node"], "local_pos": npc["local_pos"]}
	return {}


func try_interact_at_world_ray(ray_origin: Vector3, ray_dir: Vector3) -> String:
	for npc in _named_npcs:
		var sp: Sprite3D = npc["sprite"]
		if not sp.visible:
			continue
		var center := sp.global_position + Vector3(0.0, 1.0, 0.0)
		var to_c := center - ray_origin
		var proj := to_c.dot(ray_dir)
		if proj > 0.2 and proj < 12.0:
			var perp := (ray_origin + ray_dir * proj - center).length()
			if perp < 0.9:
				return npc["speech"]
	return ""


func get_photographable_npcs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for npc in _named_npcs:
		var sp: Sprite3D = npc["sprite"]
		if sp.visible:
			out.append({
				"id": npc["id"],
				"name": npc["name"],
				"world_position": sp.global_position + Vector3(0.0, 0.95, 0.0),
			})
	return out
