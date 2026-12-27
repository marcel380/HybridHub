extends SceneTree

## Comprehensive automated test suite for Hybrid Hub Engine Version Manager.
## Covers security (HTTPS-only, SHA-256, ZIP path traversal, no overwrite),
## multi-version side-by-side installs, GitHub Releases JSON parsing,
## update checks, local dev build registration, safe uninstall (never touches user projects),
## and full UI wiring inside MainWindow.

const TEST_CFG := "user://hybrid_hub_vm_test.cfg"
const TEST_REG := "user://hybrid_hub_vm_installs_test.json"
const REAL_BASELINE_EXE := "C:/HYBRID-ENGINE-DEV/Builds/Godot-Baseline/godot.windows.editor.x86_64.exe"

var _failures: Array[String] = []
var _sandbox_root: String = ""


func _assert(cond: bool, label: String) -> void:
	if cond:
		print("[PASS] ", label)
	else:
		_failures.append(label)
		push_error("[FAIL] " + label)


func _initialize() -> void:
	call_deferred("_run_all")


func _make_zip(zip_path: String, entries: Dictionary) -> bool:
	var packer := ZIPPacker.new()
	if packer.open(zip_path) != OK:
		return false
	for rel_path in entries:
		packer.start_file(str(rel_path))
		var val: Variant = entries[rel_path]
		if val is PackedByteArray:
			packer.write_file(val)
		else:
			packer.write_file(str(val).to_utf8_buffer())
		packer.close_file()
	packer.close()
	return true


func _run_all() -> void:
	var cfg: HubConfigStore = HubConfigStore.instance()
	_assert(cfg != null, "HubConfigStore autoload available")
	if cfg == null:
		_finish()
		return

	var orig_cfg_path := cfg.config_path
	_sandbox_root = ProjectSettings.globalize_path("user://vm_test_sandbox_" + str(Time.get_ticks_usec())).replace("\\", "/")
	var editors_dir := _sandbox_root + "/Editors"
	var projects_dir := _sandbox_root + "/Projects"
	var packages_dir := _sandbox_root + "/Packages"
	DirAccess.make_dir_recursive_absolute(editors_dir)
	DirAccess.make_dir_recursive_absolute(projects_dir)
	DirAccess.make_dir_recursive_absolute(packages_dir)

	# Create a sentinel user project to prove uninstall NEVER deletes user projects
	var user_project_file := projects_dir + "/MyGame/project.godot"
	DirAccess.make_dir_recursive_absolute(user_project_file.get_base_dir())
	var pf := FileAccess.open(user_project_file, FileAccess.WRITE)
	pf.store_string("config_version=5\n")
	pf.close()

	# --- 1. Config defaults & GitHub validation ---
	if FileAccess.file_exists(TEST_CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG))
	cfg.load_settings(TEST_CFG)
	_assert(str(cfg.get_value("installs_dir", "")).ends_with("HybridEngine/Editors"), "Default installs_dir uses %LOCALAPPDATA%/HybridEngine/Editors")
	_assert(str(cfg.get_value("github_owner", "")) == "marcel380" and str(cfg.get_value("github_repo", "")) == "HybridEngine", "GitHub owner/repo default to official marcel380/HybridEngine repository")
	_assert(cfg.save_settings({"github_owner": "only-owner", "github_repo": ""}) == ERR_INVALID_DATA, "Config rejects half-configured GitHub repo")
	_assert(cfg.save_settings({
		"installs_dir": editors_dir,
		"projects_dir": projects_dir,
		"downloads_dir": packages_dir,
		"github_owner": "",
		"github_repo": "",
	}) == OK, "Config saves isolated test directories")

	# --- 2. Security tests (HTTPS, SHA-256, ZIP traversal) ---
	_assert(PackageSecurity.is_https_url("https://github.com/org/repo/releases/download/v0.1.0/pkg.zip"), "HTTPS URL accepted")
	_assert(not PackageSecurity.is_https_url("http://github.com/org/repo/pkg.zip"), "HTTP URL rejected")
	_assert(not PackageSecurity.is_https_url("file:///C:/pkg.zip"), "file:// URL rejected")
	_assert(not PackageSecurity.is_https_url(""), "Empty URL rejected")

	var traversal_zip := packages_dir + "/evil_traversal.zip"
	_assert(_make_zip(traversal_zip, {"../escaped.txt": "bad", "hybrid.exe": "MZ"}), "Created traversal test ZIP")
	var trav_check := PackageSecurity.validate_zip_entries(traversal_zip)
	_assert(not bool(trav_check["ok"]), "ZIP path traversal rejected by validate_zip_entries")

	var nested_trav_zip := packages_dir + "/evil_nested.zip"
	_assert(_make_zip(nested_trav_zip, {"sub/../../escaped.txt": "bad"}), "Created nested traversal test ZIP")
	var nested_ext := PackageSecurity.extract_zip_safely(nested_trav_zip, editors_dir + "/evil", packages_dir + "/.tmp")
	_assert(not bool(nested_ext["ok"]), "Nested ZIP path traversal blocked during extract_zip_safely")
	_assert(not FileAccess.file_exists(editors_dir + "/escaped.txt"), "No files escaped outside target directory")

	# --- 3. GitHub Releases API JSON parser & Semver ---
	var dummy_sha := "a".repeat(64)
	var sample_gh_json := JSON.stringify([
		{
			"tag_name": "v0.2.0-preview.1",
			"name": "Hybrid Engine 0.2.0 Preview",
			"draft": false,
			"prerelease": true,
			"published_at": "2026-12-27T12:00:00Z",
			"body": "Preview release notes.\nSHA-256: " + dummy_sha,
			"assets": [
				{
					"name": "hybrid-engine-0.2.0-win64.zip",
					"browser_download_url": "https://github.com/example/hybrid/releases/download/v0.2.0-preview.1/hybrid-engine-0.2.0-win64.zip",
					"size": 104857600
				}
			]
		},
		{
			"tag_name": "v0.1.0",
			"name": "Hybrid Engine 0.1.0",
			"draft": false,
			"prerelease": false,
			"published_at": "2026-12-20T10:00:00Z",
			"body": "Initial stable release.",
			"assets": [
				{
					"name": "hybrid-engine-0.1.0-win64.zip",
					"browser_download_url": "https://github.com/example/hybrid/releases/download/v0.1.0/hybrid-engine-0.1.0-win64.zip",
					"size": 98000000,
					"digest": "sha256:" + "b".repeat(64)
				}
			]
		}
	])
	var parsed_gh := EngineVersionManager.parse_github_releases_json(sample_gh_json)
	_assert(bool(parsed_gh["ok"]) and (parsed_gh["releases"] as Array).size() == 2, "GitHub Releases JSON parses 2 releases")
	var r0: Dictionary = parsed_gh["releases"][0]
	var r1: Dictionary = parsed_gh["releases"][1]
	_assert(r0["channel"] == "Preview" and r0["sha256"] == dummy_sha, "Parses Preview channel and SHA-256 from release notes")
	_assert(r1["channel"] == "Stable" and r1["sha256"] == "b".repeat(64), "Parses Stable channel and native GitHub asset digest")
	_assert(EngineVersionManager.compare_semver("0.2.0", "0.1.0") > 0, "Semver comparison detects newer version")

	# --- 4. Instantiate MainWindow & bind isolated registry ---
	var packed: PackedScene = load("res://scenes/main.tscn")
	var win: MainWindow = packed.instantiate() as MainWindow
	root.add_child(win)
	await process_frame

	var vm: EngineVersionManager = win.get_version_manager()
	if FileAccess.file_exists(TEST_REG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_REG))
	vm.registry.load_registry(TEST_REG)
	win.select_section("installs")
	var installs_view: InstallsView = win.get_section_view("installs") as InstallsView
	installs_view.refresh_views()

	# --- 5. Install 0.1.0 and 0.2.0 side-by-side from real verified ZIPs ---
	var zip_010 := packages_dir + "/hybrid-0.1.0-win64.zip"
	var zip_020 := packages_dir + "/hybrid-0.2.0-win64.zip"
	var zip_no_exe := packages_dir + "/hybrid-noexe.zip"
	_assert(_make_zip(zip_010, {"hybrid.windows.editor.x86_64.exe": "MZ_DUMMY_010", "README.txt": "0.1.0"}), "Created test ZIP 0.1.0")
	_assert(_make_zip(zip_020, {"hybrid.windows.editor.x86_64.exe": "MZ_DUMMY_020", "README.txt": "0.2.0"}), "Created test ZIP 0.2.0")
	_assert(_make_zip(zip_no_exe, {"README.txt": "missing executable"}), "Created test ZIP without executable")

	var sha_010 := PackageSecurity.compute_file_sha256(zip_010)
	var sha_020 := PackageSecurity.compute_file_sha256(zip_020)
	var sha_no_exe := PackageSecurity.compute_file_sha256(zip_no_exe)
	_assert(PackageSecurity.is_valid_sha256_hex(sha_010), "Computed valid 64-hex SHA-256 for 0.1.0")

	# Bad SHA-256 must fail
	var bad_sha_res := vm.install_from_local_package({
		"name": "Hybrid Engine 0.1.0",
		"version": "0.1.0",
		"channel": "Stable",
		"sha256": "0".repeat(64),
	}, zip_010)
	_assert(not bool(bad_sha_res["ok"]), "Install rejects mismatched SHA-256 checksum")
	_assert(not DirAccess.dir_exists_absolute(editors_dir + "/0.1.0"), "Failed SHA-256 leaves no target folder")

	# Missing executable must fail and clean up
	var no_exe_res := vm.install_from_local_package({
		"name": "Hybrid Broken",
		"version": "0.0.9",
		"channel": "Dev",
		"sha256": sha_no_exe,
	}, zip_no_exe)
	_assert(not bool(no_exe_res["ok"]), "Install rejects package missing .exe binary")
	_assert(not DirAccess.dir_exists_absolute(editors_dir + "/0.0.9"), "Missing-exe failure cleans up target folder")

	# Valid install 0.1.0
	var inst_010 := vm.install_from_local_package({
		"name": "Hybrid Engine 0.1.0",
		"version": "0.1.0",
		"channel": "Stable",
		"platform": "Windows x64",
		"published_at": "2026-12-20",
		"release_notes": "Initial 0.1.0 release notes.",
		"sha256": sha_010,
	}, zip_010)
	_assert(bool(inst_010["ok"]), "Installed Hybrid Engine 0.1.0 cleanly")
	_assert(DirAccess.dir_exists_absolute(editors_dir + "/0.1.0"), "0.1.0 installed to Editors/0.1.0")

	# Attempt overwrite 0.1.0 -> must be refused
	var overwrite_res := vm.install_from_local_package({
		"name": "Hybrid Engine 0.1.0 Duplicate",
		"version": "0.1.0",
		"channel": "Stable",
		"sha256": sha_010,
	}, zip_010)
	_assert(not bool(overwrite_res["ok"]), "Refuses to overwrite existing 0.1.0 installation")

	# Valid side-by-side install 0.2.0
	var inst_020 := vm.install_from_local_package({
		"name": "Hybrid Engine 0.2.0 Preview",
		"version": "0.2.0",
		"channel": "Preview",
		"platform": "Windows x64",
		"published_at": "2026-12-27",
		"release_notes": "0.2.0 preview improvements.",
		"sha256": sha_020,
	}, zip_020)
	_assert(bool(inst_020["ok"]), "Installed Hybrid Engine 0.2.0 simultaneously alongside 0.1.0")
	_assert(DirAccess.dir_exists_absolute(editors_dir + "/0.1.0") and DirAccess.dir_exists_absolute(editors_dir + "/0.2.0"), "Multiple versions coexist side-by-side")

	# --- 6. Local Dev Build registration with REAL compiled Godot 4.8 Baseline binary ---
	var baseline_exists := FileAccess.file_exists(REAL_BASELINE_EXE)
	_assert(baseline_exists, "Real compiled Godot 4.8 Baseline executable exists on disk")
	var local_reg := vm.register_local_dev_build(
		"Godot 4.8 Baseline (Local Dev)",
		"4.8.0",
		"Dev",
		REAL_BASELINE_EXE,
		"local_dev",
		"Locally compiled baseline build from hybrid/0.1."
	)
	_assert(bool(local_reg["ok"]), "Registered real local development build")
	var installed_list := vm.get_installed()
	_assert(installed_list.size() == 3, "Registry tracks all 3 installed versions")

	# Default switching
	var id_010 := str(inst_010["entry"]["id"])
	var id_020 := str(inst_020["entry"]["id"])
	var id_local := str(local_reg["entry"]["id"])
	_assert(bool(vm.registry.get_by_id(id_010)["is_default"]), "First installed version becomes default automatically")
	_assert(bool(vm.set_default_version(id_020)["ok"]), "Can switch default version to 0.2.0")
	_assert(bool(vm.registry.get_by_id(id_020)["is_default"]) and not bool(vm.registry.get_by_id(id_010)["is_default"]), "Only 0.2.0 is marked default")

	# Update checker with loaded catalog
	vm.load_available_catalog([
		{"name": "Hybrid Engine 5.0.0", "version": "5.0.0", "channel": "Stable", "platform": "Windows x64", "published_at": "2027-01-01", "sha256": sha_020, "download_url": "http://insecure.example/x.zip"}
	])
	var upd := vm.evaluate_updates_from_catalog()
	_assert(bool(upd["has_update"]), "Update checker detects newer available version 5.0.0")
	var non_https_start := vm.start_release_install(vm.get_available()[0])
	_assert(not bool(non_https_start["ok"]), "start_release_install blocks non-HTTPS download URL")

	# --- 7. Safe Uninstall tests ---
	var uninst_020 := vm.uninstall_version(id_020)
	_assert(bool(uninst_020["ok"]) and bool(uninst_020["deleted_files"]), "Managed 0.2.0 uninstalled and its folder removed")
	_assert(not DirAccess.dir_exists_absolute(editors_dir + "/0.2.0"), "Editors/0.2.0 directory deleted")
	_assert(DirAccess.dir_exists_absolute(editors_dir + "/0.1.0"), "Sibling version Editors/0.1.0 untouched")
	_assert(FileAccess.file_exists(user_project_file), "User project file untouched after uninstall")

	var uninst_local := vm.uninstall_version(id_local)
	_assert(bool(uninst_local["ok"]) and not bool(uninst_local["deleted_files"]), "Local dev build unregistered without deleting external files")
	_assert(FileAccess.file_exists(REAL_BASELINE_EXE), "Real Baseline executable on disk preserved intact")

	# --- 8. UI modals & tabs sanity ---
	installs_view.set_tab("available")
	_assert(installs_view.get_active_tab() == "available", "InstallsView switches to Available tab")
	installs_view.set_tab("installed")
	_assert(installs_view.get_active_tab() == "installed", "InstallsView switches back to Installed tab")

	win.open_info_modal("Release Notes", "v0.1.0", "Notes body")
	_assert(win.get_info_modal().visible, "HubInfoModal opens cleanly")
	win.get_info_modal().close_modal()
	_assert(not win.get_info_modal().visible, "HubInfoModal closes cleanly")

	win.open_register_modal("local_dev")
	_assert(win.get_register_modal().visible, "RegisterBuildModal opens cleanly")
	win.get_register_modal().close_modal()
	_assert(not win.get_register_modal().visible, "RegisterBuildModal closes cleanly")

	# --- Cleanup isolated test artifacts ---
	PackageSecurity.remove_dir_recursive(_sandbox_root)
	if FileAccess.file_exists(TEST_CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG))
	if FileAccess.file_exists(TEST_REG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_REG))
	cfg.load_settings(orig_cfg_path)

	win.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	if _failures.is_empty():
		print("=== ALL ENGINE VERSION MANAGER TESTS PASSED ===")
		quit(0)
	else:
		print("=== ENGINE VERSION MANAGER TESTS FAILED (%d) ===" % _failures.size())
		quit(1)
