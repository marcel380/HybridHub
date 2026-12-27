class_name ImportProjectModal
extends Control

## Modal to import an existing Godot project (read-only inspection, never alters project files).

signal project_imported(project: Dictionary)
signal cancelled

var _project_manager: ProjectManager = null
var _version_manager: EngineVersionManager = null

var _path_edit: LineEdit
var _preview_card: PanelContainer
var _preview_label: Label
var _engine_select: OptionButton
var _error_label: Label
var _import_btn: Button
var _file_dialog: FileDialog
var _dir_dialog: FileDialog

var _inspected: Dictionary = {}
var _engine_ids: Array[String] = []


func _init() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.05, 0.76)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(580, 0)
	card.add_theme_stylebox_override(
		"panel",
		HubTheme.make_box(HubTheme.COLOR_BG_ELEVATED, HubTheme.COLOR_BORDER_STRONG, 12, 24, 22, 1)
	)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "Import Existing Godot Project"
	title.add_theme_font_size_override("font_size", 19)
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "Select a project.godot file or project root folder. Original project files will NOT be modified."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	vbox.add_child(sub)

	vbox.add_child(HSeparator.new())

	var path_row := HBoxContainer.new()
	path_row.add_theme_constant_override("separation", 8)
	vbox.add_child(path_row)

	_path_edit = LineEdit.new()
	_path_edit.placeholder_text = "Path to project folder or project.godot..."
	_path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_path_edit.text_changed.connect(func(_t: String) -> void: _inspect_current_path())
	path_row.add_child(_path_edit)

	var pick_file_btn := Button.new()
	pick_file_btn.text = "project.godot..."
	pick_file_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pick_file_btn.pressed.connect(func() -> void: _file_dialog.popup_centered_ratio(0.65))
	path_row.add_child(pick_file_btn)

	var pick_dir_btn := Button.new()
	pick_dir_btn.text = "Folder..."
	pick_dir_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pick_dir_btn.pressed.connect(func() -> void: _dir_dialog.popup_centered_ratio(0.65))
	path_row.add_child(pick_dir_btn)

	_preview_card = PanelContainer.new()
	_preview_card.visible = false
	_preview_card.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, 8, 14, 12, 1))
	vbox.add_child(_preview_card)

	_preview_label = Label.new()
	_preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_label.add_theme_font_size_override("font_size", 13)
	_preview_card.add_child(_preview_label)

	var eng_lbl := Label.new()
	eng_lbl.text = "Associate with Installed Hybrid Engine Version"
	eng_lbl.add_theme_font_size_override("font_size", 13)
	eng_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	vbox.add_child(eng_lbl)

	_engine_select = OptionButton.new()
	_engine_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(_engine_select)

	_error_label = Label.new()
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_label.add_theme_color_override("font_color", HubTheme.COLOR_ERROR)
	_error_label.visible = false
	vbox.add_child(_error_label)

	vbox.add_child(HSeparator.new())

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_row)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cancel_btn.pressed.connect(close_modal)
	btn_row.add_child(cancel_btn)

	_import_btn = Button.new()
	_import_btn.text = "Import Project"
	_import_btn.theme_type_variation = &"PrimaryButton"
	_import_btn.disabled = true
	_import_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_import_btn.pressed.connect(_on_import_pressed)
	btn_row.add_child(_import_btn)

	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.filters = PackedStringArray(["project.godot ; Godot Project File"])
	_file_dialog.title = "Select project.godot"
	_file_dialog.file_selected.connect(func(p: String) -> void:
		_path_edit.text = p.replace("\\", "/")
		_inspect_current_path()
	)
	add_child(_file_dialog)

	_dir_dialog = FileDialog.new()
	_dir_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_dir_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dir_dialog.title = "Select Godot Project Root Folder"
	_dir_dialog.dir_selected.connect(func(p: String) -> void:
		_path_edit.text = p.replace("\\", "/")
		_inspect_current_path()
	)
	add_child(_dir_dialog)


func bind_managers(pm: ProjectManager, vm: EngineVersionManager) -> void:
	_project_manager = pm
	_version_manager = vm


func open_modal() -> void:
	_path_edit.text = ""
	_inspected = {}
	_preview_card.visible = false
	_error_label.visible = false
	_import_btn.disabled = true
	_populate_engines()
	visible = true
	_path_edit.grab_focus()


func close_modal() -> void:
	visible = false
	cancelled.emit()


func _populate_engines() -> void:
	_engine_select.clear()
	_engine_ids.clear()
	_engine_select.add_item("Use Default / Detected Version")
	_engine_ids.append("")

	if _version_manager:
		for eng in _version_manager.get_installed():
			if str(eng.get("status", "")) == "Ready":
				_engine_select.add_item("%s (v%s • %s)" % [eng["name"], eng["version"], eng["channel"]])
				_engine_ids.append(str(eng["id"]))


func _inspect_current_path() -> void:
	var txt := _path_edit.text.strip_edges()
	if txt.is_empty():
		_preview_card.visible = false
		_error_label.visible = false
		_import_btn.disabled = true
		return

	var res := ProjectManager.inspect_godot_project(txt)
	_inspected = res
	if bool(res["ok"]):
		_error_label.visible = false
		_preview_card.visible = true
		_preview_label.text = "Detected Project: %s\nGodot Version: %s   •   Renderer: %s\nMain Scene: %s\nRoot Path: %s" % [
			str(res["name"]),
			str(res["detected_version"]) if not str(res["detected_version"]).is_empty() else "Not specified",
			str(res["renderer"]),
			str(res["main_scene"]) if not str(res["main_scene"]).is_empty() else "None",
			str(res["path"]),
		]
		_import_btn.disabled = false
	else:
		_preview_card.visible = false
		_error_label.text = str(res["error"])
		_error_label.visible = true
		_import_btn.disabled = true


func _on_import_pressed() -> void:
	if _project_manager == null or not bool(_inspected.get("ok", false)):
		return
	var eng_id := _engine_ids[_engine_select.selected] if _engine_select.selected >= 0 and _engine_select.selected < _engine_ids.size() else ""
	var res := _project_manager.import_project(_path_edit.text.strip_edges(), eng_id)
	if bool(res["ok"]):
		visible = false
		project_imported.emit(res["project"])
	else:
		_error_label.text = str(res["error"])
		_error_label.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close_modal()
		get_viewport().set_input_as_handled()
