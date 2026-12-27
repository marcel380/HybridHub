class_name ProjectsView
extends VBoxContainer

## Project Manager section: recent projects in Cards or List view, Search, Sort,
## Open in assigned engine, Show in Explorer, Remove from list (non-destructive),
## Import Existing, and New Project Wizard.

signal status_requested(level: int, message: String)
signal confirm_requested(title: String, body: String, confirm_label: String, destructive: bool, on_confirm: Callable)
signal new_project_requested(template_id: String)
signal import_project_requested

const SECTION_ID := "projects"
const SECTION_TITLE := "Projects"
const SECTION_SUBTITLE := "Create, import, organize, and open your Hybrid Engine projects."

var _manager: ProjectManager = null
var _view_mode: String = "cards"  # "cards" or "list"
var _sort_mode: int = 0

var _search_input: LineEdit
var _sort_select: OptionButton
var _view_toggle_btn: Button
var _scroll: ScrollContainer
var _items_host: Control
var _empty_state: EmptyStatePanel


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)

	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	add_child(toolbar)

	_search_input = LineEdit.new()
	_search_input.placeholder_text = "Search projects by name, path, type, or engine..."
	_search_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_input.clear_button_enabled = true
	_search_input.text_changed.connect(func(_t: String) -> void: refresh_list())
	toolbar.add_child(_search_input)

	_sort_select = OptionButton.new()
	_sort_select.add_item("Sort: Last Opened", 0)
	_sort_select.add_item("Sort: Name (A–Z)", 1)
	_sort_select.add_item("Sort: Name (Z–A)", 2)
	_sort_select.add_item("Sort: Engine Version", 3)
	_sort_select.item_selected.connect(func(idx: int) -> void:
		_sort_mode = idx
		refresh_list()
	)
	toolbar.add_child(_sort_select)

	_view_toggle_btn = Button.new()
	_view_toggle_btn.text = "List View"
	_view_toggle_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_view_toggle_btn.pressed.connect(_on_toggle_view_mode)
	toolbar.add_child(_view_toggle_btn)

	var import_btn := Button.new()
	import_btn.text = "Import Project"
	import_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	import_btn.pressed.connect(func() -> void: import_project_requested.emit())
	toolbar.add_child(import_btn)

	var new_btn := Button.new()
	new_btn.text = "+ New Project"
	new_btn.theme_type_variation = &"PrimaryButton"
	new_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	new_btn.pressed.connect(func() -> void: new_project_requested.emit(""))
	toolbar.add_child(new_btn)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.visible = false
	add_child(_scroll)

	_empty_state = EmptyStatePanel.new()
	_empty_state.configure(
		"P",
		"No Projects Yet",
		"Create a new project from verified templates or import an existing Godot project without modifying its files.",
		"Create New Project",
		"Import Existing Project"
	)
	_empty_state.primary_action_pressed.connect(func() -> void:
		if not _search_input.text.strip_edges().is_empty():
			_search_input.text = ""
			refresh_list()
		else:
			new_project_requested.emit("")
	)
	_empty_state.secondary_action_pressed.connect(func() -> void: import_project_requested.emit())
	add_child(_empty_state)


func bind_manager(pm: ProjectManager) -> void:
	_manager = pm
	_manager.projects_changed.connect(func(_items: Array[Dictionary]) -> void: refresh_list())
	refresh_list()


func on_activated() -> void:
	if _manager:
		_manager.refresh_projects()
	refresh_list()


func set_loading(active: bool, message: String = "Refreshing projects...") -> void:
	_empty_state.set_loading(active, message)
	if not active and _manager:
		_manager.refresh_projects()


func set_search_query(query: String) -> void:
	_search_input.text = query
	refresh_list()


func set_sort_mode(mode: int) -> void:
	_sort_mode = mode
	_sort_select.select(mode)
	refresh_list()


func set_view_mode(mode: String) -> void:
	_view_mode = mode if mode in ["cards", "list"] else "cards"
	_view_toggle_btn.text = "List View" if _view_mode == "cards" else "Card View"
	refresh_list()


func get_visible_project_count() -> int:
	return _items_host.get_child_count() if _items_host != null else 0


func refresh_list() -> void:
	var dir_path := str(HubConfigStore.instance().get_value("projects_dir", "")) if HubConfigStore.instance() else ""
	_empty_state.set_meta_text("Default workspace: %s" % dir_path)

	if _manager == null:
		return

	var all_projects := _manager.list_projects()
	var filtered := _filter_and_sort(all_projects)

	if _items_host != null:
		_items_host.queue_free()
		_items_host = null

	var has_items := not filtered.is_empty()
	_scroll.visible = has_items
	_empty_state.visible = not has_items

	if not has_items:
		if not all_projects.is_empty() and not _search_input.text.strip_edges().is_empty():
			_empty_state.configure("?", "No Matching Projects", "No projects match '%s'." % _search_input.text.strip_edges(), "Clear Search")
		else:
			_empty_state.configure(
				"P",
				"No Projects Yet",
				"Create a new project from verified templates or import an existing Godot project without modifying its files.",
				"Create New Project",
				"Import Existing Project"
			)
		return

	if _view_mode == "cards":
		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 14)
		_scroll.add_child(grid)
		_items_host = grid
		for proj in filtered:
			grid.add_child(_build_project_card(proj))
	else:
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 10)
		_scroll.add_child(list)
		_items_host = list
		for proj in filtered:
			list.add_child(_build_project_row(proj))


func _filter_and_sort(items: Array[Dictionary]) -> Array[Dictionary]:
	var q := _search_input.text.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for p in items:
		if q.is_empty():
			out.append(p)
		else:
			var hay := "%s %s %s %s" % [
				str(p.get("name", "")),
				str(p.get("path", "")),
				str(p.get("project_type", "")),
				str(p.get("engine_display", "")),
			]
			if hay.to_lower().contains(q):
				out.append(p)

	match _sort_mode:
		0:  # Last opened descending
			out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return str(a.get("last_opened", "")) > str(b.get("last_opened", ""))
			)
		1:  # Name A-Z
			out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return str(a.get("name", "")).nocasecmp_to(str(b.get("name", ""))) < 0
			)
		2:  # Name Z-A
			out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return str(a.get("name", "")).nocasecmp_to(str(b.get("name", ""))) > 0
			)
		3:  # Engine version descending
			out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return EngineVersionManager.compare_semver(str(a.get("engine_version", "0.0.0")), str(b.get("engine_version", "0.0.0"))) > 0
			)
	return out


func _build_project_card(proj: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var is_ready := str(proj.get("status", "")) == "Ready"
	card.add_theme_stylebox_override(
		"panel",
		HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER if is_ready else HubTheme.COLOR_ERROR, 12, 16, 14, 1)
	)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	# Cover banner
	var cover := TextureRect.new()
	cover.texture = TemplateCatalog.load_cover_texture(str(proj.get("cover_path", "")))
	cover.custom_minimum_size = Vector2(0, 112)
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	vbox.add_child(cover)

	# Title + type badge
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	vbox.add_child(top)

	var name_lbl := Label.new()
	name_lbl.text = str(proj.get("name", "Untitled"))
	name_lbl.add_theme_font_size_override("font_size", 16)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(name_lbl)

	top.add_child(_make_pill(str(proj.get("project_type", "Godot")), HubTheme.COLOR_ACCENT))

	# Engine + last accessed
	var meta := Label.new()
	var eng_ready := bool(proj.get("engine_ready", false))
	meta.text = "Engine: %s   •   Last opened: %s" % [
		str(proj.get("engine_display", "Unassigned")),
		_format_date(str(proj.get("last_opened", ""))),
	]
	meta.add_theme_font_size_override("font_size", 12)
	meta.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY if eng_ready else HubTheme.COLOR_WARNING)
	vbox.add_child(meta)

	var path_lbl := Label.new()
	path_lbl.text = str(proj.get("path", "")) if is_ready else ("MISSING ON DISK: " + str(proj.get("path", "")))
	path_lbl.tooltip_text = str(proj.get("path", ""))
	path_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	path_lbl.add_theme_font_size_override("font_size", 11)
	path_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED if is_ready else HubTheme.COLOR_ERROR)
	vbox.add_child(path_lbl)

	# Actions
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	vbox.add_child(actions)

	var pid := str(proj["id"])
	var open_btn := Button.new()
	open_btn.text = "Open"
	open_btn.theme_type_variation = &"PrimaryButton"
	open_btn.disabled = (not is_ready) or (not eng_ready)
	open_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	open_btn.pressed.connect(func() -> void: _on_open_project(pid, str(proj["name"])))
	actions.add_child(open_btn)

	var exp_btn := Button.new()
	exp_btn.text = "Show in Explorer"
	exp_btn.disabled = not is_ready
	exp_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	exp_btn.pressed.connect(func() -> void: _on_show_in_explorer(pid))
	actions.add_child(exp_btn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(sp)

	var rem_btn := Button.new()
	rem_btn.text = "Remove"
	rem_btn.theme_type_variation = &"GhostButton"
	rem_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	rem_btn.pressed.connect(func() -> void: _on_remove_project(proj))
	actions.add_child(rem_btn)

	return card


func _build_project_row(proj: Dictionary) -> PanelContainer:
	var row_card := PanelContainer.new()
	row_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var is_ready := str(proj.get("status", "")) == "Ready"
	var eng_ready := bool(proj.get("engine_ready", false))
	row_card.add_theme_stylebox_override(
		"panel",
		HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER if is_ready else HubTheme.COLOR_ERROR, 10, 14, 12, 1)
	)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	row_card.add_child(hbox)

	var thumb := TextureRect.new()
	thumb.texture = TemplateCatalog.load_cover_texture(str(proj.get("cover_path", "")))
	thumb.custom_minimum_size = Vector2(96, 56)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hbox.add_child(thumb)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 3)
	hbox.add_child(info)

	var line1 := HBoxContainer.new()
	line1.add_theme_constant_override("separation", 8)
	info.add_child(line1)

	var name_lbl := Label.new()
	name_lbl.text = str(proj.get("name", "Untitled"))
	name_lbl.add_theme_font_size_override("font_size", 15)
	line1.add_child(name_lbl)
	line1.add_child(_make_pill(str(proj.get("project_type", "Godot")), HubTheme.COLOR_ACCENT))

	var meta := Label.new()
	meta.text = "Engine: %s   •   Last opened: %s" % [str(proj.get("engine_display", "")), _format_date(str(proj.get("last_opened", "")))]
	meta.add_theme_font_size_override("font_size", 12)
	meta.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY if eng_ready else HubTheme.COLOR_WARNING)
	info.add_child(meta)

	var path_lbl := Label.new()
	path_lbl.text = str(proj.get("path", ""))
	path_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	path_lbl.add_theme_font_size_override("font_size", 11)
	path_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
	info.add_child(path_lbl)

	var pid := str(proj["id"])
	var open_btn := Button.new()
	open_btn.text = "Open"
	open_btn.theme_type_variation = &"PrimaryButton"
	open_btn.disabled = (not is_ready) or (not eng_ready)
	open_btn.pressed.connect(func() -> void: _on_open_project(pid, str(proj["name"])))
	hbox.add_child(open_btn)

	var exp_btn := Button.new()
	exp_btn.text = "Explorer"
	exp_btn.disabled = not is_ready
	exp_btn.pressed.connect(func() -> void: _on_show_in_explorer(pid))
	hbox.add_child(exp_btn)

	var rem_btn := Button.new()
	rem_btn.text = "Remove"
	rem_btn.theme_type_variation = &"GhostButton"
	rem_btn.pressed.connect(func() -> void: _on_remove_project(proj))
	hbox.add_child(rem_btn)

	return row_card


func _on_toggle_view_mode() -> void:
	set_view_mode("list" if _view_mode == "cards" else "cards")


func _on_open_project(project_id: String, proj_name: String) -> void:
	if _manager == null:
		return
	var res := _manager.open_project(project_id)
	if bool(res["ok"]):
		status_requested.emit(StatusBanner.Level.SUCCESS, "Opened '%s' in %s (PID %d)." % [proj_name, str(res["engine_name"]), int(res["pid"])])
	else:
		status_requested.emit(StatusBanner.Level.ERROR, str(res["error"]))


func _on_show_in_explorer(project_id: String) -> void:
	if _manager == null:
		return
	var res := _manager.show_in_explorer(project_id)
	if not bool(res["ok"]):
		status_requested.emit(StatusBanner.Level.ERROR, str(res["error"]))


func _on_remove_project(proj: Dictionary) -> void:
	if _manager == null:
		return
	var pid := str(proj["id"])
	var do_remove := func() -> void:
		var res := _manager.remove_from_list(pid)
		if bool(res["ok"]):
			status_requested.emit(StatusBanner.Level.INFO, "Removed '%s' from list. Project files on disk were NOT deleted." % proj["name"])
		else:
			status_requested.emit(StatusBanner.Level.ERROR, str(res["error"]))

	confirm_requested.emit(
		"Remove '%s' from Hybrid Hub?" % str(proj["name"]),
		"This only removes the project from your Hybrid Hub list.\n\nOriginal project files at:\n%s\nwill NOT be deleted." % str(proj["path"]),
		"Remove from List",
		false,
		do_remove
	)


func _make_pill(text_val: String, color: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", HubTheme.make_box(Color(color.r, color.g, color.b, 0.14), Color(color.r, color.g, color.b, 0.45), 6, 8, 2, 1))
	var l := Label.new()
	l.text = text_val
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", color)
	p.add_child(l)
	return p


static func _format_date(iso_str: String) -> String:
	if iso_str.is_empty():
		return "—"
	return iso_str.replace("T", " ").left(16)
