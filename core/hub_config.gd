class_name HubConfigStore
extends Node

## Local configuration manager for Hybrid Hub.
## Persists user preferences using Godot's ConfigFile without external dependencies.
## Never stores private GitHub tokens.

signal settings_changed(settings: Dictionary)
signal settings_error(message: String)

const DEFAULT_CONFIG_PATH := "user://hybrid_hub_settings.cfg"
const SECTION_PATHS := "paths"
const SECTION_UI := "ui"
const SECTION_GENERAL := "general"
const SECTION_RELEASES := "releases"

const SECTION_TEAM := "team"

const VALID_SECTIONS := ["projects", "team", "activity", "tasks", "installs", "templates", "downloads", "settings", "account", "help"]
const VALID_THEMES := ["Graphite Dark", "Midnight Slate"]
const VALID_LANGUAGES := ["es", "en", "fr", "zh", "hi", "ar", "bn", "pt", "ru", "id"]
const INVALID_PATH_CHARS := ["<", ">", "\"", "|", "?", "*"]

static var _instance: HubConfigStore = null

var config_path: String = DEFAULT_CONFIG_PATH
var _data: Dictionary = {}


static func instance() -> HubConfigStore:
	if _instance != null and is_instance_valid(_instance):
		return _instance
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var node := (loop as SceneTree).root.get_node_or_null("HubConfig")
		if node is HubConfigStore:
			_instance = node
			return _instance
	return null


static func get_default_editors_dir() -> String:
	var local_app_data := OS.get_environment("LOCALAPPDATA").strip_edges().replace("\\", "/")
	if not local_app_data.is_empty():
		return local_app_data.trim_suffix("/") + "/HybridEngine/Editors"
	return ProjectSettings.globalize_path("user://Editors").replace("\\", "/")


static func get_default_projects_dir() -> String:
	if not OS.has_feature("standalone") and DirAccess.dir_exists_absolute("C:/HYBRID-ENGINE-DEV"):
		return "C:/HYBRID-ENGINE-DEV/Projects"
	var docs := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).strip_edges().replace("\\", "/")
	if not docs.is_empty():
		return docs.trim_suffix("/") + "/HybridEngine/Projects"
	return ProjectSettings.globalize_path("user://Projects").replace("\\", "/")


static func get_default_templates_dir() -> String:
	var exe_templates := OS.get_executable_path().get_base_dir().replace("\\", "/").trim_suffix("/") + "/Templates"
	if OS.has_feature("standalone") and DirAccess.dir_exists_absolute(exe_templates):
		return exe_templates
	if DirAccess.dir_exists_absolute("C:/HYBRID-ENGINE-DEV/Templates"):
		return "C:/HYBRID-ENGINE-DEV/Templates"
	if DirAccess.dir_exists_absolute(exe_templates):
		return exe_templates
	var local_app_data := OS.get_environment("LOCALAPPDATA").strip_edges().replace("\\", "/")
	if not local_app_data.is_empty():
		return local_app_data.trim_suffix("/") + "/HybridEngine/Templates"
	return ProjectSettings.globalize_path("user://Templates").replace("\\", "/")


static func get_default_downloads_dir() -> String:
	if not OS.has_feature("standalone") and DirAccess.dir_exists_absolute("C:/HYBRID-ENGINE-DEV/Packages"):
		return "C:/HYBRID-ENGINE-DEV/Packages"
	var local_app_data := OS.get_environment("LOCALAPPDATA").strip_edges().replace("\\", "/")
	if not local_app_data.is_empty():
		return local_app_data.trim_suffix("/") + "/HybridEngine/Packages"
	return ProjectSettings.globalize_path("user://Packages").replace("\\", "/")


func _enter_tree() -> void:
	_instance = self


func _ready() -> void:
	load_settings()


func get_defaults() -> Dictionary:
	return {
		"projects_dir": get_default_projects_dir(),
		"installs_dir": get_default_editors_dir(),
		"templates_dir": get_default_templates_dir(),
		"downloads_dir": get_default_downloads_dir(),
		"last_section": "projects",
		"remember_last_section": true,
		"confirm_destructive": true,
		"compact_sidebar": false,
		"theme_name": "Graphite Dark",
		"language": "es",
		"github_owner": "marcel380",
		"github_repo": "HybridEngine",
		"default_engine_id": "",
		"team_server_url": "",
		"team_username": "",
		"team_workspace": "",
	}


func load_settings(path: String = "") -> Error:
	if not path.is_empty():
		config_path = path

	_data = get_defaults()
	var cfg := ConfigFile.new()
	var err := cfg.load(config_path)

	if err == ERR_FILE_NOT_FOUND:
		return save_settings(_data)

	if err != OK:
		settings_error.emit("Could not read settings file (%s). Using default configuration." % error_string(err))
		return err

	_data["projects_dir"] = str(cfg.get_value(SECTION_PATHS, "projects_dir", _data["projects_dir"]))
	_data["installs_dir"] = str(cfg.get_value(SECTION_PATHS, "installs_dir", _data["installs_dir"]))
	_data["templates_dir"] = str(cfg.get_value(SECTION_PATHS, "templates_dir", _data["templates_dir"]))
	_data["downloads_dir"] = str(cfg.get_value(SECTION_PATHS, "downloads_dir", _data["downloads_dir"]))

	var loaded_section := str(cfg.get_value(SECTION_UI, "last_section", _data["last_section"]))
	_data["last_section"] = loaded_section if loaded_section in VALID_SECTIONS else "projects"
	_data["remember_last_section"] = bool(cfg.get_value(SECTION_UI, "remember_last_section", _data["remember_last_section"]))
	_data["compact_sidebar"] = bool(cfg.get_value(SECTION_UI, "compact_sidebar", _data["compact_sidebar"]))

	var loaded_theme := str(cfg.get_value(SECTION_UI, "theme_name", _data["theme_name"]))
	_data["theme_name"] = loaded_theme if loaded_theme in VALID_THEMES else "Graphite Dark"
	var loaded_lang := str(cfg.get_value(SECTION_UI, "language", _data["language"]))
	_data["language"] = loaded_lang if loaded_lang in VALID_LANGUAGES else "es"

	_data["confirm_destructive"] = bool(cfg.get_value(SECTION_GENERAL, "confirm_destructive", _data["confirm_destructive"]))
	_data["github_owner"] = str(cfg.get_value(SECTION_RELEASES, "github_owner", _data["github_owner"])).strip_edges()
	_data["github_repo"] = str(cfg.get_value(SECTION_RELEASES, "github_repo", _data["github_repo"])).strip_edges()
	_data["default_engine_id"] = str(cfg.get_value(SECTION_RELEASES, "default_engine_id", "")).strip_edges()
	_data["team_server_url"] = str(cfg.get_value(SECTION_TEAM, "server_url", "")).strip_edges()
	_data["team_username"] = str(cfg.get_value(SECTION_TEAM, "username", "")).strip_edges()
	_data["team_workspace"] = str(cfg.get_value(SECTION_TEAM, "workspace", "")).strip_edges()

	settings_changed.emit(get_all())
	return OK


func validate_settings(candidate: Dictionary) -> String:
	var path_fields := {
		"projects_dir": "Projects folder",
		"installs_dir": "Installs folder",
		"templates_dir": "Templates folder",
		"downloads_dir": "Downloads folder",
	}
	for key in path_fields:
		var value := str(candidate.get(key, "")).strip_edges()
		if value.is_empty():
			return "%s cannot be empty." % path_fields[key]
		for bad_char in INVALID_PATH_CHARS:
			if value.contains(bad_char):
				return "%s contains an invalid character ('%s')." % [path_fields[key], bad_char]

	var section := str(candidate.get("last_section", "projects"))
	if not (section in VALID_SECTIONS):
		return "Invalid default section: %s." % section

	var owner := str(candidate.get("github_owner", "")).strip_edges()
	var repo := str(candidate.get("github_repo", "")).strip_edges()
	if owner.is_empty() != repo.is_empty():
		return "Configure both GitHub owner and repository name, or leave both empty."
	if not owner.is_empty() and not _is_valid_github_slug(owner):
		return "GitHub owner contains invalid characters."
	if not repo.is_empty() and not _is_valid_github_slug(repo):
		return "GitHub repository name contains invalid characters."

	return ""


func save_settings(new_values: Dictionary) -> Error:
	var merged := _data.duplicate(true)
	for key in new_values:
		merged[key] = new_values[key]

	for path_key in ["projects_dir", "installs_dir", "templates_dir", "downloads_dir"]:
		merged[path_key] = str(merged.get(path_key, "")).strip_edges().replace("\\", "/").trim_suffix("/")
	merged["github_owner"] = str(merged.get("github_owner", "")).strip_edges()
	merged["github_repo"] = str(merged.get("github_repo", "")).strip_edges()
	merged["default_engine_id"] = str(merged.get("default_engine_id", "")).strip_edges()
	merged["team_server_url"] = str(merged.get("team_server_url", "")).strip_edges()
	merged["team_username"] = str(merged.get("team_username", "")).strip_edges()
	merged["team_workspace"] = str(merged.get("team_workspace", "")).strip_edges()

	var tname := str(merged.get("theme_name", "Graphite Dark"))
	merged["theme_name"] = tname if tname in VALID_THEMES else "Graphite Dark"
	var lang := str(merged.get("language", "es"))
	merged["language"] = lang if lang in VALID_LANGUAGES else "es"

	var validation_error := validate_settings(merged)
	if not validation_error.is_empty():
		settings_error.emit(validation_error)
		return ERR_INVALID_DATA

	var cfg := ConfigFile.new()
	cfg.set_value(SECTION_PATHS, "projects_dir", merged["projects_dir"])
	cfg.set_value(SECTION_PATHS, "installs_dir", merged["installs_dir"])
	cfg.set_value(SECTION_PATHS, "templates_dir", merged["templates_dir"])
	cfg.set_value(SECTION_PATHS, "downloads_dir", merged["downloads_dir"])
	cfg.set_value(SECTION_UI, "last_section", merged["last_section"])
	cfg.set_value(SECTION_UI, "remember_last_section", bool(merged["remember_last_section"]))
	cfg.set_value(SECTION_UI, "compact_sidebar", bool(merged["compact_sidebar"]))
	cfg.set_value(SECTION_UI, "theme_name", merged["theme_name"])
	cfg.set_value(SECTION_UI, "language", merged["language"])
	cfg.set_value(SECTION_GENERAL, "confirm_destructive", bool(merged["confirm_destructive"]))
	cfg.set_value(SECTION_RELEASES, "github_owner", merged["github_owner"])
	cfg.set_value(SECTION_RELEASES, "github_repo", merged["github_repo"])
	cfg.set_value(SECTION_RELEASES, "default_engine_id", merged["default_engine_id"])
	cfg.set_value(SECTION_TEAM, "server_url", merged["team_server_url"])
	cfg.set_value(SECTION_TEAM, "username", merged["team_username"])
	cfg.set_value(SECTION_TEAM, "workspace", merged["team_workspace"])

	var err := cfg.save(config_path)
	if err != OK:
		settings_error.emit("Failed to save settings (%s)." % error_string(err))
		return err

	_data = merged
	settings_changed.emit(get_all())
	return OK


func reset_defaults() -> Error:
	return save_settings(get_defaults())


func get_value(key: String, default_value: Variant = null) -> Variant:
	return _data.get(key, default_value)


func set_last_section(section_id: String) -> void:
	if not (section_id in VALID_SECTIONS):
		return
	if _data.get("last_section", "") == section_id:
		return
	_data["last_section"] = section_id
	if bool(_data.get("remember_last_section", true)):
		save_settings({"last_section": section_id})


func get_all() -> Dictionary:
	return _data.duplicate(true)


func get_resolved_config_path() -> String:
	return ProjectSettings.globalize_path(config_path)


static func _is_valid_github_slug(value: String) -> bool:
	var rx := RegEx.new()
	rx.compile("^[A-Za-z0-9_.-]{1,100}$")
	return rx.search(value) != null and value != "." and value != ".."
