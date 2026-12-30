extends SceneTree

var _failures: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("[FAIL] ", msg)
	else:
		print("[PASS] ", msg)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== TEST ProjectUpgrader: Backup, Migration, Import Verification & Rollback ===")
	var sandbox := ProjectSettings.globalize_path("user://upgrader_test_" + str(Time.get_ticks_usec())).replace("\\", "/")
	DirAccess.make_dir_recursive_absolute(sandbox + "/scripts")

	# Create a realistic legacy Godot 4.4 / Hybrid 0.1.0 project with deprecated keys & old feature tag
	var old_proj := """config_version=5

[application]

config/name="Legacy 4.4 Game"
config/features=PackedStringArray("4.4", "Forward Plus")

[hybrid_engine]

graphics/override_enabled=false

[rendering]

renderer/rendering_method="forward_plus"
"""
	var pf := FileAccess.open(sandbox + "/project.godot", FileAccess.WRITE)
	pf.store_string(old_proj)
	pf.close()

	var sf := FileAccess.open(sandbox + "/scripts/check.gd", FileAccess.WRITE)
	sf.store_string("extends Node\nfunc test():\n\treturn ProjectSettings.get_setting(\"hybrid_engine/graphics/override_enabled\")\n")
	sf.close()

	var shf := FileAccess.open(sandbox + "/scripts/legacy.gdshader", FileAccess.WRITE)
	shf.store_string("shader_type spatial;\n// SCREEN_TEXTURE legacy warning check\n")
	shf.close()

	var target_engine := {
		"id": "1.1.0-stable",
		"name": "Hybridengine 1.1.0",
		"version": "1.1.0",
		"executable_path": "C:/HYBRID-ENGINE-DEV/Builds/Hybrid-1.1.0/HybridEngine.exe",
		"status": "Ready",
	}

	# 1. Analyze read-only
	var plan := ProjectUpgrader.analyze_upgrade(sandbox, "0.1.0", target_engine)
	_check(bool(plan.get("ok", false)), "analyze_upgrade succeeds")
	_check(bool(plan.get("is_upgrade", false)), "analyze_upgrade detects 0.1.0 -> 1.1.0 is an upgrade")
	_check((plan.get("changes", []) as Array).size() >= 4, "analyze_upgrade lists migration changes")
	_check((plan.get("warnings", []) as Array).size() == 1, "analyze_upgrade flags legacy SCREEN_TEXTURE shader warning")

	# 2. Execute full upgrade including real Hybridengine 1.1.0 --headless --import verification
	var res := ProjectUpgrader.upgrade_project(sandbox, "0.1.0", target_engine, true)
	_check(bool(res.get("ok", false)), "upgrade_project succeeds")
	_check(bool(res.get("import_ok", false)), "target Hybridengine 1.1.0 --headless --import returns EXIT=0")

	var backup_dir := str(res.get("backup_path", ""))
	_check(FileAccess.file_exists(backup_dir + "/files/project.godot"), "automatic backup saved project.godot")
	_check(FileAccess.file_exists(backup_dir + "/files/scripts/check.gd"), "automatic backup saved modified script")
	_check(FileAccess.file_exists(sandbox + "/.hybrid/last_upgrade_report.json"), "last_upgrade_report.json written")

	# 3. Verify migrated project.godot standards
	var cfg := ConfigFile.new()
	_check(cfg.load(sandbox + "/project.godot") == OK, "migrated project.godot parses cleanly")
	var feats: PackedStringArray = cfg.get_value("application", "config/features", PackedStringArray())
	_check("4.8" in feats and not ("4.4" in feats), "config/features upgraded 4.4 -> 4.8 (" + ", ".join(feats) + ")")
	_check(str(cfg.get_value("physics", "3d/physics_engine", "")) == "Jolt Physics", "physics/3d/physics_engine upgraded to Jolt Physics")
	_check(cfg.has_section_key("hybrid_engine", "graphics/enabled") and not cfg.has_section_key("hybrid_engine", "graphics/override_enabled"), "deprecated override_enabled migrated to enabled")

	# 4. Verify script reference migration
	var rf := FileAccess.open(sandbox + "/scripts/check.gd", FileAccess.READ)
	var new_script := rf.get_as_text()
	rf.close()
	_check(new_script.contains("hybrid_engine/graphics/enabled") and not new_script.contains("override_enabled"), "GDScript legacy setting reference migrated")

	# 5. Verify .hybrid/project.json metadata
	var meta := ProjectManager.read_hybrid_metadata(sandbox)
	_check(str(meta.get("engine_version", "")) == "1.1.0", ".hybrid/project.json engine_version == 1.1.0")
	_check("hybrid_water_3d" in meta.get("capabilities", []), ".hybrid/project.json records hybrid_water_3d capability")

	# 6. Verify rollback restores original project.godot & script cleanly
	var rb := ProjectUpgrader.rollback_from_backup(sandbox, backup_dir)
	_check(bool(rb.get("ok", false)), "rollback_from_backup succeeds")
	var rcfg := ConfigFile.new()
	rcfg.load(sandbox + "/project.godot")
	var rfeats: PackedStringArray = rcfg.get_value("application", "config/features", PackedStringArray())
	_check("4.4" in rfeats, "rollback restored original 4.4 feature tag")

	PackageSecurity.remove_dir_recursive(sandbox)
	print("=== PROJECT UPGRADER TEST SUMMARY: ", _failures.size(), " failure(s) ===")
	quit(0 if _failures.is_empty() else 1)
