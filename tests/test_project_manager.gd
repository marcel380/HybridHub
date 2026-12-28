extends SceneTree

## Comprehensive automated test suite for Hybrid Hub Project Manager & Templates.
## Tests all 7 modular templates, unverified template rejection, compatibility checks,
## project creation (with Git init + verification + real Godot 4.8 execution),
## non-destructive import (byte-identical project.godot), .hybrid/project.json,
## search/sort/remove-from-list (never deletes files), and Wizard/Import UI.

const TEST_CFG := "user://hybrid_hub_pm_test.cfg"
const TEST_REG := "user://hybrid_hub_pm_installs_test.json"
const TEST_PROJ_REG := "user://hybrid_hub_pm_projects_test.json"
const REAL_BASELINE_EXE := "C:/HYBRID-ENGINE-DEV/Builds/Godot-Baseline/godot.windows.editor.x86_64.exe"
const REAL_BASELINE_CONSOLE := "C:/HYBRID-ENGINE-DEV/Builds/Godot-Baseline/godot.windows.editor.x86_64.console.exe"
const TEMPLATES_DIR := "C:/HYBRID-ENGINE-DEV/Templates"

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


func _run_all() -> void:
	var cfg: HubConfigStore = HubConfigStore.instance()
	_assert(cfg != null, "HubConfigStore available")
	if cfg == null:
		_finish()
		return

	var orig_cfg_path := cfg.config_path
	_sandbox_root = ProjectSettings.globalize_path("user://pm_test_sandbox_" + str(Time.get_ticks_usec())).replace("\\", "/")
	var projects_dir := _sandbox_root + "/Projects"
	var broken_tpl_dir := _sandbox_root + "/BrokenTemplates"
	DirAccess.make_dir_recursive_absolute(projects_dir)
	DirAccess.make_dir_recursive_absolute(broken_tpl_dir + "/bad_tpl/files")

	# Broken template (missing main_scene & cover) must be rejected
	var bf := FileAccess.open(broken_tpl_dir + "/bad_tpl/template.json", FileAccess.WRITE)
	bf.store_string('{"id":"bad_tpl","name":"Broken","description":"Bad","category":"2D","min_engine_version":"0.1.0","max_engine_version":"4.99.0","cover_image":"missing.svg","main_scene":"res://missing.tscn","required_files":["project.godot.tpl"]}')
	bf.close()

	var bad_catalog := TemplateCatalog.new()
	var bad_loaded := bad_catalog.reload(broken_tpl_dir)
	_assert(bad_loaded.is_empty() and bad_catalog.get_rejected().size() == 1, "Unverified/broken template is rejected and never shown")

	# Configure isolated settings pointing to real external Templates folder
	if FileAccess.file_exists(TEST_CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG))
	cfg.load_settings(TEST_CFG)
	cfg.save_settings({
		"projects_dir": projects_dir,
		"templates_dir": TEMPLATES_DIR,
	})

	# Instantiate MainWindow with isolated registries
	var packed: PackedScene = load("res://scenes/main.tscn")
	var win: MainWindow = packed.instantiate() as MainWindow
	root.add_child(win)
	await process_frame

	var vm: EngineVersionManager = win.get_version_manager()
	var pm: ProjectManager = win.get_project_manager()
	if FileAccess.file_exists(TEST_REG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_REG))
	if FileAccess.file_exists(TEST_PROJ_REG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROJ_REG))
	vm.registry.load_registry(TEST_REG)
	pm.load_projects(TEST_PROJ_REG)
	var tpls := pm.reload_templates(TEMPLATES_DIR)

	# --- 1. Verify all 7 modular templates ---
	_assert(tpls.size() == 7, "All 7 external modular templates loaded and verified")
	var expected_ids: Array[String] = ["empty_2d", "platformer_2d", "pixel_art_2d", "rpg_2d", "empty_3d", "starter_3d", "rpg_3d"]
	for tid in expected_ids:
		var t := pm.template_catalog.get_by_id(tid)
		_assert(not t.is_empty(), "Verified template present: " + tid)
		var should_exp := (tid == "rpg_2d" or tid == "rpg_3d")
		_assert(bool(t.get("experimental", false)) == should_exp, "Experimental flag accurate for: " + tid)
		_assert(TemplateCatalog.is_compatible_with_version(t, "4.8.0"), "Template compatible with 4.8.0: " + tid)
		_assert(not TemplateCatalog.is_compatible_with_version(t, "5.0.0"), "Template rejects incompatible version 5.0.0: " + tid)

	# --- 2. Register real compiled Godot 4.8 Baseline Build ---
	var reg := vm.register_local_dev_build(
		"Godot 4.8 Baseline",
		"4.8.0",
		"Dev",
		REAL_BASELINE_EXE,
		"local_dev",
		"Compiled Godot 4.8 baseline."
	)
	_assert(bool(reg["ok"]), "Registered compiled Godot 4.8 Baseline engine")
	var engine_id := str(reg["entry"]["id"])

	# Refuses creation with uninstalled engine
	var no_eng_res := pm.create_project({
		"name": "ShouldFail",
		"location": projects_dir,
		"engine_id": "nonexistent-engine",
		"template_id": "empty_2d",
		"renderer": "Forward+",
		"create_subfolder": true,
		"init_git": false,
	})
	_assert(not bool(no_eng_res["ok"]), "Refuses to create project with uninstalled engine version")

	# --- 3. Create projects from ALL 7 templates (with Git init on platformer_2d) ---
	var created_ids: Array[String] = []
	for tid in expected_ids:
		var proj_name := "Test_" + tid
		var use_git := (tid == "platformer_2d")
		var renderer := "Compatibility" if tid == "pixel_art_2d" else "Forward+"
		var cres := pm.create_project({
			"name": proj_name,
			"location": projects_dir,
			"engine_id": engine_id,
			"template_id": tid,
			"renderer": renderer,
			"create_subfolder": true,
			"init_git": use_git,
		})
		_assert(bool(cres["ok"]), "Created and verified project from template: " + tid)
		var proj: Dictionary = cres["project"]
		created_ids.append(str(proj["id"]))

		var ppath := str(proj["path"])
		var meta := ProjectManager.read_hybrid_metadata(ppath)
		_assert(str(meta.get("engine_id", "")) == engine_id and str(meta.get("template_id", "")) == tid, ".hybrid/project.json stores version & template for: " + tid)
		if use_git:
			_assert(bool(cres["git_initialized"]) and DirAccess.dir_exists_absolute(ppath + "/.git"), "Git repository initialized for platformer_2d")

		# Run the created project headless on our compiled Godot 4.8 to prove scene/script integrity!
		var out: Array = []
		var run_code := OS.execute(REAL_BASELINE_CONSOLE, PackedStringArray(["--headless", "--path", ppath, "--quit-after", "3"]), out, true)
		_assert(run_code == 0, "Created project runs cleanly in compiled Godot 4.8: " + tid)

	# Prevent duplicate overwrite at same path
	var dup_res := pm.create_project({
		"name": "Test_empty_2d",
		"location": projects_dir,
		"engine_id": engine_id,
		"template_id": "empty_2d",
		"renderer": "Forward+",
		"create_subfolder": true,
		"init_git": false,
	})
	_assert(not bool(dup_res["ok"]), "Refuses to overwrite existing project.godot")

	# --- 4. Import existing Godot project (read-only guarantee) ---
	var ext_dir := _sandbox_root + "/ExternalLegacyGame"
	DirAccess.make_dir_recursive_absolute(ext_dir)
	var ext_proj_file := ext_dir + "/project.godot"
	var ef := FileAccess.open(ext_proj_file, FileAccess.WRITE)
	ef.store_string("config_version=5\n\n[application]\nconfig/name=\"Legacy RPG\"\nrun/main_scene=\"res://main.tscn\"\nconfig/features=PackedStringArray(\"4.8\", \"Forward Plus\")\n")
	ef.close()
	var sha_before := PackageSecurity.compute_file_sha256(ext_proj_file)

	# Inspect via project.godot file path
	var insp := ProjectManager.inspect_godot_project(ext_proj_file)
	_assert(bool(insp["ok"]) and insp["name"] == "Legacy RPG" and insp["detected_version"] == "4.8" and insp["main_scene"] == "res://main.tscn", "Auto-detects name, version, main scene, and path from project.godot")

	# Import via folder path
	var imp := pm.import_project(ext_dir, engine_id)
	_assert(bool(imp["ok"]), "Imported existing Godot project via root folder")
	var sha_after := PackageSecurity.compute_file_sha256(ext_proj_file)
	_assert(sha_before == sha_after, "Imported project.godot is byte-for-byte unmodified")
	_assert(not FileAccess.file_exists(ext_dir + "/.hybrid/project.json"), "Import does not create or alter files inside imported project")

	var dup_imp := pm.import_project(ext_proj_file, engine_id)
	_assert(not bool(dup_imp["ok"]), "Duplicate import of same project is rejected")

	# --- 5. ProjectsView Search, Sort, View Mode & Non-destructive Remove ---
	win.select_section("projects")
	var pv: ProjectsView = win.get_section_view("projects") as ProjectsView
	pv.refresh_list()
	_assert(pv.get_visible_project_count() == 8, "ProjectsView shows all 8 projects (7 created + 1 imported)")

	pv.set_search_query("Legacy")
	_assert(pv.get_visible_project_count() == 1, "Search filters projects accurately")
	pv.set_search_query("")
	pv.set_sort_mode(1)
	pv.set_view_mode("list")
	_assert(pv.get_visible_project_count() == 8, "List view renders all 8 projects")
	pv.set_view_mode("cards")

	var imported_id := str(imp["project"]["id"])
	var rem_res := pm.remove_from_list(imported_id)
	_assert(bool(rem_res["ok"]), "Removed imported project from Hub list")
	_assert(FileAccess.file_exists(ext_proj_file), "Remove from list NEVER deletes original project files on disk")

	# --- 5b. Safe Delete Project (moves folder to OS Trash & blocks unsafe paths) ---
	_assert(not ProjectManager._is_safe_project_delete_path("C:/"), "Delete safety guard blocks drive root")
	_assert(not ProjectManager._is_safe_project_delete_path(_sandbox_root), "Delete safety guard blocks folder without project.godot")
	var del_target := pm.list_projects()[0]
	var del_path := str(del_target["path"])
	var del_res := pm.delete_project(str(del_target["id"]))
	_assert(bool(del_res["ok"]), "delete_project succeeds on real verified project folder")
	_assert(not DirAccess.dir_exists_absolute(del_path), "delete_project removes folder from disk (moved to Recycle Bin)")
	_assert(pm.get_by_id(str(del_target["id"])).is_empty(), "delete_project removes project from Hub list")

	# --- 6. Templates view + New Project Window & Import modal ---
	_assert(win.get_section_view("templates") != null, "Templates catalog is available in ENGINE sidebar group")
	win.open_new_project_wizard("platformer_2d")
	var wiz: NewProjectWizard = win.get_new_project_wizard()
	_assert(wiz.visible and wiz.get_current_stage() == NewProjectWizard.Stage.UNIFIED, "NewProjectWizard opens directly in unified view")
	_assert(wiz.get_visible_template_count() == 7, "All 7 verified templates appear immediately inside New Project window")
	wiz.close_wizard()

	win.open_import_project_modal()
	_assert(win.get_import_project_modal().visible, "ImportProjectModal opens cleanly")
	win.get_import_project_modal().close_modal()

	# --- Cleanup sandbox ---
	PackageSecurity.remove_dir_recursive(_sandbox_root)
	for tmp_f in [TEST_CFG, TEST_REG, TEST_PROJ_REG]:
		if FileAccess.file_exists(tmp_f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_f))
	cfg.load_settings(orig_cfg_path)

	win.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	if _failures.is_empty():
		print("=== ALL PROJECT MANAGER TESTS PASSED ===")
		quit(0)
	else:
		print("=== PROJECT MANAGER TESTS FAILED (%d) ===" % _failures.size())
		quit(1)
