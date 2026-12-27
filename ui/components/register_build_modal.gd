class_name RegisterBuildModal
extends Control

## Modal form to locate an existing engine installation or register a local development build.

signal build_submitted(payload: Dictionary)
signal cancelled

var _title_label: Label
var _subtitle_label: Label
var _name_edit: LineEdit
var _version_edit: LineEdit
var _channel_select: OptionButton
var _exe_edit: LineEdit
var _notes_edit: LineEdit
var _error_label: Label
var _file_dialog: FileDialog
var _source_kind: String = "local_dev"


func _init() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.05, 0.74)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 0)
	card.add_theme_stylebox_override(
		"panel",
		HubTheme.make_box(HubTheme.COLOR_BG_ELEVATED, HubTheme.COLOR_BORDER_STRONG, 12, 24, 22, 1)
	)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 19)
	vbox.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_label.add_theme_font_size_override("font_size", 13)
	_subtitle_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	vbox.add_child(_subtitle_label)

	vbox.add_child(HSeparator.new())

	_name_edit = _add_field(vbox, "Display Name", "e.g. Hybrid Engine 0.1.0 (Local Dev)")
	_version_edit = _add_field(vbox, "Version Number", "e.g. 0.1.0 or 4.8.0")

	var ch_group := VBoxContainer.new()
	ch_group.add_theme_constant_override("separation", 5)
	vbox.add_child(ch_group)
	var ch_lbl := Label.new()
	ch_lbl.text = "Channel"
	ch_lbl.add_theme_font_size_override("font_size", 13)
	ch_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	ch_group.add_child(ch_lbl)

	_channel_select = OptionButton.new()
	_channel_select.add_item("Stable", 0)
	_channel_select.add_item("Preview", 1)
	_channel_select.add_item("Dev", 2)
	_channel_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch_group.add_child(_channel_select)

	var exe_group := VBoxContainer.new()
	exe_group.add_theme_constant_override("separation", 5)
	vbox.add_child(exe_group)
	var exe_lbl := Label.new()
	exe_lbl.text = "Engine Executable (.exe)"
	exe_lbl.add_theme_font_size_override("font_size", 13)
	exe_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	exe_group.add_child(exe_lbl)

	var exe_row := HBoxContainer.new()
	exe_row.add_theme_constant_override("separation", 8)
	exe_group.add_child(exe_row)

	_exe_edit = LineEdit.new()
	_exe_edit.placeholder_text = "C:/HYBRID-ENGINE-DEV/Builds/Godot-Baseline/godot.windows.editor.x86_64.exe"
	_exe_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exe_row.add_child(_exe_edit)

	var browse_btn := Button.new()
	browse_btn.text = "Browse..."
	browse_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	browse_btn.pressed.connect(_on_browse_pressed)
	exe_row.add_child(browse_btn)

	_notes_edit = _add_field(vbox, "Release Notes (Optional)", "Short notes about this build")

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

	var submit_btn := Button.new()
	submit_btn.text = "Register Version"
	submit_btn.theme_type_variation = &"PrimaryButton"
	submit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	submit_btn.pressed.connect(submit)
	btn_row.add_child(submit_btn)

	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.filters = PackedStringArray(["*.exe ; Windows Executables"])
	_file_dialog.title = "Select Hybrid Engine / Godot Executable"
	_file_dialog.file_selected.connect(func(path: String) -> void:
		_exe_edit.text = path.replace("\\", "/")
		if _name_edit.text.strip_edges().is_empty():
			_name_edit.text = path.get_file().get_basename()
	)
	add_child(_file_dialog)


func open_for_mode(source_kind: String = "local_dev") -> void:
	_source_kind = source_kind
	_error_label.visible = false
	_name_edit.text = ""
	_version_edit.text = ""
	_exe_edit.text = ""
	_notes_edit.text = ""

	if source_kind == "located":
		_title_label.text = "Locate Existing Engine Installation"
		_subtitle_label.text = "Register an already-installed Hybrid Engine or Godot 4.8 executable without copying files."
		_channel_select.select(0)  # Stable
	else:
		_title_label.text = "Register Local Development Build"
		_subtitle_label.text = "Attach a locally compiled executable (for example from C:/HYBRID-ENGINE-DEV/Builds/) for testing."
		_channel_select.select(2)  # Dev

	visible = true
	_name_edit.grab_focus()


func set_error(message: String) -> void:
	_error_label.text = message
	_error_label.visible = not message.is_empty()


func submit() -> void:
	var display_name := _name_edit.text.strip_edges()
	var version := _version_edit.text.strip_edges()
	var exe := _exe_edit.text.strip_edges()
	var channel := _channel_select.get_item_text(_channel_select.selected)

	if display_name.is_empty() or version.is_empty() or exe.is_empty():
		set_error("Display name, version number, and executable path are required.")
		return

	_error_label.visible = false
	build_submitted.emit({
		"name": display_name,
		"version": version,
		"channel": channel,
		"executable_path": exe,
		"source_kind": _source_kind,
		"release_notes": _notes_edit.text.strip_edges(),
	})


func close_modal() -> void:
	visible = false
	cancelled.emit()


func _on_browse_pressed() -> void:
	_file_dialog.popup_centered_ratio(0.65)


func _add_field(parent: VBoxContainer, label_text: String, placeholder: String) -> LineEdit:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 5)
	parent.add_child(group)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	group.add_child(lbl)

	var edit := LineEdit.new()
	edit.placeholder_text = placeholder
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_child(edit)
	return edit


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close_modal()
		get_viewport().set_input_as_handled()
