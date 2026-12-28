extends SceneTree

## Tests HubUpdater (semver parsing, HTTPS enforcement, SHA-256 verification, ZIP staging)
## and per-project engine version switching via ProjectCard + ProjectManager.

var _failures: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] %s" % msg)
	else:
		_failures.append(msg)
		push_error("[FAIL] %s" % msg)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var cur := HubUpdater.get_current_version()
	_assert(cur == "0.1.1", "HubUpdater reads current version 0.1.1 from project.godot")

	# 1. Newer release detected cleanly
	var fake_rel := {
		"tag_name": "v0.2.0",
		"body": "SHA-256: `aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa`",
		"assets": [
			{
				"name": "HybridHub-0.2.0-windows-x86_64.zip",
				"browser_download_url": "https://github.com/marcel380/HybridHub/releases/download/v0.2.0/HybridHub-0.2.0-windows-x86_64.zip",
			}
		],
	}
	var parsed := HubUpdater.parse_latest_release(fake_rel, "0.1.1")
	_assert(bool(parsed["has_update"]) and str(parsed["version"]) == "0.2.0", "Detects newer Hub release v0.2.0 > 0.1.1")
	_assert(str(parsed["sha256"]) == "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "Extracts SHA-256 from release notes")

	# 2. Same or older release ignored
	var same := HubUpdater.parse_latest_release(fake_rel, "0.2.0")
	_assert(not bool(same["has_update"]), "Ignores same version v0.2.0 == 0.2.0")

	# 3. Non-HTTPS release asset rejected
	var bad_rel := {
		"tag_name": "v0.3.0",
		"body": "",
		"assets": [{"name": "HybridHub-0.3.0-windows-x86_64.zip", "browser_download_url": "http://evil.example/hub.zip"}],
	}
	var bad_parsed := HubUpdater.parse_latest_release(bad_rel, "0.1.1")
	_assert(not bool(bad_parsed["has_update"]), "Blocks non-HTTPS Hub release assets")

	# 4. Real ZIP verification & staging (valid + SHA mismatch rejection)
	var sandbox := ProjectSettings.globalize_path("user://hub_updater_test_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(sandbox)
	var zip_path := sandbox + "/HybridHub-0.2.0-windows-x86_64.zip"
	var zp := ZIPPacker.new()
	_assert(zp.open(zip_path) == OK, "Created test Hub update ZIP")
	zp.start_file("HybridHub-0.2.0/HybridHub.exe")
	zp.write_file("MZ_FAKE_HUB".to_utf8_buffer())
	zp.close_file()
	zp.close()

	var real_sha := FileAccess.get_sha256(zip_path)
	var bad_sha_res := HubUpdater.verify_and_stage_package(zip_path, "0".repeat(64), sandbox + "/stage_bad", sandbox + "/tmp1")
	_assert(not bool(bad_sha_res["ok"]), "Rejects Hub update ZIP with mismatched SHA-256")

	var ok_res := HubUpdater.verify_and_stage_package(zip_path, real_sha, sandbox + "/stage_ok", sandbox + "/tmp2")
	_assert(bool(ok_res["ok"]) and FileAccess.file_exists(str(ok_res["exe_path"])), "Verifies SHA-256 and stages HybridHub.exe safely")

	# 5. ProjectCard version picker emits version_changed
	var engines: Array[Dictionary] = [
		{"id": "0.1.0-stable", "version": "0.1.0", "channel": "Stable", "status": "Ready"},
		{"id": "0.1.1-stable", "version": "0.1.1", "channel": "Stable", "status": "Ready"},
	]
	var proj := {"id": "p1", "name": "Demo", "path": sandbox, "status": "Ready", "engine_ready": true, "engine_id": "0.1.0-stable", "engine_version": "0.1.0", "project_type": "Empty 2D"}
	var row := ProjectCard.create_row(proj, engines)
	root.add_child(row)
	var picked := {"id": "", "eng": ""}
	row.version_changed.connect(func(pid: String, eid: String) -> void:
		picked["id"] = pid
		picked["eng"] = eid
	)
	var picker: OptionButton = row.find_children("*", "OptionButton", true, false)[0] as OptionButton
	_assert(picker != null and picker.item_count == 2 and picker.selected == 0, "ProjectCard renders version picker with 2 installed versions")
	picker.item_selected.emit(1)
	_assert(picked["id"] == "p1" and picked["eng"] == "0.1.1-stable", "Selecting version in ProjectCard emits version_changed(p1, 0.1.1-stable)")

	row.queue_free()
	PackageSecurity.remove_dir_recursive(sandbox)
	await process_frame
	if _failures.is_empty():
		print("=== ALL HUB UPDATER & VERSION SWITCHER TESTS PASSED ===")
		quit(0)
	else:
		quit(1)
