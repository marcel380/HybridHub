class_name NewProjectWizard
extends Control

## Ultra-simple Unity Hub-style New Project window.
## Templates are shown right here when creating a project:
## Top: Engine version selector + 2D/3D filter
## Left: Visual TemplateCard grid
## Right: Name, Location, Renderer, Options, and Create button

signal project_created(project: Dictionary)
signal navigate_requested(section_id: String)
signal status_requested(level: int, message: String)
signal closed

enum Stage { UNIFIED, RESULT }

var _project_manager: ProjectManager = null
var _version_manager: EngineVersionManager = null
var _stage: Stage = Stage.UNIFIED

var _selected_engine_id: String = ""
var _selected_engine_version: String = ""
var _selected_template_id: String = ""
var _selected_category: String = "All"
var _engine_entries: Array[Dictionary] = []
var _created_project: Dictionary = {}

var _modal_card: PanelContainer
var _title_label: Label
var _engine_lbl: Label
var _engine_select: OptionButton
var _no_engine_banner: PanelContainer
var _no_engine_label: Label
var _go_installs_btn: Button
var _cat_buttons: Dictionary = {}
var _body_split: HBoxContainer
var _templates_grid: GridContainer
var _result_panel: VBoxContainer

var _form_head: Label
var _name_lbl: Label
var _name_edit: LineEdit
var _loc_lbl: Label
var _location_edit: LineEdit
var _browse_btn: Button
var _preview_path_label: Label
var _renderer_lbl: Label
var _renderer_select: OptionButton
var _subfolder_toggle: CheckButton
var _git_toggle: CheckButton
var _open_after_toggle: CheckButton
var _error_label: Label
var _create_btn: Button
var _cancel_btn: Button
var _folder_dialog: FileDialog


func _init() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.02, 0.03, 0.76)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_modal_card = PanelContainer.new()
	_modal_card.custom_minimum_size = Vector2(920, 580)
	_modal_card.add_theme_stylebox_override(
		"panel",
		HubTheme.make_modal_box(HubTheme.COLOR_BG_ELEVATED, HubTheme.COLOR_BORDER_STRONG, HubTheme.RADIUS_LG, 20, 18, 1)
	)
	center.add_child(_modal_card)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	_modal_card.add_child(root_vbox)

	# --- Top Header Bar: Title + Engine Selector + Category Filter ---
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header)

	_title_label = Label.new()
	_title_label.text = HubI18n.t("wizard_title")
	_title_label.add_theme_font_size_override("font_size", 18)
	header.add_child(_title_label)

	var cat_row := HBoxContainer.new()
	cat_row.add_theme_constant_override("separation", 6)
	header.add_child(cat_row)
	for cat in ["All", "2D", "3D"]:
		var cb := Button.new()
		cb.text = HubI18n.t("all") if cat == "All" else cat
		cb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cb.pressed.connect(func() -> void: _set_category(cat))
		cat_row.add_child(cb)
		_cat_buttons[cat] = cb

	var hspacer := Control.new()
	hspacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(hspacer)

	_engine_lbl = Label.new()
	_engine_lbl.text = HubI18n.t("engine_version") + ":"
	_engine_lbl.add_theme_font_size_override("font_size", 12)
	_engine_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	header.add_child(_engine_lbl)

	_engine_select = OptionButton.new()
	_engine_select.custom_minimum_size = Vector2(220, 0)
	_engine_select.item_selected.connect(_on_engine_selected)
	header.add_child(_engine_select)

	# Warning banner if no installed engine is ready
	_no_engine_banner = PanelContainer.new()
	_no_engine_banner.visible = false
	_no_engine_banner.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_ERROR_BG, HubTheme.COLOR_ERROR, HubTheme.RADIUS_SM, 12, 8, 1))
	root_vbox.add_child(_no_engine_banner)

	var wb_row := HBoxContainer.new()
	wb_row.add_theme_constant_override("separation", 10)
	_no_engine_banner.add_child(wb_row)

	_no_engine_label = Label.new()
	_no_engine_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_no_engine_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_no_engine_label.add_theme_font_size_override("font_size", 12)
	wb_row.add_child(_no_engine_label)

	_go_installs_btn = Button.new()
	_go_installs_btn.text = HubI18n.t("go_installs")
	_go_installs_btn.theme_type_variation = &"PrimaryButton"
	_go_installs_btn.pressed.connect(func() -> void:
		close_wizard()
		navigate_requested.emit("installs")
	)
	wb_row.add_child(_go_installs_btn)

	root_vbox.add_child(HSeparator.new())

	# --- Main 2-Column Split: Left Templates Grid | Right Project Settings ---
	_body_split = HBoxContainer.new()
	_body_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_split.add_theme_constant_override("separation", 16)
	root_vbox.add_child(_body_split)

	var left_scroll := ScrollContainer.new()
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body_split.add_child(left_scroll)

	_templates_grid = GridContainer.new()
	_templates_grid.columns = 2
	_templates_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_templates_grid.add_theme_constant_override("h_separation", 10)
	_templates_grid.add_theme_constant_override("v_separation", 10)
	left_scroll.add_child(_templates_grid)

	# Right panel: clean Project Settings form
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(280, 0)
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_split.add_child(right_panel)

	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 10)
	right_panel.add_child(form)

	_form_head = Label.new()
	_form_head.text = HubI18n.t("project_settings")
	_form_head.add_theme_font_size_override("font_size", 14)
	form.add_child(_form_head)
	form.add_child(HSeparator.new())

	_name_lbl = _small_label(HubI18n.t("project_name"))
	form.add_child(_name_lbl)
	_name_edit = LineEdit.new()
	_name_edit.text = "MiProyecto"
	_name_edit.placeholder_text = "MyGame"
	_name_edit.text_changed.connect(func(_t: String) -> void: _update_path_preview())
	form.add_child(_name_edit)

	_loc_lbl = _small_label(HubI18n.t("location"))
	form.add_child(_loc_lbl)
	var loc_row := HBoxContainer.new()
	loc_row.add_theme_constant_override("separation", 6)
	form.add_child(loc_row)

	_location_edit = LineEdit.new()
	_location_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_location_edit.text_changed.connect(func(_t: String) -> void: _update_path_preview())
	loc_row.add_child(_location_edit)

	_browse_btn = Button.new()
	_browse_btn.text = HubI18n.t("browse")
	_browse_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_browse_btn.pressed.connect(func() -> void: _folder_dialog.popup_centered_ratio(0.65))
	loc_row.add_child(_browse_btn)

	_preview_path_label = Label.new()
	_preview_path_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_preview_path_label.add_theme_font_size_override("font_size", 11)
	_preview_path_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
	form.add_child(_preview_path_label)

	_renderer_lbl = _small_label(HubI18n.t("renderer"))
	form.add_child(_renderer_lbl)
	_renderer_select = OptionButton.new()
	for r in ["Forward+", "Mobile", "Compatibility"]:
		_renderer_select.add_item(r)
	form.add_child(_renderer_select)

	_subfolder_toggle = CheckButton.new()
	_subfolder_toggle.text = HubI18n.t("create_subfolder")
	_subfolder_toggle.button_pressed = true
	_subfolder_toggle.toggled.connect(func(_v: bool) -> void: _update_path_preview())
	form.add_child(_subfolder_toggle)

	_git_toggle = CheckButton.new()
	_git_toggle.text = HubI18n.t("init_git")
	_git_toggle.button_pressed = false
	form.add_child(_git_toggle)

	_open_after_toggle = CheckButton.new()
	_open_after_toggle.text = HubI18n.t("open_after")
	_open_after_toggle.button_pressed = true
	form.add_child(_open_after_toggle)

	var fspacer := Control.new()
	fspacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	form.add_child(fspacer)

	_error_label = Label.new()
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_label.add_theme_font_size_override("font_size", 12)
	_error_label.add_theme_color_override("font_color", HubTheme.COLOR_ERROR)
	_error_label.visible = false
	form.add_child(_error_label)

	# Result panel (shown after creation if user didn't auto-close)
	_result_panel = VBoxContainer.new()
	_result_panel.visible = false
	_result_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_result_panel.add_theme_constant_override("separation", 10)
	root_vbox.add_child(_result_panel)

	root_vbox.add_child(HSeparator.new())

	# Footer
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	footer.alignment = BoxContainer.ALIGNMENT_END
	root_vbox.add_child(footer)

	_cancel_btn = Button.new()
	_cancel_btn.text = HubI18n.t("cancel")
	_cancel_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_cancel_btn.pressed.connect(close_wizard)
	footer.add_child(_cancel_btn)

	_create_btn = Button.new()
	_create_btn.text = HubI18n.t("create_project")
	_create_btn.theme_type_variation = &"PrimaryButton"
	_create_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_create_btn.pressed.connect(_on_primary_pressed)
	footer.add_child(_create_btn)

	_folder_dialog = FileDialog.new()
	_folder_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_folder_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_folder_dialog.title = HubI18n.t("location")
	_folder_dialog.dir_selected.connect(func(p: String) -> void:
		_location_edit.text = p.replace("\\", "/")
		_update_path_preview()
	)
	add_child(_folder_dialog)


func bind_managers(pm: ProjectManager, vm: EngineVersionManager) -> void:
	_project_manager = pm
	_version_manager = vm


func apply_locale() -> void:
	_title_label.text = HubI18n.t("wizard_title")
	_engine_lbl.text = HubI18n.t("engine_version") + ":"
	_form_head.text = HubI18n.t("project_settings")
	_name_lbl.text = HubI18n.t("project_name")
	_loc_lbl.text = HubI18n.t("location")
	_browse_btn.text = HubI18n.t("browse")
	_renderer_lbl.text = HubI18n.t("renderer")
	_subfolder_toggle.text = HubI18n.t("create_subfolder")
	_git_toggle.text = HubI18n.t("init_git")
	_open_after_toggle.text = HubI18n.t("open_after")
	_cancel_btn.text = HubI18n.t("cancel")
	_create_btn.text = HubI18n.t("create_project")
	_no_engine_label.text = HubI18n.t("no_engine_warn")
	_go_installs_btn.text = HubI18n.t("go_installs")
	_folder_dialog.title = HubI18n.t("location")
	if _cat_buttons.has("All"):
		(_cat_buttons["All"] as Button).text = HubI18n.t("all")


func open_wizard(preselected_template_id: String = "") -> void:
	_modal_card.add_theme_stylebox_override("panel", HubTheme.make_modal_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER_STRONG, HubTheme.RADIUS_LG, 20, 18, 1))
	_stage = Stage.UNIFIED
	_selected_template_id = preselected_template_id
	_selected_category = "All"
	_created_project = {}
	_error_label.visible = false
	_body_split.visible = true
	_result_panel.visible = false

	apply_locale()

	var default_loc := str(HubConfigStore.instance().get_value("projects_dir", HubConfigStore.get_default_projects_dir())) if HubConfigStore.instance() else HubConfigStore.get_default_projects_dir()
	_location_edit.text = default_loc
	_name_edit.text = "MiProyecto" if HubI18n.lang() == "es" else "NewProject"
	_update_path_preview()

	if _project_manager:
		_project_manager.reload_templates()

	_populate_engines()
	_set_category("All")
	visible = true
	if DisplayServer.get_name() != "headless":
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_name_edit.grab_focus()


func close_wizard() -> void:
	visible = false
	closed.emit()


func get_current_stage() -> Stage:
	return _stage


func get_visible_template_count() -> int:
	return _templates_grid.get_child_count()


func _populate_engines() -> void:
	_engine_select.clear()
	_engine_entries.clear()
	_selected_engine_id = ""
	_selected_engine_version = ""

	var installed := _version_manager.get_installed() if _version_manager else []
	var default_idx := 0
	for eng in installed:
		if str(eng.get("status", "")) == "Ready":
			var idx := _engine_entries.size()
			_engine_entries.append(eng)
			_engine_select.add_item("%s (v%s)" % [str(eng["name"]), str(eng["version"])])
			if bool(eng.get("is_default", false)):
				default_idx = idx

	var has_engine := not _engine_entries.is_empty()
	_no_engine_banner.visible = not has_engine
	_engine_select.disabled = not has_engine
	if has_engine:
		_engine_select.select(default_idx)
		_selected_engine_id = str(_engine_entries[default_idx]["id"])
		_selected_engine_version = str(_engine_entries[default_idx]["version"])
	else:
		_engine_select.add_item("—")
	_update_create_enabled()


func _on_engine_selected(idx: int) -> void:
	if idx >= 0 and idx < _engine_entries.size():
		_selected_engine_id = str(_engine_entries[idx]["id"])
		_selected_engine_version = str(_engine_entries[idx]["version"])
		_rebuild_templates()


func _set_category(cat: String) -> void:
	_selected_category = cat
	for k in _cat_buttons:
		var btn: Button = _cat_buttons[k]
		btn.theme_type_variation = &"PrimaryButton" if k == _selected_category else &""
	_rebuild_templates()


func _rebuild_templates() -> void:
	for child in _templates_grid.get_children():
		_templates_grid.remove_child(child)
		child.queue_free()

	var all_tpls := _project_manager.template_catalog.get_all() if _project_manager else []
	var visible_tpls: Array[Dictionary] = []
	for tpl in all_tpls:
		if _selected_category == "All" or str(tpl["category"]) == _selected_category:
			visible_tpls.append(tpl)

	# Ensure a valid compatible template is selected
	var sel_valid := false
	for tpl in visible_tpls:
		var compat := _selected_engine_version.is_empty() or TemplateCatalog.is_compatible_with_version(tpl, _selected_engine_version)
		if str(tpl["id"]) == _selected_template_id and compat:
			sel_valid = true
			break
	if not sel_valid:
		_selected_template_id = ""
		for tpl in visible_tpls:
			var compat := _selected_engine_version.is_empty() or TemplateCatalog.is_compatible_with_version(tpl, _selected_engine_version)
			if compat:
				_selected_template_id = str(tpl["id"])
				break

	for tpl in visible_tpls:
		var compat := _selected_engine_version.is_empty() or TemplateCatalog.is_compatible_with_version(tpl, _selected_engine_version)
		var is_sel := compat and (str(tpl["id"]) == _selected_template_id)
		var tcard := TemplateCard.create(tpl, compat, is_sel)
		tcard.selected.connect(func(tid: String) -> void:
			_selected_template_id = tid
			_sync_renderers_for_selected_template()
			_rebuild_templates()
		)
		_templates_grid.add_child(tcard)

	_sync_renderers_for_selected_template()
	_update_create_enabled()


func _sync_renderers_for_selected_template() -> void:
	if _project_manager == null or _selected_template_id.is_empty():
		return
	var tpl := _project_manager.template_catalog.get_by_id(_selected_template_id)
	if tpl.is_empty():
		return
	var prev := _renderer_select.get_item_text(_renderer_select.selected) if _renderer_select.item_count > 0 else ""
	_renderer_select.clear()
	var renderers: Array = tpl.get("supported_renderers", ["Forward+", "Mobile", "Compatibility"])
	var pick := 0
	for i in renderers.size():
		var r := str(renderers[i])
		_renderer_select.add_item(r)
		if r == prev:
			pick = i
	_renderer_select.select(pick)


func _update_path_preview() -> void:
	if _preview_path_label == null:
		return
	var base := PackageSecurity.normalize_path(_location_edit.text)
	var pname := _name_edit.text.strip_edges()
	var target := (base + "/" + pname) if (_subfolder_toggle and _subfolder_toggle.button_pressed) else base
	_preview_path_label.text = target
	_preview_path_label.tooltip_text = target


func _update_create_enabled() -> void:
	if _create_btn == null:
		return
	_create_btn.disabled = _selected_engine_id.is_empty() or _selected_template_id.is_empty()


func _on_primary_pressed() -> void:
	if _stage == Stage.RESULT:
		if not _created_project.is_empty() and _project_manager:
			var open_res := _project_manager.open_project(str(_created_project["id"]))
			if bool(open_res["ok"]):
				status_requested.emit(StatusBanner.Level.SUCCESS, "Opened %s." % _created_project["name"])
				close_wizard()
			else:
				_error_label.text = str(open_res["error"])
				_error_label.visible = true
		return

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
		_error_label.text = str(res["error"])
		_error_label.visible = true
		return

	_error_label.visible = false
	_created_project = res["project"]
	project_created.emit(_created_project)

	if _open_after_toggle.button_pressed:
		var open_res := _project_manager.open_project(str(_created_project["id"]))
		if bool(open_res["ok"]):
			status_requested.emit(StatusBanner.Level.SUCCESS, "Created & opened '%s'." % _created_project["name"])
			close_wizard()
			return

	_show_result_view(res)


func _show_result_view(res: Dictionary) -> void:
	_stage = Stage.RESULT
	_body_split.visible = false
	_result_panel.visible = true
	for child in _result_panel.get_children():
		_result_panel.remove_child(child)
		child.queue_free()

	var heading := Label.new()
	heading.text = "Project created: %s" % str(_created_project.get("name", ""))
	heading.add_theme_font_size_override("font_size", 16)
	heading.add_theme_color_override("font_color", HubTheme.COLOR_SUCCESS)
	_result_panel.add_child(heading)

	for chk in res.get("checks", []):
		var lbl := Label.new()
		lbl.text = "%s  %s" % ["[OK]" if bool(chk["ok"]) else "[FAIL]", str(chk["label"])]
		lbl.add_theme_color_override("font_color", HubTheme.COLOR_SUCCESS if bool(chk["ok"]) else HubTheme.COLOR_ERROR)
		_result_panel.add_child(lbl)

	_cancel_btn.text = HubI18n.t("close")
	_create_btn.text = HubI18n.t("launch")
	_create_btn.disabled = false


static func _small_label(text_val: String) -> Label:
	var l := Label.new()
	l.text = text_val
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	return l


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close_wizard()
		get_viewport().set_input_as_handled()
