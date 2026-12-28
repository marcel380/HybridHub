class_name HubUpdater
extends Node

## Secure self-updater for Hybrid Hub using public GitHub Releases (HTTPS, no tokens).
## Verifies SHA-256 and safe ZIP extraction before replacing HybridHub files.
## Never touches user projects, settings (%APPDATA%), or installed engines (%LOCALAPPDATA%).

signal update_available(info: Dictionary)
signal up_to_date(current_version: String)
signal update_progress(stage: String, message: String)
signal update_ready_to_restart(version: String)
signal update_failed(message: String)

const DEFAULT_HUB_REPO := "HybridHub"

var _api_http: HTTPRequest
var _dl_http: HTTPRequest
var _busy: bool = false
var _pending_info: Dictionary = {}
var _pending_zip_path: String = ""
var _pending_stage_dir: String = ""


func _ready() -> void:
	_api_http = HTTPRequest.new()
	_api_http.timeout = 15.0
	_api_http.request_completed.connect(_on_release_checked)
	add_child(_api_http)

	_dl_http = HTTPRequest.new()
	_dl_http.timeout = 180.0
	_dl_http.request_completed.connect(_on_download_completed)
	add_child(_dl_http)


static func get_current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.1.1")).strip_edges().trim_prefix("v")


func get_available_update() -> Dictionary:
	return _pending_info.duplicate(true)


func check_for_updates(owner_override: String = "", repo_override: String = "") -> void:
	if _busy:
		return
	var cfg := HubConfigStore.instance()
	var owner := owner_override.strip_edges()
	if owner.is_empty() and cfg != null:
		owner = str(cfg.get_value("github_owner", "marcel380")).strip_edges()
	var repo := repo_override.strip_edges() if not repo_override.strip_edges().is_empty() else DEFAULT_HUB_REPO
	if owner.is_empty() or repo.is_empty():
		return

	var url := "https://api.github.com/repos/%s/%s/releases/latest" % [owner, repo]
	var headers := PackedStringArray([
		"Accept: application/vnd.github+json",
		"User-Agent: Hybrid-Hub/%s" % get_current_version(),
	])
	var err := _api_http.request(url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		update_failed.emit("Could not check Hybrid Hub updates (%s)." % error_string(err))


func download_and_apply_update(info: Dictionary = {}) -> Dictionary:
	if _busy:
		return {"ok": false, "error": "An update is already in progress."}
	var target: Dictionary = info if not info.is_empty() else _pending_info
	if target.is_empty():
		return {"ok": false, "error": "No Hybrid Hub update available."}

	var url := str(target.get("download_url", "")).strip_edges()
	if not PackageSecurity.is_https_url(url):
		var err_msg := "Blocked non-HTTPS Hub update URL."
		update_failed.emit(err_msg)
		return {"ok": false, "error": err_msg}

	var cfg := HubConfigStore.instance()
	var dl_root := PackageSecurity.normalize_path(str(cfg.get_value("downloads_dir", HubConfigStore.get_default_downloads_dir()))) if cfg else HubConfigStore.get_default_downloads_dir()
	var work_dir := dl_root + "/_hub_update_tmp"
	PackageSecurity.remove_dir_recursive(work_dir)
	DirAccess.make_dir_recursive_absolute(work_dir)

	_pending_info = target.duplicate(true)
	_pending_zip_path = work_dir + "/" + str(target.get("asset_name", "HybridHub-update.zip"))
	_pending_stage_dir = work_dir + "/staged"
	_dl_http.download_file = _pending_zip_path
	_busy = true
	update_progress.emit("Downloading", "Downloading Hybrid Hub v%s..." % str(target.get("version", "")))

	var headers := PackedStringArray(["User-Agent: Hybrid-Hub/%s" % get_current_version()])
	var req_err := _dl_http.request(url, headers, HTTPClient.METHOD_GET)
	if req_err != OK:
		_busy = false
		var msg := "Failed starting Hub update download (%s)." % error_string(req_err)
		update_failed.emit(msg)
		return {"ok": false, "error": msg}
	return {"ok": true, "error": ""}


## Verifies a downloaded ZIP (SHA-256 + safe extraction + HybridHub.exe check) without touching active install.
static func verify_and_stage_package(zip_path: String, expected_sha256: String, stage_dir: String, temp_root: String) -> Dictionary:
	if not FileAccess.file_exists(zip_path):
		return {"ok": false, "error": "Update ZIP not found: %s" % zip_path}
	if not expected_sha256.is_empty():
		var sha_res := PackageSecurity.verify_sha256(zip_path, expected_sha256)
		if not bool(sha_res["ok"]):
			return {"ok": false, "error": str(sha_res["error"])}
	var ext_res := PackageSecurity.extract_zip_safely(zip_path, stage_dir, temp_root)
	if not bool(ext_res["ok"]):
		return {"ok": false, "error": str(ext_res["error"])}
	var exe_found := PackageSecurity.find_engine_executable(stage_dir)
	if exe_found.is_empty() or not exe_found.get_file().to_lower().contains("hybridhub"):
		PackageSecurity.remove_dir_recursive(stage_dir)
		return {"ok": false, "error": "Verified update archive does not contain HybridHub.exe."}
	return {"ok": true, "staged_root": exe_found.get_base_dir(), "exe_path": exe_found, "error": ""}


static func parse_latest_release(raw: Dictionary, current_version: String) -> Dictionary:
	var tag := str(raw.get("tag_name", "")).strip_edges()
	var version := tag.trim_prefix("v").trim_prefix("V")
	if version.is_empty():
		return {"has_update": false, "error": "Release tag missing."}
	if EngineVersionManager.compare_semver(version, current_version) <= 0:
		return {"has_update": false, "version": version, "error": ""}

	var notes := str(raw.get("body", ""))
	var asset_name := ""
	var download_url := ""
	var sha256 := ""
	for item in raw.get("assets", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var a: Dictionary = item
		var aname := str(a.get("name", ""))
		var alow := aname.to_lower()
		var aurl := str(a.get("browser_download_url", ""))
		if alow.begins_with("hybridhub-") and alow.ends_with(".zip") and PackageSecurity.is_https_url(aurl):
			asset_name = aname
			download_url = aurl
			var dig := str(a.get("digest", "")).strip_edges().to_lower()
			if dig.begins_with("sha256:"):
				dig = dig.substr(7)
			if PackageSecurity.is_valid_sha256_hex(dig):
				sha256 = dig
			break

	if download_url.is_empty():
		return {"has_update": false, "error": "No Windows HybridHub ZIP asset found in release %s." % tag}
	if sha256.is_empty():
		sha256 = EngineVersionManager.extract_sha256_from_notes(notes, asset_name)

	return {
		"has_update": true,
		"version": version,
		"tag": tag,
		"asset_name": asset_name,
		"download_url": download_url,
		"sha256": sha256,
		"release_notes": notes,
		"error": "",
	}


func _on_release_checked(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var check := parse_latest_release(parsed as Dictionary, get_current_version())
	if bool(check.get("has_update", false)):
		_pending_info = check
		update_available.emit(check)
	else:
		_pending_info = {}
		up_to_date.emit(get_current_version())


func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_busy = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		update_failed.emit("Hub update download failed (HTTP %d)." % response_code)
		return

	update_progress.emit("Verifying", "Checking SHA-256 & extracting Hybrid Hub update...")
	var work_dir := _pending_zip_path.get_base_dir()
	var expected_sha := str(_pending_info.get("sha256", ""))
	if expected_sha.is_empty():
		update_failed.emit("Security block: release missing SHA-256 checksum.")
		return

	var staged := verify_and_stage_package(_pending_zip_path, expected_sha, _pending_stage_dir, work_dir + "/tmp")
	if not bool(staged["ok"]):
		update_failed.emit(str(staged["error"]))
		return

	var staged_root := str(staged["staged_root"])
	var ver := str(_pending_info.get("version", ""))
	if not OS.has_feature("standalone"):
		update_progress.emit("Staged", "Verified v%s at %s (dev mode: restart skipped)." % [ver, staged_root])
		update_ready_to_restart.emit(ver)
		return

	if not _launch_windows_swap_script(staged_root, OS.get_executable_path()):
		update_failed.emit("Failed to launch updater script.")
		return

	update_ready_to_restart.emit(ver)
	get_tree().quit(0)


static func _launch_windows_swap_script(staged_dir: String, current_exe: String) -> bool:
	var target_dir := current_exe.get_base_dir().replace("/", "\\")
	var src_dir := staged_dir.replace("/", "\\")
	var exe_win := current_exe.replace("/", "\\")
	var pid := OS.get_process_id()
	var temp_dir := OS.get_environment("TEMP").strip_edges().replace("/", "\\")
	if temp_dir.is_empty():
		temp_dir = target_dir
	var script_path := temp_dir.trim_suffix("\\") + "\\hybrid_hub_apply_update.cmd"
	var cmd_body := (
		"@echo off\r\n"
		+ ":waitloop\r\n"
		+ "tasklist /FI \"PID eq %d\" 2>NUL | find /I \"%d\" >NUL\r\n" % [pid, pid]
		+ "if not errorlevel 1 (\r\n"
		+ "  timeout /t 1 /nobreak >NUL\r\n"
		+ "  goto waitloop\r\n"
		+ ")\r\n"
		+ "xcopy /E /Y /I \"%s\\*\" \"%s\\\" >NUL\r\n" % [src_dir, target_dir]
		+ "start \"\" \"%s\"\r\n" % exe_win
		+ "rmdir /S /Q \"%s\" 2>NUL\r\n" % src_dir
		+ "del \"%%~f0\" 2>NUL\r\n"
	)
	var f := FileAccess.open(script_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(cmd_body)
	f.close()
	return OS.create_process("cmd.exe", PackedStringArray(["/C", script_path])) != -1
