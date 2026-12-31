extends SceneTree

# Hybrid Hub 0.3.0 Automated Verification Suite (P071-P080 + 3.0.0 -> 4.0.0 Upgrader + world_studio_4_0 Template)

var passed := 0
var failures := 0

func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if detail != "" else ""])
	else:
		failures += 1
		printerr("[FAIL] %s%s" % [label, (" — " + detail) if detail != "" else ""])

func _initialize() -> void:
	print("=== HYBRID HUB 0.3.0 VERIFICATION SUITE (P071-P080) ===")

	var tmp := ProjectSettings.globalize_path("user://hub_030_test_sandbox")
	PackageSecurity.remove_dir_recursive(tmp)
	DirAccess.make_dir_recursive_absolute(tmp)

	# 1. Template Catalog includes new world_studio_4_0 ("Mundo Gigante (HybridWorldStudio 4.0)")
	var catalog := TemplateCatalog.new()
	var tpls := catalog.reload("C:/HYBRID-ENGINE-DEV/Templates")
	var ws_tpl := catalog.get_by_id("world_studio_4_0")
	_check(not ws_tpl.is_empty() and str(ws_tpl["name"]).contains("HybridWorldStudio 4.0") and TemplateCatalog.is_compatible_with_version(ws_tpl, "4.0.0"),
		"P080 TemplateCatalog world_studio_4_0",
		"total_templates=%d, first=%s" % [tpls.size(), str(tpls[0]["id"]) if not tpls.is_empty() else ""])

	# 2. P071 Universal Search + P080 Subsystem Demos
	var sres := HubEcosystem.universal_search("water", [{"name": "OceanGame", "path": tmp, "engine_version": "4.0.0"}], tpls, [{"id": "4.0.0-stable", "name": "Hybridengine 4.0.0", "version": "4.0.0", "channel": "Stable"}])
	var demos := HubEcosystem.get_subsystem_demos()
	_check(int(sres["total_matches"]) >= 2 and demos.size() >= 6,
		"P071+P080 Universal Search & Subsystem Demos",
		"matches=%d, demos=%d" % [int(sres["total_matches"]), demos.size()])

	# 3. Create synthetic 3.0.0 project, test P072 Quick Actions, P073 Clone, P074 CC0 Pack, P075 Benchmark History, P076 Launch Profiles, P077 Disk Cleaner, P078 3.0.0->4.0.0 Migration + Rollback, P079 Config Bundle
	var p30 := tmp + "/proj_v3"
	DirAccess.make_dir_recursive_absolute(p30 + "/.godot")
	var pf := FileAccess.open(p30 + "/project.godot", FileAccess.WRITE)
	pf.store_string("config_version=5\n\n[application]\nconfig/name=\"LegacyV3\"\nconfig/features=PackedStringArray(\"4.8\", \"Forward Plus\")\n")
	pf.close()
	var gf := FileAccess.open(p30 + "/.godot/cache.bin", FileAccess.WRITE)
	gf.store_string("cached_bytes_should_not_be_cloned")
	gf.close()

	var qacts := HubEcosystem.get_project_quick_actions({"name": "LegacyV3", "path": p30})
	var clone := HubEcosystem.clone_project_as_experiment(p30, tmp, "LegacyV3_Exp")
	var clone_no_godot := not DirAccess.dir_exists_absolute(str(clone.get("clone_dir", "")) + "/.godot")
	var cc0 := HubEcosystem.install_cc0_prototype_pack(p30)
	HubEcosystem.record_benchmark_sample(p30, "3.0.0", 58.2, 51.0, 2100.0)
	HubEcosystem.record_benchmark_sample(p30, "4.0.0", 64.5, 59.1, 1850.0)
	var bhist := HubEcosystem.get_benchmark_history(p30)
	var args := HubEcosystem.build_launch_profile_args({"language": "fr", "keyboard_layout": "AZERTY", "resolution": "1280x800", "fullscreen": false})

	HubEcosystem.create_snapshot(p30, "snap1")
	HubEcosystem.create_snapshot(p30, "snap2")
	HubEcosystem.create_snapshot(p30, "snap3")
	var disk := HubEcosystem.analyze_hub_disk_space([p30])
	var clean := HubEcosystem.clean_old_snapshots(p30, 1)

	var bundle_path := tmp + "/hub_config_bundle.json"
	var exp_b := HubEcosystem.export_hub_config_bundle(bundle_path, {"language": "fr", "default_engine_id": "4.0.0-stable"}, [{"name": "SteamDeck", "resolution": "1280x800"}])
	var imp_b := HubEcosystem.import_hub_config_bundle(bundle_path)

	# P078: Migrate 3.0.0 -> 4.0.0 with preview + rollback
	var target_eng := {"id": "4.0.0-stable", "name": "Hybridengine 4.0.0", "version": "4.0.0", "executable_path": ""}
	var plan := ProjectUpgrader.analyze_upgrade(p30, "3.0.0", target_eng)
	var upg := ProjectUpgrader.upgrade_project(p30, "3.0.0", target_eng, false)
	var rb := ProjectUpgrader.rollback_from_backup(p30, str(upg.get("backup_path", "")))

	_check(qacts.size() == 6 and bool(clone["ok"]) and clone_no_godot and bool(cc0["ok"]) and bhist.size() == 2 and ("--hybrid-kb=AZERTY" in args) and int(disk["total_bytes"]) > 0 and int(clean["removed_snapshots"]) >= 1 and bool(exp_b["ok"]) and bool(imp_b["ok"]),
		"P072-P077+P079 QuickActions, Clone, CC0 Pack, Benchmark History, Launch Profiles, Cleaner & Config Bundle",
		"clones_ok=%s, bhist=%d, cleaned_snaps=%d" % [str(clone_no_godot), bhist.size(), int(clean["removed_snapshots"])])

	_check(bool(plan["ok"]) and ProjectUpgrader.get_target_godot_feature("4.0.0") == "4.8" and bool(upg["ok"]) and bool(rb["ok"]) and ("hybrid_world_studio" in plan["capabilities"]),
		"P078 ProjectUpgrader v3 (3.0.0 -> 4.0.0 + 1-click rollback)",
		"target_feat=%s, caps=%d, restored=%d" % [ProjectUpgrader.get_target_godot_feature("4.0.0"), (plan["capabilities"] as Array).size(), (rb["restored_files"] as Array).size()])

	PackageSecurity.remove_dir_recursive(tmp)
	print("=== HUB 0.3.0 SUMMARY: %d passed, %d failure(s) ===" % [passed, failures])
	quit(0 if failures == 0 else 1)
