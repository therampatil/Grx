extends SceneTree
## Headless CLI pipeline to validate, downsample, and import real equirectangular captures.
## Usage:
##   godot --headless --path . --script res://tools/import_real_panorama.gd -- <input_dir> [manifest_path]

const OUTPUT_DIR := "res://assets/textures/real"
const TARGET_WIDTH := 2048
const TARGET_HEIGHT := 1024
const ASPECT_TOLERANCE := 0.01
const METERS_PER_DEG_LAT := 111320.0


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
			_fail("Invalid aspect ratio for '%s': got %dx%d (ratio %.3f), expected strict 2:1 equirectangular (width == 2 * height)." % [filename, w, h, ratio])
			return

		validated.append({
			"entry": entry,
			"filename": filename,
			"src_path": src_path,
			"image": img,
			"lat": float(entry["lat"]),
			"lon": float(entry["lon"]),
			"altitude_m": float(entry["altitude_m"]),
			"heading_deg": wrapf(float(entry["heading_deg"]), -180.0, 180.0),
		})

	var abs_out_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	var mk_err := DirAccess.make_dir_recursive_absolute(abs_out_dir)
	if mk_err != OK and not DirAccess.dir_exists_absolute(abs_out_dir):
		_fail("Could not create output directory %s (error %d)." % [OUTPUT_DIR, mk_err])
		return

	var origin_lat := float(validated[0]["lat"])
	var origin_lon := float(validated[0]["lon"])
	var origin_alt := float(validated[0]["altitude_m"])
	var cos_lat := cos(deg_to_rad(origin_lat))

	for idx in range(validated.size()):
		var item := validated[idx]
		var entry: Dictionary = item["entry"]
		var filename: String = item["filename"]
		var img: Image = item["image"]

		if img.get_width() != TARGET_WIDTH or img.get_height() != TARGET_HEIGHT:
			img.resize(TARGET_WIDTH, TARGET_HEIGHT, Image.INTERPOLATE_LANCZOS)

		var stem := _sanitize_stem(filename.get_file().get_basename())
		var node_id := str(entry.get("node_id", stem)).strip_edges()
		if node_id.is_empty():
			node_id = stem
		var display_name := str(entry.get("display_name", node_id)).strip_edges()

		var png_res_path := OUTPUT_DIR.path_join("%s.png" % stem)
		var png_abs_path := ProjectSettings.globalize_path(png_res_path)
		var save_err := img.save_png(png_abs_path)
		if save_err != OK:
			_fail("Failed to save PNG %s (error %d)." % [png_res_path, save_err])
			return

		var import_abs_path := "%s.import" % png_abs_path
		var import_txt := _build_import_file(png_res_path)
		var imp_file := FileAccess.open(import_abs_path, FileAccess.WRITE)
		if imp_file == null:
			_fail("Failed to write import sidecar: %s" % import_abs_path)
			return
		imp_file.store_string(import_txt)
		imp_file.close()

		var east_m := (float(item["lon"]) - origin_lon) * METERS_PER_DEG_LAT * cos_lat
		var north_m := (float(item["lat"]) - origin_lat) * METERS_PER_DEG_LAT
		var up_m := float(item["altitude_m"]) - origin_alt
		var pos_world := Vector3(east_m, up_m, -north_m)

		var tres_res_path := OUTPUT_DIR.path_join("%s.tres" % stem)
		var tres_abs_path := ProjectSettings.globalize_path(tres_res_path)
		var tres_txt := _build_node_tres(node_id, display_name, png_res_path, pos_world, float(item["heading_deg"]))
		var tres_file := FileAccess.open(tres_abs_path, FileAccess.WRITE)
		if tres_file == null:
			_fail("Failed to write PanoramaNode resource: %s" % tres_abs_path)
			return
		tres_file.store_string(tres_txt)
		tres_file.close()

		print("Imported [%d/%d]: %s -> %s (%dx%d), heading=%.1f deg, world_m=%s, node=%s" % [
			idx + 1, validated.size(), filename, png_res_path,
			TARGET_WIDTH, TARGET_HEIGHT, float(item["heading_deg"]), str(pos_world), tres_res_path
		])

	print("SUCCESS: Imported %d real equirectangular panorama node(s) into %s." % [validated.size(), OUTPUT_DIR])
	quit(0)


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
		if is_alnum or ch == "_" or ch == "-":
			out += ch
		else:
			out += "_"
	return out if not out.is_empty() else "panorama_node"


func _build_import_file(res_png_path: String) -> String:
	return "\n".join([
		"[remap]",
		"",
		"importer=\"texture\"",
		"type=\"CompressedTexture2D\"",
		"",
		"[deps]",
		"",
		"source_file=\"%s\"" % res_png_path,
		"",
		"[params]",
		"",
		"compress/mode=0",
		"compress/high_quality=false",
		"compress/lossy_quality=0.7",
		"mipmaps/generate=false",
		"mipmaps/limit=-1",
		"process/fix_alpha_border=true",
		"process/premult_alpha=false",
		"process/hdr_as_srgb=false",
		"detect_3d/compress_to=0",
		""
	])


func _build_node_tres(node_id: String, display_name: String, tex_path: String, world_pos: Vector3, heading_deg: float) -> String:
	return "\n".join([
		"[gd_resource type=\"Resource\" script_class=\"PanoramaNode\" load_steps=3 format=3]",
		"",
		"[ext_resource type=\"Script\" path=\"res://scripts/panorama_node.gd\" id=\"1_script\"]",
		"[ext_resource type=\"Texture2D\" path=\"%s\" id=\"2_tex\"]" % tex_path,
		"",
		"[resource]",
		"script = ExtResource(\"1_script\")",
		"node_id = \"%s\"" % node_id.replace("\"", "\\\""),
		"display_name = \"%s\"" % display_name.replace("\"", "\\\""),
		"panorama_texture = ExtResource(\"2_tex\")",
		"capture_position_world_m = Vector3(%s, %s, %s)" % [str(snappedf(world_pos.x, 0.001)), str(snappedf(world_pos.y, 0.001)), str(snappedf(world_pos.z, 0.001))],
		"capture_heading_degrees = %s" % str(snappedf(heading_deg, 0.01)),
		"yaw_center_degrees = %s" % str(snappedf(heading_deg, 0.01)),
		"walkable_half_width_m = 8.0",
		""
	])


func _fail(msg: String) -> void:
	push_error("[import_real_panorama] " + msg)
	printerr("ERROR: " + msg)
	quit(1)
