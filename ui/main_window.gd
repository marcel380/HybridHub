class_name MainWindow
extends Control

## Ultra-simple, neutral graphite desktop shell for Hybrid Hub.
## 4 clean sidebar sections (Projects, Installs, Downloads, Settings).
## Templates appear exclusively inside the New Project window.

const SIDEBAR_EXPANDED_WIDTH := 220
const SIDEBAR_COMPACT_WIDTH := 58

const NAV_GROUPS := [
	{"group_key": "grp_workspace", "items": [
		{"id": "projects", "key": "nav_projects", "icon": "projects", "shortcut": "Ctrl+1"},
		{"id": "team", "key": "nav_team", "icon": "team", "shortcut": "Ctrl+2"},
		{"id": "activity", "key": "nav_activity", "icon": "activity", "shortcut": "Ctrl+3"},
		{"id": "tasks", "key": "nav_tasks", "icon": "tasks", "shortcut": "Ctrl+4"},
	]},
	{"group_key": "grp_engine", "items": [
		{"id": "installs", "key": "nav_installs", "icon": "installs", "shortcut": "Ctrl+5"},
		{"id": "templates", "key": "nav_templates", "icon": "templates", "shortcut": "Ctrl+6"},
		{"id": "downloads", "key": "nav_downloads", "icon": "downloads", "shortcut": "Ctrl+7"},
	]},
	{"group_key": "grp_general", "items": [
		{"id": "settings", "key": "nav_settings", "icon": "settings", "shortcut": "Ctrl+,"},
		{"id": "account", "key": "nav_account", "icon": "account", "shortcut": ""},
		{"id": "help", "key": "nav_help", "icon": "help", "shortcut": ""},
	]},
]

var _group_labels: Array[Dictionary] = []

var _app_bg: ColorRect
var _sidebar: PanelContainer
var _brand_text_box: VBoxContainer
var _collapse_btn: Button
var _header_title: Label
var _refresh_btn: Button
var _status_banner: StatusBanner
var _content_host: Control
var _confirm_dialog: HubConfirmDialog
var _info_modal: HubInfoModal
var _register_modal: RegisterBuildModal
var _new_project_wizard: NewProjectWizard
var _import_project_modal: ImportProjectModal
var _version_manager: EngineVersionManager
var _project_manager: ProjectManager
var _team_client: HybridTeamClient
var _hub_updater: HubUpdater
var _team_status_btn: Button
var _update_hub_btn: Button

var _nav_buttons: Dictionary = {}
var _sections: Dictionary = {}
var _active_section_id: String = ""
var _refresh_timer: Timer
var _is_refreshing: bool = false
var _last_focus_before_modal: Control = null


func _ready() -> void:
	theme = HubTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_title("Hybrid Hub")
		DisplayServer.window_set_min_size(Vector2i(920, 580))

	_version_manager = EngineVersionManager.new()
	add_child(_version_manager)

	_project_manager = ProjectManager.new()
	_project_manager.bind_version_manager(_version_manager)
	add_child(_project_manager)

	_team_client = HybridTeamClient.new()
	add_child(_team_client)
	_team_client.connection_changed.connect(_on_team_connection_changed)
	_team_client.conflict_detected.connect(func(pname: String, files: Array[String]) -> void:
		show_status(StatusBanner.Level.WARNING, "Conflicto en '%s': %s" % [pname, ", ".join(files)])
	)

	_hub_updater = HubUpdater.new()
	add_child(_hub_updater)
	_hub_updater.update_available.connect(_on_hub_update_available)
	_hub_updater.update_progress.connect(func(_st: String, msg: String) -> void:
		show_status(StatusBanner.Level.LOADING, msg)
	)
	_hub_updater.update_failed.connect(func(msg: String) -> void:
		show_status(StatusBanner.Level.ERROR, msg)
	)

	_build_shell()
	_build_sections()

	_refresh_timer = Timer.new()
	_refresh_timer.one_shot = true
	_refresh_timer.timeout.connect(_on_refresh_finished)
	add_child(_refresh_timer)

	var cfg := HubConfigStore.instance()
	cfg.settings_changed.connect(_on_settings_changed)
	cfg.settings_error.connect(_on_settings_error)

	_apply_sidebar_mode(bool(cfg.get_value("compact_sidebar", false)))

	var start_section := "projects"
	if bool(cfg.get_value("remember_last_section", true)):
		var saved := str(cfg.get_value("last_section", "projects"))
		if _sections.has(saved):
			start_section = saved
	select_section(start_section)

	if DisplayServer.get_name() != "headless":
		_hub_updater.check_for_updates()


func _build_shell() -> void:
	_app_bg = ColorRect.new()
	_app_bg.color = HubTheme.COLOR_BG_APP
	_app_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_app_bg)

	var root_split := HBoxContainer.new()
	root_split.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_split.add_theme_constant_override("separation", 0)
	add_child(root_split)

	# --- Minimalist Left Sidebar ---
	_sidebar = PanelContainer.new()
	_sidebar.custom_minimum_size = Vector2(SIDEBAR_EXPANDED_WIDTH, 0)
	_sidebar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_apply_sidebar_panel_style()
	root_split.add_child(_sidebar)

	var side_vbox := VBoxContainer.new()
	side_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_vbox.add_theme_constant_override("separation", 12)
	_sidebar.add_child(side_vbox)

	# Brand header with Hybrid Hub identity logo
	var brand_row := HBoxContainer.new()
	brand_row.add_theme_constant_override("separation", 10)
	side_vbox.add_child(brand_row)

	var logo := TextureRect.new()
	logo.texture = HubIcons.get_icon("brand_logo", HubTheme.NOIR_SILVER)
	logo.custom_minimum_size = Vector2(28, 28)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	brand_row.add_child(logo)

	_brand_text_box = VBoxContainer.new()
	_brand_text_box.add_theme_constant_override("separation", 0)
	_brand_text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand_row.add_child(_brand_text_box)

	var brand_title := Label.new()
	brand_title.text = "Hybrid Hub"
	brand_title.add_theme_font_size_override("font_size", 14)
	_brand_text_box.add_child(brand_title)

	var brand_ver := Label.new()
	brand_ver.text = "v" + HubUpdater.get_current_version()
	brand_ver.add_theme_font_size_override("font_size", 11)
	brand_ver.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
	_brand_text_box.add_child(brand_ver)

	side_vbox.add_child(HSeparator.new())

	# Grouped 3-Zone Navigation (WORKSPACE / ENGINE / GENERAL)
	var nav_scroll := ScrollContainer.new()
	nav_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_vbox.add_child(nav_scroll)

	var nav_list := VBoxContainer.new()
	nav_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_list.add_theme_constant_override("separation", 3)
	nav_scroll.add_child(nav_list)

	for g_idx in NAV_GROUPS.size():
		var grp: Dictionary = NAV_GROUPS[g_idx]
		if g_idx > 0:
			var spacer := Control.new()
			spacer.custom_minimum_size = Vector2(0, 8)
			nav_list.add_child(spacer)
		var gl := Label.new()
		gl.text = HubI18n.t(str(grp["group_key"]))
		gl.add_theme_font_size_override("font_size", 10)
		gl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
		nav_list.add_child(gl)
		_group_labels.append({"label": gl, "key": str(grp["group_key"])})

		for item in grp["items"]:
			var nav_btn := SidebarNavItem.new()
			nav_btn.setup(item["id"], HubI18n.t(item["key"]), item["icon"], item["shortcut"])
			nav_btn.nav_selected.connect(select_section)
			nav_list.add_child(nav_btn)
			_nav_buttons[item["id"]] = nav_btn

	# Sidebar Footer: Hybrid Team Connection Status Pill + Collapse Toggle
	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 6)
	side_vbox.add_child(footer_row)

	_team_status_btn = Button.new()
	_team_status_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_team_status_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_team_status_btn.text = "Team: LOCAL"
	_team_status_btn.tooltip_text = "Estado de conexión de Hybrid Team (clic para abrir)"
	_team_status_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_team_status_btn.pressed.connect(func() -> void: select_section("team"))
	footer_row.add_child(_team_status_btn)

	_collapse_btn = Button.new()
	_collapse_btn.theme_type_variation = &"IconButton"
	_collapse_btn.tooltip_text = "Compact sidebar"
	_collapse_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_collapse_btn.pressed.connect(_on_toggle_sidebar_pressed)
	footer_row.add_child(_collapse_btn)

	# --- Main Content Panel ---
	var main_margin := MarginContainer.new()
	main_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_margin.add_theme_constant_override("margin_left", 24)
	main_margin.add_theme_constant_override("margin_right", 24)
	main_margin.add_theme_constant_override("margin_top", 18)
	main_margin.add_theme_constant_override("margin_bottom", 18)
	root_split.add_child(main_margin)

	var main_vbox := VBoxContainer.new()
	main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_theme_constant_override("separation", 12)
	main_margin.add_child(main_vbox)

	# Clean Compact Header Bar
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	main_vbox.add_child(header_row)

	_header_title = Label.new()
	_header_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_title.add_theme_font_size_override("font_size", 20)
	header_row.add_child(_header_title)

	_update_hub_btn = Button.new()
	_update_hub_btn.visible = false
	_update_hub_btn.theme_type_variation = &"PrimaryButton"
	_update_hub_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_update_hub_btn.pressed.connect(_on_update_hub_pressed)
	header_row.add_child(_update_hub_btn)

	_refresh_btn = Button.new()
	_refresh_btn.theme_type_variation = &"IconButton"
	_refresh_btn.icon = HubIcons.get_icon("refresh", HubTheme.COLOR_TEXT_SECONDARY)
	_refresh_btn.tooltip_text = HubI18n.t("refresh")
	_refresh_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_refresh_btn.pressed.connect(trigger_loading_refresh)
	header_row.add_child(_refresh_btn)

	main_vbox.add_child(HSeparator.new())

	_status_banner = StatusBanner.new()
	main_vbox.add_child(_status_banner)

	_content_host = MarginContainer.new()
	_content_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(_content_host)

	# Global Modals (restore focus when closed)
	_info_modal = HubInfoModal.new()
	_info_modal.closed.connect(_restore_modal_focus)
	add_child(_info_modal)

	_register_modal = RegisterBuildModal.new()
	_register_modal.build_submitted.connect(_on_register_build_submitted)
	_register_modal.cancelled.connect(_restore_modal_focus)
	add_child(_register_modal)

	_new_project_wizard = NewProjectWizard.new()
	_new_project_wizard.bind_managers(_project_manager, _version_manager)
	_new_project_wizard.navigate_requested.connect(select_section)
	_new_project_wizard.status_requested.connect(show_status)
	_new_project_wizard.closed.connect(_restore_modal_focus)
	_new_project_wizard.project_created.connect(func(p: Dictionary) -> void:
		if _team_client != null:
			_team_client.record_activity("PROJECT", "Proyecto creado: '%s'" % str(p.get("name", "")))
		select_section("projects")
	)
	add_child(_new_project_wizard)

	_import_project_modal = ImportProjectModal.new()
	_import_project_modal.bind_managers(_project_manager, _version_manager)
	_import_project_modal.cancelled.connect(_restore_modal_focus)
	_import_project_modal.project_imported.connect(func(proj: Dictionary) -> void:
		show_status(StatusBanner.Level.SUCCESS, "Imported '%s' (original files untouched)." % str(proj["name"]))
		select_section("projects")
		_restore_modal_focus()
	)
	add_child(_import_project_modal)

	_confirm_dialog = HubConfirmDialog.new()
	_confirm_dialog.cancelled.connect(_restore_modal_focus)
	_confirm_dialog.confirmed.connect(_restore_modal_focus)
	add_child(_confirm_dialog)


func _build_sections() -> void:
	var projects_view := ProjectsView.new()
	projects_view.bind_manager(_project_manager, _version_manager)
	var team_view := TeamView.new()
	team_view.bind_managers(_project_manager, _team_client)
	var activity_view := ActivityView.new()
	activity_view.bind_managers(_project_manager, _version_manager, _team_client)
	var tasks_view := TasksView.new()
	tasks_view.bind_manager(_project_manager, _team_client)
	var installs_view := InstallsView.new()
	installs_view.bind_manager(_version_manager)
	var templates_view := TemplatesView.new()
	templates_view.bind_manager(_project_manager)
	templates_view.new_project_with_template_requested.connect(open_new_project_wizard)
	var downloads_view := DownloadsView.new()
	downloads_view.bind_manager(_version_manager)

	var help_view := HelpView.new()
	help_view.bind_updater(_hub_updater)

	var views: Array[Control] = [
		projects_view,
		team_view,
		activity_view,
		tasks_view,
		installs_view,
		templates_view,
		downloads_view,
		SettingsView.new(),
		AccountView.new(),
		help_view,
	]
	for view in views:
		view.visible = false
		_content_host.add_child(view)
		var id: String = view.get("SECTION_ID")
		_sections[id] = view
		if view.has_signal("status_requested"):
			view.connect("status_requested", show_status)
		if view.has_signal("confirm_requested"):
			view.connect("confirm_requested", open_confirmation)
		if view.has_signal("info_modal_requested"):
			view.connect("info_modal_requested", open_info_modal)
		if view.has_signal("register_modal_requested"):
			view.connect("register_modal_requested", open_register_modal)
		if view.has_signal("navigate_requested"):
			view.connect("navigate_requested", select_section)
		if view.has_signal("new_project_requested"):
			view.connect("new_project_requested", open_new_project_wizard)
		if view.has_signal("import_project_requested"):
			view.connect("import_project_requested", open_import_project_modal)


func select_section(section_id: String) -> void:
	if not _sections.has(section_id):
		show_status(StatusBanner.Level.ERROR, "Unknown section: %s" % section_id)
		return

	_active_section_id = section_id
	if _status_banner.visible and _status_banner.get_level() != StatusBanner.Level.LOADING:
		_status_banner.hide_banner()
	for id in _sections:
		(_sections[id] as Control).visible = (id == section_id)

	for id in _nav_buttons:
		(_nav_buttons[id] as SidebarNavItem).set_active(id == section_id)

	var active_view: Control = _sections[section_id]
	_header_title.text = str(active_view.call("get_section_title")) if active_view.has_method("get_section_title") else section_id.capitalize()
	_refresh_btn.visible = active_view.has_method("set_loading")

	if active_view.has_method("on_activated"):
		active_view.call("on_activated")

	if DisplayServer.get_name() != "headless":
		active_view.modulate.a = 0.0
		create_tween().tween_property(active_view, "modulate:a", 1.0, 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	HubConfigStore.instance().set_last_section(section_id)


func get_team_client() -> HybridTeamClient:
	return _team_client


func get_hub_updater() -> HubUpdater:
	return _hub_updater


func _on_hub_update_available(info: Dictionary) -> void:
	if _update_hub_btn != null:
		_update_hub_btn.text = "Actualizar Hub v%s" % str(info.get("version", ""))
		_update_hub_btn.visible = true


func _on_update_hub_pressed() -> void:
	var info: Dictionary = _hub_updater.get_available_update()
	if info.is_empty():
		return
	var ver := str(info.get("version", ""))
	open_confirmation(
		"Actualizar Hybrid Hub a v%s" % ver,
		"Se descargará Hybrid Hub v%s desde GitHub (SHA-256 verificado) y se reiniciará la app.\nTus proyectos y versiones del motor NO se borrarán." % ver,
		"Actualizar ahora",
		false,
		func() -> void:
			_hub_updater.download_and_apply_update(info)
	)


func _on_team_connection_changed(label: String, detail: String) -> void:
	if _team_status_btn != null:
		_team_status_btn.text = "Team: " + label
		_team_status_btn.tooltip_text = detail


func get_active_section_id() -> String:
	return _active_section_id


func get_section_view(section_id: String) -> Control:
	return _sections.get(section_id, null)


func show_status(level: int, message: String) -> void:
	_status_banner.show_message(level as StatusBanner.Level, message)


func hide_status() -> void:
	_status_banner.hide_banner()


func get_status_banner() -> StatusBanner:
	return _status_banner


func open_confirmation(title: String, body: String, confirm_label: String = "Confirm", destructive: bool = false, on_confirm: Callable = Callable()) -> void:
	_remember_focus()
	_confirm_dialog.open_dialog(title, body, confirm_label, destructive, on_confirm)


func get_confirm_dialog() -> HubConfirmDialog:
	return _confirm_dialog


func get_version_manager() -> EngineVersionManager:
	return _version_manager


func get_project_manager() -> ProjectManager:
	return _project_manager


func get_info_modal() -> HubInfoModal:
	return _info_modal


func get_register_modal() -> RegisterBuildModal:
	return _register_modal


func get_new_project_wizard() -> NewProjectWizard:
	return _new_project_wizard


func get_import_project_modal() -> ImportProjectModal:
	return _import_project_modal


func open_info_modal(title: String, meta: String, body: String, action_label: String = "", on_action: Callable = Callable()) -> void:
	_remember_focus()
	_info_modal.open_info(title, meta, body, action_label, on_action)


func open_register_modal(source_kind: String = "local_dev") -> void:
	_remember_focus()
	_register_modal.open_for_mode(source_kind)


func open_new_project_wizard(preselected_template_id: String = "") -> void:
	_remember_focus()
	_new_project_wizard.open_wizard(preselected_template_id)


func open_import_project_modal() -> void:
	_remember_focus()
	_import_project_modal.open_modal()


func _on_register_build_submitted(payload: Dictionary) -> void:
	var res := _version_manager.register_local_dev_build(
		str(payload.get("name", "")),
		str(payload.get("version", "")),
		str(payload.get("channel", "Dev")),
		str(payload.get("executable_path", "")),
		str(payload.get("source_kind", "local_dev")),
		str(payload.get("release_notes", ""))
	)
	if bool(res["ok"]):
		_register_modal.close_modal()
		var entry: Dictionary = res["entry"]
		show_status(StatusBanner.Level.SUCCESS, "Registered %s (v%s)." % [entry["name"], entry["version"]])
	else:
		_register_modal.set_error(str(res["error"]))


func trigger_loading_refresh(duration_sec: float = 0.5) -> void:
	var active_view: Control = _sections.get(_active_section_id, null)
	if active_view == null or not active_view.has_method("set_loading"):
		return
	_is_refreshing = true
	_refresh_btn.disabled = true
	active_view.call("set_loading", true)
	show_status(StatusBanner.Level.LOADING, HubI18n.t("refresh") + "...")
	_refresh_timer.start(duration_sec)


func is_refreshing() -> bool:
	return _is_refreshing


func _on_refresh_finished() -> void:
	_is_refreshing = false
	_refresh_btn.disabled = false
	for id in _sections:
		var view: Control = _sections[id]
		if view.has_method("set_loading"):
			view.call("set_loading", false)
	if _status_banner.visible and _status_banner.get_level() == StatusBanner.Level.LOADING:
		_status_banner.hide_banner()


func _on_toggle_sidebar_pressed() -> void:
	var cfg := HubConfigStore.instance()
	cfg.save_settings({"compact_sidebar": not bool(cfg.get_value("compact_sidebar", false))})


func _apply_sidebar_panel_style() -> void:
	var box := HubTheme.make_box(HubTheme.COLOR_BG_SIDEBAR, HubTheme.COLOR_BORDER, 0, 10, 14, 0)
	box.border_width_right = 1
	_sidebar.add_theme_stylebox_override("panel", box)


func _apply_sidebar_mode(compact: bool) -> void:
	_sidebar.custom_minimum_size.x = SIDEBAR_COMPACT_WIDTH if compact else SIDEBAR_EXPANDED_WIDTH
	_brand_text_box.visible = not compact
	if _team_status_btn != null:
		_team_status_btn.visible = not compact
	_collapse_btn.text = ""
	_collapse_btn.icon = HubIcons.get_icon("expand" if compact else "collapse", HubTheme.COLOR_TEXT_SECONDARY)
	for gl_item in _group_labels:
		(gl_item["label"] as Label).visible = not compact
	for id in _nav_buttons:
		(_nav_buttons[id] as SidebarNavItem).set_compact(compact)


func _on_settings_changed(settings: Dictionary) -> void:
	theme = HubTheme.build(str(settings.get("theme_name", "Noir Monochrome")))
	layout_direction = Control.LAYOUT_DIRECTION_RTL if HubI18n.is_rtl(str(settings.get("language", "es"))) else Control.LAYOUT_DIRECTION_LTR
	_app_bg.color = HubTheme.COLOR_BG_APP
	_apply_sidebar_panel_style()
	_apply_sidebar_mode(bool(settings.get("compact_sidebar", false)))

	for gl_item in _group_labels:
		var gl: Label = gl_item["label"]
		gl.text = HubI18n.t(str(gl_item["key"]))
		gl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
	for grp in NAV_GROUPS:
		for item in grp["items"]:
			var btn: SidebarNavItem = _nav_buttons[item["id"]]
			btn.set_label(HubI18n.t(item["key"]))
			btn.refresh_theme()

	_refresh_btn.icon = HubIcons.get_icon("refresh", HubTheme.COLOR_TEXT_SECONDARY)
	_refresh_btn.tooltip_text = HubI18n.t("refresh")
	for sec_id in _sections:
		var view: Control = _sections[sec_id]
		if view.has_method("apply_locale"):
			view.call("apply_locale")
	if _new_project_wizard != null and _new_project_wizard.has_method("apply_locale"):
		_new_project_wizard.apply_locale()

	var active_view: Control = _sections.get(_active_section_id, null)
	if active_view:
		_header_title.text = str(active_view.call("get_section_title")) if active_view.has_method("get_section_title") else _active_section_id.capitalize()


func _on_settings_error(message: String) -> void:
	show_status(StatusBanner.Level.ERROR, message)


func _remember_focus() -> void:
	var vp := get_viewport()
	_last_focus_before_modal = vp.gui_get_focus_owner() if vp != null else null


func _restore_modal_focus() -> void:
	if _last_focus_before_modal != null and is_instance_valid(_last_focus_before_modal) and _last_focus_before_modal.is_visible_in_tree():
		_last_focus_before_modal.grab_focus()
	_last_focus_before_modal = null


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _confirm_dialog.visible:
			_confirm_dialog.cancel_dialog()
			return
		if _info_modal.visible:
			_info_modal.close_modal()
			return
		if _register_modal.visible:
			_register_modal.close_modal()
			return
		if _new_project_wizard.visible:
			_new_project_wizard.close_wizard()
			return
		if _import_project_modal.visible:
			_import_project_modal.close_modal()
			return
		var tv: TasksView = _sections.get("tasks", null) as TasksView
		if tv != null and tv.has_open_modal():
			tv.close_create_modal()
			return
		var tmv: TeamView = _sections.get("team", null) as TeamView
		if tmv != null and tmv.has_open_modal():
			tmv.close_any_modal()
			return

	if _confirm_dialog.visible or _info_modal.visible or _register_modal.visible or _new_project_wizard.visible or _import_project_modal.visible:
		return
	var cur_tv: TasksView = _sections.get("tasks", null) as TasksView
	var cur_tmv: TeamView = _sections.get("team", null) as TeamView
	if (cur_tv != null and cur_tv.has_open_modal()) or (cur_tmv != null and cur_tmv.has_open_modal()):
		return

	if event is InputEventKey and event.pressed and not event.echo and event.ctrl_pressed:
		match event.keycode:
			KEY_N:
				open_new_project_wizard("")
			KEY_I:
				open_import_project_modal()
			KEY_1:
				select_section("projects")
			KEY_2:
				select_section("team")
			KEY_3:
				select_section("activity")
			KEY_4:
				select_section("tasks")
			KEY_5:
				select_section("installs")
			KEY_6:
				select_section("templates")
			KEY_7:
				select_section("downloads")
			KEY_COMMA:
				select_section("settings")


func _load_logo_texture() -> Texture2D:
	var res := load("res://assets/icons/hybrid_logo.svg")
	if res is Texture2D:
		return res
	var img := Image.new()
	var svg_bytes := FileAccess.get_file_as_bytes("res://assets/icons/hybrid_logo.svg")
	if not svg_bytes.is_empty() and img.load_svg_from_buffer(svg_bytes, 1.0) == OK:
		return ImageTexture.create_from_image(img)
	return null
