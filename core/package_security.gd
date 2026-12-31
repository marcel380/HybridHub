class_name PackageSecurity
extends RefCounted

## Security and archive validation utilities for Hybrid Hub engine packages.
## Enforces HTTPS-only downloads, streaming SHA-256 verification,
## ZIP path-traversal prevention, safe temp extraction, and executable verification.

const HASH_CHUNK_BYTES := 1048576  # 1 MiB streaming chunks


static func is_https_url(url: String) -> bool:
	var trimmed := url.strip_edges()
	if not trimmed.begins_with("https://"):
		return false
	if trimmed.length() <= 8:
		return false
	if trimmed.contains(" ") or trimmed.contains("\n") or trimmed.contains("\r") or trimmed.contains("\t"):
		return false
	var rest := trimmed.substr(8)
	var slash_idx := rest.find("/")
	var host := rest if slash_idx == -1 else rest.substr(0, slash_idx)
	return (not host.is_empty()) and host.contains(".")


static func is_valid_sha256_hex(hex: String) -> bool:
	var rx := RegEx.new()
	rx.compile("^[0-9a-fA-F]{64}$")
	return rx.search(hex.strip_edges()) != null


static func compute_file_sha256(file_path: String) -> String:
	var file := FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		return ""
	var ctx := HashingContext.new()
	if ctx.start(HashingContext.HASH_SHA256) != OK:
		return ""
	while not file.eof_reached():
		var chunk := file.get_buffer(HASH_CHUNK_BYTES)
		if chunk.size() > 0:
			ctx.update(chunk)
	file.close()
	return ctx.finish().hex_encode().to_lower()


static func verify_sha256(file_path: String, expected_sha256: String) -> Dictionary:
	var expected := expected_sha256.strip_edges().to_lower()
	if not is_valid_sha256_hex(expected):
		return {"ok": false, "actual": "", "error": "Missing or invalid expected SHA-256 checksum."}
	var actual := compute_file_sha256(file_path)
	if actual.is_empty():
		return {"ok": false, "actual": "", "error": "Unable to read package file for SHA-256 check."}
	if actual != expected:
		return {
			"ok": false,
			"actual": actual,
			"error": "SHA-256 checksum mismatch (expected %s..., got %s...)." % [expected.left(12), actual.left(12)],
		}
	return {"ok": true, "actual": actual, "error": ""}


static func validate_zip_entries(zip_path: String) -> Dictionary:
	var reader := ZIPReader.new()
	var err := reader.open(zip_path)
	if err != OK:
		return {"ok": false, "files": PackedStringArray(), "error": "Invalid or corrupted ZIP archive (%s)." % error_string(err)}

	var files := reader.get_files()
	reader.close()

	if files.is_empty():
		return {"ok": false, "files": PackedStringArray(), "error": "ZIP package is empty."}

	for raw_entry in files:
		var entry := str(raw_entry)
		if entry.is_empty() or entry.to_utf8_buffer().has(0):
			return {"ok": false, "files": PackedStringArray(), "error": "ZIP contains an invalid filename."}
		var norm := entry.replace("\\", "/")
		if norm.begins_with("/") or norm.contains(":"):
			return {"ok": false, "files": PackedStringArray(), "error": "ZIP contains an absolute or drive-qualified path: %s" % entry}
		var parts := norm.split("/", false)
		for part in parts:
			if part == ".." or part == ".":
				return {"ok": false, "files": PackedStringArray(), "error": "ZIP path traversal detected: %s" % entry}

	return {"ok": true, "files": files, "error": ""}


static func extract_zip_safely(zip_path: String, target_dir: String, temp_root: String) -> Dictionary:
	var clean_target := normalize_path(target_dir)
	var clean_temp_root := normalize_path(temp_root)

	if DirAccess.dir_exists_absolute(clean_target) and not is_dir_empty(clean_target):
		return {"ok": false, "error": "Target directory already exists and is not empty: %s" % clean_target}

	var check := validate_zip_entries(zip_path)
	if not bool(check["ok"]):
		return {"ok": false, "error": str(check["error"])}

	var staging_dir := clean_temp_root + "/hybrid_stage_" + str(Time.get_ticks_usec())
	if DirAccess.make_dir_recursive_absolute(staging_dir) != OK:
		return {"ok": false, "error": "Could not create temporary staging directory."}

	var reader := ZIPReader.new()
	if reader.open(zip_path) != OK:
		remove_dir_recursive(staging_dir)
		return {"ok": false, "error": "Could not reopen validated ZIP archive."}

	var files: PackedStringArray = check["files"]
	for raw_entry in files:
		var norm := str(raw_entry).replace("\\", "/")
		var out_path := staging_dir + "/" + norm
		if not is_path_within(out_path, staging_dir):
			reader.close()
			remove_dir_recursive(staging_dir)
			return {"ok": false, "error": "Blocked extraction outside staging directory: %s" % raw_entry}

		if norm.ends_with("/"):
			DirAccess.make_dir_recursive_absolute(out_path)
			continue

		var parent_dir := out_path.get_base_dir()
		if DirAccess.make_dir_recursive_absolute(parent_dir) != OK:
			reader.close()
			remove_dir_recursive(staging_dir)
			return {"ok": false, "error": "Failed creating directory: %s" % parent_dir}

		var data := reader.read_file(raw_entry)
		var out_file := FileAccess.open(out_path, FileAccess.WRITE)
		if out_file == null:
			reader.close()
			remove_dir_recursive(staging_dir)
			return {"ok": false, "error": "Failed writing extracted file: %s" % norm}
		out_file.store_buffer(data)
		out_file.close()

	reader.close()

	# Ensure parent directory of target exists, then move staging into target atomically.
	var target_parent := clean_target.get_base_dir()
	if DirAccess.make_dir_recursive_absolute(target_parent) != OK:
		remove_dir_recursive(staging_dir)
		return {"ok": false, "error": "Could not create Editors parent directory: %s" % target_parent}

	if DirAccess.dir_exists_absolute(clean_target):
		DirAccess.remove_absolute(clean_target)

	var move_err := DirAccess.rename_absolute(staging_dir, clean_target)
	if move_err != OK:
		# Fallback if temp_root and target_dir are on different drives.
		var copy_ok := _copy_dir_recursive(staging_dir, clean_target)
		remove_dir_recursive(staging_dir)
		if not copy_ok:
			remove_dir_recursive(clean_target)
			return {"ok": false, "error": "Could not move extracted engine into target directory."}

	return {"ok": true, "error": ""}


static func find_engine_executable(root_dir: String) -> String:
	var norm_root := normalize_path(root_dir)
	var candidates := _collect_executables(norm_root, 0)
	if candidates.is_empty():
		return ""
	# Prefer root-level non-console Hybrid/Godot editor executable over nested helper tools (e.g. GodotSharp/Tools).
	for path in candidates:
		var lower := path.get_file().to_lower()
		if path.get_base_dir() == norm_root and (lower.contains("hybrid") or lower.contains("godot")) and not lower.contains("console"):
			return path
	for path in candidates:
		var lower := path.get_file().to_lower()
		if (lower.contains("hybrid") or lower.contains("godot")) and not lower.contains("console") and not lower.begins_with("godottools."):
			return path
	for path in candidates:
		if not path.get_file().to_lower().contains("console"):
			return path
	return candidates[0]


static func _collect_executables(dir_path: String, depth: int) -> Array[String]:
	var found: Array[String] = []
	if depth > 3:
		return found
	var da := DirAccess.open(dir_path)
	if da == null:
		return found
	da.list_dir_begin()
	var item := da.get_next()
	while not item.is_empty():
		if item != "." and item != "..":
			var full := dir_path + "/" + item
			if da.current_is_dir():
				found.append_array(_collect_executables(full, depth + 1))
			elif item.to_lower().ends_with(".exe"):
				found.append(full)
		item = da.get_next()
	da.list_dir_end()
	return found


static func normalize_path(path: String) -> String:
	return path.strip_edges().replace("\\", "/").trim_suffix("/")


static func is_path_within(path: String, parent_dir: String) -> bool:
	var p := normalize_path(path).to_lower()
	var base := normalize_path(parent_dir).to_lower()
	if base.is_empty() or p.is_empty():
		return false
	if p == base:
		return false
	return p.begins_with(base + "/")


static func is_dir_empty(dir_path: String) -> bool:
	var da := DirAccess.open(dir_path)
	if da == null:
		return true
	da.list_dir_begin()
	var item := da.get_next()
	while not item.is_empty():
		if item != "." and item != "..":
			da.list_dir_end()
			return false
		item = da.get_next()
	da.list_dir_end()
	return true


static func remove_dir_recursive(dir_path: String) -> bool:
	var clean := normalize_path(dir_path)
	if not DirAccess.dir_exists_absolute(clean):
		return true
	var da := DirAccess.open(clean)
	if da == null:
		return false
	da.list_dir_begin()
	var item := da.get_next()
	while not item.is_empty():
		if item != "." and item != "..":
			var full := clean + "/" + item
			if da.current_is_dir():
				if not remove_dir_recursive(full):
					da.list_dir_end()
					return false
			else:
				if DirAccess.remove_absolute(full) != OK:
					da.list_dir_end()
					return false
		item = da.get_next()
	da.list_dir_end()
	return DirAccess.remove_absolute(clean) == OK


static func _copy_dir_recursive(src_dir: String, dst_dir: String) -> bool:
	if DirAccess.make_dir_recursive_absolute(dst_dir) != OK:
		return false
	var da := DirAccess.open(src_dir)
	if da == null:
		return false
	da.list_dir_begin()
	var item := da.get_next()
	while not item.is_empty():
		if item != "." and item != "..":
			var src := src_dir + "/" + item
			var dst := dst_dir + "/" + item
			if da.current_is_dir():
				if not _copy_dir_recursive(src, dst):
					da.list_dir_end()
					return false
			else:
				if DirAccess.copy_absolute(src, dst) != OK:
					da.list_dir_end()
					return false
		item = da.get_next()
	da.list_dir_end()
	return true
