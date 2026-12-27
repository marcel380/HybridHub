class_name MainWindow
extends Control

## Root window shell for Hybrid Hub: sidebar navigation, adaptive layout,
## loading states, error banner, confirmation modal, and local settings sync.

const SIDEBAR_EXPANDED_WIDTH := 236
const SIDEBAR_COMPACT_WIDTH := 76

const NAV_ITEMS := [
	{"id": "projects", "title": "Projects", "glyph": "P", "shortcut": "Ctrl+1"},
	{"id": "installs", "title": "Installs", "glyph": "I", "shortcut": "Ctrl+2"},
	{"id": "templates", "title": "Templates", "glyph": "T", "shortcut": "Ctrl+3"},
	{"id": "downloads", "title": "Downloads", "glyph": "D", "shortcut": "Ctrl+4"},
	{"id": "settings", "title": "Settings", "glyph": "S", "shortcut": "Ctrl+5"},
]

var _sidebar: PanelContainer
var _brand_text_box: VBoxContainer
var _footer_meta_label: Label
var _collapse_btn: Button
var _header_title: Label
var _header_subtitle: Label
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

var _nav_buttons: Dictionary = {}
var _sections: Dictionary = {}
var _active_section_id: String = ""
var _refresh_timer: Timer
var _is_refreshing: bool = false


func _ready() -> void:
	theme = HubTheme.build()
	set_anchors_preset(Control.PRESET_FULL_RECT)

	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_title("Hybrid Hub — Hybrid Engine")
		DisplayServer.window_set_min_size(Vector2i(960, 620))

	_version_manager = EngineVersionManager.new()
	add_child(_version_manager)

	_project_manager = ProjectManager.new()
	_project_manager.bind_version_manager(_version_manager)
	add_child(_project_manager)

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
		start_section = str(cfg.get_value("last_section", "projects"))
	select_section(start_section)


func _build_shell() -> void:
	var bg := ColorRect.new()
	bg.color = HubTheme.COLOR_BG_APP
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root_split := HBoxContainer.new()
	root_split.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_split.add_theme_constant_override("separation", 0)
	add_child(root_split)

	# --- Sidebar ---
	_sidebar = PanelContainer.new()
	_sidebar.custom_minimum_size = Vector2(SIDEBAR_EXPANDED_WIDTH, 0)
	_sidebar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sidebar_box := HubTheme.make_box(HubTheme.COLOR_BG_SIDEBAR, HubTheme.COLOR_BORDER, 0, 14, 18, 0)
	sidebar_box.border_width_right = 1
	_sidebar.add_theme_stylebox_override("panel", sidebar_box)
	root_split.add_child(_sidebar)

	var side_vbox := VBoxContainer.new()
	side_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_vbox.add_theme_constant_override("separation", 16)
	_sidebar.add_child(side_vbox)

	# Brand header with Hybrid Hub SVG logo
	var brand_row := HBoxContainer.new()
	brand_row.add_theme_constant_override("separation", 12)
	brand_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	side_vbox.add_child(brand_row)

	var logo := TextureRect.new()
	logo.texture = _load_logo_texture()
	logo.custom_minimum_size = Vector2(38, 38)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	brand_row.add_child(logo)

	_brand_text_box = VBoxContainer.new()
	_brand_text_box.add_theme_constant_override("separation", 1)
	_brand_text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand_row.add_child(_brand_text_box)

	var brand_title := Label.new()
	brand_title.text = "HYBRID HUB"
	brand_title.add_theme_font_size_override("font_size", 15)
	brand_title.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_PRIMARY)
	_brand_text_box.add_child(brand_title)

	var brand_ver := Label.new()
	brand_ver.text = "v0.1.0  •  Godot 4.8"
	brand_ver.add_theme_font_size_override("font_size", 11)
	brand_ver.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
	_brand_text_box.add_child(brand_ver)

	side_vbox.add_child(HSeparator.new())

	# Navigation items
	var nav_list := VBoxContainer.new()
	nav_list.add_theme_constant_override("separation", 6)
	nav_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_vbox.add_child(nav_list)

	for item in NAV_ITEMS:
		var nav_btn := SidebarNavItem.new()
		nav_btn.setup(item["id"], item["title"], item["glyph"], item["shortcut"])
		nav_btn.nav_selected.connect(select_section)
		nav_list.add_child(nav_btn)
		_nav_buttons[item["id"]] = nav_btn

	side_vbox.add_child(HSeparator.new())

	# Sidebar footer
	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 8)
	side_vbox.add_child(footer_row)

	_footer_meta_label = Label.new()
	_footer_meta_label.text = "Windows x64"
	_footer_meta_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer_meta_label.add_theme_font_size_override("font_size", 12)
	_footer_meta_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
	footer_row.add_child(_footer_meta_label)

	_collapse_btn = Button.new()
	_collapse_btn.text = "<<"
	_collapse_btn.tooltip_text = "Toggle compact sidebar"
	_collapse_btn.theme_type_variation = &"GhostButton"
	_collapse_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_collapse_btn.pressed.connect(_on_toggle_sidebar_pressed)
	footer_row.add_child(_collapse_btn)

	# --- Main Content Area ---
	var main_margin := MarginContainer.new()
	main_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_margin.add_theme_constant_override("margin_left", 28)
	main_margin.add_theme_constant_override("margin_right", 28)
	main_margin.add_theme_constant_override("margin_top", 22)
	main_margin.add_theme_constant_override("margin_bottom", 22)
	root_split.add_child(main_margin)

	var main_vbox := VBoxContainer.new()
	main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_theme_constant_override("separation", 16)
	main_margin.add_child(main_vbox)

	# Top header bar
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 12)
	main_vbox.add_child(header_row)

	var titles_box := VBoxContainer.new()
	titles_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles_box.add_theme_constant_override("separation", 2)
	header_row.add_child(titles_box)

	_header_title = Label.new()
	_header_title.add_theme_font_size_override("font_size", 24)
	_header_title.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_PRIMARY)
	titles_box.add_child(_header_title)

	_header_subtitle = Label.new()
	_header_subtitle.add_theme_font_size_override("font_size", 13)
	_header_subtitle.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	titles_box.add_child(_header_subtitle)

	_refresh_btn = Button.new()
	_refresh_btn.text = "Refresh"
	_refresh_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_refresh_btn.pressed.connect(trigger_loading_refresh)
	header_row.add_child(_refresh_btn)

	main_vbox.add_child(HSeparator.new())

	# Global status/error/loading banner
	_status_banner = StatusBanner.new()
	main_vbox.add_child(_status_banner)

	# Section host
	_content_host = MarginContainer.new()
	_content_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vbox.add_child(_content_host)

	# Global overlays
	_info_modal = HubInfoModal.new()
	add_child(_info_modal)

	_register_modal = RegisterBuildModal.new()
	_register_modal.build_submitted.connect(_on_register_build_submitted)
	add_child(_register_modal)

	_new_project_wizard = NewProjectWizard.new()
	_new_project_wizard.bind_managers(_project_manager, _version_manager)
	_new_project_wizard.navigate_requested.connect(select_section)
	_new_project_wizard.status_requested.connect(show_status)
	_new_project_wizard.project_created.connect(func(_p: Dictionary) -> void:
		select_section("projects")
	)
	add_child(_new_project_wizard)

	_import_project_modal = ImportProjectModal.new()
	_import_project_modal.bind_managers(_project_manager, _version_manager)
	_import_project_modal.project_imported.connect(func(proj: Dictionary) -> void:
		show_status(StatusBanner.Level.SUCCESS, "Imported '%s' (original files untouched)." % str(proj["name"]))
		select_section("projects")
	)
	add_child(_import_project_modal)

	_confirm_dialog = HubConfirmDialog.new()
	add_child(_confirm_dialog)


func _build_sections() -> void:
	var projects_view := ProjectsView.new()
	projects_view.bind_manager(_project_manager)
	var installs_view := InstallsView.new()
	installs_view.bind_manager(_version_manager)
	var templates_view := TemplatesView.new()
	templates_view.bind_manager(_project_manager)
	var downloads_view := DownloadsView.new()
	downloads_view.bind_manager(_version_manager)

	var views: Array[Control] = [
		projects_view,
		installs_view,
		templates_view,
		downloads_view,
		SettingsView.new(),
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
		if view.has_signal("use_template_requested"):
			view.connect("use_template_requested", open_new_project_wizard)


func select_section(section_id: String) -> void:
	if not _sections.has(section_id):
		show_status(StatusBanner.Level.ERROR, "Unknown section requested: %s" % section_id)
		return

	_active_section_id = section_id
	for id in _sections:
		var view: Control = _sections[id]
		view.visible = (id == section_id)

	for id in _nav_buttons:
		var btn: SidebarNavItem = _nav_buttons[id]
		btn.set_active(id == section_id)

	var active_view: Control = _sections[section_id]
	_header_title.text = str(active_view.get("SECTION_TITLE"))
	_header_subtitle.text = str(active_view.get("SECTION_SUBTITLE"))
	_refresh_btn.visible = active_view.has_method("set_loading")

	if active_view.has_method("on_activated"):
		active_view.call("on_activated")

	HubConfigStore.instance().set_last_section(section_id)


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


func open_confirmation(
	title: String,
	body: String,
	confirm_label: String = "Confirm",
	destructive: bool = false,
	on_confirm: Callable = Callable()
) -> void:
	_confirm_dialog.open_dialog(title, body, confirm_label, destructive, on_confirm)


func get_confirm_dialog() -> HubConfirmDialog:
	return _confirm_dialog


func get_version_manager() -> EngineVersionManager:
	return _version_manager


func get_project_manager() -> ProjectManager:
	return _project_manager


func get_new_project_wizard() -> NewProjectWizard:
	return _new_project_wizard


func get_import_project_modal() -> ImportProjectModal:
	return _import_project_modal


func open_new_project_wizard(preselected_template_id: String = "") -> void:
	_new_project_wizard.open_wizard(preselected_template_id)


func open_import_project_modal() -> void:
	_import_project_modal.open_modal()


func get_info_modal() -> HubInfoModal:
	return _info_modal


func get_register_modal() -> RegisterBuildModal:
	return _register_modal


func open_info_modal(
	title: String,
	meta: String,
	body: String,
	action_label: String = "",
	on_action: Callable = Callable()
) -> void:
	_info_modal.open_info(title, meta, body, action_label, on_action)


func open_register_modal(source_kind: String = "local_dev") -> void:
	_register_modal.open_for_mode(source_kind)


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


func trigger_loading_refresh(duration_sec: float = 0.65) -> void:
	var active_view: Control = _sections.get(_active_section_id, null)
	if active_view == null or not active_view.has_method("set_loading"):
		return
	_is_refreshing = true
	_refresh_btn.disabled = true
	active_view.call("set_loading", true)
	show_status(StatusBanner.Level.LOADING, "Refreshing %s..." % _header_title.text)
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
	var next_compact := not bool(cfg.get_value("compact_sidebar", false))
	cfg.save_settings({"compact_sidebar": next_compact})


func _apply_sidebar_mode(compact: bool) -> void:
	_sidebar.custom_minimum_size.x = SIDEBAR_COMPACT_WIDTH if compact else SIDEBAR_EXPANDED_WIDTH
	_brand_text_box.visible = not compact
	_footer_meta_label.visible = not compact
	_collapse_btn.text = ">>" if compact else "<<"
	for id in _nav_buttons:
		var btn: SidebarNavItem = _nav_buttons[id]
		btn.set_compact(compact)


func _on_settings_changed(settings: Dictionary) -> void:
	_apply_sidebar_mode(bool(settings.get("compact_sidebar", false)))
	var active_view: Control = _sections.get(_active_section_id, null)
	if active_view and active_view.has_method("on_activated") and _active_section_id != "settings":
		active_view.call("on_activated")


func _on_settings_error(message: String) -> void:
	show_status(StatusBanner.Level.ERROR, message)


func _unhandled_input(event: InputEvent) -> void:
	if _confirm_dialog.visible or _info_modal.visible or _register_modal.visible or _new_project_wizard.visible or _import_project_modal.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.ctrl_pressed:
		match event.keycode:
			KEY_1:
				select_section("projects")
			KEY_2:
				select_section("installs")
			KEY_3:
				select_section("templates")
			KEY_4:
				select_section("downloads")
			KEY_5:
				select_section("settings")


func _load_logo_texture() -> Texture2D:
	# Works both before and after .import cache is generated.
	var res := load("res://assets/icons/hybrid_logo.svg")
	if res is Texture2D:
		return res
	var img := Image.new()
	var svg_bytes := FileAccess.get_file_as_bytes("res://assets/icons/hybrid_logo.svg")
	if not svg_bytes.is_empty() and img.load_svg_from_buffer(svg_bytes, 1.0) == OK:
		return ImageTexture.create_from_image(img)
	return null
