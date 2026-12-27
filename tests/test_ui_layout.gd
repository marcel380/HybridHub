extends SceneTree

## Headless multi-resolution UI layout audit (godot-ui-control & godot-ui-audit).
## Verifies Hybrid Hub layout holds cleanly at 1280x720, 1920x1080, and 2560x1440
## with zero controls overflowing the viewport horizontally across all sections and modals.

const RESOLUTIONS := [
	Vector2i(1280, 720),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]

var _failures: Array[String] = []


func _assert(cond: bool, label: String) -> void:
	if cond:
		print("[PASS] ", label)
	else:
		_failures.append(label)
		push_error("[FAIL] " + label)


func _initialize() -> void:
	call_deferred("_run_audit")


func _run_audit() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var win: MainWindow = packed.instantiate() as MainWindow
	root.add_child(win)
	await process_frame

	for res in RESOLUTIONS:
		root.size = res
		win.size = Vector2(res.x, res.y)
		await process_frame
		await process_frame

		for sec in ["projects", "team", "activity", "tasks", "installs", "templates", "downloads", "settings", "account", "help"]:
			win.select_section(sec)
			await process_frame
			var clip_err := _check_horizontal_bounds(win, float(res.x))
			_assert(clip_err.is_empty(), "%dx%d section '%s' fits within viewport (%s)" % [res.x, res.y, sec, clip_err])

		win.open_new_project_wizard("")
		await process_frame
		var wiz_err := _check_horizontal_bounds(win.get_new_project_wizard(), float(res.x))
		_assert(wiz_err.is_empty(), "%dx%d NewProjectWizard fits within viewport (%s)" % [res.x, res.y, wiz_err])
		win.get_new_project_wizard().close_wizard()

	win.queue_free()
	await process_frame
	if _failures.is_empty():
		print("=== ALL MULTI-RES UI LAYOUT AUDITS PASSED ===")
		quit(0)
	else:
		print("=== UI LAYOUT AUDITS FAILED (%d) ===" % _failures.size())
		quit(1)


func _check_horizontal_bounds(node: Control, vp_width: float) -> String:
	var rect := node.get_global_rect()
	if node.visible and rect.size.x > 0 and (rect.position.x < -2.0 or rect.end.x > vp_width + 2.0):
		return "%s rect=%s exceeds width=%s" % [node.name, str(rect), str(vp_width)]
	for child in node.get_children():
		if child is Control and (child as Control).visible:
			if child is ScrollContainer:
				# ScrollContainer clips its own children cleanly
				var srect := (child as Control).get_global_rect()
				if srect.position.x < -2.0 or srect.end.x > vp_width + 2.0:
					return "ScrollContainer exceeds width"
				continue
			var err := _check_horizontal_bounds(child as Control, vp_width)
			if not err.is_empty():
				return err
	return ""
