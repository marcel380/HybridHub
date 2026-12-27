class_name NewProjectWizard
extends Control

## 4-stage New Project Wizard:
## Stage A: Select installed engine
## Stage B: Select verified & compatible template
## Stage C: Configure name, location, renderer, subfolder, git init
## Stage D: Create, verify structure, and launch editor

signal project_created(project: Dictionary)
signal navigate_requested(section_id: String)
signal status_requested(level: int, message: String)
signal closed

enum Stage { ENGINE, TEMPLATE, CONFIGURE, RESULT }

var _project_manager: ProjectManager = null
var _version_manager: EngineVersionManager = null
var _stage: Stage = Stage.ENGINE

var _selected_engine_id: String = ""
var _selected_engine_version: String = ""
var _selected_template_id: String = ""
var _preselected_template_id: String = ""
var _created_project: Dictionary = {}

var _step_labels: Array[Label] = []
var _stage_host: VBoxContainer
var _error_label: Label
var _back_btn: Button
var _next_btn: Button
var _cancel_btn: Button

# Stage C widgets (rebuilt on stage entry, read when creating)
var _name_edit: LineEdit
var _location_edit: LineEdit
var _preview_path_label: Label
var _renderer_select: OptionButton
var _subfolder_toggle: CheckButton
var _git_toggle: CheckButton
var _open_after_toggle: CheckButton
var _folder_dialog: FileDialog


func _init() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.05, 0.78)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(780, 560)
	card.add_theme_stylebox_override(
		"panel",
		HubTheme.make_box(HubTheme.COLOR_BG_ELEVATED, HubTheme.COLOR_BORDER_STRONG, 14, 24, 22, 1)
	)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	# Title + step indicator bar
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	vbox.add_child(header)

	var title := Label.new()
	title.text = "New Project"
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var steps_row := HBoxContainer.new()
	steps_row.add_theme_constant_override("separation", 12)
	header.add_child(steps_row)

	for step_text in ["1. Engine", "2. Template", "3. Configure", "4. Create"]:
		var lbl := Label.new()
		lbl.text = step_text
		lbl.add_theme_font_size_override("font_size", 12)
		steps_row.add_child(lbl)
		_step_labels.append(lbl)

	vbox.add_child(HSeparator.new())

	# Scrollable stage content
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_stage_host = VBoxContainer.new()
	_stage_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_host.add_theme_constant_override("separation", 12)
	scroll.add_child(_stage_host)

	_error_label = Label.new()
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_label.add_theme_color_override("font_color", HubTheme.COLOR_ERROR)
	_error_label.visible = false
	vbox.add_child(_error_label)

	vbox.add_child(HSeparator.new())

	# Footer buttons
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	vbox.add_child(footer)

	_cancel_btn = Button.new()
	_cancel_btn.text = "Cancel"
	_cancel_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_cancel_btn.pressed.connect(close_wizard)
	footer.add_child(_cancel_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)

	_back_btn = Button.new()
	_back_btn.text = "Back"
	_back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_back_btn.pressed.connect(_on_back_pressed)
	footer.add_child(_back_btn)

	_next_btn = Button.new()
	_next_btn.text = "Next"
	_next_btn.theme_type_variation = &"PrimaryButton"
	_next_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_next_btn.pressed.connect(_on_next_pressed)
	footer.add_child(_next_btn)

	_folder_dialog = FileDialog.new()
	_folder_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_folder_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_folder_dialog.title = "Select Project Location"
	_folder_dialog.dir_selected.connect(func(dir_path: String) -> void:
		if _location_edit:
			_location_edit.text = dir_path.replace("\\", "/")
			_update_path_preview()
	)
	add_child(_folder_dialog)


func bind_managers(pm: ProjectManager, vm: EngineVersionManager) -> void:
	_project_manager = pm
	_version_manager = vm


func open_wizard(preselected_template_id: String = "") -> void:
	_preselected_template_id = preselected_template_id
	_selected_template_id = preselected_template_id
	_selected_engine_id = ""
	_selected_engine_version = ""
	_created_project = {}
	_error_label.visible = false

	if _project_manager:
		_project_manager.reload_templates()

	# Preselect default ready installed engine if available
	if _version_manager:
		var installed := _version_manager.get_installed()
		for eng in installed:
			if str(eng.get("status", "")) == "Ready" and bool(eng.get("is_default", false)):
				_selected_engine_id = str(eng["id"])
				_selected_engine_version = str(eng["version"])
				break
		if _selected_engine_id.is_empty():
			for eng in installed:
				if str(eng.get("status", "")) == "Ready":
					_selected_engine_id = str(eng["id"])
					_selected_engine_version = str(eng["version"])
					break

	visible = true
	_go_to_stage(Stage.ENGINE)


func close_wizard() -> void:
	visible = false
	closed.emit()


func get_current_stage() -> Stage:
	return _stage


func _go_to_stage(stage: Stage) -> void:
	_stage = stage
	_error_label.visible = false

	for i in _step_labels.size():
		var col := HubTheme.COLOR_ACCENT if i == int(stage) else (HubTheme.COLOR_SUCCESS if i < int(stage) else HubTheme.COLOR_TEXT_MUTED)
		_step_labels[i].add_theme_color_override("font_color", col)

	for child in _stage_host.get_children():
		child.queue_free()

	match stage:
		Stage.ENGINE:
			_build_stage_engine()
		Stage.TEMPLATE:
			_build_stage_template()
		Stage.CONFIGURE:
			_build_stage_configure()
		Stage.RESULT:
			_build_stage_result({})


func _build_stage_engine() -> void:
	var heading := Label.new()
	heading.text = "Select Installed Hybrid Engine Version"
	heading.add_theme_font_size_override("font_size", 16)
	_stage_host.add_child(heading)

	var sub := Label.new()
	sub.text = "Only installed and verified engine binaries can be used to create and open projects."
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	_stage_host.add_child(sub)

	var installed := _version_manager.get_installed() if _version_manager else []
	var ready_count := 0
	for eng in installed:
		if str(eng.get("status", "")) == "Ready":
			ready_count += 1

	if ready_count == 0:
		var warn := PanelContainer.new()
		warn.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_ERROR_BG, HubTheme.COLOR_ERROR, 10, 18, 16, 1))
		_stage_host.add_child(warn)

		var wv := VBoxContainer.new()
		wv.add_theme_constant_override("separation", 10)
		warn.add_child(wv)

		var wl := Label.new()
		wl.text = "No installed Hybrid Engine version is ready.\nInstall a release or register a local development build in Installs before creating a project."
		wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wv.add_child(wl)

		var go_btn := Button.new()
		go_btn.text = "Open Installs Section"
		go_btn.theme_type_variation = &"PrimaryButton"
		go_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		go_btn.pressed.connect(func() -> void:
			close_wizard()
			navigate_requested.emit("installs")
		)
		wv.add_child(go_btn)

	for eng in installed:
		var is_ready := str(eng.get("status", "")) == "Ready"
		var eng_id := str(eng["id"])
		var is_selected := is_ready and (eng_id == _selected_engine_id)

		var item_card := PanelContainer.new()
		item_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item_card.add_theme_stylebox_override(
			"panel",
			HubTheme.make_box(
				HubTheme.COLOR_BG_ACTIVE if is_selected else HubTheme.COLOR_BG_SURFACE,
				HubTheme.COLOR_ACCENT if is_selected else (HubTheme.COLOR_BORDER if is_ready else HubTheme.COLOR_ERROR),
				10, 16, 12, 1
			)
		)
		_stage_host.add_child(item_card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		item_card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 3)
		row.add_child(info)

		var name_lbl := Label.new()
		var def_tag := "  [DEFAULT]" if bool(eng.get("is_default", false)) else ""
		name_lbl.text = "%s (v%s • %s)%s" % [str(eng["name"]), str(eng["version"]), str(eng["channel"]), def_tag]
		info.add_child(name_lbl)

		var path_lbl := Label.new()
		path_lbl.text = str(eng["executable_path"]) if is_ready else ("WARNING: Executable missing — " + str(eng["executable_path"]))
		path_lbl.add_theme_font_size_override("font_size", 12)
		path_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY if is_ready else HubTheme.COLOR_ERROR)
		info.add_child(path_lbl)

		var pick_btn := Button.new()
		pick_btn.text = "Selected" if is_selected else ("Select" if is_ready else "Unavailable")
		pick_btn.theme_type_variation = &"PrimaryButton" if is_selected else &""
		pick_btn.disabled = not is_ready
		pick_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pick_btn.pressed.connect(func() -> void:
			_selected_engine_id = eng_id
			_selected_engine_version = str(eng["version"])
			_go_to_stage(Stage.ENGINE)
		)
		row.add_child(pick_btn)

	_cancel_btn.text = "Cancel"
	_back_btn.visible = false
	_next_btn.visible = true
	_next_btn.text = "Next: Template"
	_next_btn.disabled = _selected_engine_id.is_empty()


func _build_stage_template() -> void:
	var heading := Label.new()
	heading.text = "Choose Project Template (Engine v%s)" % _selected_engine_version
	heading.add_theme_font_size_override("font_size", 16)
	_stage_host.add_child(heading)

	var sub := Label.new()
	sub.text = "Only verified templates compatible with your selected engine are selectable. RPG templates are marked Experimental."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	_stage_host.add_child(sub)

	var templates := _project_manager.template_catalog.get_all() if _project_manager else []
	if templates.is_empty():
		var empty := Label.new()
		empty.text = "No verified templates found in Templates directory."
		empty.add_theme_color_override("font_color", HubTheme.COLOR_ERROR)
		_stage_host.add_child(empty)

	# Auto-select first compatible template if current selection is empty or incompatible
	var current_valid := false
	for tpl in templates:
		if str(tpl["id"]) == _selected_template_id and TemplateCatalog.is_compatible_with_version(tpl, _selected_engine_version):
			current_valid = true
			break
	if not current_valid:
		_selected_template_id = ""
		for tpl in templates:
			if TemplateCatalog.is_compatible_with_version(tpl, _selected_engine_version):
				_selected_template_id = str(tpl["id"])
				break

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_stage_host.add_child(grid)

	for tpl in templates:
		var tpl_id := str(tpl["id"])
		var compat := TemplateCatalog.is_compatible_with_version(tpl, _selected_engine_version)
		var is_selected := compat and (tpl_id == _selected_template_id)

		var tcard := PanelContainer.new()
		tcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tcard.add_theme_stylebox_override(
			"panel",
			HubTheme.make_box(
				HubTheme.COLOR_BG_ACTIVE if is_selected else HubTheme.COLOR_BG_SURFACE,
				HubTheme.COLOR_ACCENT if is_selected else HubTheme.COLOR_BORDER,
				10, 14, 12, 1
			)
		)
		grid.add_child(tcard)

		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 8)
		tcard.add_child(tv)

		var cover := TextureRect.new()
		cover.texture = TemplateCatalog.load_cover_texture(str(tpl["cover_path"]))
		cover.custom_minimum_size = Vector2(0, 96)
		cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tv.add_child(cover)

		var title_row := HBoxContainer.new()
		title_row.add_theme_constant_override("separation", 6)
		tv.add_child(title_row)

		var tname := Label.new()
		tname.text = str(tpl["name"])
		tname.add_theme_font_size_override("font_size", 15)
		tname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_row.add_child(tname)

		var cat_lbl := Label.new()
		cat_lbl.text = "[%s]" % str(tpl["category"])
		cat_lbl.add_theme_font_size_override("font_size", 11)
		cat_lbl.add_theme_color_override("font_color", HubTheme.COLOR_ACCENT)
		title_row.add_child(cat_lbl)

		if bool(tpl["experimental"]):
			var exp_lbl := Label.new()
			exp_lbl.text = "[EXPERIMENTAL]"
			exp_lbl.add_theme_font_size_override("font_size", 11)
			exp_lbl.add_theme_color_override("font_color", HubTheme.COLOR_WARNING)
			title_row.add_child(exp_lbl)

		var desc := Label.new()
		desc.text = str(tpl["description"])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
		tv.add_child(desc)

		var bottom := HBoxContainer.new()
		tv.add_child(bottom)

		var compat_lbl := Label.new()
		compat_lbl.text = ("v%s – v%s" % [tpl["min_engine_version"], tpl["max_engine_version"]]) if compat else ("Incompatible with v%s" % _selected_engine_version)
		compat_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		compat_lbl.add_theme_font_size_override("font_size", 11)
		compat_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED if compat else HubTheme.COLOR_ERROR)
		bottom.add_child(compat_lbl)

		var sel_btn := Button.new()
		sel_btn.text = "Selected" if is_selected else ("Select" if compat else "Incompatible")
		sel_btn.theme_type_variation = &"PrimaryButton" if is_selected else &""
		sel_btn.disabled = not compat
		sel_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		sel_btn.pressed.connect(func() -> void:
			_selected_template_id = tpl_id
			_go_to_stage(Stage.TEMPLATE)
		)
		bottom.add_child(sel_btn)

	_cancel_btn.text = "Cancel"
	_back_btn.visible = true
	_next_btn.visible = true
	_next_btn.text = "Next: Configure"
	_next_btn.disabled = _selected_template_id.is_empty()


func _build_stage_configure() -> void:
	var tpl := _project_manager.template_catalog.get_by_id(_selected_template_id) if _project_manager else {}
	var heading := Label.new()
	heading.text = "Configure Project — %s" % str(tpl.get("name", ""))
	heading.add_theme_font_size_override("font_size", 16)
	_stage_host.add_child(heading)

	var name_lbl := Label.new()
	name_lbl.text = "Project Name"
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	_stage_host.add_child(name_lbl)

	_name_edit = LineEdit.new()
	_name_edit.text = "NewHybridProject"
	_name_edit.placeholder_text = "MyHybridGame"
	_name_edit.text_changed.connect(func(_t: String) -> void: _update_path_preview())
	_stage_host.add_child(_name_edit)

	var loc_lbl := Label.new()
	loc_lbl.text = "Location"
	loc_lbl.add_theme_font_size_override("font_size", 13)
	loc_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	_stage_host.add_child(loc_lbl)

	var loc_row := HBoxContainer.new()
	loc_row.add_theme_constant_override("separation", 8)
	_stage_host.add_child(loc_row)

	var default_loc := str(HubConfigStore.instance().get_value("projects_dir", "C:/HYBRID-ENGINE-DEV/Projects")) if HubConfigStore.instance() else "C:/HYBRID-ENGINE-DEV/Projects"
	_location_edit = LineEdit.new()
	_location_edit.text = default_loc
	_location_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_location_edit.text_changed.connect(func(_t: String) -> void: _update_path_preview())
	loc_row.add_child(_location_edit)

	var browse_btn := Button.new()
	browse_btn.text = "Browse..."
	browse_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	browse_btn.pressed.connect(func() -> void: _folder_dialog.popup_centered_ratio(0.65))
	loc_row.add_child(browse_btn)

	_preview_path_label = Label.new()
	_preview_path_label.add_theme_font_size_override("font_size", 12)
	_preview_path_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
	_stage_host.add_child(_preview_path_label)

	var ren_lbl := Label.new()
	ren_lbl.text = "Renderer"
	ren_lbl.add_theme_font_size_override("font_size", 13)
	ren_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	_stage_host.add_child(ren_lbl)

	_renderer_select = OptionButton.new()
	var renderers: Array = tpl.get("supported_renderers", ["Forward+", "Mobile", "Compatibility"])
	for r in renderers:
		_renderer_select.add_item(str(r))
	_stage_host.add_child(_renderer_select)

	_subfolder_toggle = CheckButton.new()
	_subfolder_toggle.text = "Create subfolder with project name"
	_subfolder_toggle.button_pressed = true
	_subfolder_toggle.toggled.connect(func(_v: bool) -> void: _update_path_preview())
	_stage_host.add_child(_subfolder_toggle)

	_git_toggle = CheckButton.new()
	_git_toggle.text = "Initialize Git repository (git init + .gitignore)"
	_git_toggle.button_pressed = false
	_stage_host.add_child(_git_toggle)

	_open_after_toggle = CheckButton.new()
	_open_after_toggle.text = "Open directly in Hybrid Engine Editor after creation"
	_open_after_toggle.button_pressed = true
	_stage_host.add_child(_open_after_toggle)

	_update_path_preview()

	_cancel_btn.text = "Cancel"
	_back_btn.visible = true
	_next_btn.visible = true
	_next_btn.text = "Create Project"
	_next_btn.disabled = false


func _build_stage_result(result: Dictionary) -> void:
	if result.is_empty():
		return

	var ok := bool(result.get("ok", false))
	var heading := Label.new()
	heading.text = "Project Created & Verified" if ok else "Project Creation Failed"
	heading.add_theme_font_size_override("font_size", 18)
	heading.add_theme_color_override("font_color", HubTheme.COLOR_SUCCESS if ok else HubTheme.COLOR_ERROR)
	_stage_host.add_child(heading)

	if ok:
		var proj: Dictionary = result["project"]
		var info := Label.new()
		info.text = "%s\nPath: %s\nEngine: %s" % [str(proj["name"]), str(proj["path"]), str(proj["engine_display"])]
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
		_stage_host.add_child(info)
	else:
		var err_lbl := Label.new()
		err_lbl.text = str(result.get("error", "Unknown error"))
		err_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		err_lbl.add_theme_color_override("font_color", HubTheme.COLOR_ERROR)
		_stage_host.add_child(err_lbl)

	var checks: Array = result.get("checks", [])
	if not checks.is_empty():
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, 8, 16, 12, 1))
		_stage_host.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)
		for chk in checks:
			var passed := bool(chk.get("ok", false))
			var cl := Label.new()
			cl.text = "%s  %s" % ["[OK]" if passed else "[FAIL]", str(chk.get("label", ""))]
			cl.add_theme_color_override("font_color", HubTheme.COLOR_SUCCESS if passed else HubTheme.COLOR_ERROR)
			cv.add_child(cl)

	if bool(result.get("git_initialized", false)):
		var gl := Label.new()
		gl.text = "[OK]  Git repository initialized"
		gl.add_theme_color_override("font_color", HubTheme.COLOR_SUCCESS)
		_stage_host.add_child(gl)
	elif not str(result.get("git_note", "")).is_empty():
		var gw := Label.new()
		gw.text = str(result["git_note"])
		gw.add_theme_color_override("font_color", HubTheme.COLOR_WARNING)
		_stage_host.add_child(gw)

	_cancel_btn.text = "Close"
	_back_btn.visible = not ok
	_next_btn.visible = ok
	_next_btn.text = "Open in Editor"
	_next_btn.disabled = not ok


func _update_path_preview() -> void:
	if _preview_path_label == null:
		return
	var base := PackageSecurity.normalize_path(_location_edit.text)
	var pname := _name_edit.text.strip_edges()
	var final_path := (base + "/" + pname) if (_subfolder_toggle and _subfolder_toggle.button_pressed) else base
	_preview_path_label.text = "Target folder: %s" % final_path


func _on_back_pressed() -> void:
	match _stage:
		Stage.TEMPLATE:
			_go_to_stage(Stage.ENGINE)
		Stage.CONFIGURE:
			_go_to_stage(Stage.TEMPLATE)
		Stage.RESULT:
			_go_to_stage(Stage.CONFIGURE)


func _on_next_pressed() -> void:
	match _stage:
		Stage.ENGINE:
			if _selected_engine_id.is_empty():
				_show_error("Select an installed Hybrid Engine version first.")
				return
			_go_to_stage(Stage.TEMPLATE)
		Stage.TEMPLATE:
			if _selected_template_id.is_empty():
				_show_error("Select a compatible template.")
				return
			_go_to_stage(Stage.CONFIGURE)
		Stage.CONFIGURE:
			_execute_create()
		Stage.RESULT:
			if not _created_project.is_empty() and _project_manager:
				var open_res := _project_manager.open_project(str(_created_project["id"]))
				if bool(open_res["ok"]):
					status_requested.emit(StatusBanner.Level.SUCCESS, "Opened %s in %s." % [_created_project["name"], open_res["engine_name"]])
					close_wizard()
				else:
					_show_error(str(open_res["error"]))


func _execute_create() -> void:
	if _project_manager == null:
		return
	var spec := {
		"name": _name_edit.text.strip_edges(),
		"location": _location_edit.text.strip_edges(),
		"engine_id": _selected_engine_id,
		"template_id": _selected_template_id,
		"renderer": _renderer_select.get_item_text(_renderer_select.selected),
		"create_subfolder": _subfolder_toggle.button_pressed,
		"init_git": _git_toggle.button_pressed,
	}
	var res := _project_manager.create_project(spec)
	if not bool(res["ok"]):
		_show_error(str(res["error"]))
		return

	_created_project = res["project"]
	var open_now := _open_after_toggle.button_pressed
	project_created.emit(_created_project)

	_stage = Stage.RESULT
	for i in _step_labels.size():
		_step_labels[i].add_theme_color_override("font_color", HubTheme.COLOR_SUCCESS if i < 3 else HubTheme.COLOR_ACCENT)
	for child in _stage_host.get_children():
		child.queue_free()
	_build_stage_result(res)

	status_requested.emit(StatusBanner.Level.SUCCESS, "Created project '%s'." % _created_project["name"])
	if open_now:
		var open_res := _project_manager.open_project(str(_created_project["id"]))
		if bool(open_res["ok"]):
			status_requested.emit(StatusBanner.Level.SUCCESS, "Created and launched '%s' in %s." % [_created_project["name"], open_res["engine_name"]])
			close_wizard()
		else:
			_show_error("Project created, but could not launch editor: %s" % str(open_res["error"]))


func _show_error(msg: String) -> void:
	_error_label.text = msg
	_error_label.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close_wizard()
		get_viewport().set_input_as_handled()
