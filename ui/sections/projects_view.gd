class_name ProjectsView
extends VBoxContainer

## Ultra-simple, Unity Hub-inspired Projects workspace.
## Defaults to compact scannable rows with optional Cards toggle.

signal status_requested(level: int, message: String)
signal confirm_requested(title: String, body: String, confirm_label: String, destructive: bool, on_confirm: Callable)
signal new_project_requested(template_id: String)
signal import_project_requested
signal navigate_requested(section_id: String)

const SECTION_ID := "projects"

var _manager: ProjectManager = null
var _vm: EngineVersionManager = null
var _view_mode: String = "list"  # compact rows by default; toggleable to "cards"
var _sort_mode: int = 0

var _onboard_strip: PanelContainer
var _onboard_title: Label
var _onboard_btn: Button
var _search_input: LineEdit
var _sort_select: OptionButton
var _view_toggle_btn: Button
var _import_btn: Button
var _new_btn: Button
var _scroll: ScrollContainer
var _items_host: Control
var _empty_state: EmptyStatePanel


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)

	# First-run onboarding strip (visible automatically whenever 0 engine versions are installed)
	_onboard_strip = PanelContainer.new()
	_onboard_strip.visible = false
	_onboard_strip.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_INFO_BG, HubTheme.COLOR_ACCENT, HubTheme.RADIUS_MD, 14, 10, 1))
	add_child(_onboard_strip)

	var ob_row := HBoxContainer.new()
	ob_row.add_theme_constant_override("separation", 12)
	_onboard_strip.add_child(ob_row)

	_onboard_title = Label.new()
	_onboard_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_onboard_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_onboard_title.add_theme_font_size_override("font_size", 12)
	ob_row.add_child(_onboard_title)

	_onboard_btn = Button.new()
	_onboard_btn.theme_type_variation = &"PrimaryButton"
	_onboard_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_onboard_btn.pressed.connect(func() -> void: navigate_requested.emit("installs"))
	ob_row.add_child(_onboard_btn)

	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	add_child(toolbar)

	_search_input = LineEdit.new()
	_search_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_input.clear_button_enabled = true
	_search_input.text_changed.connect(func(_t: String) -> void: refresh_list())
	toolbar.add_child(_search_input)

	_sort_select = OptionButton.new()
	_sort_select.item_selected.connect(func(idx: int) -> void:
		_sort_mode = idx
		refresh_list()
	)
	toolbar.add_child(_sort_select)

	_view_toggle_btn = Button.new()
	_view_toggle_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_view_toggle_btn.pressed.connect(func() -> void: set_view_mode("cards" if _view_mode == "list" else "list"))
	toolbar.add_child(_view_toggle_btn)

	_import_btn = Button.new()
	_import_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_import_btn.pressed.connect(func() -> void: import_project_requested.emit())
	toolbar.add_child(_import_btn)

	_new_btn = Button.new()
	_new_btn.theme_type_variation = &"PrimaryButton"
	_new_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_new_btn.pressed.connect(func() -> void: new_project_requested.emit(""))
	toolbar.add_child(_new_btn)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.visible = false
	add_child(_scroll)

	_empty_state = EmptyStatePanel.new()
	_empty_state.primary_action_pressed.connect(func() -> void:
		if not _search_input.text.strip_edges().is_empty():
			_search_input.text = ""
			refresh_list()
		else:
			new_project_requested.emit("")
	)
	_empty_state.secondary_action_pressed.connect(func() -> void: import_project_requested.emit())
	add_child(_empty_state)

	apply_locale()


func apply_locale() -> void:
	_onboard_title.text = HubI18n.t("no_engine_warn")
	_onboard_btn.text = HubI18n.t("go_installs")
	_search_input.placeholder_text = HubI18n.t("search_projects")
	_import_btn.text = HubI18n.t("import_project")
	_new_btn.text = HubI18n.t("new_project")
	_view_toggle_btn.text = HubI18n.t("view_cards") if _view_mode == "list" else HubI18n.t("view_list")
	var prev_sort := _sort_mode
	_sort_select.clear()
	_sort_select.add_item(HubI18n.t("sort_recent"), 0)
	_sort_select.add_item(HubI18n.t("sort_az"), 1)
	_sort_select.add_item(HubI18n.t("sort_za"), 2)
	_sort_select.add_item(HubI18n.t("sort_ver"), 3)
	_sort_select.select(prev_sort)
	refresh_list()


func get_section_title() -> String:
	return HubI18n.t("nav_projects")


func bind_manager(pm: ProjectManager, vm: EngineVersionManager = null) -> void:
	_manager = pm
	_vm = vm
	_manager.projects_changed.connect(func(_items: Array[Dictionary]) -> void: refresh_list())
	if _vm != null:
		_vm.installed_changed.connect(func(_items: Array[Dictionary]) -> void:
			_update_onboarding()
			refresh_list()
		)
	_update_onboarding()
	refresh_list()


func _update_onboarding() -> void:
	if _vm == null:
		_onboard_strip.visible = false
		return
	_onboard_strip.visible = _vm.get_installed().is_empty()


func on_activated() -> void:
	if _manager:
		_manager.refresh_projects()
	apply_locale()


func set_loading(active: bool, message: String = "Refreshing...") -> void:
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
	_view_mode = mode if mode in ["cards", "list"] else "list"
	_view_toggle_btn.text = HubI18n.t("view_cards") if _view_mode == "list" else HubI18n.t("view_list")
	refresh_list()


func get_visible_project_count() -> int:
	return _items_host.get_child_count() if _items_host != null else 0


func refresh_list() -> void:
	if _items_host != null:
		_scroll.remove_child(_items_host)
		_items_host.queue_free()
		_items_host = null

	var all_projects: Array[Dictionary] = []
	if _manager != null:
		all_projects = _manager.list_projects()
	var filtered := _filter_and_sort(all_projects)

	var has_items := not filtered.is_empty()
	_scroll.visible = has_items
	_empty_state.visible = not has_items

	if not has_items:
		if not all_projects.is_empty() and not _search_input.text.strip_edges().is_empty():
			_empty_state.configure("projects", HubI18n.t("no_matches_title"), _search_input.text.strip_edges(), HubI18n.t("clear_search"))
		else:
			_empty_state.configure("projects", HubI18n.t("no_projects_title"), HubI18n.t("no_projects_desc"), HubI18n.t("new_project"), HubI18n.t("import_project"))
		return

	var ready_engines: Array[Dictionary] = []
	if _vm != null:
		for eng in _vm.get_installed():
			if str(eng.get("status", "")) == "Ready":
				ready_engines.append(eng)

	if _view_mode == "cards":
		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		_scroll.add_child(grid)
		_items_host = grid
		for proj in filtered:
			var card := ProjectCard.create_card(proj, ready_engines)
			_connect_card(card)
			grid.add_child(card)
	else:
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 8)
		_scroll.add_child(list)
		_items_host = list
		for proj in filtered:
			var row := ProjectCard.create_row(proj, ready_engines)
			_connect_card(row)
			list.add_child(row)


func _connect_card(card: ProjectCard) -> void:
	card.open_requested.connect(_on_open_project)
	card.explorer_requested.connect(_on_show_in_explorer)
	card.remove_requested.connect(_on_remove_project)
	card.delete_requested.connect(_on_delete_project)
	card.version_changed.connect(_on_change_project_version)
	card.upgrade_requested.connect(_on_upgrade_project)
	card.snapshot_requested.connect(_on_snapshot_project)
	card.package_requested.connect(_on_package_project)


func _filter_and_sort(items: Array[Dictionary]) -> Array[Dictionary]:
	var q := _search_input.text.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for p in items:
		if q.is_empty():
			out.append(p)
		else:
			var hay := "%s %s %s %s" % [str(p.get("name", "")), str(p.get("path", "")), str(p.get("project_type", "")), str(p.get("engine_display", ""))]
			if hay.to_lower().contains(q):
				out.append(p)

	match _sort_mode:
		0:
			out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("last_opened", "")) > str(b.get("last_opened", "")))
		1:
			out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("name", "")).nocasecmp_to(str(b.get("name", ""))) < 0)
		2:
			out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("name", "")).nocasecmp_to(str(b.get("name", ""))) > 0)
		3:
			out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return EngineVersionManager.compare_semver(str(a.get("engine_version", "0.0.0")), str(b.get("engine_version", "0.0.0"))) > 0)
	return out


func _on_snapshot_project(proj: Dictionary) -> void:
	var res := HubEcosystem.create_snapshot(str(proj.get("path", "")), "manual")
	if bool(res.get("ok", false)):
		status_requested.emit(StatusBanner.Level.SUCCESS, "Snapshot creado (%d archivos): %s" % [int(res.get("files_packed", 0)), str(res.get("snapshot_path", "")).get_file()])
	else:
		status_requested.emit(StatusBanner.Level.ERROR, str(res.get("error", "Error al crear snapshot.")))


func _on_package_project(proj: Dictionary) -> void:
	var cfg := HubConfigStore.instance()
	var out_root := str(cfg.get_value("downloads_dir", HubConfigStore.get_default_downloads_dir())) if cfg else HubConfigStore.get_default_downloads_dir()
	var res := HubEcosystem.package_game_project(str(proj.get("path", "")), out_root + "/GameExports", str(proj.get("name", "HybridGame")))
	if bool(res.get("ok", false)):
		status_requested.emit(StatusBanner.Level.SUCCESS, "Juego empaquetado (%d archivos): %s" % [int(res.get("file_count", 0)), str(res.get("zip_path", ""))])
	else:
		status_requested.emit(StatusBanner.Level.ERROR, str(res.get("error", "Error al empaquetar proyecto.")))


func _on_open_project(project_id: String, proj_name: String) -> void:
	if _manager == null:
		return
	var res := _manager.open_project(project_id)
	if bool(res["ok"]):
		status_requested.emit(StatusBanner.Level.SUCCESS, "Opened '%s' in %s." % [proj_name, str(res["engine_name"])])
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
			status_requested.emit(StatusBanner.Level.INFO, "Removed '%s' from list (files untouched)." % proj["name"])
		else:
			status_requested.emit(StatusBanner.Level.ERROR, str(res["error"]))

	confirm_requested.emit(
		"Remove '%s'?" % str(proj["name"]),
		"This only removes the entry from Hybrid Hub.\nFiles at %s will NOT be deleted." % str(proj["path"]),
		HubI18n.t("remove"),
		false,
		do_remove
	)


func _on_change_project_version(project_id: String, engine_id: String) -> void:
	if _manager == null:
		return
	var proj := _manager.get_by_id(project_id)
	var plan := _manager.analyze_project_upgrade(project_id, engine_id)
	if bool(plan.get("ok", false)) and bool(plan.get("is_upgrade", false)):
		_on_upgrade_project(proj, engine_id)
		return
	var res := _manager.assign_engine_version(project_id, engine_id)
	if bool(res["ok"]):
		var p := _manager.get_by_id(project_id)
		status_requested.emit(StatusBanner.Level.SUCCESS, "'%s' -> %s" % [str(p.get("name", "")), str(p.get("engine_display", ""))])
	else:
		status_requested.emit(StatusBanner.Level.ERROR, str(res["error"]))


func _on_upgrade_project(proj: Dictionary, target_engine_id: String) -> void:
	if _manager == null or proj.is_empty():
		return
	var pid := str(proj["id"])
	var plan := _manager.analyze_project_upgrade(pid, target_engine_id)
	if not bool(plan.get("ok", false)):
		status_requested.emit(StatusBanner.Level.ERROR, str(plan.get("error", "Upgrade analysis failed.")))
		refresh_list()
		return

	var target_name := str(plan.get("target_name", ""))
	var from_ver := str(plan.get("from_version", ""))
	var target_ver := str(plan.get("target_version", ""))
	var lines: Array[String] = [
		"Se actualizará '%s' de v%s → v%s (%s)." % [str(proj["name"]), from_ver if not from_ver.is_empty() else "?", target_ver, target_name],
		"Se creará automáticamente una copia de seguridad en .hybrid/backups/ antes de cambiar archivos.\n",
		"Acciones de migración:",
	]
	for ch in plan.get("changes", []):
		lines.append("• %s" % str(ch))
	var warns: Array = plan.get("warnings", [])
	if not warns.is_empty():
		lines.append("\nAvisos detectados:")
		for w in warns:
			lines.append("! %s" % str(w))

	var do_upgrade := func() -> void:
		status_requested.emit(StatusBanner.Level.INFO, "Actualizando '%s' a %s..." % [str(proj["name"]), target_name])
		var res := _manager.upgrade_project_to_engine(pid, target_engine_id, true)
		if bool(res["ok"]):
			var n_changes: int = (res.get("applied_changes", []) as Array).size()
			var imp_note := "Verificado con --import OK." if bool(res.get("import_ok", false)) else "Migrado con avisos (ver .hybrid/last_upgrade_report.json)."
			status_requested.emit(
				StatusBanner.Level.SUCCESS,
				"'%s' actualizado a %s (%d cambios, backup guardado). %s" % [str(proj["name"]), target_name, n_changes, imp_note]
			)
		else:
			status_requested.emit(StatusBanner.Level.ERROR, str(res["error"]))
			refresh_list()

	confirm_requested.emit(
		"Actualizar proyecto a %s" % target_name,
		"\n".join(lines),
		"Actualizar proyecto",
		false,
		do_upgrade
	)


func _on_delete_project(proj: Dictionary) -> void:
	if _manager == null:
		return
	var pid := str(proj["id"])
	var do_delete := func() -> void:
		var res := _manager.delete_project(pid)
		if bool(res["ok"]):
			status_requested.emit(StatusBanner.Level.INFO, "Deleted '%s' (moved to Recycle Bin)." % proj["name"])
		else:
			status_requested.emit(StatusBanner.Level.ERROR, str(res["error"]))

	confirm_requested.emit(
		"%s '%s'?" % [HubI18n.t("delete"), str(proj["name"])],
		"The project folder will be moved to the Recycle Bin and removed from Hybrid Hub:\n%s" % str(proj["path"]),
		HubI18n.t("delete"),
		true,
		do_delete
	)
