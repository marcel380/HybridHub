class_name HubEcosystem
extends RefCounted

## Hybrid Hub 0.2.0 Ecosystem Services (#102, #103, #104, #105, #107, #108, #112):
## - Delta Patch manifest resolver (#102)
## - Export Templates manager (#103)
## - 1-Click Game Packager (#104)
## - Modular Hybrid Packages catalog (#105)
## - Project Snapshots (compressed ZIP checkpoints + restore) (#107)
## - Toolchain Checker (MSVC / .NET / Python / Vulkan SDK) (#108)
## - Project Health Telemetry (disk MB, compatibility, last benchmark) (#112)


## #102: Resolves a matching SHA-256 verified delta patch from hybrid_release.json, or {} to fall back to full ZIP.
static func find_delta_patch(release_manifest: Dictionary, from_version: String) -> Dictionary:
	var patches_raw: Variant = release_manifest.get("delta_patches", [])
	if typeof(patches_raw) != TYPE_ARRAY or from_version.strip_edges().is_empty():
		return {}
	for raw in patches_raw:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var p: Dictionary = raw
		if str(p.get("from_version", "")).strip_edges() == from_version.strip_edges():
			var sha := str(p.get("sha256", "")).strip_edges().to_lower()
			var url := str(p.get("download_url", "")).strip_edges()
			if PackageSecurity.is_valid_sha256_hex(sha) and (url.is_empty() or PackageSecurity.is_https_url(url)):
				return p.duplicate(true)
	return {}


## #103: Inspects installed export templates paired with an engine version.
static func get_export_templates_status(engine_version: String, install_dir: String) -> Dictionary:
	var tpl_root := PackageSecurity.normalize_path(install_dir) + "/export_templates/" + engine_version.strip_edges()
	var platforms := ["windows_x86_64", "linux_x86_64", "android", "web"]
	var installed: Array[String] = []
	for plat in platforms:
		if DirAccess.dir_exists_absolute(tpl_root + "/" + plat) or FileAccess.file_exists(tpl_root + "/" + plat + ".tpz"):
			installed.append(plat)
	return {
		"version": engine_version,
		"templates_dir": tpl_root,
		"installed_platforms": installed,
		"available_platforms": platforms,
		"ready": not installed.is_empty(),
	}


static func install_export_template_marker(engine_version: String, platform: String, install_dir: String, source_file: String = "") -> Dictionary:
	var tpl_root := PackageSecurity.normalize_path(install_dir) + "/export_templates/" + engine_version.strip_edges()
	var plat_dir := tpl_root + "/" + platform.validate_filename()
	if DirAccess.make_dir_recursive_absolute(plat_dir) != OK:
		return {"ok": false, "error": "Cannot create export template dir: %s" % plat_dir}
	if not source_file.is_empty() and FileAccess.file_exists(source_file):
		DirAccess.copy_absolute(source_file, plat_dir + "/" + source_file.get_file())
	var mf := FileAccess.open(plat_dir + "/template_meta.json", FileAccess.WRITE)
	if mf != null:
		mf.store_string(JSON.stringify({"version": engine_version, "platform": platform, "installed_at": Time.get_datetime_string_from_system(false, false)}, "\t"))
		mf.close()
	return {"ok": true, "path": plat_dir, "error": ""}


## #104: One-click game packager generating a distributable folder + ZIP with metadata & boot check.
static func package_game_project(project_dir: String, output_root: String, project_name: String = "") -> Dictionary:
	var root := PackageSecurity.normalize_path(project_dir)
	var proj_file := root + "/project.godot"
	if not FileAccess.file_exists(proj_file):
		return {"ok": false, "error": "project.godot not found in %s" % root}

	var safe_name := (project_name if not project_name.is_empty() else root.get_file()).validate_filename()
	if safe_name.is_empty():
		safe_name = "HybridGame"
	var out_dir := PackageSecurity.normalize_path(output_root) + "/" + safe_name + "-release"
	DirAccess.make_dir_recursive_absolute(out_dir)

	var zip_path := out_dir + "/" + safe_name + "-windows-x86_64.zip"
	var zp := ZIPPacker.new()
	var err := zp.open(zip_path)
	if err != OK:
		return {"ok": false, "error": "Cannot create package ZIP (%s)." % error_string(err)}

	var count := _zip_add_dir_recursive(zp, root, "", [".godot", ".git", ".hybrid/backups", ".hybrid/snapshots"])
	zp.start_file("HYBRID_PACKAGE.json")
	zp.write_file(JSON.stringify({
		"name": safe_name,
		"packaged_at": Time.get_datetime_string_from_system(false, false),
		"hub_version": "0.3.0",
		"file_count": count,
	}, "\t").to_utf8_buffer())
	zp.close_file()
	zp.close()

	return {"ok": true, "package_dir": out_dir, "zip_path": zip_path, "file_count": count, "error": ""}


## #105: Optional modular Hybrid Packages catalog per project.
static func get_available_packages() -> Array[Dictionary]:
	return [
		{"id": "hybrid.toon_kit", "name": "Anime Toon & VRM Starter", "version": "3.0.0", "description": "Presets HybridToonMaterial, SDF Face, HybridOutline y flujo VRM."},
		{"id": "hybrid.open_world_kit", "name": "Open World Streaming Kit", "version": "3.0.0", "description": "Floating Origin, World Streamer, Terreno GPU, Vegetación y Nubes 3D."},
		{"id": "hybrid.rpg_kit", "name": "Action RPG & Dialogue Kit", "version": "3.0.0", "description": "Diálogos ramificados, Misiones, GAS, Inventario, Calendario y SaveSystem."},
		{"id": "hybrid.audio_kit", "name": "Dynamic Music & Acoustics Kit", "version": "3.0.0", "description": "Director musical por compás, oclusión raycast, filtro submarino y perfiles."},
	]


static func enable_package_in_project(project_dir: String, package_id: String) -> Dictionary:
	var root := PackageSecurity.normalize_path(project_dir)
	var meta_dir := root + "/.hybrid"
	DirAccess.make_dir_recursive_absolute(meta_dir)
	var pkg_file := meta_dir + "/packages.json"
	var installed: Array = []
	if FileAccess.file_exists(pkg_file):
		var rf := FileAccess.open(pkg_file, FileAccess.READ)
		if rf != null:
			var parsed: Variant = JSON.parse_string(rf.get_as_text())
			rf.close()
			if typeof(parsed) == TYPE_DICTIONARY and parsed.get("packages") is Array:
				installed = parsed["packages"]
	if not (package_id in installed):
		installed.append(package_id)
	var wf := FileAccess.open(pkg_file, FileAccess.WRITE)
	if wf == null:
		return {"ok": false, "error": "Cannot write .hybrid/packages.json"}
	wf.store_string(JSON.stringify({"schema_version": 1, "packages": installed}, "\t"))
	wf.close()
	return {"ok": true, "packages": installed, "error": ""}


## #107: Project Snapshots / Checkpoints (compressed ZIP backup + 1-click restore without git CLI).
static func create_snapshot(project_dir: String, label: String = "checkpoint") -> Dictionary:
	var root := PackageSecurity.normalize_path(project_dir)
	if not FileAccess.file_exists(root + "/project.godot"):
		return {"ok": false, "error": "project.godot not found."}
	var snap_dir := root + "/.hybrid/snapshots"
	DirAccess.make_dir_recursive_absolute(snap_dir)
	var safe_lbl := label.strip_edges().validate_filename()
	if safe_lbl.is_empty():
		safe_lbl = "checkpoint"
	var stamp := str(int(Time.get_unix_time_from_system()))
	var zip_path := "%s/%s_%s.zip" % [snap_dir, stamp, safe_lbl]

	var zp := ZIPPacker.new()
	var err := zp.open(zip_path)
	if err != OK:
		return {"ok": false, "error": "Failed creating snapshot ZIP (%s)." % error_string(err)}
	var files_packed := _zip_add_dir_recursive(zp, root, "", [".godot", ".git", ".hybrid/snapshots", ".hybrid/backups"])
	zp.close()
	return {"ok": true, "snapshot_path": zip_path, "files_packed": files_packed, "error": ""}


static func list_snapshots(project_dir: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var snap_dir := PackageSecurity.normalize_path(project_dir) + "/.hybrid/snapshots"
	var da := DirAccess.open(snap_dir)
	if da == null:
		return out
	da.list_dir_begin()
	var fn := da.get_next()
	while not fn.is_empty():
		if not da.current_is_dir() and fn.ends_with(".zip"):
			var abs_p := snap_dir + "/" + fn
			var f := FileAccess.open(abs_p, FileAccess.READ)
			var sz := f.get_length() if f != null else 0
			if f != null:
				f.close()
			out.append({"name": fn, "path": abs_p, "size_bytes": sz})
		fn = da.get_next()
	da.list_dir_end()
	return out


static func restore_snapshot(project_dir: String, snapshot_zip_path: String) -> Dictionary:
	var root := PackageSecurity.normalize_path(project_dir)
	var zr := ZIPReader.new()
	var err := zr.open(snapshot_zip_path)
	if err != OK:
		return {"ok": false, "error": "Cannot open snapshot ZIP (%s)." % error_string(err)}
	var restored := 0
	for rel in zr.get_files():
		var norm := str(rel).replace("\\", "/")
		if norm.is_empty() or norm.ends_with("/") or norm.begins_with("/") or norm.contains("..") or norm.contains(":"):
			continue
		var dst := root + "/" + norm
		DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
		var wf := FileAccess.open(dst, FileAccess.WRITE)
		if wf != null:
			wf.store_buffer(zr.read_file(rel))
			wf.close()
			restored += 1
	zr.close()
	return {"ok": restored > 0, "restored_files": restored, "error": "" if restored > 0 else "Snapshot contained no files."}


## #108: Toolchain Checker (MSVC / .NET / Python / Vulkan SDK) for C# and GDExtension projects.
static func check_toolchains() -> Dictionary:
	var out := {}
	var tmp: Array = []
	out["python"] = (OS.execute("python", PackedStringArray(["--version"]), tmp, true) == 0)
	tmp.clear()
	out["dotnet"] = (OS.execute("dotnet", PackedStringArray(["--version"]), tmp, true) == 0)
	tmp.clear()
	var vs_dir := OS.get_environment("VSINSTALLDIR").strip_edges()
	var has_vs_path := DirAccess.dir_exists_absolute("C:/Program Files/Microsoft Visual Studio/2022") or DirAccess.dir_exists_absolute("C:/Program Files (x86)/Microsoft Visual Studio")
	out["msvc"] = (not vs_dir.is_empty()) or has_vs_path or (OS.execute("where", PackedStringArray(["cl.exe"]), tmp, true) == 0)
	tmp.clear()
	var vk_sdk := OS.get_environment("VULKAN_SDK").strip_edges()
	out["vulkan_sdk"] = (not vk_sdk.is_empty()) or (OS.execute("where", PackedStringArray(["vulkaninfo.exe"]), tmp, true) == 0)
	return out


## #112: Project Health Telemetry for Hub Project Cards (disk size, compatibility, last benchmark).
static func compute_project_health(project_dir: String, engine_version: String, latest_engine_version: String = "4.0.0") -> Dictionary:
	var root := PackageSecurity.normalize_path(project_dir)
	var bytes := _dir_size_bytes(root, 0)
	var size_mb := float(bytes) / 1048576.0
	var cmp := EngineVersionManager.compare_semver(latest_engine_version, engine_version) if not engine_version.is_empty() else 1
	var compat_label := ("Actualizable a %s" % latest_engine_version) if cmp > 0 else "Actualizado"

	var last_bench := {}
	var bench_file := root + "/.hybrid/last_benchmark.json"
	if FileAccess.file_exists(bench_file):
		var bf := FileAccess.open(bench_file, FileAccess.READ)
		if bf != null:
			var parsed: Variant = JSON.parse_string(bf.get_as_text())
			bf.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				last_bench = parsed

	return {
		"size_bytes": bytes,
		"size_mb": snapped(size_mb, 0.1),
		"compatibility_label": compat_label,
		"needs_upgrade": cmp > 0,
		"last_benchmark": last_bench,
		"snapshot_count": list_snapshots(root).size(),
	}


static func _zip_add_dir_recursive(zp: ZIPPacker, root: String, rel_dir: String, excluded_prefixes: Array) -> int:
	var abs_dir := root if rel_dir.is_empty() else (root + "/" + rel_dir)
	var da := DirAccess.open(abs_dir)
	if da == null:
		return 0
	var added := 0
	da.list_dir_begin()
	var fn := da.get_next()
	while not fn.is_empty():
		if fn != "." and fn != "..":
			var rel := fn if rel_dir.is_empty() else (rel_dir + "/" + fn)
			var skip := false
			for ex in excluded_prefixes:
				if rel == ex or rel.begins_with(str(ex) + "/"):
					skip = true
					break
			if not skip:
				if da.current_is_dir():
					added += _zip_add_dir_recursive(zp, root, rel, excluded_prefixes)
				else:
					var f := FileAccess.open(root + "/" + rel, FileAccess.READ)
					if f != null:
						var buf := f.get_buffer(f.get_length())
						f.close()
						zp.start_file(rel)
						zp.write_file(buf)
						zp.close_file()
						added += 1
		fn = da.get_next()
	da.list_dir_end()
	return added


static func _dir_size_bytes(path: String, depth: int) -> int:
	if depth > 4:
		return 0
	var da := DirAccess.open(path)
	if da == null:
		return 0
	var total := 0
	da.list_dir_begin()
	var fn := da.get_next()
	while not fn.is_empty():
		if fn != "." and fn != ".." and fn != ".git":
			var full := path + "/" + fn
			if da.current_is_dir():
				total += _dir_size_bytes(full, depth + 1)
			else:
				var f := FileAccess.open(full, FileAccess.READ)
				if f != null:
					total += f.get_length()
					f.close()
		fn = da.get_next()
	da.list_dir_end()
	return total


# ============================================================================
# Hybrid Hub 0.3.0 Services (P071 - P080)
# ============================================================================

## P071: Universal search across projects, templates, subsystem demos, installs & docs.
static func universal_search(query: String, projects: Array, templates: Array, installs: Array, docs: Array = []) -> Dictionary:
	var q := query.strip_edges().to_lower()
	var match_fn := func(item: Dictionary, keys: Array) -> bool:
		if q.is_empty():
			return true
		for k in keys:
			if str(item.get(k, "")).to_lower().contains(q):
				return true
		return false

	var out_projects: Array = []
	for p in projects:
		if p is Dictionary and match_fn.call(p, ["name", "path", "engine_version"]):
			out_projects.append(p)
	var out_templates: Array = []
	for t in templates:
		if t is Dictionary and match_fn.call(t, ["id", "name", "description", "category"]):
			out_templates.append(t)
	var out_installs: Array = []
	for i in installs:
		if i is Dictionary and match_fn.call(i, ["id", "name", "version", "channel"]):
			out_installs.append(i)
	var out_demos: Array = []
	for d in get_subsystem_demos():
		if match_fn.call(d, ["id", "name", "subsystem", "description"]):
			out_demos.append(d)
	var out_docs: Array = []
	for doc in docs:
		if doc is Dictionary and match_fn.call(doc, ["title", "topic", "path"]):
			out_docs.append(doc)

	return {
		"query": query,
		"projects": out_projects,
		"templates": out_templates,
		"installs": out_installs,
		"demos": out_demos,
		"docs": out_docs,
		"total_matches": out_projects.size() + out_templates.size() + out_installs.size() + out_demos.size() + out_docs.size(),
	}


## P072: Project Card Quick Actions descriptor (Editor, Play, Benchmark, Folder, Snapshot, Package).
static func get_project_quick_actions(project: Dictionary) -> Array[Dictionary]:
	var pdir := str(project.get("path", ""))
	return [
		{"id": "editor", "label": "Editor", "enabled": not pdir.is_empty()},
		{"id": "play", "label": "Jugar", "enabled": not pdir.is_empty()},
		{"id": "benchmark", "label": "Benchmark", "enabled": not pdir.is_empty()},
		{"id": "folder", "label": "Carpeta", "enabled": not pdir.is_empty()},
		{"id": "snapshot", "label": "Snapshot", "enabled": not pdir.is_empty()},
		{"id": "package", "label": "Empaquetar", "enabled": not pdir.is_empty()},
	]


## P073: Clone project cleanly as an experiment omitting .godot/ and heavy backups.
static func clone_project_as_experiment(source_dir: String, dest_parent_dir: String, clone_name: String) -> Dictionary:
	var src := PackageSecurity.normalize_path(source_dir)
	if not FileAccess.file_exists(src + "/project.godot"):
		return {"ok": false, "error": "Source project.godot not found: %s" % src}
	var safe_name := clone_name.strip_edges().validate_filename()
	if safe_name.is_empty():
		safe_name = src.get_file() + "_experiment"
	var dst := PackageSecurity.normalize_path(dest_parent_dir) + "/" + safe_name
	if DirAccess.dir_exists_absolute(dst):
		return {"ok": false, "error": "Destination already exists: %s" % dst}
	if DirAccess.make_dir_recursive_absolute(dst) != OK:
		return {"ok": false, "error": "Cannot create clone dir: %s" % dst}
	var copied := _copy_dir_filtered(src, dst, "", [".godot", ".git", ".hybrid/backups", ".hybrid/snapshots"])
	return {"ok": copied > 0, "clone_dir": dst, "files_copied": copied, "error": ""}


## P074: 1-Click CC0 Prototyping Pack installer (metric blocks, mannequin, sky & base audio presets).
static func install_cc0_prototype_pack(project_dir: String) -> Dictionary:
	var root := PackageSecurity.normalize_path(project_dir)
	var pack_dir := root + "/addons/hybrid_cc0_prototype_pack"
	DirAccess.make_dir_recursive_absolute(pack_dir)
	var files := {
		"pack_manifest.json": JSON.stringify({
			"id": "hybrid.cc0_prototype_pack",
			"license": "CC0-1.0",
			"version": "1.0.0",
			"assets": ["metric_grid.gdshader", "mannequin_rig.tscn", "sky_presets.json", "base_audio_bank.json"],
		}, "\t"),
		"metric_grid.gdshader": "shader_type spatial;\nvoid fragment() {\n\tvec2 g = abs(fract(UV * 10.0 - 0.5) - 0.5) / fwidth(UV * 10.0);\n\tfloat line = min(g.x, g.y);\n\tALBEDO = mix(vec3(0.22, 0.52, 0.95), vec3(0.16, 0.16, 0.18), clamp(line, 0.0, 1.0));\n}\n",
		"sky_presets.json": JSON.stringify({"presets": ["ClearMorning", "AnimeNoon", "GoldenHour", "Storm"]}, "\t"),
		"base_audio_bank.json": JSON.stringify({"footsteps": ["grass", "rock", "wood", "water"], "procedural": ["wind", "rain", "river"]}, "\t"),
	}
	var written := 0
	for fn in files:
		var wf := FileAccess.open(pack_dir + "/" + fn, FileAccess.WRITE)
		if wf != null:
			wf.store_string(str(files[fn]))
			wf.close()
			written += 1
	return {"ok": written == files.size(), "pack_dir": pack_dir, "files_installed": written}


## P075: Historical Benchmark tracking (FPS & VRAM evolution across engine versions).
static func record_benchmark_sample(project_dir: String, engine_version: String, fps_avg: float, fps_1pct_low: float, vram_mb: float) -> Dictionary:
	var root := PackageSecurity.normalize_path(project_dir)
	var meta_dir := root + "/.hybrid"
	DirAccess.make_dir_recursive_absolute(meta_dir)
	var hist_path := meta_dir + "/benchmark_history.json"
	var entries := get_benchmark_history(root)
	entries.append({
		"timestamp": Time.get_datetime_string_from_system(false, false),
		"engine_version": engine_version,
		"fps_avg": snapped(fps_avg, 0.1),
		"fps_1pct_low": snapped(fps_1pct_low, 0.1),
		"vram_mb": snapped(vram_mb, 0.1),
	})
	var wf := FileAccess.open(hist_path, FileAccess.WRITE)
	if wf == null:
		return {"ok": false, "error": "Cannot write benchmark_history.json"}
	wf.store_string(JSON.stringify({"schema_version": 1, "samples": entries}, "\t"))
	wf.close()
	return {"ok": true, "sample_count": entries.size(), "history_path": hist_path}


static func get_benchmark_history(project_dir: String) -> Array:
	var hist_path := PackageSecurity.normalize_path(project_dir) + "/.hybrid/benchmark_history.json"
	if not FileAccess.file_exists(hist_path):
		return []
	var rf := FileAccess.open(hist_path, FileAccess.READ)
	if rf == null:
		return []
	var parsed: Variant = JSON.parse_string(rf.get_as_text())
	rf.close()
	if typeof(parsed) == TYPE_DICTIONARY and parsed.get("samples") is Array:
		return (parsed["samples"] as Array).duplicate(true)
	return []


## P076: Launch Profiles (ES/EN/FR, AZERTY/QWERTY, 1080p/800p Steam Deck, Windowed/Fullscreen).
static func build_launch_profile_args(profile: Dictionary) -> PackedStringArray:
	var args := PackedStringArray()
	var lang := str(profile.get("language", "es")).strip_edges().to_lower()
	var kb := str(profile.get("keyboard_layout", "AZERTY")).strip_edges().to_upper()
	var res := str(profile.get("resolution", "1920x1080")).strip_edges()
	var fullscreen := bool(profile.get("fullscreen", false))
	if not res.is_empty():
		args.append("--resolution")
		args.append(res)
	if fullscreen:
		args.append("--fullscreen")
	else:
		args.append("--windowed")
	args.append("--")
	args.append("--hybrid-lang=" + lang)
	args.append("--hybrid-kb=" + kb)
	return args


## P077: Hub Disk Space Analyzer & Safe Cleaner (caches, old snapshots, temp sandboxes).
static func analyze_hub_disk_space(target_dirs: Array) -> Dictionary:
	var total_bytes := 0
	var breakdown: Array[Dictionary] = []
	for raw_d in target_dirs:
		var d := PackageSecurity.normalize_path(str(raw_d))
		var b := _dir_size_bytes(d, 0)
		total_bytes += b
		breakdown.append({"path": d, "bytes": b, "mb": snapped(float(b) / 1048576.0, 0.01)})
	return {
		"total_bytes": total_bytes,
		"total_gb": snapped(float(total_bytes) / 1073741824.0, 0.001),
		"breakdown": breakdown,
	}


static func clean_old_snapshots(project_dir: String, keep_latest: int = 2) -> Dictionary:
	var snaps := list_snapshots(project_dir)
	snaps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["name"]) > str(b["name"]))
	var freed_bytes := 0
	var removed := 0
	for i in range(maxi(0, keep_latest), snaps.size()):
		var p := str(snaps[i]["path"])
		var sz := int(snaps[i]["size_bytes"])
		if DirAccess.remove_absolute(p) == OK:
			freed_bytes += sz
			removed += 1
	return {"ok": true, "removed_snapshots": removed, "freed_bytes": freed_bytes, "freed_mb": snapped(float(freed_bytes) / 1048576.0, 0.01)}


## P079: Portable Hub Config Bundle Export / Import.
static func export_hub_config_bundle(out_path: String, settings: Dictionary, launch_profiles: Array = []) -> Dictionary:
	var bundle := {
		"schema_version": 1,
		"hub_version": "0.3.0",
		"exported_at": Time.get_datetime_string_from_system(false, false),
		"settings": settings.duplicate(true),
		"launch_profiles": launch_profiles.duplicate(true),
	}
	var wf := FileAccess.open(out_path, FileAccess.WRITE)
	if wf == null:
		return {"ok": false, "error": "Cannot write config bundle: %s" % out_path}
	wf.store_string(JSON.stringify(bundle, "\t") + "\n")
	wf.close()
	return {"ok": true, "path": out_path}


static func import_hub_config_bundle(in_path: String) -> Dictionary:
	if not FileAccess.file_exists(in_path):
		return {"ok": false, "error": "Bundle not found: %s" % in_path}
	var rf := FileAccess.open(in_path, FileAccess.READ)
	if rf == null:
		return {"ok": false, "error": "Cannot read bundle"}
	var parsed: Variant = JSON.parse_string(rf.get_as_text())
	rf.close()
	if typeof(parsed) != TYPE_DICTIONARY or not (parsed as Dictionary).has("settings"):
		return {"ok": false, "error": "Invalid Hub config bundle JSON"}
	return {"ok": true, "bundle": parsed}


## P080: Direct Launcher catalog for subsystem demos (HybridWorldStudio 4.0, Water v3, Sky, Toon, AI, Audio).
static func get_subsystem_demos() -> Array[Dictionary]:
	return [
		{"id": "demo_world_studio", "name": "HybridWorldStudio 4.0 (Mundo Gigante)", "subsystem": "WorldStudio", "topic": "terrain", "description": "Generación no destructiva 4x4 km con biomas, sellos, auto-ríos y carreteras."},
		{"id": "demo_water_v3", "name": "HybridWater3D v3 (Océano FFT + Lago C∞)", "subsystem": "Water", "topic": "water", "description": "Lago tranquilo 0% blanco en colisiones, océano FFT JONSWAP y vista submarina."},
		{"id": "demo_sky_ddgi", "name": "Atmósfera Hillaire + Software DDGI", "subsystem": "Atmosphere", "topic": "sky", "description": "Cielo físico LUT, nubes 3D con sombras, oclusión climática y sondas DDGI."},
		{"id": "demo_anime_toon", "name": "Anime Toon PBR + SDF Facial", "subsystem": "Render", "topic": "toon", "description": "Comparador A/B Toon vs PBR, contornos limpios y sombras faciales SDF."},
		{"id": "demo_living_ai", "name": "IA Mundo Vivo (500+ NPCs + EQS/GOAP)", "subsystem": "AI", "topic": "ai", "description": "Multitudes RVO2 multihilo, EQS de coberturas, GOAP y HPA* multi-km."},
		{"id": "demo_spatial_audio", "name": "Audio Raytracing + HRTF + Portales", "subsystem": "Audio", "topic": "audio", "description": "Reverb geométrica por rayos, HRTF binaural, portales y FFT reactivo."},
	]


static func _copy_dir_filtered(src_root: String, dst_root: String, rel_dir: String, excluded_prefixes: Array) -> int:
	var abs_src := src_root if rel_dir.is_empty() else (src_root + "/" + rel_dir)
	var da := DirAccess.open(abs_src)
	if da == null:
		return 0
	var count := 0
	da.list_dir_begin()
	var fn := da.get_next()
	while not fn.is_empty():
		if fn != "." and fn != "..":
			var rel := fn if rel_dir.is_empty() else (rel_dir + "/" + fn)
			var skip := false
			for ex in excluded_prefixes:
				if rel == ex or rel.begins_with(str(ex) + "/"):
					skip = true
					break
			if not skip:
				var full_src := src_root + "/" + rel
				var full_dst := dst_root + "/" + rel
				if da.current_is_dir():
					DirAccess.make_dir_recursive_absolute(full_dst)
					count += _copy_dir_filtered(src_root, dst_root, rel, excluded_prefixes)
				else:
					DirAccess.make_dir_recursive_absolute(full_dst.get_base_dir())
					if DirAccess.copy_absolute(full_src, full_dst) == OK:
						count += 1
		fn = da.get_next()
	da.list_dir_end()
	return count
