extends SceneTree
## Headless CLI pipeline to validate, downsample, and import real equirectangular captures
## (with optional 16-bit depth maps, night emissive masks, and branching NodeExits).
## Usage:
##   godot --headless --path . --script res://tools/import_real_panorama.gd -- <input_dir> [manifest_path]

const OUTPUT_DIR := "res://assets/textures/real"
const TARGET_WIDTH := 2048
const TARGET_HEIGHT := 1024
const ASPECT_TOLERANCE := 0.01
const METERS_PER_DEG_LAT := 111320.0
const AUTO_LINK_MAX_DIST_M := 30.0


func _initialize() -> void:
	var user_args := OS.get_cmdline_user_args()
	if user_args.is_empty():
		_fail("Missing <input_dir>. Usage: godot --headless --path . --script res://tools/import_real_panorama.gd -- <input_dir> [manifest_path]")
		return

	var input_dir := user_args[0]
	var manifest_path := user_args[1] if user_args.size() >= 2 else input_dir.path_join("manifest.json")
	var abs_input_dir := _resolve_path(input_dir)
	var abs_manifest_path := _resolve_path(manifest_path)

	if not DirAccess.dir_exists_absolute(abs_input_dir):
		_fail("Input directory does not exist: %s" % input_dir)
		return
	if not FileAccess.file_exists(abs_manifest_path):
		_fail("Manifest file not found: %s" % manifest_path)
		return

	var json_text := FileAccess.get_file_as_string(abs_manifest_path)
	if json_text.strip_edges().is_empty():
		_fail("Manifest file is empty: %s" % manifest_path)
		return

	var parsed: Variant = JSON.parse_string(json_text)
	if not (parsed is Array):
		_fail("Manifest root must be a JSON array of capture entries: %s" % manifest_path)
		return

	var entries := parsed as Array
	if entries.is_empty():
		_fail("Manifest array is empty: %s" % manifest_path)
		return

	var validated: Array[Dictionary] = []
	for idx in range(entries.size()):
		var raw_entry: Variant = entries[idx]
		if not (raw_entry is Dictionary):
			_fail("Manifest entry #%d must be a JSON object." % idx)
			return
		var entry := raw_entry as Dictionary
		for key in ["file", "lat", "lon", "altitude_m", "heading_deg"]:
			if not entry.has(key) or entry[key] == null:
				_fail("Manifest entry #%d is missing required field '%s'." % [idx, key])
				return
		var filename := str(entry["file"]).strip_edges()
		if filename.is_empty():
			_fail("Manifest entry #%d has an empty 'file' field." % idx)
			return
		if not _is_number(entry["lat"]) or not _is_number(entry["lon"]) or not _is_number(entry["altitude_m"]) or not _is_number(entry["heading_deg"]):
			_fail("Manifest entry #%d ('%s') requires numeric lat, lon, altitude_m, and heading_deg." % [idx, filename])
			return

		var src_path := filename if filename.is_absolute_path() else abs_input_dir.path_join(filename)
		if not FileAccess.file_exists(src_path):
			_fail("Source image for manifest entry #%d not found: %s" % [idx, src_path])
			return

		var img := Image.new()
		var load_err := img.load(src_path)
		if load_err != OK or img.is_empty():
			_fail("Failed to decode image '%s' (error %d)." % [src_path, load_err])
			return

		var w := img.get_width()
		var h := img.get_height()
		var ratio := float(w) / float(maxi(h, 1))
		if h <= 0 or absf(ratio - 2.0) > ASPECT_TOLERANCE:
			_fail("Invalid aspect ratio for '%s': got %dx%d (ratio %.3f), expected strict 2:1 equirectangular." % [filename, w, h, ratio])
			return

		var stem := _sanitize_stem(filename.get_file().get_basename())
		var node_id := str(entry.get("node_id", stem)).strip_edges()
		if node_id.is_empty():
			node_id = stem

		# Optional depth map (<stem>_depth.png or entry["depth_file"])
		var depth_src := ""
		if entry.has("depth_file") and not str(entry["depth_file"]).strip_edges().is_empty():
			var df := str(entry["depth_file"]).strip_edges()
			depth_src = df if df.is_absolute_path() else abs_input_dir.path_join(df)
		else:
			var auto_depth := abs_input_dir.path_join("%s_depth.png" % filename.get_file().get_basename())
			if FileAccess.file_exists(auto_depth):
				depth_src = auto_depth

		# Optional night emissive mask (<stem>_emissive.png or entry["emissive_file"])
		var emissive_src := ""
		if entry.has("emissive_file") and not str(entry["emissive_file"]).strip_edges().is_empty():
			var ef := str(entry["emissive_file"]).strip_edges()
			emissive_src = ef if ef.is_absolute_path() else abs_input_dir.path_join(ef)
		else:
			var auto_em := abs_input_dir.path_join("%s_emissive.png" % filename.get_file().get_basename())
			if FileAccess.file_exists(auto_em):
				emissive_src = auto_em

		validated.append({
			"entry": entry,
			"filename": filename,
			"stem": stem,
			"node_id": node_id,
			"display_name": str(entry.get("display_name", node_id)).strip_edges(),
			"street_name": str(entry.get("street_name", entry.get("display_name", node_id))).strip_edges(),
			"is_indoor": bool(entry.get("is_indoor", false)),
			"env_type": int(entry.get("environment_type", 4 if bool(entry.get("is_indoor", false)) else 0)),
			"src_path": src_path,
			"depth_src": depth_src,
			"emissive_src": emissive_src,
			"image": img,
			"lat": float(entry["lat"]),
			"lon": float(entry["lon"]),
			"altitude_m": float(entry["altitude_m"]),
			"heading_deg": wrapf(float(entry["heading_deg"]), -180.0, 180.0),
		})

	var abs_out_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_out_dir)

	var origin_lat := float(validated[0]["lat"])
	var origin_lon := float(validated[0]["lon"])
	var origin_alt := float(validated[0]["altitude_m"])
	var cos_lat := cos(deg_to_rad(origin_lat))

	for item in validated:
		var east_m := (float(item["lon"]) - origin_lon) * METERS_PER_DEG_LAT * cos_lat
		var north_m := (float(item["lat"]) - origin_lat) * METERS_PER_DEG_LAT
		var up_m := float(item["altitude_m"]) - origin_alt
		item["world_pos"] = Vector3(east_m, up_m, -north_m)

	for idx in range(validated.size()):
		var item := validated[idx]
		var entry: Dictionary = item["entry"]
		var stem: String = item["stem"]
		var img: Image = item["image"]
		if img.get_width() < TARGET_WIDTH or img.get_height() < TARGET_HEIGHT:
			img.resize(TARGET_WIDTH, TARGET_HEIGHT, Image.INTERPOLATE_LANCZOS)
		elif img.get_width() > 4096:
			img.resize(4096, 2048, Image.INTERPOLATE_LANCZOS)

		var png_res := OUTPUT_DIR.path_join("%s.png" % stem)
		img.save_png(ProjectSettings.globalize_path(png_res))
		_write_import(ProjectSettings.globalize_path(png_res), false)

		var depth_res := ""
		var d_src: String = item["depth_src"]
		if not d_src.is_empty() and FileAccess.file_exists(d_src):
			depth_res = OUTPUT_DIR.path_join("%s_depth.png" % stem)
			DirAccess.copy_absolute(d_src, ProjectSettings.globalize_path(depth_res))
			_write_import(ProjectSettings.globalize_path(depth_res), true)

		var em_res := ""
		var e_src: String = item["emissive_src"]
		if not e_src.is_empty() and FileAccess.file_exists(e_src):
			em_res = OUTPUT_DIR.path_join("%s_emissive.png" % stem)
			DirAccess.copy_absolute(e_src, ProjectSettings.globalize_path(em_res))
			_write_import(ProjectSettings.globalize_path(em_res), false)

		var exits_spec: Array = entry.get("exits", [])
		if exits_spec.is_empty() and validated.size() > 1:
			exits_spec = _auto_compute_exits(idx, validated)

		var tres_res := OUTPUT_DIR.path_join("%s.tres" % stem)
		var tres_txt := _build_node_tres(item, png_res, depth_res, em_res, exits_spec)
		var tres_file := FileAccess.open(ProjectSettings.globalize_path(tres_res), FileAccess.WRITE)
		if tres_file == null:
			_fail("Failed writing %s" % tres_res)
			return
		tres_file.store_string(tres_txt)
		tres_file.close()

		print("Imported [%d/%d]: %s -> %s (%dx%d), depth=%s, exits=%d" % [
			idx + 1, validated.size(), item["filename"], png_res,
			img.get_width(), img.get_height(), depth_res if not depth_res.is_empty() else "none", exits_spec.size()
		])

	print("SUCCESS: Imported %d real equirectangular panorama node(s) into %s." % [validated.size(), OUTPUT_DIR])
	quit(0)


func _auto_compute_exits(idx: int, all_items: Array[Dictionary]) -> Array:
	var cur: Dictionary = all_items[idx]
	var cur_pos: Vector3 = cur["world_pos"]
	var out: Array = []
	for j in range(all_items.size()):
		if j == idx:
			continue
		var other: Dictionary = all_items[j]
		var delta: Vector3 = other["world_pos"] - cur_pos
		var dist := Vector2(delta.x, delta.z).length()
		if dist <= 0.1 or dist > AUTO_LINK_MAX_DIST_M:
			continue
		if absf(j - idx) != 1 and dist > 16.0:
			continue
		var dir2 := Vector2(delta.x, delta.z).normalized()
		var exit_type := 2
		if absf(dir2.x) >= absf(dir2.y):
			exit_type = 2 if dir2.x >= 0.0 else 3
		else:
			exit_type = 1 if dir2.y >= 0.0 else 0
		var trig := Vector3(dir2.x * 2.6, -1.2, -4.0 + dir2.y * 2.3)
		var spawn := Vector3(-dir2.x * 2.0, -1.2, -4.0 - dir2.y * 1.8)
		out.append({
			"target": other["node_id"],
			"label": other["display_name"],
			"type": exit_type,
			"trig": [trig.x, trig.y, trig.z],
			"spawn": [spawn.x, spawn.y, spawn.z],
		})
	return out


func _resolve_path(raw: String) -> String:
	if raw.begins_with("res://") or raw.begins_with("user://"):
		return ProjectSettings.globalize_path(raw)
	if raw.is_absolute_path():
		return raw
	return ProjectSettings.globalize_path("res://").path_join(raw)


func _is_number(v: Variant) -> bool:
	return v is float or v is int


func _sanitize_stem(raw: String) -> String:
	var out := ""
	for i in range(raw.length()):
		var ch := raw[i]
		var code := ch.unicode_at(0)
		var is_alnum := (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122)
		out += ch if (is_alnum or ch == "_" or ch == "-") else "_"
	return out if not out.is_empty() else "panorama_node"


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
	var imp_file := FileAccess.open(abs_png + ".import", FileAccess.WRITE)
	if imp_file != null:
		imp_file.store_string("\n".join(lines) + "\n")
		imp_file.close()


func _build_node_tres(item: Dictionary, tex_path: String, depth_path: String, em_path: String, exits_spec: Array) -> String:
	var world_pos: Vector3 = item["world_pos"]
	var lines := PackedStringArray([
		"[gd_resource type=\"Resource\" script_class=\"PanoramaNode\" load_steps=6 format=3]",
		"",
		"[ext_resource type=\"Script\" path=\"res://scripts/panorama_node.gd\" id=\"1_script\"]",
		"[ext_resource type=\"Script\" path=\"res://scripts/node_exit.gd\" id=\"2_exit\"]",
		"[ext_resource type=\"Texture2D\" path=\"%s\" id=\"3_tex\"]" % tex_path,
	])
	if not depth_path.is_empty():
		lines.append("[ext_resource type=\"Texture2D\" path=\"%s\" id=\"4_depth\"]" % depth_path)
	if not em_path.is_empty():
		lines.append("[ext_resource type=\"Texture2D\" path=\"%s\" id=\"5_em\"]" % em_path)
	lines.append("")

	var sub_ids := PackedStringArray()
	for ei in range(exits_spec.size()):
		var ex: Dictionary = exits_spec[ei]
		var sid := "NodeExit_%d" % ei
		sub_ids.append("SubResource(\"%s\")" % sid)
		var trig: Array = ex.get("trig", [2.6, -1.2, -4.0])
		var spw: Array = ex.get("spawn", [-2.0, -1.2, -4.0])
		lines.append("[sub_resource type=\"Resource\" id=\"%s\"]" % sid)
		lines.append("script = ExtResource(\"2_exit\")")
		lines.append("target_node_id = \"%s\"" % str(ex.get("target", "")).replace("\"", "\\\""))
		lines.append("direction_label = \"%s\"" % str(ex.get("label", "")).replace("\"", "\\\""))
		lines.append("exit_type = %d" % int(ex.get("type", 2)))
		lines.append("trigger_position_local = Vector3(%s, %s, %s)" % [trig[0], trig[1], trig[2]])
		lines.append("spawn_position_local = Vector3(%s, %s, %s)" % [spw[0], spw[1], spw[2]])
		lines.append("")

	lines.append("[resource]")
	lines.append("script = ExtResource(\"1_script\")")
	lines.append("node_id = \"%s\"" % str(item["node_id"]).replace("\"", "\\\""))
	lines.append("display_name = \"%s\"" % str(item["display_name"]).replace("\"", "\\\""))
	lines.append("street_name = \"%s\"" % str(item["street_name"]).replace("\"", "\\\""))
	lines.append("environment_type = %d" % int(item["env_type"]))
	lines.append("is_indoor = %s" % ("true" if bool(item["is_indoor"]) else "false"))
	lines.append("panorama_texture = ExtResource(\"3_tex\")")
	if not depth_path.is_empty():
		lines.append("depth_map = ExtResource(\"4_depth\")")
	if not em_path.is_empty():
		lines.append("emissive_mask = ExtResource(\"5_em\")")
	lines.append("capture_position_world_m = Vector3(%s, %s, %s)" % [snappedf(world_pos.x, 0.001), snappedf(world_pos.y, 0.001), snappedf(world_pos.z, 0.001)])
	lines.append("capture_heading_degrees = %s" % snappedf(float(item["heading_deg"]), 0.01))
	lines.append("yaw_center_degrees = %s" % snappedf(float(item["heading_deg"]), 0.01))
	lines.append("gps_lat = %s" % item["lat"])
	lines.append("gps_lon = %s" % item["lon"])
	lines.append("exits = Array[ExtResource(\"2_exit\")]([%s])" % ", ".join(sub_ids))
	lines.append("walkable_half_width_m = 3.2")
	return "\n".join(lines) + "\n"


func _fail(msg: String) -> void:
	push_error("[import_real_panorama] " + msg)
	printerr("ERROR: " + msg)
	quit(1)
