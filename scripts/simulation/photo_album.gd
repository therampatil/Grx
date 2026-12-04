class_name PhotoAlbum
extends RefCounted
## Handles depth-map & 3D dynamic vehicle occlusion checks, real thumbnail capture
## to user://album/, and living-world photo mission tracking.

const ALBUM_DIR := "user://album"
const LINEAR_MAX_DEPTH_M := 20.0

var entries: Array[Dictionary] = []
var completed_missions: Dictionary = {}

var _cached_depth_node_id: String = ""
var _cached_depth_img: Image = null


func clear() -> void:
	entries.clear()
	completed_missions.clear()


func serialize() -> Dictionary:
	return {
		"entries": entries.duplicate(true),
		"missions": completed_missions.duplicate(true),
	}


func deserialize(data: Dictionary) -> void:
	entries.clear()
	completed_missions.clear()
	var raw_entries: Variant = data.get("entries", [])
	if raw_entries is Array:
		for item in raw_entries:
			if item is Dictionary:
				entries.append(item.duplicate(true))
	var raw_missions: Variant = data.get("missions", {})
	if raw_missions is Dictionary:
		for k in (raw_missions as Dictionary).keys():
			completed_missions[str(k)] = bool(raw_missions[k])


func invalidate_depth_cache() -> void:
	_cached_depth_node_id = ""
	_cached_depth_img = null


func is_target_occluded(
	cam_pos: Vector3,
	target_local_pos: Vector3,
	node: PanoramaNode,
	vehicle_boxes_xz: Array[Rect2]
) -> bool:
	# 1. Dynamic 3D vehicle occlusion (bus/van/sedan passing between camera and low target)
	var ray_xz_start := Vector2(cam_pos.x, cam_pos.z)
	var ray_xz_end := Vector2(target_local_pos.x, target_local_pos.z)
	var total_dist_xz := ray_xz_start.distance_to(ray_xz_end)
	if total_dist_xz > 0.2:
		for box in vehicle_boxes_xz:
			var t_hit := _segment_aabb_2d_t(ray_xz_start, ray_xz_end, box)
			if t_hit > 0.02 and t_hit < 0.96:
				var hit_y := lerpf(cam_pos.y, target_local_pos.y, t_hit)
				if hit_y >= -1.25 and hit_y <= 0.15:
					return true

	# 2. Equirectangular depth_map occlusion check
	if node == null or node.depth_map == null:
		return false
	if _cached_depth_node_id != node.node_id or _cached_depth_img == null:
		_cached_depth_node_id = node.node_id
		_cached_depth_img = node.depth_map.get_image()
	if _cached_depth_img == null or _cached_depth_img.is_empty():
		return false

	# Depth map is anchored around sphere center (0, 0.3, 0)
	var sphere_origin := Vector3(0.0, 0.3, 0.0)
	var to_target := target_local_pos - sphere_origin
	var target_dist := to_target.length()
	if target_dist <= 0.25:
		return false
	var dir := to_target / target_dist
	var phi := atan2(dir.x, -dir.z)
	var u := wrapf(phi / TAU, 0.0, 1.0)
	var lat := asin(clampf(dir.y, -1.0, 1.0))
	var v := clampf(0.5 - lat / PI, 0.0, 0.999)

	var px := clampi(int(floor(u * float(_cached_depth_img.get_width()))), 0, _cached_depth_img.get_width() - 1)
	var py := clampi(int(floor(v * float(_cached_depth_img.get_height()))), 0, _cached_depth_img.get_height() - 1)
	var d_norm := _cached_depth_img.get_pixel(px, py).r
	if d_norm <= 0.002:
		return false # Sky / far horizon >= 20m

	var env_dist := (1.0 - d_norm) * LINEAR_MAX_DEPTH_M
	# Occluded if an opaque building/wall in the panorama sits meaningfully closer than the target
	return env_dist < (target_dist - 0.65)


func record_capture(
	world_vp: SubViewport,
	target_id: String,
	subject_name: String,
	node: PanoramaNode,
	time_str: String,
	weather_str: String,
	zoom_factor: float,
	is_night: bool,
	is_rain: bool,
	subject_kind: String
) -> Dictionary:
	var photo_id := "photo_%04d_%d" % [entries.size() + 1, Time.get_ticks_msec() % 10000]
	var abs_dir := ProjectSettings.globalize_path(ALBUM_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var res_path := ALBUM_DIR.path_join("%s.png" % photo_id)

	var thumb := _capture_thumbnail(world_vp)
	if thumb != null:
		thumb.save_png(ProjectSettings.globalize_path(res_path))

	var mission_tag := _evaluate_missions(target_id, node, is_night, is_rain, subject_kind)
	var score := 100
	if zoom_factor >= 1.9:
		score += 25
	if not mission_tag.is_empty():
		score += 50

	var entry := {
		"photo_id": photo_id,
		"file_path": res_path,
		"target_id": target_id,
		"subject_name": subject_name,
		"node_id": node.node_id if node != null else "",
		"node_name": node.display_name if node != null else "Street",
		"game_time": time_str,
		"weather": weather_str,
		"zoom": zoom_factor,
		"score": score,
		"mission_tag": mission_tag,
	}
	entries.append(entry)
	return entry


func _evaluate_missions(target_id: String, node: PanoramaNode, is_night: bool, is_rain: bool, subject_kind: String) -> String:
	if (target_id == "neon_sign" or (node != null and node.node_id == "alley_neon")) and is_night:
		completed_missions["night_neon"] = true
		return "Night Neon"
	if subject_kind == "vehicle":
		completed_missions["street_transit"] = true
		return "City Transit"
	if subject_kind == "npc":
		completed_missions["city_portrait"] = true
		return "City Portrait"
	if target_id.begins_with("umbrella") and is_rain:
		completed_missions["rain_umbrella"] = true
		return "Rainy Shelter"
	if target_id.begins_with("cat"):
		completed_missions["neighborhood_cat"] = true
		return "Street Cat"
	return ""


func get_mission_summary() -> Array[Dictionary]:
	return [
		{"id": "night_neon", "title": "Neon at Night (7PM+)", "done": bool(completed_missions.get("night_neon", false))},
		{"id": "street_transit", "title": "Snap Moving Vehicle", "done": bool(completed_missions.get("street_transit", false))},
		{"id": "city_portrait", "title": "Portrait: Maya or Leo", "done": bool(completed_missions.get("city_portrait", false))},
		{"id": "rain_umbrella", "title": "Umbrella in Rain", "done": bool(completed_missions.get("rain_umbrella", false))},
		{"id": "neighborhood_cat", "title": "Neighborhood Cat", "done": bool(completed_missions.get("neighborhood_cat", false))},
	]


func _capture_thumbnail(world_vp: SubViewport) -> Image:
	if world_vp == null or DisplayServer.get_name() == "headless":
		var fallback := Image.create(160, 120, false, Image.FORMAT_RGBA8)
		fallback.fill(Color8(44, 52, 72, 255))
		return fallback
	var vp_img := world_vp.get_texture().get_image()
	if vp_img == null or vp_img.is_empty():
		return null
	var w := vp_img.get_width()
	var h := vp_img.get_height()
	var crop_h := mini(h, int(float(h) * 0.72))
	var crop_w := mini(w, int(float(crop_h) * (4.0 / 3.0)))
	var rect := Rect2i((w - crop_w) / 2, (h - crop_h) / 2, crop_w, crop_h)
	var cropped := vp_img.get_region(rect)
	cropped.resize(160, 120, Image.INTERPOLATE_BILINEAR)
	return cropped


func _segment_aabb_2d_t(p0: Vector2, p1: Vector2, box: Rect2) -> float:
	var d := p1 - p0
	var tmin := 0.0
	var tmax := 1.0
	var bmin := box.position
	var bmax := box.position + box.size
	for axis in range(2):
		var o := p0[axis]
		var dir_v := d[axis]
		if absf(dir_v) < 1e-6:
			if o < bmin[axis] or o > bmax[axis]:
				return -1.0
		else:
			var inv := 1.0 / dir_v
			var t1 := (bmin[axis] - o) * inv
			var t2 := (bmax[axis] - o) * inv
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			tmin = maxf(tmin, t1)
			tmax = minf(tmax, t2)
			if tmin > tmax:
				return -1.0
	return tmin
