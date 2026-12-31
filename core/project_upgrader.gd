class_name ProjectUpgrader
extends RefCounted

## Safe, version-aware project upgrader & migrator for Hybrid Engine projects.
## Creates automatic timestamped backups before modifying anything, updates
## project.godot feature tags & standards, migrates deprecated keys, writes
## .hybrid/project.json metadata & upgrade report, clears stale caches, and
## runs target-engine `--headless --import` verification.

const BACKUPS_REL := ".hybrid/backups"
const REPORT_REL := ".hybrid/last_upgrade_report.json"
const HYBRID_META_REL := ".hybrid/project.json"

const LEGACY_KEY_RENAMES := {
	"hybrid_engine/graphics/override_enabled": "hybrid_engine/graphics/enabled",
}

const LEGACY_SCENE_PROP_RENAMES := {
	"hybrid_graphics_enabled": "enabled",
	"water_wind_speed": "wind_speed",
}


static func get_capabilities_for_version(engine_version: String) -> Array[String]:
	var caps: Array[String] = ["godot_4_8_base"]
	if EngineVersionManager.compare_semver(engine_version, "0.2.0") >= 0:
		caps.append("hybrid_graphics")
		caps.append("jolt_physics_3d")
	if EngineVersionManager.compare_semver(engine_version, "1.1.0") >= 0:
		caps.append("hybrid_water_3d")
	if EngineVersionManager.compare_semver(engine_version, "3.0.0") >= 0:
		caps.append("hybrid_world")
		caps.append("hybrid_render")
		caps.append("hybrid_character")
		caps.append("hybrid_physics")
		caps.append("hybrid_ai")
		caps.append("hybrid_gameplay")
		caps.append("hybrid_audio")
		caps.append("hybrid_ux")
	if EngineVersionManager.compare_semver(engine_version, "4.0.0") >= 0:
		caps.append("hybrid_core")
		caps.append("hybrid_world_studio")
		caps.append("hybrid_spatial_audio")
		caps.append("hybrid_net_persistence")
		caps.append("hybrid_accessibility")
		caps.append("hybrid_modding")
	return caps


static func get_target_godot_feature(engine_version: String) -> String:
	# Hybrid Engine 0.x through 4.x are built on Godot 4.8-stable format.
	var parts := engine_version.strip_edges().trim_prefix("v").split("-")[0].split(".")
	if parts.size() >= 2 and parts[0].is_valid_int():
		var major := int(parts[0])
		if major <= 4:
			return "4.8"
		return "%s.%s" % [parts[0], parts[1]]
	return "4.8"


## Read-only analysis of what an upgrade to `target_engine` will update.
static func analyze_upgrade(project_dir: String, from_version: String, target_engine: Dictionary) -> Dictionary:
	var root := PackageSecurity.normalize_path(project_dir)
	var proj_file := root + "/project.godot"
	if not FileAccess.file_exists(proj_file):
		return {"ok": false, "error": "project.godot not found at: %s" % root}

	var target_ver := str(target_engine.get("version", "")).strip_edges()
	var target_name := str(target_engine.get("name", "Hybrid Engine " + target_ver)).strip_edges()
	if target_ver.is_empty():
		return {"ok": false, "error": "Target engine has no version number."}

	var cfg := ConfigFile.new()
	var err := cfg.load(proj_file)
	if err != OK:
		return {"ok": false, "error": "Could not parse project.godot (%s)." % error_string(err)}

	var changes: Array[String] = []
	var warnings: Array[String] = []
	var legacy_scripts: Array[String] = []

	# 1. Check config_version & Godot feature tags
	var target_feature := get_target_godot_feature(target_ver)
	var features_raw: Variant = cfg.get_value("application", "config/features", PackedStringArray())
	var has_target_feature := false
	var outdated_features: Array[String] = []
	if features_raw is PackedStringArray or features_raw is Array:
		for f in features_raw:
			var s := str(f).strip_edges()
			if s == target_feature:
				has_target_feature = true
			elif _is_older_godot_4_feature(s, target_feature):
				outdated_features.append(s)
	if not has_target_feature or not outdated_features.is_empty():
		changes.append("Actualizar config/features en project.godot a la base '%s' (reemplazando %s)." % [
			target_feature, ", ".join(outdated_features) if not outdated_features.is_empty() else "sin etiqueta"
		])

	# 2. Check legacy Hybrid Engine keys in project.godot
	for old_key in LEGACY_KEY_RENAMES:
		var split_old := str(old_key).split("/", false, 1)
		if split_old.size() == 2 and cfg.has_section_key(split_old[0], split_old[1]):
			changes.append("Migrar clave obsoleta '%s' → '%s' en project.godot." % [old_key, LEGACY_KEY_RENAMES[old_key]])

	# 3. Check 3D Physics standard for Hybrid Engine >= 1.0.0 on Forward+ projects
	var rm := str(cfg.get_value("rendering", "renderer/rendering_method", "forward_plus")).to_lower()
	var phys_eng := str(cfg.get_value("physics", "3d/physics_engine", "")).strip_edges()
	if EngineVersionManager.compare_semver(target_ver, "1.0.0") >= 0 and rm == "forward_plus":
		if phys_eng.is_empty() or phys_eng == "DEFAULT":
			changes.append("Actualizar física 3D estándar a 'Jolt Physics' (norma Hybrid Engine >= 1.0.0).")

	# 4. Scan project scripts, scenes (.tscn/.tres) & shaders for deprecated keys or compatibility advisories
	var scan := _scan_project_files(root)
	legacy_scripts = scan["legacy_scripts"]
	var legacy_scenes: Array[String] = scan["legacy_scenes"]
	var diff_preview: Array[String] = scan["diff_preview"]
	warnings.append_array(scan["warnings"])
	if not legacy_scripts.is_empty():
		changes.append("Actualizar referencias obsoletas en %d script(s) GDScript." % legacy_scripts.size())
	if not legacy_scenes.is_empty():
		changes.append("Migrar propiedades renombradas en %d archivo(s) .tscn/.tres." % legacy_scenes.size())

	# 5. Metadata & cache refresh (P078: Visual 3.0.0 -> 4.0.0 migration preview)
	var caps := get_capabilities_for_version(target_ver)
	if EngineVersionManager.compare_semver(target_ver, "4.0.0") >= 0 and (from_version.is_empty() or EngineVersionManager.compare_semver(from_version, "4.0.0") < 0):
		changes.append("Habilitar ecosistema Hybridengine 4.0.0 (HybridCore, HybridWorldStudio, Audio HRTF/Raytracing, Co-op Predicción, Modding & AZERTY nativo).")
	changes.append("Actualizar .hybrid/project.json a %s (capacidades: %s)." % [target_name, ", ".join(caps)])
	changes.append("Regenerar caché .godot/ y validar el proyecto con %s (--headless --import)." % target_name)

	var cmp := EngineVersionManager.compare_semver(target_ver, from_version) if not from_version.is_empty() else 1
	return {
		"ok": true,
		"project_dir": root,
		"from_version": from_version,
		"target_version": target_ver,
		"target_name": target_name,
		"is_upgrade": cmp > 0,
		"changes": changes,
		"diff_preview": diff_preview,
		"warnings": warnings,
		"legacy_scripts": legacy_scripts,
		"legacy_scenes": legacy_scenes,
		"capabilities": caps,
		"error": "",
	}


## Executes the full safe project upgrade with automatic backup and target-engine verification.
static func upgrade_project(
	project_dir: String,
	from_version: String,
	target_engine: Dictionary,
	run_engine_import: bool = true
) -> Dictionary:
	var plan := analyze_upgrade(project_dir, from_version, target_engine)
	if not bool(plan["ok"]):
		return plan

	var root := str(plan["project_dir"])
	var proj_file := root + "/project.godot"
	var target_ver := str(plan["target_version"])
	var target_name := str(plan["target_name"])
	var target_id := str(target_engine.get("id", "")).strip_edges()
	var target_exe := PackageSecurity.normalize_path(str(target_engine.get("executable_path", "")))

	if run_engine_import and (target_exe.is_empty() or not FileAccess.file_exists(target_exe)):
		return {"ok": false, "error": "Target engine executable not found: %s" % target_exe}

	# 1. Create automatic timestamped backup before ANY modification
	var legacy_scripts: Array[String] = plan["legacy_scripts"]
	var legacy_scenes: Array[String] = plan.get("legacy_scenes", [])
	var all_backup_extras: Array[String] = []
	all_backup_extras.append_array(legacy_scripts)
	all_backup_extras.append_array(legacy_scenes)
	var backup_res := _create_backup(root, from_version, target_ver, all_backup_extras)
	if not bool(backup_res["ok"]):
		return {"ok": false, "error": "Backup failed — upgrade aborted safely: %s" % str(backup_res["error"])}
	var backup_dir := str(backup_res["backup_dir"])

	var applied: Array[String] = []
	var warnings: Array[String] = plan["warnings"].duplicate()

	# 2. Migrate project.godot cleanly via ConfigFile
	var cfg := ConfigFile.new()
	if cfg.load(proj_file) != OK:
		return {"ok": false, "error": "Could not reload project.godot for migration."}

	# 2a. Normalize application/config/features
	var target_feature := get_target_godot_feature(target_ver)
	var old_features: Variant = cfg.get_value("application", "config/features", PackedStringArray())
	var new_features := PackedStringArray()
	var added_ver := false
	var has_renderer_feat := false
	if old_features is PackedStringArray or old_features is Array:
		for raw_f in old_features:
			var s := str(raw_f).strip_edges()
			if s.is_empty():
				continue
			if s == target_feature or _is_older_godot_4_feature(s, target_feature):
				if not added_ver:
					new_features.append(target_feature)
					added_ver = true
			else:
				if s in ["Forward Plus", "Mobile", "GL Compatibility"]:
					has_renderer_feat = true
				new_features.append(s)
	if not added_ver:
		new_features.insert(0, target_feature)
	if not has_renderer_feat:
		var rm_str := str(cfg.get_value("rendering", "renderer/rendering_method", "forward_plus")).to_lower()
		if rm_str == "mobile":
			new_features.append("Mobile")
		elif rm_str == "gl_compatibility":
			new_features.append("GL Compatibility")
		else:
			new_features.append("Forward Plus")
	cfg.set_value("application", "config/features", new_features)
	applied.append("config/features -> %s" % ", ".join(new_features))

	# 2b. Migrate deprecated Hybrid keys
	for old_key in LEGACY_KEY_RENAMES:
		var split_old := str(old_key).split("/", false, 1)
		var split_new := str(LEGACY_KEY_RENAMES[old_key]).split("/", false, 1)
		if split_old.size() == 2 and split_new.size() == 2 and cfg.has_section_key(split_old[0], split_old[1]):
			var val: Variant = cfg.get_value(split_old[0], split_old[1])
			if not cfg.has_section_key(split_new[0], split_new[1]):
				cfg.set_value(split_new[0], split_new[1], val)
			cfg.erase_section_key(split_old[0], split_old[1])
			applied.append("Migrated key %s -> %s" % [old_key, LEGACY_KEY_RENAMES[old_key]])

	# 2c. Standardize 3D physics to Jolt Physics for Hybrid >= 1.0.0 Forward+ projects
	var rm := str(cfg.get_value("rendering", "renderer/rendering_method", "forward_plus")).to_lower()
	var phys_eng := str(cfg.get_value("physics", "3d/physics_engine", "")).strip_edges()
	if EngineVersionManager.compare_semver(target_ver, "1.0.0") >= 0 and rm == "forward_plus":
		if phys_eng.is_empty() or phys_eng == "DEFAULT":
			cfg.set_value("physics", "3d/physics_engine", "Jolt Physics")
			applied.append("physics/3d/physics_engine -> Jolt Physics")

	var save_err := cfg.save(proj_file)
	if save_err != OK:
		return {"ok": false, "error": "Failed saving migrated project.godot (%s). Backup kept at %s" % [error_string(save_err), backup_dir]}
	# Ensure Godot's required top-level `config_version=5` header is preserved
	_ensure_config_version_header(proj_file)

	# 3. Migrate safe deprecated references in GDScript files
	for rel_script in legacy_scripts:
		var abs_script := root + "/" + rel_script
		var sf := FileAccess.open(abs_script, FileAccess.READ)
		if sf == null:
			continue
		var txt := sf.get_as_text()
		sf.close()
		var updated := txt
		for old_key in LEGACY_KEY_RENAMES:
			updated = updated.replace(str(old_key), str(LEGACY_KEY_RENAMES[old_key]))
		if updated != txt:
			var wf := FileAccess.open(abs_script, FileAccess.WRITE)
			if wf != null:
				wf.store_string(updated)
				wf.close()
				applied.append("Updated legacy references in %s" % rel_script)

	# 3b. Migrate renamed properties in .tscn / .tres files (#106 ProjectUpgrader v2)
	for rel_scn in legacy_scenes:
		var abs_scn := root + "/" + rel_scn
		var sf2 := FileAccess.open(abs_scn, FileAccess.READ)
		if sf2 == null:
			continue
		var txt2 := sf2.get_as_text()
		sf2.close()
		var updated2 := txt2
		for old_prop in LEGACY_SCENE_PROP_RENAMES:
			updated2 = updated2.replace(str(old_prop) + " =", str(LEGACY_SCENE_PROP_RENAMES[old_prop]) + " =")
		if updated2 != txt2:
			var wf2 := FileAccess.open(abs_scn, FileAccess.WRITE)
			if wf2 != null:
				wf2.store_string(updated2)
				wf2.close()
				applied.append("Migrated renamed properties in %s" % rel_scn)

	# 4. Update .hybrid/project.json metadata
	var now := Time.get_datetime_string_from_system(false, false)
	var meta := _read_meta(root)
	var caps: Array[String] = plan["capabilities"]
	meta["schema_version"] = 2
	meta["engine_id"] = target_id
	meta["engine_version"] = target_ver
	meta["engine_name"] = target_name
	meta["capabilities"] = caps
	meta["migrated_from"] = from_version
	meta["migrated_at"] = now
	meta["last_backup_path"] = backup_dir
	meta["applied_migrations"] = applied
	if _write_meta(root, meta) == OK:
		applied.append(".hybrid/project.json updated to schema v2 (%s)" % target_ver)

	# 5. Clear stale script class cache so new engine classes (e.g. HybridWater3D) refresh cleanly
	var class_cache := root + "/.godot/global_script_class_cache.cfg"
	if FileAccess.file_exists(class_cache):
		DirAccess.remove_absolute(class_cache)
		applied.append("Cleared stale .godot/global_script_class_cache.cfg")

	# 6. Optional target-engine headless --import verification
	var import_ok := true
	var import_code := 0
	var import_log := ""
	if run_engine_import:
		var console_exe := _prefer_console_exe(target_exe)
		var out_lines: Array = []
		import_code = OS.execute(console_exe, PackedStringArray(["--headless", "--import", "--path", root]), out_lines, true)
		import_ok = (import_code == 0)
		import_log = "\n".join(out_lines).left(4000)
		if import_ok:
			applied.append("Verified project import with %s (--headless --import EXIT=0)" % target_name)
		else:
			warnings.append("Engine import returned code %d (backup available at %s)." % [import_code, backup_dir])

	# 7. Save upgrade report inside .hybrid/last_upgrade_report.json
	var report := {
		"upgraded_at": now,
		"from_version": from_version,
		"target_version": target_ver,
		"target_name": target_name,
		"backup_path": backup_dir,
		"applied_changes": applied,
		"warnings": warnings,
		"import_ok": import_ok,
		"import_exit_code": import_code,
		"import_log_excerpt": import_log,
	}
	var rf := FileAccess.open(root + "/" + REPORT_REL, FileAccess.WRITE)
	if rf != null:
		rf.store_string(JSON.stringify(report, "\t"))
		rf.close()

	return {
		"ok": true,
		"backup_path": backup_dir,
		"applied_changes": applied,
		"warnings": warnings,
		"import_ok": import_ok,
		"import_exit_code": import_code,
		"target_version": target_ver,
		"target_name": target_name,
		"error": "",
	}


## Restores project.godot, .hybrid/project.json, and backed-up scripts from a backup folder.
static func rollback_from_backup(project_dir: String, backup_dir: String) -> Dictionary:
	var root := PackageSecurity.normalize_path(project_dir)
	var bdir := PackageSecurity.normalize_path(backup_dir)
	var manifest_path := bdir + "/backup_manifest.json"
	if not FileAccess.file_exists(manifest_path):
		return {"ok": false, "error": "Backup manifest not found at: %s" % bdir}

	var mf := FileAccess.open(manifest_path, FileAccess.READ)
	if mf == null:
		return {"ok": false, "error": "Could not read backup manifest."}
	var parsed: Variant = JSON.parse_string(mf.get_as_text())
	mf.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "error": "Invalid backup manifest format."}

	var files: Variant = (parsed as Dictionary).get("files", [])
	var restored: Array[String] = []
	if files is Array:
		for raw_rel in files:
			var rel := str(raw_rel)
			var src := bdir + "/files/" + rel
			var dst := root + "/" + rel
			if FileAccess.file_exists(src):
				DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
				if DirAccess.copy_absolute(src, dst) == OK:
					restored.append(rel)

	return {"ok": not restored.is_empty(), "restored_files": restored, "error": "" if not restored.is_empty() else "No files were restored."}


static func _create_backup(root: String, from_ver: String, to_ver: String, extra_rels: Array[String]) -> Dictionary:
	var safe_from := EngineRegistry.sanitize_version_dirname(from_ver if not from_ver.is_empty() else "unknown")
	var safe_to := EngineRegistry.sanitize_version_dirname(to_ver)
	var stamp := str(int(Time.get_unix_time_from_system()))
	var bdir := "%s/%s/pre_upgrade_%s_to_%s_%s" % [root, BACKUPS_REL, safe_from, safe_to, stamp]
	if DirAccess.make_dir_recursive_absolute(bdir + "/files") != OK:
		return {"ok": false, "error": "Could not create backup directory: %s" % bdir}

	var to_backup: Array[String] = ["project.godot"]
	if FileAccess.file_exists(root + "/" + HYBRID_META_REL):
		to_backup.append(HYBRID_META_REL)
	for rel in extra_rels:
		if not (rel in to_backup):
			to_backup.append(rel)

	var copied: Array[String] = []
	for rel in to_backup:
		var src := root + "/" + rel
		if not FileAccess.file_exists(src):
			continue
		var dst := bdir + "/files/" + rel
		DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
		if DirAccess.copy_absolute(src, dst) != OK:
			return {"ok": false, "error": "Failed backing up %s" % rel}
		copied.append(rel)

	var mf := FileAccess.open(bdir + "/backup_manifest.json", FileAccess.WRITE)
	if mf != null:
		mf.store_string(JSON.stringify({
			"created_at": Time.get_datetime_string_from_system(false, false),
			"from_version": from_ver,
			"to_version": to_ver,
			"files": copied,
		}, "\t"))
		mf.close()

	return {"ok": true, "backup_dir": bdir, "files": copied, "error": ""}


static func _ensure_config_version_header(proj_file: String) -> void:
	var rf := FileAccess.open(proj_file, FileAccess.READ)
	if rf == null:
		return
	var text := rf.get_as_text()
	rf.close()
	if text.contains("config_version="):
		return
	var wf := FileAccess.open(proj_file, FileAccess.WRITE)
	if wf != null:
		wf.store_string("; Engine configuration file.\n\nconfig_version=5\n\n" + text)
		wf.close()


static func _scan_project_files(root: String) -> Dictionary:
	var legacy_scripts: Array[String] = []
	var legacy_scenes: Array[String] = []
	var diff_preview: Array[String] = []
	var warnings: Array[String] = []
	_walk_dir_scan(root, "", legacy_scripts, legacy_scenes, diff_preview, warnings)
	return {"legacy_scripts": legacy_scripts, "legacy_scenes": legacy_scenes, "diff_preview": diff_preview, "warnings": warnings}


static func _walk_dir_scan(root: String, rel_dir: String, legacy_scripts: Array[String], legacy_scenes: Array[String], diff_preview: Array[String], warnings: Array[String]) -> void:
	var abs_dir := root if rel_dir.is_empty() else (root + "/" + rel_dir)
	var da := DirAccess.open(abs_dir)
	if da == null:
		return
	da.list_dir_begin()
	var fname := da.get_next()
	while not fname.is_empty():
		if fname != "." and fname != ".." and fname != ".godot" and fname != ".hybrid" and fname != ".git":
			var rel_path := fname if rel_dir.is_empty() else (rel_dir + "/" + fname)
			if da.current_is_dir():
				_walk_dir_scan(root, rel_path, legacy_scripts, legacy_scenes, diff_preview, warnings)
			elif fname.ends_with(".gd") or fname.ends_with(".gdshader") or fname.ends_with(".tscn") or fname.ends_with(".tres"):
				var f := FileAccess.open(root + "/" + rel_path, FileAccess.READ)
				if f != null:
					var content := f.get_as_text()
					f.close()
					if fname.ends_with(".gd"):
						for old_key in LEGACY_KEY_RENAMES:
							if content.contains(str(old_key)):
								legacy_scripts.append(rel_path)
								diff_preview.append("%s: %s -> %s" % [rel_path, old_key, LEGACY_KEY_RENAMES[old_key]])
								break
					elif fname.ends_with(".tscn") or fname.ends_with(".tres"):
						for old_prop in LEGACY_SCENE_PROP_RENAMES:
							if content.contains(str(old_prop) + " ="):
								legacy_scenes.append(rel_path)
								diff_preview.append("%s: %s -> %s" % [rel_path, old_prop, LEGACY_SCENE_PROP_RENAMES[old_prop]])
								break
					elif fname.ends_with(".gdshader"):
						if content.contains("SCREEN_TEXTURE") or content.contains("DEPTH_TEXTURE"):
							warnings.append("%s usa SCREEN_TEXTURE/DEPTH_TEXTURE antiguo (en 4.8 usa sampler2D con hint_screen_texture / hint_depth_texture)." % rel_path)
		fname = da.get_next()
	da.list_dir_end()


static func _is_older_godot_4_feature(feat: String, target_feat: String) -> bool:
	var rx := RegEx.new()
	rx.compile("^4\\.([0-9]+)$")
	var m := rx.search(feat)
	var tm := rx.search(target_feat)
	if m == null or tm == null:
		return false
	return int(m.get_string(1)) < int(tm.get_string(1))


static func _prefer_console_exe(exe_path: String) -> String:
	if exe_path.ends_with(".exe") and not exe_path.ends_with(".console.exe"):
		var candidate := exe_path.left(exe_path.length() - 4) + ".console.exe"
		if FileAccess.file_exists(candidate):
			return candidate
	return exe_path


static func _read_meta(project_dir: String) -> Dictionary:
	var path := PackageSecurity.normalize_path(project_dir) + "/" + HYBRID_META_REL
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


static func _write_meta(project_dir: String, meta: Dictionary) -> Error:
	var dir := PackageSecurity.normalize_path(project_dir) + "/.hybrid"
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return ERR_CANT_CREATE
	var f := FileAccess.open(dir + "/project.json", FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(meta, "\t"))
	f.close()
	return OK
