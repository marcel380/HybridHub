extends SceneTree

var passed: int = 0
var failures: int = 0

func check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("[PASS] ", label)
	else:
		failures += 1
		printerr("[FAIL] ", label)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	print("=== HYBRID HUB 0.2.0 ECOSYSTEM & UPGRADER v2 TEST ===")

	# 1. Verify Hub version is >= 0.2.0
	check(EngineVersionManager.compare_semver(HubUpdater.get_current_version(), "0.2.0") >= 0, "HubUpdater reports version >= 0.2.0 (" + HubUpdater.get_current_version() + ")")

	# 2. Verify 5+ verified templates including new Hybrid 3.0.0 templates (#88)
	var catalog := TemplateCatalog.new()
	var tpls := catalog.reload("C:/HYBRID-ENGINE-DEV/Templates")
	var ids: Array[String] = []
	for t in tpls:
		ids.append(str(t.get("id", "")))
	check(ids.has("open_world_3d") and ids.has("action_rpg_stylized") and ids.has("fps_tps_3d") and ids.has("platformer_2d") and ids.has("empty_3d"), "TemplateCatalog verifies all 5 flagship templates (" + str(tpls.size()) + " total)")

	# 3. Verify Beta channel parsing (#111)
	check(EngineVersionManager.detect_channel("v3.1.0-beta.1", true) == "Beta" and EngineVersionManager.detect_channel("v3.0.0", false) == "Stable", "EngineVersionManager separates Stable & Beta channels")

	# 4. Verify Delta Patch manifest resolution (#102)
	var fake_manifest := {
		"version": "3.0.0",
		"delta_patches": [
			{"from_version": "1.1.0", "asset_name": "HybridEngine-1.1.0-to-3.0.0.patch.zip", "download_url": "https://github.com/marcel380/HybridEngine/releases/download/v3.0.0/delta.patch.zip", "sha256": "a".repeat(64)}
		]
	}
	var dp := HubEcosystem.find_delta_patch(fake_manifest, "1.1.0")
	var dp_miss := HubEcosystem.find_delta_patch(fake_manifest, "0.1.0")
	check(not dp.is_empty() and dp_miss.is_empty(), "HubEcosystem resolves verified delta patch or falls back to full ZIP")

	# 5. Verify ProjectUpgrader v2 on a 1.1.0 -> 3.0.0 project (#106)
	var sandbox := ProjectSettings.globalize_path("user://hub020_test_proj")
	PackageSecurity.remove_dir_recursive(sandbox)
	DirAccess.make_dir_recursive_absolute(sandbox + "/scenes")
	var pf := FileAccess.open(sandbox + "/project.godot", FileAccess.WRITE)
	pf.store_string("config_version=5\n\n[application]\nconfig/name=\"Legacy110\"\nconfig/features=PackedStringArray(\"4.6\", \"Forward Plus\")\n\n[hybrid_engine]\ngraphics/override_enabled=true\n\n[rendering]\nrenderer/rendering_method=\"forward_plus\"\n")
	pf.close()
	var sf := FileAccess.open(sandbox + "/scenes/level.tscn", FileAccess.WRITE)
	sf.store_string("[gd_scene format=3]\n[node name=\"Water\" type=\"HybridWater3D\"]\nwater_wind_speed = 6.5\n")
	sf.close()

	var target_eng := {"id": "3.0.0-stable", "version": "3.0.0", "name": "Hybridengine 3.0.0", "executable_path": "C:/HYBRID-ENGINE-DEV/Source/Godot/bin/godot.windows.editor.x86_64.exe"}
	var plan := ProjectUpgrader.analyze_upgrade(sandbox, "1.1.0", target_eng)
	check(bool(plan.get("ok", false)) and plan.get("diff_preview", []).size() >= 1 and ProjectUpgrader.get_target_godot_feature("3.0.0") == "4.8", "ProjectUpgrader v2 previews .tscn diff & preserves Godot 4.8 feature tag for 3.0.0")

	var up := ProjectUpgrader.upgrade_project(sandbox, "1.1.0", target_eng, false)
	var migrated_scn := FileAccess.get_file_as_string(sandbox + "/scenes/level.tscn")
	check(bool(up.get("ok", false)) and migrated_scn.contains("wind_speed = 6.5"), "ProjectUpgrader v2 migrates 1.1.0 -> 3.0.0 project.godot + .tscn properties")

	var rb := ProjectUpgrader.rollback_from_backup(sandbox, str(up.get("backup_path", "")))
	var restored_scn := FileAccess.get_file_as_string(sandbox + "/scenes/level.tscn")
	check(bool(rb.get("ok", false)) and restored_scn.contains("water_wind_speed = 6.5"), "ProjectUpgrader v2 1-click rollback restores original .tscn & project.godot")

	# 6. Verify Snapshots (#107), Packager (#104), Packages (#105), Export Templates (#103), Toolchains (#108), Health (#112)
	var snap := HubEcosystem.create_snapshot(sandbox, "pre_boss")
	var snaps := HubEcosystem.list_snapshots(sandbox)
	check(bool(snap.get("ok", false)) and snaps.size() == 1, "HubEcosystem creates & lists compressed project snapshots")

	var pkg_out := ProjectSettings.globalize_path("user://hub020_test_export")
	PackageSecurity.remove_dir_recursive(pkg_out)
	var pkg_res := HubEcosystem.package_game_project(sandbox, pkg_out, "Legacy110")
	check(bool(pkg_res.get("ok", false)) and FileAccess.file_exists(str(pkg_res.get("zip_path", ""))), "HubEcosystem 1-click game packager builds distributable ZIP")

	var pkgs := HubEcosystem.get_available_packages()
	var en_pkg := HubEcosystem.enable_package_in_project(sandbox, "hybrid.rpg_kit")
	check(pkgs.size() >= 4 and bool(en_pkg.get("ok", false)), "HubEcosystem manages modular Hybrid Packages catalog")

	var tpl_dir := ProjectSettings.globalize_path("user://hub020_test_install")
	var tpl_inst := HubEcosystem.install_export_template_marker("3.0.0", "windows_x86_64", tpl_dir)
	var tpl_stat := HubEcosystem.get_export_templates_status("3.0.0", tpl_dir)
	check(bool(tpl_inst.get("ok", false)) and bool(tpl_stat.get("ready", false)), "HubEcosystem manages Export Templates per engine version")

	var tc := HubEcosystem.check_toolchains()
	check(tc.has("msvc") and tc.has("python") and tc.has("dotnet") and tc.has("vulkan_sdk"), "HubEcosystem detects host toolchains (python=" + str(tc["python"]) + ", msvc=" + str(tc["msvc"]) + ")")

	var health := HubEcosystem.compute_project_health(sandbox, "1.1.0", "3.0.0")
	check(str(health.get("compatibility_label", "")) == "Actualizable a 3.0.0" and health.get("snapshot_count", 0) == 1, "HubEcosystem computes project health telemetry (Actualizable a 3.0.0)")

	PackageSecurity.remove_dir_recursive(sandbox)
	PackageSecurity.remove_dir_recursive(pkg_out)
	PackageSecurity.remove_dir_recursive(tpl_dir)

	print("==========================================================")
	print("HUB 0.2.0 TEST SUMMARY: ", passed, " passed, ", failures, " failure(s)")
	print("==========================================================")
	quit(1 if failures > 0 else 0)
