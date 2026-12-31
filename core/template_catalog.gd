class_name TemplateCatalog
extends RefCounted

## Loads and verifies external modular templates from the configured Templates directory.
## Templates live outside Hybrid Hub source code so they can be updated independently.
## Only templates whose manifest, cover artwork, and required files pass verification are exposed.

const DISPLAY_ORDER := [
	"world_studio_4_0",
	"open_world_3d",
	"action_rpg_stylized",
	"fps_tps_3d",
	"platformer_2d",
	"empty_3d",
	"empty_2d",
	"pixel_art_2d",
	"rpg_2d",
	"starter_3d",
	"rpg_3d",
	"hybrid_arena_3d",
]

var _templates: Array[Dictionary] = []
var _rejected: Array[Dictionary] = []


func reload(custom_dir: String = "") -> Array[Dictionary]:
	_templates.clear()
	_rejected.clear()

	var root_dir := custom_dir
	if root_dir.is_empty():
		var cfg := HubConfigStore.instance()
		root_dir = str(cfg.get_value("templates_dir", "C:/HYBRID-ENGINE-DEV/Templates")) if cfg else "C:/HYBRID-ENGINE-DEV/Templates"
	root_dir = PackageSecurity.normalize_path(root_dir)

	if not DirAccess.dir_exists_absolute(root_dir):
		return []

	var da := DirAccess.open(root_dir)
	if da == null:
		return []

	da.list_dir_begin()
	var entry := da.get_next()
	while not entry.is_empty():
		if entry != "." and entry != ".." and da.current_is_dir():
			var tpl_dir := root_dir + "/" + entry
			var verified := _load_and_verify_template(tpl_dir)
			if bool(verified["ok"]):
				_templates.append(verified["template"])
			else:
				_rejected.append({"dir": tpl_dir, "error": str(verified["error"])})
		entry = da.get_next()
	da.list_dir_end()

	_templates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ia := DISPLAY_ORDER.find(str(a["id"]))
		var ib := DISPLAY_ORDER.find(str(b["id"]))
		if ia == -1:
			ia = 999
		if ib == -1:
			ib = 999
		if ia != ib:
			return ia < ib
		return str(a["name"]).nocasecmp_to(str(b["name"])) < 0
	)
	return get_all()


func get_all() -> Array[Dictionary]:
	return _templates.duplicate(true)


func get_rejected() -> Array[Dictionary]:
	return _rejected.duplicate(true)


func get_by_id(template_id: String) -> Dictionary:
	for tpl in _templates:
		if str(tpl.get("id", "")) == template_id:
			return tpl.duplicate(true)
	return {}


static func is_compatible_with_version(tpl: Dictionary, engine_version: String) -> bool:
	var ver := engine_version.strip_edges()
	if ver.is_empty():
		return false
	var min_v := str(tpl.get("min_engine_version", "0.1.0"))
	var max_v := str(tpl.get("max_engine_version", "99.0.0"))
	return (
		EngineVersionManager.compare_semver(ver, min_v) >= 0
		and EngineVersionManager.compare_semver(ver, max_v) <= 0
	)


static var _cover_cache: Dictionary = {}


static func load_cover_texture(image_path: String) -> Texture2D:
	if image_path.is_empty() or not FileAccess.file_exists(image_path):
		return null
	if _cover_cache.has(image_path):
		return _cover_cache[image_path]
	var img := Image.new()
	var lower := image_path.to_lower()
	var err := ERR_FILE_UNRECOGNIZED
	if lower.ends_with(".svg"):
		var bytes := FileAccess.get_file_as_bytes(image_path)
		if not bytes.is_empty():
			err = img.load_svg_from_buffer(bytes, 1.0)
	else:
		err = img.load(image_path)
	if err != OK or img.is_empty():
		return null
	# Keep template cover artwork strictly noir (#0A0A0A / #1F1F1F) with blue (#3B82F6) as the only color accent
	const COVER_BLUE := Color("#3B82F6")
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.a <= 0.01:
				continue
			var lum := 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
			var out_c := HubTheme.NOIR_BLACK
			if lum >= 0.34:
				out_c = COVER_BLUE
			elif lum >= 0.14:
				out_c = HubTheme.NOIR_CHARCOAL
			out_c.a = c.a
			img.set_pixel(x, y, out_c)
	var tex := ImageTexture.create_from_image(img)
	_cover_cache[image_path] = tex
	return tex


func _load_and_verify_template(tpl_dir: String) -> Dictionary:
	var manifest_path := tpl_dir + "/template.json"
	if not FileAccess.file_exists(manifest_path):
		return {"ok": false, "error": "Missing template.json"}

	var f := FileAccess.open(manifest_path, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "Unable to read template.json"}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()

	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "error": "Invalid JSON in template.json"}
	var data: Dictionary = parsed

	for field in ["id", "name", "description", "category", "min_engine_version", "max_engine_version", "cover_image", "main_scene"]:
		if str(data.get(field, "")).strip_edges().is_empty():
			return {"ok": false, "error": "Missing required field '%s'" % field}

	var req_raw: Variant = data.get("required_files", [])
	if typeof(req_raw) != TYPE_ARRAY or (req_raw as Array).is_empty():
		return {"ok": false, "error": "required_files must be a non-empty array"}

	var cover_abs := PackageSecurity.normalize_path(tpl_dir + "/" + str(data["cover_image"]))
	if not PackageSecurity.is_path_within(cover_abs, tpl_dir) or not FileAccess.file_exists(cover_abs):
		return {"ok": false, "error": "Missing or invalid cover_image"}

	var files_dir := tpl_dir + "/files"
	if not DirAccess.dir_exists_absolute(files_dir):
		return {"ok": false, "error": "Missing files/ directory"}

	var required_files: Array[String] = []
	var has_project_tpl := false
	for raw_rel in req_raw:
		var rel := str(raw_rel).replace("\\", "/").trim_prefix("/")
		if rel.is_empty() or rel.contains("..") or rel.contains(":"):
			return {"ok": false, "error": "Unsafe required_file entry: %s" % rel}
		var abs_path := PackageSecurity.normalize_path(files_dir + "/" + rel)
		if not PackageSecurity.is_path_within(abs_path, files_dir) or not FileAccess.file_exists(abs_path):
			return {"ok": false, "error": "Missing template file: %s" % rel}
		required_files.append(rel)
		if rel == "project.godot.tpl":
			has_project_tpl = true

	if not has_project_tpl:
		return {"ok": false, "error": "Template must include files/project.godot.tpl"}

	var main_scene := str(data["main_scene"]).strip_edges()
	if not main_scene.begins_with("res://"):
		return {"ok": false, "error": "main_scene must start with res://"}
	var main_scene_rel := main_scene.substr(6)
	if not FileAccess.file_exists(files_dir + "/" + main_scene_rel):
		return {"ok": false, "error": "main_scene file missing inside files/: %s" % main_scene_rel}

	var renderers_raw: Variant = data.get("supported_renderers", ["Forward+", "Mobile", "Compatibility"])
	var renderers: Array[String] = []
	if typeof(renderers_raw) == TYPE_ARRAY:
		for r in renderers_raw:
			renderers.append(str(r))
	if renderers.is_empty():
		renderers = ["Forward+", "Mobile", "Compatibility"]

	return {
		"ok": true,
		"template": {
			"id": str(data["id"]).strip_edges(),
			"name": str(data["name"]).strip_edges(),
			"description": str(data["description"]).strip_edges(),
			"category": str(data["category"]).strip_edges(),
			"experimental": bool(data.get("experimental", false)),
			"min_engine_version": str(data["min_engine_version"]).strip_edges(),
			"max_engine_version": str(data["max_engine_version"]).strip_edges(),
			"cover_image": str(data["cover_image"]).strip_edges(),
			"cover_path": cover_abs,
			"main_scene": main_scene,
			"supported_renderers": renderers,
			"required_files": required_files,
			"template_dir": tpl_dir,
			"files_dir": files_dir,
		},
	}
