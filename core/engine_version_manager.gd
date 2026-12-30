class_name EngineVersionManager
extends Node

## Orchestrates available release discovery (GitHub Releases API over HTTPS),
## secure downloading, SHA-256 verification, safe ZIP extraction, registration,
## update checks, and local development build management.

signal installed_changed(installed: Array[Dictionary])
signal available_changed(available: Array[Dictionary])
signal fetch_started
signal fetch_finished(ok: bool, message: String)
signal install_started(release: Dictionary)
signal install_progress(version: String, stage: String, progress_01: float, detail: String)
signal install_finished(ok: bool, message: String, entry: Dictionary)
signal update_check_finished(has_update: bool, message: String, latest_release: Dictionary)
signal transfer_history_changed(history: Array[Dictionary])

const GITHUB_API_BASE := "https://api.github.com/repos"

var registry: EngineRegistry = EngineRegistry.new()
var available_releases: Array[Dictionary] = []
var transfer_history: Array[Dictionary] = []

var _api_request: HTTPRequest
var _meta_request: HTTPRequest
var _dl_request: HTTPRequest
var _is_fetching: bool = false
var _is_installing: bool = false
var _pending_update_check: bool = false
var _active_install_release: Dictionary = {}
var _active_download_path: String = ""
var _pending_meta_kind: String = ""


func _ready() -> void:
	registry.load_registry()

	_api_request = HTTPRequest.new()
	_api_request.use_threads = true
	_api_request.timeout = 20.0
	_api_request.request_completed.connect(_on_api_request_completed)
	add_child(_api_request)

	_meta_request = HTTPRequest.new()
	_meta_request.use_threads = true
	_meta_request.timeout = 15.0
	_meta_request.request_completed.connect(_on_meta_request_completed)
	add_child(_meta_request)

	_dl_request = HTTPRequest.new()
	_dl_request.use_threads = true
	_dl_request.download_chunk_size = 65536
	_dl_request.request_completed.connect(_on_download_completed)
	add_child(_dl_request)


func _process(_delta: float) -> void:
	if not _is_installing or _active_download_path.is_empty():
		return
	var body_size := _dl_request.get_body_size()
	var downloaded := _dl_request.get_downloaded_bytes()
	if body_size > 0:
		var pct := clampf(float(downloaded) / float(body_size), 0.0, 1.0)
		var detail := "Downloading %.1f MB / %.1f MB" % [downloaded / 1048576.0, body_size / 1048576.0]
		install_progress.emit(str(_active_install_release.get("version", "")), "Downloading", pct * 0.75, detail)
	elif downloaded > 0:
		var detail := "Downloading %.1f MB..." % (downloaded / 1048576.0)
		install_progress.emit(str(_active_install_release.get("version", "")), "Downloading", 0.35, detail)


func get_installed() -> Array[Dictionary]:
	return registry.list_installed()


func get_available() -> Array[Dictionary]:
	return available_releases.duplicate(true)


func is_installing() -> bool:
	return _is_installing


func is_fetching() -> bool:
	return _is_fetching


func get_configured_repo_slug() -> String:
	var cfg := HubConfigStore.instance()
	if cfg == null:
		return ""
	var owner := str(cfg.get_value("github_owner", "")).strip_edges()
	var repo := str(cfg.get_value("github_repo", "")).strip_edges()
	if owner.is_empty() or repo.is_empty():
		return ""
	return "%s/%s" % [owner, repo]


func fetch_available_releases(also_check_updates: bool = false) -> void:
	if _is_fetching:
		return
	var slug := get_configured_repo_slug()
	if slug.is_empty():
		available_releases.clear()
		available_changed.emit(get_available())
		var msg := "GitHub repository not configured. Set Owner and Repository in Settings to fetch published releases."
		fetch_finished.emit(false, msg)
		if also_check_updates:
			update_check_finished.emit(false, msg, {})
		return

	var url := "%s/%s/releases" % [GITHUB_API_BASE, slug]
	if not PackageSecurity.is_https_url(url):
		fetch_finished.emit(false, "Blocked non-HTTPS release endpoint.")
		return

	_is_fetching = true
	_pending_update_check = also_check_updates
	fetch_started.emit()

	var headers := PackedStringArray([
		"Accept: application/vnd.github+json",
		"User-Agent: Hybrid-Hub/0.1.0",
	])
	var err := _api_request.request(url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		_is_fetching = false
		_pending_update_check = false
		fetch_finished.emit(false, "Could not start GitHub Releases request (%s)." % error_string(err))


func load_available_catalog(releases: Array[Dictionary]) -> void:
	available_releases = releases.duplicate(true)
	available_changed.emit(get_available())


func check_for_updates(use_loaded_catalog_if_unconfigured: bool = false) -> Dictionary:
	if not available_releases.is_empty() and (use_loaded_catalog_if_unconfigured or get_configured_repo_slug().is_empty()):
		return evaluate_updates_from_catalog()
	fetch_available_releases(true)
	return {"pending": true}


func evaluate_updates_from_catalog() -> Dictionary:
	if available_releases.is_empty():
		var empty_res := {"has_update": false, "message": "No available releases loaded to compare.", "latest": {}}
		update_check_finished.emit(false, empty_res["message"], {})
		return empty_res

	var latest := available_releases[0]
	for rel in available_releases:
		if compare_semver(str(rel.get("version", "0.0.0")), str(latest.get("version", "0.0.0"))) > 0:
			latest = rel

	var installed := get_installed()
	if installed.is_empty():
		var msg := "Latest available release is %s (%s). No local versions installed yet." % [latest["version"], latest["channel"]]
		update_check_finished.emit(true, msg, latest)
		return {"has_update": true, "message": msg, "latest": latest}

	var highest_installed := "0.0.0"
	for inst in installed:
		var v := str(inst.get("version", "0.0.0"))
		if compare_semver(v, highest_installed) > 0:
			highest_installed = v

	if compare_semver(str(latest.get("version", "0.0.0")), highest_installed) > 0:
		var msg := "Update available: %s (%s) is newer than installed %s." % [latest["version"], latest["channel"], highest_installed]
		update_check_finished.emit(true, msg, latest)
		return {"has_update": true, "message": msg, "latest": latest}

	var up_msg := "You are up to date (highest installed: %s)." % highest_installed
	update_check_finished.emit(false, up_msg, latest)
	return {"has_update": false, "message": up_msg, "latest": latest}


func start_release_install(release: Dictionary) -> Dictionary:
	if _is_installing:
		return {"ok": false, "error": "Another installation is already in progress."}

	var version := str(release.get("version", "")).strip_edges()
	if version.is_empty():
		return {"ok": false, "error": "Release is missing a version number."}

	var target_dir := registry.get_target_install_dir(version)
	if DirAccess.dir_exists_absolute(target_dir) and not PackageSecurity.is_dir_empty(target_dir):
		return {"ok": false, "error": "Version %s already exists at %s. Refusing to overwrite." % [version, target_dir]}

	var expected_sha := str(release.get("sha256", "")).strip_edges().to_lower()
	var local_pkg := str(release.get("local_package_path", "")).strip_edges()

	if not local_pkg.is_empty():
		if not PackageSecurity.is_valid_sha256_hex(expected_sha):
			return {"ok": false, "error": "Release %s is missing a valid SHA-256 checksum and cannot be installed safely." % version}
		return install_from_local_package(release, local_pkg)

	var url := str(release.get("download_url", "")).strip_edges()
	if not PackageSecurity.is_https_url(url):
		return {"ok": false, "error": "Blocked download: release asset URL must use HTTPS."}

	# If SHA-256 wasn't in asset.digest or release notes, fetch companion hybrid_release.json or SHA256SUMS.txt over HTTPS first.
	if not PackageSecurity.is_valid_sha256_hex(expected_sha):
		var manifest_url := str(release.get("release_manifest_url", "")).strip_edges()
		var sums_url := str(release.get("sha256sums_url", "")).strip_edges()
		var meta_url := ""
		if PackageSecurity.is_https_url(manifest_url):
			meta_url = manifest_url
			_pending_meta_kind = "manifest"
		elif PackageSecurity.is_https_url(sums_url):
			meta_url = sums_url
			_pending_meta_kind = "sums"
		else:
			return {"ok": false, "error": "Release %s has no SHA-256 digest, hybrid_release.json, or SHA256SUMS.txt asset." % version}

		_active_install_release = release.duplicate(true)
		_is_installing = true
		var meta_headers := PackedStringArray(["User-Agent: Hybrid-Hub/0.1.0"])
		var merr := _meta_request.request(meta_url, meta_headers, HTTPClient.METHOD_GET)
		if merr != OK:
			_is_installing = false
			_active_install_release = {}
			return {"ok": false, "error": "Failed to fetch SHA-256 metadata over HTTPS (%s)." % error_string(merr)}
		install_started.emit(_active_install_release)
		install_progress.emit(version, "Fetching Checksum", 0.03, "Downloading release integrity metadata over HTTPS...")
		return {"ok": true, "error": ""}

	return _begin_https_zip_download(release)


func _begin_https_zip_download(release: Dictionary) -> Dictionary:
	var version := str(release.get("version", "")).strip_edges()
	var url := str(release.get("download_url", "")).strip_edges()
	if not PackageSecurity.is_https_url(url):
		return {"ok": false, "error": "Blocked download: release asset URL must use HTTPS."}

	var temp_root := _get_temp_root()
	DirAccess.make_dir_recursive_absolute(temp_root)
	_active_download_path = temp_root + "/hybrid_dl_" + EngineRegistry.sanitize_version_dirname(version) + "_" + str(Time.get_ticks_usec()) + ".zip"
	_active_install_release = release.duplicate(true)
	var already_started := _is_installing
	_is_installing = true

	_dl_request.download_file = _active_download_path
	var headers := PackedStringArray(["User-Agent: Hybrid-Hub/0.1.0"])
	var err := _dl_request.request(url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		_is_installing = false
		_active_download_path = ""
		_active_install_release = {}
		return {"ok": false, "error": "Failed to start HTTPS download (%s)." % error_string(err)}

	if not already_started:
		install_started.emit(_active_install_release)
	install_progress.emit(version, "Downloading", 0.05, "Connecting via HTTPS...")
	return {"ok": true, "error": ""}


func _on_meta_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var release := _active_install_release.duplicate(true)
	var kind := _pending_meta_kind
	_pending_meta_kind = ""

	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_is_installing = false
		_active_install_release = {}
		_fail_install(release, "Could not download release checksum metadata (result=%d, HTTP %d)." % [result, response_code])
		return

	var text := body.get_string_from_utf8()
	var resolved_sha := ""
	if kind == "manifest":
		var m := parse_hybrid_release_json(text)
		if bool(m["ok"]):
			resolved_sha = str(m["data"].get("sha256", ""))
	else:
		resolved_sha = parse_sha256sums_txt(text, str(release.get("asset_name", "")))

	if not PackageSecurity.is_valid_sha256_hex(resolved_sha):
		_is_installing = false
		_active_install_release = {}
		_fail_install(release, "Checksum metadata did not contain a valid SHA-256 for %s." % str(release.get("asset_name", "package")))
		return

	release["sha256"] = resolved_sha
	var dl_res := _begin_https_zip_download(release)
	if not bool(dl_res["ok"]):
		_fail_install(release, str(dl_res["error"]))


func install_from_local_package(release: Dictionary, zip_source_path: String) -> Dictionary:
	if _is_installing:
		return {"ok": false, "error": "Another installation is already in progress."}

	var version := str(release.get("version", "")).strip_edges()
	if version.is_empty():
		return {"ok": false, "error": "Package metadata is missing a version number."}
	if not FileAccess.file_exists(zip_source_path):
		return {"ok": false, "error": "Package archive not found: %s" % zip_source_path}

	var temp_root := _get_temp_root()
	if DirAccess.make_dir_recursive_absolute(temp_root) != OK:
		return {"ok": false, "error": "Could not prepare temporary directory."}

	var temp_zip := temp_root + "/hybrid_pkg_" + EngineRegistry.sanitize_version_dirname(version) + "_" + str(Time.get_ticks_usec()) + ".zip"
	if DirAccess.copy_absolute(zip_source_path, temp_zip) != OK:
		return {"ok": false, "error": "Could not stage package archive into temp folder."}

	_is_installing = true
	_active_install_release = release.duplicate(true)
	install_started.emit(_active_install_release)
	var result := _complete_staged_zip_install(release, temp_zip)
	_is_installing = false
	_active_install_release = {}
	return result


func register_local_dev_build(
	display_name: String,
	version: String,
	channel: String,
	executable_path: String,
	source_kind: String = "local_dev",
	release_notes: String = ""
) -> Dictionary:
	var res := registry.register_local_build(display_name, version, channel, executable_path, source_kind, release_notes)
	if bool(res["ok"]):
		installed_changed.emit(get_installed())
	return res


func set_default_version(engine_id: String) -> Dictionary:
	var res := registry.set_default(engine_id)
	if bool(res["ok"]):
		installed_changed.emit(get_installed())
	return res


func launch_version(engine_id: String) -> Dictionary:
	return registry.launch_version(engine_id)


func uninstall_version(engine_id: String) -> Dictionary:
	var res := registry.uninstall_version(engine_id, true)
	if bool(res["ok"]):
		installed_changed.emit(get_installed())
	return res


func _on_api_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_is_fetching = false
	var should_check_updates := _pending_update_check
	_pending_update_check = false

	if result != HTTPRequest.RESULT_SUCCESS:
		var net_msg := "Network error while contacting GitHub Releases API (code %d)." % result
		fetch_finished.emit(false, net_msg)
		if should_check_updates:
			update_check_finished.emit(false, net_msg, {})
		return

	if response_code != 200:
		var http_msg := "GitHub Releases API returned HTTP %d. Verify repository visibility and Owner/Repo in Settings." % response_code
		fetch_finished.emit(false, http_msg)
		if should_check_updates:
			update_check_finished.emit(false, http_msg, {})
		return

	var parsed := parse_github_releases_json(body.get_string_from_utf8())
	if not bool(parsed["ok"]):
		fetch_finished.emit(false, str(parsed["error"]))
		if should_check_updates:
			update_check_finished.emit(false, str(parsed["error"]), {})
		return

	available_releases = parsed["releases"]
	available_changed.emit(get_available())
	var ok_msg := "Loaded %d release(s) from %s." % [available_releases.size(), get_configured_repo_slug()]
	fetch_finished.emit(true, ok_msg)
	if should_check_updates:
		evaluate_updates_from_catalog()


func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var zip_path := _active_download_path
	var release := _active_install_release.duplicate(true)
	_active_download_path = ""

	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		if not zip_path.is_empty() and FileAccess.file_exists(zip_path):
			DirAccess.remove_absolute(zip_path)
		_is_installing = false
		_active_install_release = {}
		var err_msg := "Download failed (result=%d, HTTP %d)." % [result, response_code]
		_record_transfer(release, "Failed", err_msg)
		install_finished.emit(false, err_msg, {})
		return

	_complete_staged_zip_install(release, zip_path)
	_is_installing = false
	_active_install_release = {}


func _complete_staged_zip_install(release: Dictionary, temp_zip: String) -> Dictionary:
	var version := str(release.get("version", "")).strip_edges()
	var expected_sha := str(release.get("sha256", "")).strip_edges().to_lower()
	var target_dir := registry.get_target_install_dir(version)
	var temp_root := _get_temp_root()

	# 1. SHA-256 verification
	install_progress.emit(version, "Verifying SHA-256", 0.80, "Checking cryptographic integrity...")
	var sha_res := PackageSecurity.verify_sha256(temp_zip, expected_sha)
	if not bool(sha_res["ok"]):
		_cleanup_file(temp_zip)
		return _fail_install(release, str(sha_res["error"]))

	# 2. Safe ZIP validation & extraction via temporary staging directory
	install_progress.emit(version, "Extracting", 0.88, "Validating archive entries and extracting...")
	var ext_res := PackageSecurity.extract_zip_safely(temp_zip, target_dir, temp_root)
	_cleanup_file(temp_zip)
	if not bool(ext_res["ok"]):
		return _fail_install(release, str(ext_res["error"]))

	# 3. Verify executable exists inside extracted directory
	install_progress.emit(version, "Verifying Executable", 0.95, "Locating engine binary...")
	var exe_path := PackageSecurity.find_engine_executable(target_dir)
	if exe_path.is_empty() or not FileAccess.file_exists(exe_path):
		PackageSecurity.remove_dir_recursive(target_dir)
		return _fail_install(release, "No Windows executable (.exe) was found inside extracted package.")

	# 4. Register installation
	var reg_res := registry.register_installation({
		"id": registry.make_unique_id(version + "-" + str(release.get("channel", "Stable")).to_lower()),
		"name": str(release.get("name", "Hybrid Engine " + version)),
		"version": version,
		"channel": str(release.get("channel", "Stable")),
		"platform": str(release.get("platform", "Windows x64")),
		"published_at": str(release.get("published_at", Time.get_date_string_from_system())),
		"install_path": target_dir,
		"executable_path": exe_path,
		"source": "managed",
		"release_notes": str(release.get("release_notes", "")),
		"sha256": expected_sha,
	})
	if not bool(reg_res["ok"]):
		PackageSecurity.remove_dir_recursive(target_dir)
		return _fail_install(release, str(reg_res["error"]))

	install_progress.emit(version, "Completed", 1.0, "Installed to %s" % target_dir)
	var entry: Dictionary = reg_res["entry"]
	_record_transfer(release, "Completed", "Installed to %s" % target_dir)
	installed_changed.emit(get_installed())
	install_finished.emit(true, "Installed %s (%s) successfully." % [entry["name"], entry["version"]], entry)
	return {"ok": true, "entry": entry, "error": ""}


func _fail_install(release: Dictionary, error_msg: String) -> Dictionary:
	_record_transfer(release, "Failed", error_msg)
	install_finished.emit(false, error_msg, {})
	return {"ok": false, "entry": {}, "error": error_msg}


func _record_transfer(release: Dictionary, status: String, detail: String) -> void:
	transfer_history.push_front({
		"name": str(release.get("name", release.get("version", "Engine Package"))),
		"version": str(release.get("version", "")),
		"status": status,
		"detail": detail,
		"timestamp": Time.get_time_string_from_system(),
		"release": release.duplicate(true),
	})
	if transfer_history.size() > 20:
		transfer_history.resize(20)
	transfer_history_changed.emit(transfer_history.duplicate(true))


func _get_temp_root() -> String:
	var cfg := HubConfigStore.instance()
	var dl_dir := str(cfg.get_value("downloads_dir", "")) if cfg else ""
	if not dl_dir.is_empty():
		return PackageSecurity.normalize_path(dl_dir) + "/.tmp"
	return ProjectSettings.globalize_path("user://tmp_packages").replace("\\", "/")


static func _cleanup_file(path: String) -> void:
	if not path.is_empty() and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


static func parse_github_releases_json(json_text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(json_text)
	if typeof(parsed) != TYPE_ARRAY:
		return {"ok": false, "releases": [], "error": "Unexpected response format from GitHub Releases API."}

	var releases: Array[Dictionary] = []
	for raw in parsed:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var rel: Dictionary = raw
		if bool(rel.get("draft", false)):
			continue

		var tag := str(rel.get("tag_name", "")).strip_edges()
		var version := tag.trim_prefix("v").trim_prefix("V")
		if version.is_empty():
			continue

		var rel_name := str(rel.get("name", "")).strip_edges()
		if rel_name.is_empty():
			rel_name = "Hybrid Engine %s" % version

		var channel := detect_channel(tag, bool(rel.get("prerelease", false)))
		var published := str(rel.get("published_at", "")).left(10)
		var body := str(rel.get("body", ""))

		var raw_assets: Variant = rel.get("assets", [])
		var asset_info := _pick_windows_x64_zip_asset(raw_assets)
		var meta_urls := _find_companion_metadata_urls(raw_assets)
		var sha256 := str(asset_info.get("sha256", ""))
		if sha256.is_empty():
			sha256 = extract_sha256_from_notes(body, str(asset_info.get("asset_name", "")))

		releases.append({
			"tag": tag,
			"name": rel_name,
			"version": version,
			"channel": channel,
			"platform": "Windows x64",
			"published_at": published,
			"release_notes": body,
			"download_url": str(asset_info.get("url", "")),
			"asset_name": str(asset_info.get("asset_name", "")),
			"size_bytes": int(asset_info.get("size", 0)),
			"sha256": sha256,
			"sha256sums_url": str(meta_urls.get("sha256sums_url", "")),
			"release_manifest_url": str(meta_urls.get("release_manifest_url", "")),
			"requirements": "Windows 10/11 x64 • Vulkan 1.2 / Direct3D 12 / OpenGL 3.3 • ~400 MB free disk space",
		})

	return {"ok": true, "releases": releases, "error": ""}


static func _find_companion_metadata_urls(raw_assets: Variant) -> Dictionary:
	var out := {"sha256sums_url": "", "release_manifest_url": ""}
	if typeof(raw_assets) != TYPE_ARRAY:
		return out
	for raw in raw_assets:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var asset: Dictionary = raw
		var name := str(asset.get("name", "")).to_lower()
		var url := str(asset.get("browser_download_url", ""))
		if not PackageSecurity.is_https_url(url):
			continue
		if name == "sha256sums.txt":
			out["sha256sums_url"] = url
		elif name == "hybrid_release.json":
			out["release_manifest_url"] = url
	return out


static func parse_sha256sums_txt(text: String, asset_name: String = "") -> String:
	var rx := RegEx.new()
	rx.compile("^([0-9a-fA-F]{64})\\s+\\*?(.+)$")
	var first_hash := ""
	for raw_line in text.split("\n"):
		var line := raw_line.strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		var m := rx.search(line)
		if m:
			var digest := m.get_string(1).to_lower()
			var fname := m.get_string(2).strip_edges()
			if first_hash.is_empty():
				first_hash = digest
			if not asset_name.is_empty() and (fname == asset_name or fname.get_file() == asset_name):
				return digest
	return first_hash if asset_name.is_empty() else ""


static func parse_hybrid_release_json(json_text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(json_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "data": {}, "error": "Invalid hybrid_release.json format."}
	var d: Dictionary = parsed
	if str(d.get("version", "")).is_empty() or not PackageSecurity.is_valid_sha256_hex(str(d.get("sha256", ""))):
		return {"ok": false, "data": {}, "error": "hybrid_release.json missing required version or sha256."}
	return {"ok": true, "data": d, "error": ""}


static func _pick_windows_x64_zip_asset(raw_assets: Variant) -> Dictionary:
	if typeof(raw_assets) != TYPE_ARRAY:
		return {}
	var fallback := {}
	for raw in raw_assets:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var asset: Dictionary = raw
		var asset_name := str(asset.get("name", ""))
		var lower := asset_name.to_lower()
		var url := str(asset.get("browser_download_url", ""))
		if not lower.ends_with(".zip") or not PackageSecurity.is_https_url(url):
			continue

		var digest := str(asset.get("digest", "")).strip_edges().to_lower()
		if digest.begins_with("sha256:"):
			digest = digest.substr(7)
		if not PackageSecurity.is_valid_sha256_hex(digest):
			digest = ""

		var item := {
			"asset_name": asset_name,
			"url": url,
			"size": int(asset.get("size", 0)),
			"sha256": digest,
		}
		if lower.begins_with("hybridengine-") and lower.contains("windows-x86_64"):
			return item
		if (lower.contains("win64") or lower.contains("windows") or lower.contains("x86_64")):
			if fallback.is_empty():
				fallback = item
		elif fallback.is_empty():
			fallback = item
	return fallback


static func extract_sha256_from_notes(notes: String, asset_name: String = "") -> String:
	var rx := RegEx.new()
	if not asset_name.is_empty():
		for line in notes.split("\n"):
			if line.contains(asset_name):
				rx.compile("([0-9a-fA-F]{64})")
				var m := rx.search(line)
				if m:
					return m.get_string(1).to_lower()
	rx.compile("(?i)sha-?256[:\\s`]+([0-9a-fA-F]{64})")
	var hit := rx.search(notes)
	return hit.get_string(1).to_lower() if hit else ""


static func detect_channel(tag: String, is_prerelease: bool) -> String:
	var lower := tag.to_lower()
	if lower.contains("dev") or lower.contains("alpha") or lower.contains("nightly"):
		return "Dev"
	if lower.contains("beta"):
		return "Beta"
	if is_prerelease or lower.contains("rc") or lower.contains("preview"):
		return "Preview"
	return "Stable"


static func compare_semver(a: String, b: String) -> int:
	var pa := _parse_semver_nums(a)
	var pb := _parse_semver_nums(b)
	for i in 3:
		if pa[i] != pb[i]:
			return 1 if pa[i] > pb[i] else -1
	var a_pre := a.contains("-")
	var b_pre := b.contains("-")
	if a_pre != b_pre:
		return -1 if a_pre else 1
	return 0


static func _parse_semver_nums(version: String) -> Array[int]:
	var core := version.strip_edges().trim_prefix("v").trim_prefix("V").split("-")[0]
	var parts := core.split(".")
	var nums: Array[int] = [0, 0, 0]
	for i in mini(parts.size(), 3):
		nums[i] = int(parts[i]) if parts[i].is_valid_int() else 0
	return nums
