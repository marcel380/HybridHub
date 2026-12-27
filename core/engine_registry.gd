class_name EngineRegistry
extends RefCounted

## Persistent registry of installed Hybrid Engine / Godot versions.
## Tracks multiple side-by-side installations, default selection, live status,
## safe launching, and safe uninstallation (never touches user projects).

const DEFAULT_REGISTRY_PATH := "user://hybrid_hub_installs.json"
const VALID_CHANNELS := ["Stable", "Preview", "Dev"]

var registry_path: String = DEFAULT_REGISTRY_PATH
var _entries: Array[Dictionary] = []


func load_registry(path: String = "") -> Error:
	if not path.is_empty():
		registry_path = path

	_entries.clear()
	if not FileAccess.file_exists(registry_path):
		return OK

	var file := FileAccess.open(registry_path, FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()

	var text := file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return ERR_PARSE_ERROR

	var items: Variant = (parsed as Dictionary).get("installations", [])
	if typeof(items) != TYPE_ARRAY:
		return ERR_PARSE_ERROR

	for raw in items:
		if typeof(raw) == TYPE_DICTIONARY:
			_entries.append(_normalize_entry(raw))

	_sync_default_flags()
	return OK


func save_registry() -> Error:
	var file := FileAccess.open(registry_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var payload := {
		"schema_version": 1,
		"installations": _entries,
	}
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return OK


func list_installed() -> Array[Dictionary]:
	_sync_default_flags()
	var out: Array[Dictionary] = []
	for entry in _entries:
		var item := entry.duplicate(true)
		var exe_path := str(item.get("executable_path", ""))
		item["status"] = "Ready" if (not exe_path.is_empty() and FileAccess.file_exists(exe_path)) else "Missing"
		out.append(item)
	return out


func get_by_id(engine_id: String) -> Dictionary:
	for item in list_installed():
		if str(item.get("id", "")) == engine_id:
			return item
	return {}


func is_version_installed(version: String) -> bool:
	var needle := version.strip_edges().to_lower()
	for entry in _entries:
		if str(entry.get("version", "")).strip_edges().to_lower() == needle:
			return true
	return false


func register_installation(raw_entry: Dictionary) -> Dictionary:
	var entry := _normalize_entry(raw_entry)
	var exe := str(entry["executable_path"])
	if exe.is_empty() or not FileAccess.file_exists(exe):
		return {"ok": false, "error": "Executable file not found: %s" % exe}
	if str(entry["name"]).is_empty() or str(entry["version"]).is_empty():
		return {"ok": false, "error": "Engine name and version are required."}

	var norm_install := PackageSecurity.normalize_path(str(entry["install_path"])).to_lower()
	var norm_exe := PackageSecurity.normalize_path(exe).to_lower()
	for existing in _entries:
		if str(existing["id"]) == str(entry["id"]):
			return {"ok": false, "error": "Version ID '%s' is already registered." % entry["id"]}
		if PackageSecurity.normalize_path(str(existing["executable_path"])).to_lower() == norm_exe:
			return {"ok": false, "error": "This executable is already registered as '%s'." % existing["name"]}
		if not norm_install.is_empty() and str(existing["source"]) == "managed" and PackageSecurity.normalize_path(str(existing["install_path"])).to_lower() == norm_install:
			return {"ok": false, "error": "An installation already exists at %s." % entry["install_path"]}

	entry["status"] = "Ready"
	_entries.append(entry)

	var cfg := HubConfigStore.instance()
	if cfg != null and str(cfg.get_value("default_engine_id", "")).is_empty():
		cfg.save_settings({"default_engine_id": entry["id"]})

	_sync_default_flags()
	var err := save_registry()
	if err != OK:
		return {"ok": false, "error": "Failed saving installations registry (%s)." % error_string(err)}
	return {"ok": true, "entry": get_by_id(str(entry["id"])), "error": ""}


func register_local_build(
	display_name: String,
	version: String,
	channel: String,
	executable_path: String,
	source_kind: String = "local_dev",
	release_notes: String = ""
) -> Dictionary:
	var clean_exe := PackageSecurity.normalize_path(executable_path)
	if not FileAccess.file_exists(clean_exe):
		return {"ok": false, "error": "Executable does not exist: %s" % clean_exe}
	if not clean_exe.to_lower().ends_with(".exe"):
		return {"ok": false, "error": "Selected file must be a Windows executable (.exe)."}

	var safe_channel := channel if channel in VALID_CHANNELS else "Dev"
	var clean_version := version.strip_edges()
	var clean_name := display_name.strip_edges()
	var id := make_unique_id("%s-%s-%s" % [source_kind, clean_version, safe_channel.to_lower()])
	var now := Time.get_date_string_from_system()

	return register_installation({
		"id": id,
		"name": clean_name,
		"version": clean_version,
		"channel": safe_channel,
		"platform": "Windows x64",
		"published_at": now,
		"install_path": clean_exe.get_base_dir(),
		"executable_path": clean_exe,
		"source": source_kind,
		"release_notes": release_notes if not release_notes.is_empty() else "Registered locally on %s." % now,
		"sha256": "",
	})


func set_default(engine_id: String) -> Dictionary:
	var found := false
	for entry in _entries:
		if str(entry["id"]) == engine_id:
			found = true
			break
	if not found:
		return {"ok": false, "error": "Engine installation not found: %s" % engine_id}

	var cfg := HubConfigStore.instance()
	if cfg != null:
		cfg.save_settings({"default_engine_id": engine_id})
	_sync_default_flags()
	save_registry()
	return {"ok": true, "error": ""}


func launch_version(engine_id: String) -> Dictionary:
	var item := get_by_id(engine_id)
	if item.is_empty():
		return {"ok": false, "error": "Engine installation not found."}
	var exe := str(item.get("executable_path", ""))
	if not FileAccess.file_exists(exe):
		return {"ok": false, "error": "Executable missing on disk: %s" % exe}

	var pid := OS.create_process(exe, PackedStringArray())
	if pid == -1:
		return {"ok": false, "error": "Failed to launch process: %s" % exe}
	return {"ok": true, "pid": pid, "error": ""}


func uninstall_version(engine_id: String, delete_managed_files: bool = true) -> Dictionary:
	var idx := -1
	for i in _entries.size():
		if str(_entries[i]["id"]) == engine_id:
			idx = i
			break
	if idx == -1:
		return {"ok": false, "error": "Installation not found."}

	var entry := _entries[idx]
	var install_path := PackageSecurity.normalize_path(str(entry.get("install_path", "")))
	var source := str(entry.get("source", "local_dev"))
	var deleted_files := false

	var cfg := HubConfigStore.instance()
	var editors_root := PackageSecurity.normalize_path(str(cfg.get_value("installs_dir", ""))) if cfg else ""
	var projects_root := PackageSecurity.normalize_path(str(cfg.get_value("projects_dir", ""))) if cfg else ""

	# Safety guard: only delete files for Hub-managed installations strictly inside Editors root
	# and NEVER inside or equal to the user's Projects directory.
	if delete_managed_files and source == "managed" and not install_path.is_empty():
		var inside_editors := PackageSecurity.is_path_within(install_path, editors_root)
		var touches_projects := (not projects_root.is_empty()) and (
			PackageSecurity.is_path_within(install_path, projects_root)
			or PackageSecurity.is_path_within(projects_root, install_path)
			or install_path.to_lower() == projects_root.to_lower()
		)
		if inside_editors and not touches_projects:
			if not PackageSecurity.remove_dir_recursive(install_path):
				return {"ok": false, "error": "Could not remove installation directory (is the editor still running?): %s" % install_path}
			deleted_files = true

	_entries.remove_at(idx)

	if cfg != null and str(cfg.get_value("default_engine_id", "")) == engine_id:
		var next_default := str(_entries[0]["id"]) if not _entries.is_empty() else ""
		cfg.save_settings({"default_engine_id": next_default})

	_sync_default_flags()
	var err := save_registry()
	if err != OK:
		return {"ok": false, "error": "Failed updating registry after uninstall."}

	return {"ok": true, "deleted_files": deleted_files, "error": ""}


func get_target_install_dir(version: String) -> String:
	var cfg := HubConfigStore.instance()
	var editors_root := PackageSecurity.normalize_path(str(cfg.get_value("installs_dir", HubConfigStore.get_default_editors_dir()))) if cfg else HubConfigStore.get_default_editors_dir()
	return editors_root + "/" + sanitize_version_dirname(version)


func make_unique_id(base: String) -> String:
	var slug := sanitize_version_dirname(base).to_lower()
	if slug.is_empty():
		slug = "engine"
	var candidate := slug
	var suffix := 2
	while _has_id(candidate):
		candidate = "%s-%d" % [slug, suffix]
		suffix += 1
	return candidate


func _has_id(id: String) -> bool:
	for entry in _entries:
		if str(entry["id"]) == id:
			return true
	return false


func _sync_default_flags() -> void:
	var cfg := HubConfigStore.instance()
	var default_id := str(cfg.get_value("default_engine_id", "")) if cfg else ""
	for entry in _entries:
		entry["is_default"] = (not default_id.is_empty()) and (str(entry["id"]) == default_id)


func _normalize_entry(raw: Dictionary) -> Dictionary:
	var ch := str(raw.get("channel", "Stable"))
	if not (ch in VALID_CHANNELS):
		ch = "Stable"
	return {
		"id": str(raw.get("id", "")).strip_edges(),
		"name": str(raw.get("name", "")).strip_edges(),
		"version": str(raw.get("version", "")).strip_edges(),
		"channel": ch,
		"platform": str(raw.get("platform", "Windows x64")).strip_edges(),
		"published_at": str(raw.get("published_at", "")).strip_edges(),
		"install_path": PackageSecurity.normalize_path(str(raw.get("install_path", ""))),
		"executable_path": PackageSecurity.normalize_path(str(raw.get("executable_path", ""))),
		"source": str(raw.get("source", "managed")),
		"release_notes": str(raw.get("release_notes", "")),
		"sha256": str(raw.get("sha256", "")).strip_edges().to_lower(),
		"status": str(raw.get("status", "Ready")),
		"is_default": bool(raw.get("is_default", false)),
	}


static func sanitize_version_dirname(version: String) -> String:
	var rx := RegEx.new()
	rx.compile("[^A-Za-z0-9._-]+")
	var clean := rx.sub(version.strip_edges(), "-", true)
	clean = clean.trim_prefix(".").trim_prefix("-").trim_suffix(".")
	return clean if not clean.is_empty() else "version"
