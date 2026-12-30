class_name InstallsView
extends VBoxContainer

## Minimalist Engine Version Manager UI using reusable InstallationCard rows.

signal status_requested(level: int, message: String)
signal confirm_requested(title: String, body: String, confirm_label: String, destructive: bool, on_confirm: Callable)
signal info_modal_requested(title: String, meta: String, body: String, action_label: String, on_action: Callable)
signal register_modal_requested(source_kind: String)
signal navigate_requested(section_id: String)

const SECTION_ID := "installs"

var _manager: EngineVersionManager = null
var _active_tab: String = "installed"
var _channel_filter: String = "All"
var _channel_buttons: Dictionary = {}

var _installed_tab_btn: Button
var _available_tab_btn: Button
var _check_updates_btn: Button
var _locate_btn: Button
var _local_btn: Button

var _progress_card: PanelContainer
var _progress_title: Label
var _progress_bar: ProgressBar
var _progress_detail: Label

var _installed_container: VBoxContainer
var _installed_scroll: ScrollContainer
var _installed_list: VBoxContainer
var _installed_empty: EmptyStatePanel

var _available_container: VBoxContainer
var _repo_label: Label
var _open_settings_btn: Button
var _fetch_btn: Button
var _available_scroll: ScrollContainer
var _available_list: VBoxContainer
var _available_empty: EmptyStatePanel


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)

	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	add_child(toolbar)

	_installed_tab_btn = Button.new()
	_installed_tab_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_installed_tab_btn.pressed.connect(func() -> void: set_tab("installed"))
	toolbar.add_child(_installed_tab_btn)

	_available_tab_btn = Button.new()
	_available_tab_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_available_tab_btn.pressed.connect(func() -> void: set_tab("available"))
	toolbar.add_child(_available_tab_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(spacer)

	_check_updates_btn = Button.new()
	_check_updates_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_check_updates_btn.pressed.connect(_on_check_updates_pressed)
	toolbar.add_child(_check_updates_btn)

	_locate_btn = Button.new()
	_locate_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_locate_btn.pressed.connect(func() -> void: register_modal_requested.emit("located"))
	toolbar.add_child(_locate_btn)

	_local_btn = Button.new()
	_local_btn.theme_type_variation = &"PrimaryButton"
	_local_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_local_btn.pressed.connect(func() -> void: register_modal_requested.emit("local_dev"))
	toolbar.add_child(_local_btn)

	# Active install progress bar
	_progress_card = PanelContainer.new()
	_progress_card.visible = false
	_progress_card.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_ELEVATED, HubTheme.COLOR_ACCENT, HubTheme.RADIUS_MD, 14, 10, 1))
	add_child(_progress_card)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 5)
	_progress_card.add_child(pv)

	_progress_title = Label.new()
	pv.add_child(_progress_title)

	_progress_bar = ProgressBar.new()
	_progress_bar.max_value = 100.0
	_progress_bar.custom_minimum_size = Vector2(0, 8)
	_progress_bar.show_percentage = false
	_progress_bar.add_theme_stylebox_override("background", HubTheme.make_box(HubTheme.COLOR_BG_INPUT, HubTheme.COLOR_BORDER, 4, 0, 0, 1))
	_progress_bar.add_theme_stylebox_override("fill", HubTheme.make_box(HubTheme.COLOR_ACCENT, HubTheme.COLOR_ACCENT, 4, 0, 0, 0))
	pv.add_child(_progress_bar)

	_progress_detail = Label.new()
	_progress_detail.add_theme_font_size_override("font_size", 11)
	_progress_detail.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	pv.add_child(_progress_detail)

	# Installed tab
	_installed_container = VBoxContainer.new()
	_installed_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_installed_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_installed_container)

	_installed_scroll = ScrollContainer.new()
	_installed_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_installed_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_installed_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_installed_container.add_child(_installed_scroll)

	_installed_list = VBoxContainer.new()
	_installed_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_installed_list.add_theme_constant_override("separation", 8)
	_installed_scroll.add_child(_installed_list)

	_installed_empty = EmptyStatePanel.new()
	_installed_empty.primary_action_pressed.connect(func() -> void: register_modal_requested.emit("local_dev"))
	_installed_empty.secondary_action_pressed.connect(func() -> void: set_tab("available"))
	_installed_container.add_child(_installed_empty)

	# Available tab
	_available_container = VBoxContainer.new()
	_available_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_available_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_available_container.add_theme_constant_override("separation", 10)
	_available_container.visible = false
	add_child(_available_container)

	var avail_bar := HBoxContainer.new()
	avail_bar.add_theme_constant_override("separation", 8)
	_available_container.add_child(avail_bar)

	for ch in ["All", "Stable", "Beta", "Preview", "Dev"]:
		var cbtn := Button.new()
		cbtn.text = HubI18n.t("all") if ch == "All" else ch
		cbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cbtn.pressed.connect(func() -> void: set_channel_filter(ch))
		avail_bar.add_child(cbtn)
		_channel_buttons[ch] = cbtn

	var asp := Control.new()
	asp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	avail_bar.add_child(asp)

	_repo_label = Label.new()
	_repo_label.add_theme_font_size_override("font_size", 11)
	_repo_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
	avail_bar.add_child(_repo_label)

	_open_settings_btn = Button.new()
	_open_settings_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_open_settings_btn.pressed.connect(func() -> void: navigate_requested.emit("settings"))
	avail_bar.add_child(_open_settings_btn)

	_fetch_btn = Button.new()
	_fetch_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_fetch_btn.pressed.connect(func() -> void:
		if _manager:
			_manager.fetch_available_releases(false)
	)
	avail_bar.add_child(_fetch_btn)

	_available_scroll = ScrollContainer.new()
	_available_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_available_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_available_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_available_container.add_child(_available_scroll)

	_available_list = VBoxContainer.new()
	_available_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_available_list.add_theme_constant_override("separation", 8)
	_available_scroll.add_child(_available_list)

	_available_empty = EmptyStatePanel.new()
	_available_empty.primary_action_pressed.connect(func() -> void: navigate_requested.emit("settings"))
	_available_empty.secondary_action_pressed.connect(func() -> void:
		if _manager:
			_manager.fetch_available_releases(false)
	)
	_available_container.add_child(_available_empty)

	set_channel_filter("All")
	set_tab("installed")
	apply_locale()


func apply_locale() -> void:
	_check_updates_btn.text = HubI18n.t("check_updates")
	_locate_btn.text = HubI18n.t("locate")
	_local_btn.text = HubI18n.t("add_local")
	_open_settings_btn.text = HubI18n.t("configure_github")
	_fetch_btn.text = HubI18n.t("fetch_releases")
	if _channel_buttons.has("All"):
		(_channel_buttons["All"] as Button).text = HubI18n.t("all")
	_installed_empty.configure("installs", HubI18n.t("no_installs_title"), HubI18n.t("no_installs_desc"), HubI18n.t("add_local"), HubI18n.t("available"))
	_available_empty.configure("downloads", HubI18n.t("no_releases_title"), HubI18n.t("no_releases_desc"), HubI18n.t("configure_github"), HubI18n.t("fetch_releases"))
	refresh_views()


func get_section_title() -> String:
	return HubI18n.t("nav_installs")


func bind_manager(manager: EngineVersionManager) -> void:
	_manager = manager
	_manager.installed_changed.connect(func(_items: Array[Dictionary]) -> void: refresh_views())
	_manager.available_changed.connect(func(_items: Array[Dictionary]) -> void: refresh_views())
	_manager.fetch_started.connect(_on_fetch_started)
	_manager.fetch_finished.connect(_on_fetch_finished)
	_manager.install_started.connect(_on_install_started)
	_manager.install_progress.connect(_on_install_progress)
	_manager.install_finished.connect(_on_install_finished)
	_manager.update_check_finished.connect(_on_update_check_finished)
	refresh_views()


func on_activated() -> void:
	apply_locale()
	if _manager != null and _manager.get_installed().is_empty() and not _manager.get_configured_repo_slug().is_empty() and DisplayServer.get_name() != "headless":
		set_tab("available")


func set_tab(tab_id: String) -> void:
	_active_tab = tab_id
	_installed_container.visible = (tab_id == "installed")
	_available_container.visible = (tab_id == "available")
	_installed_tab_btn.theme_type_variation = &"PrimaryButton" if tab_id == "installed" else &""
	_available_tab_btn.theme_type_variation = &"PrimaryButton" if tab_id == "available" else &""
	if tab_id == "available" and _manager != null and _manager.get_available().is_empty() and not _manager.get_configured_repo_slug().is_empty() and not _manager.is_fetching() and DisplayServer.get_name() != "headless":
		_manager.fetch_available_releases(false)


func get_active_tab() -> String:
	return _active_tab


func set_channel_filter(channel: String) -> void:
	_channel_filter = channel
	for ch in _channel_buttons:
		var btn: Button = _channel_buttons[ch]
		btn.theme_type_variation = &"PrimaryButton" if ch == _channel_filter else &""
	refresh_views()


func get_channel_filter() -> String:
	return _channel_filter


func get_visible_available_count() -> int:
	return _available_list.get_child_count()


func set_loading(active: bool, message: String = "Refreshing...") -> void:
	_installed_empty.set_loading(active, message)
	_available_empty.set_loading(active, message)
	if not active:
		refresh_views()


func refresh_views() -> void:
	if _manager == null:
		return

	var installed := _manager.get_installed()
	var available := _manager.get_available()
	_installed_tab_btn.text = "%s (%d)" % [HubI18n.t("installed"), installed.size()]
	_available_tab_btn.text = "%s (%d)" % [HubI18n.t("available"), available.size()]

	_rebuild_installed_list(installed)
	_rebuild_available_list(available)

	var slug := _manager.get_configured_repo_slug()
	_repo_label.text = ("GitHub: " + slug) if not slug.is_empty() else ""


func _rebuild_installed_list(installed: Array[Dictionary]) -> void:
	for child in _installed_list.get_children():
		_installed_list.remove_child(child)
		child.queue_free()

	var has_items := not installed.is_empty()
	_installed_scroll.visible = has_items
	_installed_empty.visible = not has_items

	for item in installed:
		var card := InstallationCard.create_installed(item)
		card.launch_requested.connect(_on_launch_pressed)
		card.set_default_requested.connect(_on_set_default_pressed)
		card.release_notes_requested.connect(_open_release_notes)
		card.uninstall_requested.connect(_on_uninstall_pressed)
		_installed_list.add_child(card)


func _rebuild_available_list(available: Array[Dictionary]) -> void:
	for child in _available_list.get_children():
		_available_list.remove_child(child)
		child.queue_free()

	var filtered: Array[Dictionary] = []
	for rel in available:
		if _channel_filter == "All" or str(rel.get("channel", "Stable")) == _channel_filter:
			filtered.append(rel)

	var has_items := not filtered.is_empty()
	_available_scroll.visible = has_items
	_available_empty.visible = not has_items

	for rel in filtered:
		var already := _manager != null and _manager.registry.is_version_installed(str(rel.get("version", "")))
		var card := InstallationCard.create_available(rel, already, _manager != null and _manager.is_installing())
		card.release_notes_requested.connect(_open_release_notes)
		card.install_requested.connect(_open_install_requirements)
		_available_list.add_child(card)


func _open_release_notes(item: Dictionary) -> void:
	var title := "%s — %s" % [str(item.get("name", "Hybrid Engine")), HubI18n.t("notes")]
	var meta := "v%s  |  %s  |  %s" % [str(item.get("version", "")), str(item.get("channel", "Stable")), str(item.get("published_at", "—"))]
	info_modal_requested.emit(title, meta, str(item.get("release_notes", "")), "", Callable())


func _open_install_requirements(rel: Dictionary) -> void:
	if _manager == null:
		return
	var version := str(rel.get("version", ""))
	var target_dir := _manager.registry.get_target_install_dir(version)
	var details := "Folder: %s\n\nRequirements:\n%s\n\nSecurity:\n- HTTPS download only\n- SHA-256 verification\n- Safe ZIP extraction (no overwrite)" % [
		target_dir,
		str(rel.get("requirements", "Windows 10/11 x64")),
	]
	var start_cb := func() -> void:
		var res := _manager.start_release_install(rel)
		if not bool(res["ok"]):
			status_requested.emit(StatusBanner.Level.ERROR, str(res["error"]))
	info_modal_requested.emit("Install %s?" % str(rel.get("name", version)), "v%s  |  %s" % [version, str(rel.get("channel", "Stable"))], details, HubI18n.t("install"), start_cb)


func _on_launch_pressed(engine_id: String, display_name: String) -> void:
	if _manager == null:
		return
	var res := _manager.launch_version(engine_id)
	if bool(res["ok"]):
		status_requested.emit(StatusBanner.Level.SUCCESS, "Launched %s." % display_name)
	else:
		status_requested.emit(StatusBanner.Level.ERROR, str(res["error"]))
		refresh_views()


func _on_set_default_pressed(engine_id: String) -> void:
	if _manager == null:
		return
	var res := _manager.set_default_version(engine_id)
	if bool(res["ok"]):
		status_requested.emit(StatusBanner.Level.SUCCESS, "Default engine updated.")
	else:
		status_requested.emit(StatusBanner.Level.ERROR, str(res["error"]))


func _on_uninstall_pressed(item: Dictionary) -> void:
	if _manager == null:
		return
	var eid := str(item.get("id", ""))
	var is_managed := str(item.get("source", "")) == "managed"
	var body := "Remove %s (v%s)?\nYour user projects will NEVER be deleted." % [str(item.get("name", "")), str(item.get("version", ""))]
	var do_uninst := func() -> void:
		var res := _manager.uninstall_version(eid)
		if bool(res["ok"]):
			status_requested.emit(StatusBanner.Level.SUCCESS, "Removed %s." % str(item.get("name", "")))
		else:
			status_requested.emit(StatusBanner.Level.ERROR, str(res["error"]))
	confirm_requested.emit("Uninstall %s?" % str(item.get("name", "")), body, HubI18n.t("uninstall") if is_managed else HubI18n.t("remove"), true, do_uninst)


func _on_check_updates_pressed() -> void:
	if _manager == null:
		return
	status_requested.emit(StatusBanner.Level.LOADING, HubI18n.t("check_updates") + "...")
	_manager.check_for_updates(false)


func _on_fetch_started() -> void:
	_fetch_btn.disabled = true
	_available_empty.set_loading(true, "Fetching releases...")


func _on_fetch_finished(ok: bool, message: String) -> void:
	_fetch_btn.disabled = false
	_available_empty.set_loading(false)
	var is_unconfigured := message.contains("not configured")
	var lvl := StatusBanner.Level.SUCCESS if ok else (StatusBanner.Level.WARNING if is_unconfigured else StatusBanner.Level.ERROR)
	status_requested.emit(lvl, message)
	refresh_views()


func _on_install_started(release: Dictionary) -> void:
	_progress_card.visible = true
	_progress_title.text = "Installing %s (v%s)" % [str(release.get("name", "")), str(release.get("version", ""))]
	_progress_bar.value = 5.0
	_progress_detail.text = "Starting..."
	refresh_views()


func _on_install_progress(version: String, stage: String, p01: float, detail: String) -> void:
	_progress_card.visible = true
	_progress_title.text = "v%s — %s" % [version, stage]
	_progress_bar.value = clampf(p01 * 100.0, 0.0, 100.0)
	_progress_detail.text = detail


func _on_install_finished(ok: bool, message: String, _entry: Dictionary) -> void:
	_progress_card.visible = false
	status_requested.emit(StatusBanner.Level.SUCCESS if ok else StatusBanner.Level.ERROR, message)
	if ok:
		set_tab("installed")
	refresh_views()


func _on_update_check_finished(has_update: bool, message: String, _latest: Dictionary) -> void:
	status_requested.emit(StatusBanner.Level.INFO if has_update else StatusBanner.Level.SUCCESS, message)
