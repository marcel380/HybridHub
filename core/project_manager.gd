class_name ProjectManager
extends Node

## Manages Hybrid Hub projects: recent list persistence, read-only Godot project
## inspection & import, template-based creation with verification, per-project
## engine assignment via .hybrid/project.json, and launching into the right editor.

signal projects_changed(projects: Array[Dictionary])
signal templates_changed(templates: Array[Dictionary])

const DEFAULT_PROJECTS_PATH := "user://hybrid_hub_projects.json"
const HYBRID_META_REL := ".hybrid/project.json"
const INVALID_NAME_CHARS := ["<", ">", ":", "\"", "/", "\\", "|", "?", "*"]

const RENDERER_MAP := {
	"Forward+": {"method": "forward_plus", "feature": "Forward Plus"},
	"Mobile": {"method": "mobile", "feature": "Mobile"},
	"Compatibility": {"method": "gl_compatibility", "feature": "GL Compatibility"},
}

var registry_path: String = DEFAULT_PROJECTS_PATH
var template_catalog: TemplateCatalog = TemplateCatalog.new()
var _version_manager: EngineVersionManager = null
var _projects: Array[Dictionary] = []


func bind_version_manager(vm: EngineVersionManager) -> void:
	_version_manager = vm


func _ready() -> void:
	load_projects()
	reload_templates()


func reload_templates(custom_dir: String = "") -> Array[Dictionary]:
	var items := template_catalog.reload(custom_dir)
	templates_changed.emit(items)
	return items


func load_projects(path: String = "") -> Error:
	if not path.is_empty():
		registry_path = path

	_projects.clear()
	if not FileAccess.file_exists(registry_path):
		projects_changed.emit(list_projects())
		return OK

	var f := FileAccess.open(registry_path, FileAccess.READ)
	if f == null:
		return FileAccess.get_open_error()
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()

	if typeof(parsed) != TYPE_DICTIONARY:
		return ERR_PARSE_ERROR
	var raw_list: Variant = (parsed as Dictionary).get("projects", [])
	if typeof(raw_list) != TYPE_ARRAY:
		return ERR_PARSE_ERROR

	for raw in raw_list:
		if typeof(raw) == TYPE_DICTIONARY:
			_projects.append(_normalize_project(raw))

	projects_changed.emit(list_projects())
	return OK


func save_projects() -> Error:
	var f := FileAccess.open(registry_path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify({"schema_version": 1, "projects": _projects}, "\t"))
	f.close()
	return OK


func list_projects() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in _projects:
		var item := p.duplicate(true)
		var root_path := str(item["path"])
		var proj_file := root_path + "/project.godot"
		var exists := FileAccess.file_exists(proj_file)
		item["status"] = "Ready" if exists else "Missing"

		# Read live .hybrid/project.json if present (read-only)
		var meta := read_hybrid_metadata(root_path)
		if not meta.is_empty():
			if not str(meta.get("engine_id", "")).is_empty():
				item["engine_id"] = str(meta["engine_id"])
			if not str(meta.get("engine_version", "")).is_empty():
				item["engine_version"] = str(meta["engine_version"])
			if not str(meta.get("project_type", "")).is_empty():
				item["project_type"] = str(meta["project_type"])

		# Resolve live cover path
		item["cover_path"] = _resolve_cover_path(root_path, str(item.get("cover_rel", "")))

		# Check if assigned engine is currently installed & ready
		var resolved_engine := _resolve_engine_for_project(item)
		item["engine_ready"] = not resolved_engine.is_empty() and str(resolved_engine.get("status", "")) == "Ready"
		if not resolved_engine.is_empty():
			item["engine_display"] = "%s (v%s)" % [str(resolved_engine.get("name", "")), str(resolved_engine.get("version", ""))]
		else:
			var fallback_ver := str(item.get("engine_version", ""))
			item["engine_display"] = ("v%s (Not installed)" % fallback_ver) if not fallback_ver.is_empty() else "Unassigned"

		# Detect if a newer Ready installed engine exists so the Hub can offer 1-click project upgrade
		item["upgrade_available_engine"] = _find_newer_installed_engine(str(item.get("engine_version", "")))

		out.append(item)
	return out


func refresh_projects() -> Array[Dictionary]:
	for i in _projects.size():
		var p := _projects[i]
		var info := inspect_godot_project(str(p["path"]))
		if bool(info["ok"]):
			_projects[i]["name"] = str(info["name"])
			_projects[i]["main_scene"] = str(info["main_scene"])
			_projects[i]["cover_rel"] = str(info["cover_rel"])
			if str(_projects[i].get("engine_version", "")).is_empty():
				_projects[i]["engine_version"] = str(info["detected_version"])
	save_projects()
	var fresh := list_projects()
	projects_changed.emit(fresh)
	return fresh


func get_by_id(project_id: String) -> Dictionary:
	for item in list_projects():
		if str(item["id"]) == project_id:
			return item
	return {}


## Read-only inspection of an existing Godot project (by folder or project.godot path).
## Never modifies any file inside the target project.
static func inspect_godot_project(input_path: String) -> Dictionary:
	var clean := PackageSecurity.normalize_path(input_path)
	if clean.is_empty():
		return {"ok": false, "error": "Select a project folder or project.godot file."}

	var project_root := clean
	if clean.get_file().to_lower() == "project.godot":
		project_root = clean.get_base_dir()

	var project_file := project_root + "/project.godot"
	if not FileAccess.file_exists(project_file):
		return {"ok": false, "error": "No project.godot found at: %s" % project_root}

	var cfg := ConfigFile.new()
	var err := cfg.load(project_file)
	if err != OK:
		return {"ok": false, "error": "Could not parse project.godot (%s)." % error_string(err)}

	var proj_name := str(cfg.get_value("application", "config/name", "")).strip_edges()
	if proj_name.is_empty():
		proj_name = project_root.get_file()

	var main_scene := str(cfg.get_value("application", "run/main_scene", "")).strip_edges()
	var icon_res := str(cfg.get_value("application", "config/icon", "")).strip_edges()
	var cover_rel := icon_res.substr(6) if icon_res.begins_with("res://") else icon_res

	var features: Variant = cfg.get_value("application", "config/features", PackedStringArray())
	var detected_version := ""
	var renderer_label := "Forward+"
	if features is PackedStringArray or features is Array:
		for feat in features:
			var s := str(feat).strip_edges()
			if _looks_like_godot_version(s):
				detected_version = s
			elif s.to_lower().contains("compatibility"):
				renderer_label = "Compatibility"
			elif s.to_lower() == "mobile":
				renderer_label = "Mobile"
			elif s.to_lower().contains("forward"):
				renderer_label = "Forward+"

	var rm := str(cfg.get_value("rendering", "renderer/rendering_method", "")).strip_edges().to_lower()
	if rm == "gl_compatibility":
		renderer_label = "Compatibility"
	elif rm == "mobile":
		renderer_label = "Mobile"
	elif rm == "forward_plus":
		renderer_label = "Forward+"

	var hybrid_meta := read_hybrid_metadata(project_root)
	var proj_type := str(hybrid_meta.get("project_type", "Godot Project"))
	var engine_id := str(hybrid_meta.get("engine_id", ""))
	if not str(hybrid_meta.get("engine_version", "")).is_empty():
		detected_version = str(hybrid_meta["engine_version"])

	return {
		"ok": true,
		"name": proj_name,
		"path": project_root,
		"project_file": project_file,
		"detected_version": detected_version,
		"main_scene": main_scene,
		"cover_rel": cover_rel,
		"renderer": renderer_label,
		"project_type": proj_type,
		"engine_id": engine_id,
		"has_hybrid_meta": not hybrid_meta.is_empty(),
		"error": "",
	}


## Imports an existing Godot project into Hybrid Hub WITHOUT modifying any files in the project.
func import_project(input_path: String, assigned_engine_id: String = "") -> Dictionary:
	var info := inspect_godot_project(input_path)
	if not bool(info["ok"]):
		return info

	var norm_path := PackageSecurity.normalize_path(str(info["path"])).to_lower()
	for existing in _projects:
		if PackageSecurity.normalize_path(str(existing["path"])).to_lower() == norm_path:
			return {"ok": false, "error": "This project is already in your Hybrid Hub list: %s" % existing["name"]}

	var engine_id := assigned_engine_id.strip_edges()
	var engine_version := str(info["detected_version"])
	if engine_id.is_empty():
		engine_id = str(info.get("engine_id", ""))

	if not engine_id.is_empty() and _version_manager != null:
		var eng := _version_manager.registry.get_by_id(engine_id)
		if not eng.is_empty():
			engine_version = str(eng.get("version", engine_version))

	var now := Time.get_datetime_string_from_system(false, false)
	var entry := _normalize_project({
		"id": _make_unique_id(str(info["name"])),
		"name": str(info["name"]),
		"path": str(info["path"]),
		"project_type": str(info["project_type"]),
		"engine_id": engine_id,
		"engine_version": engine_version,
		"renderer": str(info["renderer"]),
		"main_scene": str(info["main_scene"]),
		"cover_rel": str(info["cover_rel"]),
		"last_opened": now,
		"imported": true,
	})

	_projects.push_front(entry)
	var err := save_projects()
	if err != OK:
		return {"ok": false, "error": "Failed saving projects registry (%s)." % error_string(err)}

	projects_changed.emit(list_projects())
	return {"ok": true, "project": get_by_id(str(entry["id"])), "error": ""}


## Creates a new project from a verified modular template, verifies output structure,
## writes .hybrid/project.json, optionally runs git init, and registers the project.
func create_project(spec: Dictionary) -> Dictionary:
	var project_name := str(spec.get("name", "")).strip_edges()
	var location := PackageSecurity.normalize_path(str(spec.get("location", "")))
	var engine_id := str(spec.get("engine_id", "")).strip_edges()
	var template_id := str(spec.get("template_id", "")).strip_edges()
	var renderer := str(spec.get("renderer", "Forward+")).strip_edges()
	var create_subfolder := bool(spec.get("create_subfolder", true))
	var init_git := bool(spec.get("init_git", false))

	# 1. Validate inputs
	var name_err := validate_project_name(project_name)
	if not name_err.is_empty():
		return {"ok": false, "error": name_err}
	if location.is_empty():
		return {"ok": false, "error": "Project location cannot be empty."}
	if not (renderer in RENDERER_MAP):
		return {"ok": false, "error": "Unsupported renderer: %s" % renderer}

	# 2. Verify selected engine is installed & ready
	if _version_manager == null:
		return {"ok": false, "error": "Engine Version Manager is not available."}
	var engine := _version_manager.registry.get_by_id(engine_id)
	if engine.is_empty() or str(engine.get("status", "")) != "Ready":
		return {"ok": false, "error": "Selected Hybrid Engine version is not installed or its executable is missing."}

	# 3. Verify template exists, is verified, and is compatible with engine version
	var tpl := template_catalog.get_by_id(template_id)
	if tpl.is_empty():
		return {"ok": false, "error": "Selected template is not available or failed verification."}
	var engine_version := str(engine.get("version", ""))
	if not TemplateCatalog.is_compatible_with_version(tpl, engine_version):
		return {
			"ok": false,
			"error": "Template '%s' requires engine v%s–v%s (selected: v%s)." % [
				tpl["name"], tpl["min_engine_version"], tpl["max_engine_version"], engine_version
			],
		}

	# 4. Prepare target directory (never overwrite existing project.godot)
	var target_dir := (location + "/" + project_name) if create_subfolder else location
	target_dir = PackageSecurity.normalize_path(target_dir)
	if FileAccess.file_exists(target_dir + "/project.godot"):
		return {"ok": false, "error": "A Godot project already exists at: %s" % target_dir}
	if create_subfolder and DirAccess.dir_exists_absolute(target_dir) and not PackageSecurity.is_dir_empty(target_dir):
		return {"ok": false, "error": "Target folder already exists and is not empty: %s" % target_dir}

	if DirAccess.make_dir_recursive_absolute(target_dir) != OK:
		return {"ok": false, "error": "Could not create project directory: %s" % target_dir}

	# 5. Copy and render template files
	var files_dir := str(tpl["files_dir"])
	var r_info: Dictionary = RENDERER_MAP[renderer]
	var engine_minor := _extract_major_minor(engine_version)
	var replacements := {
		"{{PROJECT_NAME}}": project_name.replace("\"", "'"),
		"{{MAIN_SCENE}}": str(tpl["main_scene"]),
		"{{ENGINE_MINOR}}": engine_minor,
		"{{RENDERER_FEATURE}}": str(r_info["feature"]),
		"{{RENDERER_METHOD}}": str(r_info["method"]),
	}

	var required_files: Array = tpl["required_files"]
	for raw_rel in required_files:
		var rel := str(raw_rel)
		var src := files_dir + "/" + rel
		if rel == "project.godot.tpl":
			var tpl_file := FileAccess.open(src, FileAccess.READ)
			if tpl_file == null:
				return {"ok": false, "error": "Failed reading project.godot.tpl"}
			var content := tpl_file.get_as_text()
			tpl_file.close()
			for token in replacements:
				content = content.replace(token, str(replacements[token]))
			# Automatically enable Hybrid Engine realistic 3D defaults for new 3D Forward+ projects on Hybrid >= 1.0.0
			# (user can toggle or disable anytime in Project Settings -> Hybrid Engine).
			var is_3d_tpl := template_id.to_lower().contains("3d") or str(tpl.get("category", "")).to_lower().contains("3d")
			if is_3d_tpl and renderer == "Forward+" and EngineVersionManager.compare_semver(engine_version, "1.0.0") >= 0:
				if not content.contains("[hybrid_engine]"):
					content += "\n[hybrid_engine]\n\n"
					content += "graphics/enabled=true\n"
					content += "graphics/preset=2\n"
					content += "graphics/ray_tracing_gi=2\n"
					content += "graphics/detailed_shadows=true\n"
					content += "graphics/shadow_quality=1\n"
					content += "graphics/advanced_reflections=true\n"
					content += "graphics/volumetric_atmosphere=true\n"
					content += "graphics/cinematic_post_fx=true\n"
					content += "graphics/override_world_environment=true\n"
					content += "graphics/auto_realistic_sky=true\n"
					content += "graphics/occlusion_and_lod_boost=true\n"
					content += "physics/enhanced_3d_physics=true\n"
					content += "physics/physics_interpolation_3d=true\n"
				if not content.contains("[physics]"):
					content += "\n[physics]\n\n"
					content += "3d/physics_engine=\"Jolt Physics\"\n"
					content += "common/max_physics_steps_per_frame=8\n"
					content += "common/physics_interpolation=true\n"
			var out_proj := FileAccess.open(target_dir + "/project.godot", FileAccess.WRITE)
			if out_proj == null:
				return {"ok": false, "error": "Failed writing project.godot"}
			out_proj.store_string(content)
			out_proj.close()
		else:
			var dst := target_dir + "/" + rel
			DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
			if DirAccess.copy_absolute(src, dst) != OK:
				return {"ok": false, "error": "Failed copying template file: %s" % rel}

	# 6. Write separate .hybrid/project.json metadata (never alters project.godot)
	var now := Time.get_datetime_string_from_system(false, false)
	var project_type := str(tpl["name"]) + (" (Experimental)" if bool(tpl["experimental"]) else "")
	var meta_err := write_hybrid_metadata(target_dir, {
		"schema_version": 1,
		"engine_id": engine_id,
		"engine_version": engine_version,
		"engine_name": str(engine.get("name", "")),
		"template_id": template_id,
		"project_type": project_type,
		"renderer": renderer,
		"cover_image": "icon.svg",
		"created_at": now,
		"last_opened": now,
	})
	if meta_err != OK:
		return {"ok": false, "error": "Failed writing .hybrid/project.json metadata."}

	# 7. Optional Git initialization
	var git_initialized := false
	var git_note := ""
	if init_git:
		var gi := FileAccess.open(target_dir + "/.gitignore", FileAccess.WRITE)
		if gi != null:
			gi.store_string(".godot/\n*.translation\n")
			gi.close()
		var git_out: Array = []
		var git_code := OS.execute("git", PackedStringArray(["init", target_dir]), git_out, true)
		git_initialized = (git_code == 0)
		if not git_initialized:
			git_note = "Project created, but 'git init' returned code %d." % git_code

	# 8. Post-creation verification (project.godot, main scene, scripts, resources, compatibility)
	var verify := verify_created_project(target_dir, tpl, engine_version)
	if not bool(verify["ok"]):
		return {"ok": false, "error": "Project verification failed: %s" % str(verify["error"]), "checks": verify["checks"]}

	# 9. Register in recent projects
	var entry := _normalize_project({
		"id": _make_unique_id(project_name),
		"name": project_name,
		"path": target_dir,
		"project_type": project_type,
		"engine_id": engine_id,
		"engine_version": engine_version,
		"renderer": renderer,
		"main_scene": str(tpl["main_scene"]),
		"cover_rel": "icon.svg",
		"last_opened": now,
		"imported": false,
	})
	_projects.push_front(entry)
	save_projects()
	projects_changed.emit(list_projects())

	return {
		"ok": true,
		"project": get_by_id(str(entry["id"])),
		"checks": verify["checks"],
		"git_initialized": git_initialized,
		"git_note": git_note,
		"error": "",
	}


static func verify_created_project(project_dir: String, tpl: Dictionary, engine_version: String) -> Dictionary:
	var checks: Array[Dictionary] = []
	var all_ok := true
	var first_err := ""

	# Check 1: project.godot exists & parses
	var proj_cfg := ConfigFile.new()
	var proj_ok := FileAccess.file_exists(project_dir + "/project.godot") and proj_cfg.load(project_dir + "/project.godot") == OK
	checks.append({"label": "project.godot valid", "ok": proj_ok})
	if not proj_ok:
		all_ok = false
		first_err = "project.godot missing or invalid"

	# Check 2: Main scene exists
	var main_scene := str(tpl.get("main_scene", ""))
	var main_rel := main_scene.substr(6) if main_scene.begins_with("res://") else main_scene
	var scene_ok := (not main_rel.is_empty()) and FileAccess.file_exists(project_dir + "/" + main_rel)
	checks.append({"label": "Main scene present (%s)" % main_scene, "ok": scene_ok})
	if not scene_ok and first_err.is_empty():
		all_ok = false
		first_err = "Main scene missing: %s" % main_scene

	# Check 3: Scripts present
	var scripts_ok := true
	var resources_ok := true
	for raw_rel in tpl.get("required_files", []):
		var rel := str(raw_rel)
		if rel == "project.godot.tpl":
			continue
		var exists := FileAccess.file_exists(project_dir + "/" + rel)
		if rel.ends_with(".gd"):
			scripts_ok = scripts_ok and exists
		else:
			resources_ok = resources_ok and exists
	checks.append({"label": "Template scripts verified", "ok": scripts_ok})
	checks.append({"label": "Template resources verified", "ok": resources_ok})
	if not scripts_ok and first_err.is_empty():
		all_ok = false
		first_err = "One or more template scripts are missing"
	if not resources_ok and first_err.is_empty():
		all_ok = false
		first_err = "One or more template resources are missing"

	# Check 4: Template compatibility & .hybrid/project.json
	var compat_ok := TemplateCatalog.is_compatible_with_version(tpl, engine_version)
	var meta_ok := not read_hybrid_metadata(project_dir).is_empty()
	checks.append({"label": "Compatible with engine v%s" % engine_version, "ok": compat_ok})
	checks.append({"label": ".hybrid/project.json metadata saved", "ok": meta_ok})
	if (not compat_ok or not meta_ok) and first_err.is_empty():
		all_ok = false
		first_err = "Compatibility or metadata verification failed"

	return {"ok": all_ok, "checks": checks, "error": first_err}


func open_project(project_id: String) -> Dictionary:
	var item := get_by_id(project_id)
	if item.is_empty():
		return {"ok": false, "error": "Project not found in registry."}
	var proj_path := str(item["path"])
	if not FileAccess.file_exists(proj_path + "/project.godot"):
		return {"ok": false, "error": "project.godot no longer exists at: %s" % proj_path}

	var engine := _resolve_engine_for_project(item)
	if engine.is_empty() or str(engine.get("status", "")) != "Ready":
		return {"ok": false, "error": "Assigned Hybrid Engine version is not installed. Register or install a version in Installs."}

	var exe := str(engine["executable_path"])
	var pid := OS.create_process(exe, PackedStringArray(["--path", proj_path, "--editor"]))
	if pid == -1:
		return {"ok": false, "error": "Could not launch editor executable: %s" % exe}

	var now := Time.get_datetime_string_from_system(false, false)
	for i in _projects.size():
		if str(_projects[i]["id"]) == project_id:
			_projects[i]["last_opened"] = now
			break
	# Only update .hybrid/project.json if the project already has one (never alter imported projects)
	var existing_meta := read_hybrid_metadata(proj_path)
	if not existing_meta.is_empty():
		existing_meta["last_opened"] = now
		write_hybrid_metadata(proj_path, existing_meta)

	save_projects()
	projects_changed.emit(list_projects())
	return {"ok": true, "pid": pid, "engine_name": str(engine["name"]), "error": ""}


func show_in_explorer(project_id: String) -> Dictionary:
	var item := get_by_id(project_id)
	if item.is_empty():
		return {"ok": false, "error": "Project not found."}
	var proj_path := str(item["path"])
	if not DirAccess.dir_exists_absolute(proj_path):
		return {"ok": false, "error": "Project directory does not exist on disk: %s" % proj_path}
	OS.shell_open(proj_path)
	return {"ok": true, "error": ""}


## Removes project ONLY from Hub list — NEVER deletes any files on disk.
func remove_from_list(project_id: String) -> Dictionary:
	for i in _projects.size():
		if str(_projects[i]["id"]) == project_id:
			_projects.remove_at(i)
			save_projects()
			projects_changed.emit(list_projects())
			return {"ok": true, "error": ""}
	return {"ok": false, "error": "Project not found in list."}


## Moves the project folder to the OS Recycle Bin / Trash and removes it from Hub.
## Strictly validates that the target is a real Godot project folder before touching disk.
func delete_project(project_id: String) -> Dictionary:
	var idx := -1
	for i in _projects.size():
		if str(_projects[i]["id"]) == project_id:
			idx = i
			break
	if idx == -1:
		return {"ok": false, "error": "Project not found in list."}

	var proj_path := PackageSecurity.normalize_path(str(_projects[idx]["path"]))
	if not _is_safe_project_delete_path(proj_path):
		return {"ok": false, "error": "Safety block: path is not a valid removable Godot project folder (%s)." % proj_path}

	var trash_err := OS.move_to_trash(proj_path)
	if trash_err != OK or DirAccess.dir_exists_absolute(proj_path):
		return {"ok": false, "error": "Could not delete project folder (close Hybrid Engine if this project is open): %s" % proj_path}

	_projects.remove_at(idx)
	save_projects()
	projects_changed.emit(list_projects())
	return {"ok": true, "trashed": true, "error": ""}


static func _is_safe_project_delete_path(proj_path: String) -> bool:
	var clean := PackageSecurity.normalize_path(proj_path)
	if clean.length() < 4 or not DirAccess.dir_exists_absolute(clean):
		return false
	# Never delete drive roots (e.g. C: or C:/) or folders without project.godot
	if clean.ends_with(":") or clean.ends_with(":/") or not FileAccess.file_exists(clean + "/project.godot"):
		return false
	var low := clean.to_lower()
	var hub_dir := PackageSecurity.normalize_path(ProjectSettings.globalize_path("res://")).to_lower()
	if low == hub_dir:
		return false
	var cfg := HubConfigStore.instance()
	if cfg != null:
		for key in ["projects_dir", "installs_dir", "templates_dir", "downloads_dir"]:
			var protected := PackageSecurity.normalize_path(str(cfg.get_value(key, ""))).to_lower()
			if not protected.is_empty() and low == protected:
				return false
	return true


func assign_engine_version(project_id: String, engine_id: String, write_meta_file: bool = true) -> Dictionary:
	if _version_manager == null:
		return {"ok": false, "error": "Version manager unavailable."}
	var eng := _version_manager.registry.get_by_id(engine_id)
	if eng.is_empty():
		return {"ok": false, "error": "Selected engine installation does not exist."}

	for i in _projects.size():
		if str(_projects[i]["id"]) == project_id:
			_projects[i]["engine_id"] = engine_id
			_projects[i]["engine_version"] = str(eng["version"])
			if write_meta_file and not bool(_projects[i].get("imported", false)):
				var proj_path := str(_projects[i]["path"])
				var meta := read_hybrid_metadata(proj_path)
				meta["schema_version"] = 1
				meta["engine_id"] = engine_id
				meta["engine_version"] = str(eng["version"])
				meta["engine_name"] = str(eng["name"])
				write_hybrid_metadata(proj_path, meta)
			save_projects()
			projects_changed.emit(list_projects())
			return {"ok": true, "error": ""}
	return {"ok": false, "error": "Project not found."}


func analyze_project_upgrade(project_id: String, target_engine_id: String) -> Dictionary:
	if _version_manager == null:
		return {"ok": false, "error": "Version manager unavailable."}
	var proj := get_by_id(project_id)
	if proj.is_empty():
		return {"ok": false, "error": "Project not found."}
	var eng := _version_manager.registry.get_by_id(target_engine_id)
	if eng.is_empty() or str(eng.get("status", "")) != "Ready":
		return {"ok": false, "error": "Target Hybrid Engine version is not installed or ready."}
	return ProjectUpgrader.analyze_upgrade(str(proj["path"]), str(proj.get("engine_version", "")), eng)


func upgrade_project_to_engine(project_id: String, target_engine_id: String, run_engine_import: bool = true) -> Dictionary:
	if _version_manager == null:
		return {"ok": false, "error": "Version manager unavailable."}
	var proj := get_by_id(project_id)
	if proj.is_empty():
		return {"ok": false, "error": "Project not found."}
	var eng := _version_manager.registry.get_by_id(target_engine_id)
	if eng.is_empty() or str(eng.get("status", "")) != "Ready":
		return {"ok": false, "error": "Target Hybrid Engine version is not installed or ready."}

	var res := ProjectUpgrader.upgrade_project(
		str(proj["path"]),
		str(proj.get("engine_version", "")),
		eng,
		run_engine_import
	)
	if not bool(res["ok"]):
		return res

	for i in _projects.size():
		if str(_projects[i]["id"]) == project_id:
			_projects[i]["engine_id"] = target_engine_id
			_projects[i]["engine_version"] = str(eng["version"])
			_projects[i]["imported"] = false
			break
	save_projects()
	projects_changed.emit(list_projects())
	return res


func _find_newer_installed_engine(current_version: String) -> Dictionary:
	if _version_manager == null:
		return {}
	var best: Dictionary = {}
	var cur := current_version.strip_edges()
	for eng in _version_manager.get_installed():
		if str(eng.get("status", "")) != "Ready":
			continue
		var v := str(eng.get("version", "")).strip_edges()
		if v.is_empty():
			continue
		if not cur.is_empty() and EngineVersionManager.compare_semver(v, cur) <= 0:
			continue
		if best.is_empty() or EngineVersionManager.compare_semver(v, str(best.get("version", "0.0.0"))) > 0:
			best = eng
	return best


static func read_hybrid_metadata(project_dir: String) -> Dictionary:
	var path := PackageSecurity.normalize_path(project_dir) + "/" + HYBRID_META_REL
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


static func write_hybrid_metadata(project_dir: String, meta: Dictionary) -> Error:
	var dir := PackageSecurity.normalize_path(project_dir) + "/.hybrid"
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return ERR_CANT_CREATE
	var f := FileAccess.open(dir + "/project.json", FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(meta, "\t"))
	f.close()
	return OK


static func validate_project_name(project_name: String) -> String:
	var trimmed := project_name.strip_edges()
	if trimmed.is_empty():
		return "Project name cannot be empty."
	if trimmed == "." or trimmed == "..":
		return "Invalid project name."
	for ch in INVALID_NAME_CHARS:
		if trimmed.contains(ch):
			return "Project name cannot contain '%s'." % ch
	return ""


func _resolve_engine_for_project(project_item: Dictionary) -> Dictionary:
	if _version_manager == null:
		return {}
	var assigned_id := str(project_item.get("engine_id", "")).strip_edges()
	if not assigned_id.is_empty():
		return _version_manager.registry.get_by_id(assigned_id)
	# If project has no assigned ID (e.g., imported without specifying one), use default installed engine if ready.
	var cfg := HubConfigStore.instance()
	var def_id := str(cfg.get_value("default_engine_id", "")) if cfg else ""
	if not def_id.is_empty():
		return _version_manager.registry.get_by_id(def_id)
	var installed := _version_manager.get_installed()
	return installed[0] if not installed.is_empty() else {}


func _resolve_cover_path(project_dir: String, cover_rel: String) -> String:
	var clean_rel := cover_rel.strip_edges().replace("\\", "/")
	if clean_rel.begins_with("res://"):
		clean_rel = clean_rel.substr(6)
	if not clean_rel.is_empty():
		var candidate := PackageSecurity.normalize_path(project_dir + "/" + clean_rel)
		if FileAccess.file_exists(candidate):
			return candidate
	var fallback := PackageSecurity.normalize_path(project_dir + "/icon.svg")
	return fallback if FileAccess.file_exists(fallback) else ""


func _make_unique_id(base_name: String) -> String:
	var slug := EngineRegistry.sanitize_version_dirname(base_name).to_lower()
	if slug.is_empty():
		slug = "project"
	var candidate := slug
	var n := 2
	while _has_id(candidate):
		candidate = "%s-%d" % [slug, n]
		n += 1
	return candidate


func _has_id(id: String) -> bool:
	for p in _projects:
		if str(p["id"]) == id:
			return true
	return false


func _normalize_project(raw: Dictionary) -> Dictionary:
	return {
		"id": str(raw.get("id", "")).strip_edges(),
		"name": str(raw.get("name", "")).strip_edges(),
		"path": PackageSecurity.normalize_path(str(raw.get("path", ""))),
		"project_type": str(raw.get("project_type", "Godot Project")).strip_edges(),
		"engine_id": str(raw.get("engine_id", "")).strip_edges(),
		"engine_version": str(raw.get("engine_version", "")).strip_edges(),
		"renderer": str(raw.get("renderer", "Forward+")).strip_edges(),
		"main_scene": str(raw.get("main_scene", "")).strip_edges(),
		"cover_rel": str(raw.get("cover_rel", "icon.svg")).strip_edges(),
		"last_opened": str(raw.get("last_opened", "")).strip_edges(),
		"imported": bool(raw.get("imported", false)),
	}


static func _looks_like_godot_version(s: String) -> bool:
	var rx := RegEx.new()
	rx.compile("^[0-9]+\\.[0-9]+(\\.[0-9]+)?$")
	return rx.search(s) != null


static func _extract_major_minor(version: String) -> String:
	var parts := version.strip_edges().trim_prefix("v").split("-")[0].split(".")
	if parts.size() >= 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
		# Hybrid 0.x is based on Godot 4.8 format; keep 4.8 feature tag for 0.x Hybrid builds
		if int(parts[0]) == 0:
			return "4.8"
		return "%s.%s" % [parts[0], parts[1]]
	return "4.8"
