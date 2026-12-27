class_name InstallsView
extends VBoxContainer

## Engine Version Manager UI (Installed & Available tabs, local dev builds,
## requirements preview, SHA-256 verified installs, update checks, and safe uninstall).

signal status_requested(level: int, message: String)
signal confirm_requested(title: String, body: String, confirm_label: String, destructive: bool, on_confirm: Callable)
signal info_modal_requested(title: String, meta: String, body: String, action_label: String, on_action: Callable)
signal register_modal_requested(source_kind: String)
signal navigate_requested(section_id: String)

const SECTION_ID := "installs"
const SECTION_TITLE := "Installs"
const SECTION_SUBTITLE := "Install, verify, launch, and manage multiple Hybrid Engine versions."

var _manager: EngineVersionManager = null
var _active_tab: String = "installed"
var _channel_filter: String = "All"
var _channel_buttons: Dictionary = {}

var _installed_tab_btn: Button
var _available_tab_btn: Button
var _check_updates_btn: Button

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
	add_theme_constant_override("separation", 14)

	# --- Top Toolbar ---
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	add_child(toolbar)

	_installed_tab_btn = Button.new()
	_installed_tab_btn.text = "Installed (0)"
	_installed_tab_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_installed_tab_btn.pressed.connect(func() -> void: set_tab("installed"))
	toolbar.add_child(_installed_tab_btn)

	_available_tab_btn = Button.new()
	_available_tab_btn.text = "Available (0)"
	_available_tab_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_available_tab_btn.pressed.connect(func() -> void: set_tab("available"))
	toolbar.add_child(_available_tab_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(spacer)

	_check_updates_btn = Button.new()
	_check_updates_btn.text = "Check Updates"
	_check_updates_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_check_updates_btn.pressed.connect(_on_check_updates_pressed)
	toolbar.add_child(_check_updates_btn)

	var locate_btn := Button.new()
	locate_btn.text = "Locate Existing"
	locate_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	locate_btn.pressed.connect(func() -> void: register_modal_requested.emit("located"))
	toolbar.add_child(locate_btn)

	var local_btn := Button.new()
	local_btn.text = "+ Local Dev Build"
	local_btn.theme_type_variation = &"PrimaryButton"
	local_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	local_btn.pressed.connect(func() -> void: register_modal_requested.emit("local_dev"))
	toolbar.add_child(local_btn)

	# --- Active Install Progress Card ---
	_progress_card = PanelContainer.new()
	_progress_card.visible = false
	_progress_card.add_theme_stylebox_override(
		"panel",
		HubTheme.make_box(HubTheme.COLOR_BG_ELEVATED, HubTheme.COLOR_ACCENT, 10, 16, 14, 1)
	)
	add_child(_progress_card)

	var prog_vbox := VBoxContainer.new()
	prog_vbox.add_theme_constant_override("separation", 6)
	_progress_card.add_child(prog_vbox)

	_progress_title = Label.new()
	_progress_title.add_theme_font_size_override("font_size", 14)
	prog_vbox.add_child(_progress_title)

	_progress_bar = ProgressBar.new()
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.custom_minimum_size = Vector2(0, 10)
	_progress_bar.show_percentage = false
	_progress_bar.add_theme_stylebox_override("background", HubTheme.make_box(HubTheme.COLOR_BG_INPUT, HubTheme.COLOR_BORDER, 4, 0, 0, 1))
	_progress_bar.add_theme_stylebox_override("fill", HubTheme.make_box(HubTheme.COLOR_ACCENT, HubTheme.COLOR_ACCENT, 4, 0, 0, 0))
	prog_vbox.add_child(_progress_bar)

	_progress_detail = Label.new()
	_progress_detail.add_theme_font_size_override("font_size", 12)
	_progress_detail.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	prog_vbox.add_child(_progress_detail)

	# --- Installed Tab ---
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
	_installed_list.add_theme_constant_override("separation", 10)
	_installed_scroll.add_child(_installed_list)

	_installed_empty = EmptyStatePanel.new()
	_installed_empty.configure(
		"I",
		"No Engine Versions Installed",
		"Register a local development build, locate an existing editor, or install a published Hybrid Engine release.",
		"Register Local Dev Build",
		"Browse Available Releases"
	)
	_installed_empty.primary_action_pressed.connect(func() -> void: register_modal_requested.emit("local_dev"))
	_installed_empty.secondary_action_pressed.connect(func() -> void: set_tab("available"))
	_installed_container.add_child(_installed_empty)

	# --- Available Tab ---
	_available_container = VBoxContainer.new()
	_available_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_available_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_available_container.add_theme_constant_override("separation", 12)
	_available_container.visible = false
	add_child(_available_container)

	var avail_bar := HBoxContainer.new()
	avail_bar.add_theme_constant_override("separation", 10)
	_available_container.add_child(avail_bar)

	_repo_label = Label.new()
	_repo_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_repo_label.add_theme_font_size_override("font_size", 13)
	_repo_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	avail_bar.add_child(_repo_label)

	_open_settings_btn = Button.new()
	_open_settings_btn.text = "Configure in Settings"
	_open_settings_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_open_settings_btn.pressed.connect(func() -> void: navigate_requested.emit("settings"))
	avail_bar.add_child(_open_settings_btn)

	_fetch_btn = Button.new()
	_fetch_btn.text = "Fetch GitHub Releases"
	_fetch_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_fetch_btn.pressed.connect(func() -> void:
		if _manager:
			_manager.fetch_available_releases(false)
	)
	avail_bar.add_child(_fetch_btn)

	var channel_row := HBoxContainer.new()
	channel_row.add_theme_constant_override("separation", 8)
	_available_container.add_child(channel_row)

	var ch_label := Label.new()
	ch_label.text = "Channel:"
	ch_label.add_theme_font_size_override("font_size", 12)
	ch_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	channel_row.add_child(ch_label)

	for ch in ["All", "Stable", "Preview", "Dev"]:
		var cbtn := Button.new()
		cbtn.text = ch
		cbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cbtn.pressed.connect(func() -> void: set_channel_filter(ch))
		channel_row.add_child(cbtn)
		_channel_buttons[ch] = cbtn

	_available_scroll = ScrollContainer.new()
	_available_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_available_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_available_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_available_container.add_child(_available_scroll)

	_available_list = VBoxContainer.new()
	_available_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_available_list.add_theme_constant_override("separation", 10)
	_available_scroll.add_child(_available_list)

	_available_empty = EmptyStatePanel.new()
	_available_empty.configure(
		"R",
		"No Published Releases Loaded",
		"Configure your public GitHub repository Owner and Name in Settings to query GitHub Releases over HTTPS.",
		"Open Settings",
		"Fetch Releases"
	)
	_available_empty.primary_action_pressed.connect(func() -> void: navigate_requested.emit("settings"))
	_available_empty.secondary_action_pressed.connect(func() -> void:
		if _manager:
			_manager.fetch_available_releases(false)
	)
	_available_container.add_child(_available_empty)

	set_channel_filter("All")
	set_tab("installed")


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
	refresh_views()


func set_tab(tab_id: String) -> void:
	_active_tab = tab_id
	_installed_container.visible = (tab_id == "installed")
	_available_container.visible = (tab_id == "available")
	_installed_tab_btn.theme_type_variation = &"PrimaryButton" if tab_id == "installed" else &""
	_available_tab_btn.theme_type_variation = &"PrimaryButton" if tab_id == "available" else &""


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


func set_loading(active: bool, message: String = "Refreshing installed engine versions...") -> void:
	_installed_empty.set_loading(active, message)
	_available_empty.set_loading(active, message)
	if not active:
		refresh_views()


func refresh_views() -> void:
	if _manager == null:
		return

	var installed := _manager.get_installed()
	var available := _manager.get_available()
	_installed_tab_btn.text = "Installed (%d)" % installed.size()
	_available_tab_btn.text = "Available (%d)" % available.size()

	var editors_dir := str(HubConfigStore.instance().get_value("installs_dir", "")) if HubConfigStore.instance() else ""
	_installed_empty.set_meta_text("Default editors folder: %s" % editors_dir)

	_rebuild_installed_list(installed)
	_rebuild_available_list(available)

	var slug := _manager.get_configured_repo_slug()
	if slug.is_empty():
		_repo_label.text = "GitHub Releases source: Not configured (set Owner & Repo in Settings)"
		_available_empty.set_meta_text("HTTPS public GitHub Releases API • No private tokens stored")
	else:
		_repo_label.text = "GitHub Releases source: https://github.com/%s" % slug
		_available_empty.set_meta_text("Repository: %s (click Fetch Releases to query)" % slug)


func _rebuild_installed_list(installed: Array[Dictionary]) -> void:
	for child in _installed_list.get_children():
		_installed_list.remove_child(child)
		child.queue_free()

	var has_items := not installed.is_empty()
	_installed_scroll.visible = has_items
	_installed_empty.visible = not has_items

	for item in installed:
		_installed_list.add_child(_build_installed_card(item))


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
		_available_list.add_child(_build_available_card(rel))


func _build_installed_card(item: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var is_default := bool(item.get("is_default", false))
	card.add_theme_stylebox_override(
		"panel",
		HubTheme.make_box(
			HubTheme.COLOR_BG_SURFACE,
			HubTheme.COLOR_ACCENT if is_default else HubTheme.COLOR_BORDER,
			10, 18, 15, 1
		)
	)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	card.add_child(outer)

	# Top row: Name + badges + actions
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	outer.add_child(top)

	var title := Label.new()
	title.text = str(item.get("name", "Hybrid Engine"))
	title.add_theme_font_size_override("font_size", 16)
	top.add_child(title)

	top.add_child(_make_badge("v" + str(item.get("version", "")), HubTheme.COLOR_TEXT_PRIMARY, HubTheme.COLOR_BG_ELEVATED))
	top.add_child(_make_channel_badge(str(item.get("channel", "Stable"))))

	var status := str(item.get("status", "Ready"))
	var status_color := HubTheme.COLOR_SUCCESS if status == "Ready" else HubTheme.COLOR_ERROR
	top.add_child(_make_badge(status, status_color, Color(status_color.r, status_color.g, status_color.b, 0.14)))

	if is_default:
		top.add_child(_make_badge("DEFAULT", HubTheme.COLOR_ACCENT, HubTheme.COLOR_ACCENT_SOFT))

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	var engine_id := str(item.get("id", ""))

	var launch_btn := Button.new()
	launch_btn.text = "Launch"
	launch_btn.theme_type_variation = &"PrimaryButton"
	launch_btn.disabled = (status != "Ready")
	launch_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	launch_btn.pressed.connect(func() -> void: _on_launch_pressed(engine_id, str(item.get("name", ""))))
	top.add_child(launch_btn)

	if not is_default:
		var def_btn := Button.new()
		def_btn.text = "Set Default"
		def_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		def_btn.pressed.connect(func() -> void: _on_set_default_pressed(engine_id))
		top.add_child(def_btn)

	var notes_btn := Button.new()
	notes_btn.text = "Release Notes"
	notes_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	notes_btn.pressed.connect(func() -> void: _open_release_notes(item))
	top.add_child(notes_btn)

	var uninstall_btn := Button.new()
	uninstall_btn.text = "Uninstall"
	uninstall_btn.theme_type_variation = &"GhostButton"
	uninstall_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	uninstall_btn.pressed.connect(func() -> void: _on_uninstall_pressed(item))
	top.add_child(uninstall_btn)

	# Metadata row: platform, published date, source
	var meta := Label.new()
	var source_label := "Managed Install" if str(item.get("source", "")) == "managed" else "Local / Located Build"
	meta.text = "Platform: %s   •   Published: %s   •   Source: %s" % [
		str(item.get("platform", "Windows x64")),
		str(item.get("published_at", "—")),
		source_label,
	]
	meta.add_theme_font_size_override("font_size", 12)
	meta.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	outer.add_child(meta)

	var path_lbl := Label.new()
	path_lbl.text = "Install path: %s" % str(item.get("install_path", ""))
	path_lbl.tooltip_text = str(item.get("executable_path", ""))
	path_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	path_lbl.add_theme_font_size_override("font_size", 12)
	path_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
	outer.add_child(path_lbl)

	return card


func _build_available_card(rel: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel",
		HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, 10, 18, 15, 1)
	)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	card.add_child(outer)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	outer.add_child(top)

	var title := Label.new()
	title.text = str(rel.get("name", "Hybrid Engine"))
	title.add_theme_font_size_override("font_size", 16)
	top.add_child(title)

	var version := str(rel.get("version", ""))
	top.add_child(_make_badge("v" + version, HubTheme.COLOR_TEXT_PRIMARY, HubTheme.COLOR_BG_ELEVATED))
	top.add_child(_make_channel_badge(str(rel.get("channel", "Stable"))))

	var already_installed := _manager != null and _manager.registry.is_version_installed(version)
	if already_installed:
		top.add_child(_make_badge("INSTALLED", HubTheme.COLOR_SUCCESS, HubTheme.COLOR_SUCCESS_BG))

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	var notes_btn := Button.new()
	notes_btn.text = "Release Notes"
	notes_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	notes_btn.pressed.connect(func() -> void: _open_release_notes(rel))
	top.add_child(notes_btn)

	var install_btn := Button.new()
	install_btn.text = "Installed" if already_installed else "Install"
	install_btn.theme_type_variation = &"" if already_installed else &"PrimaryButton"
	install_btn.disabled = already_installed or (_manager != null and _manager.is_installing())
	install_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	install_btn.pressed.connect(func() -> void: _open_install_requirements(rel))
	top.add_child(install_btn)

	var meta := Label.new()
	var size_mb := float(rel.get("size_bytes", 0)) / 1048576.0
	var size_txt := "%.1f MB" % size_mb if size_mb > 0.05 else "Size TBD"
	var sha_ok := (
		PackageSecurity.is_valid_sha256_hex(str(rel.get("sha256", "")))
		or PackageSecurity.is_https_url(str(rel.get("release_manifest_url", "")))
		or PackageSecurity.is_https_url(str(rel.get("sha256sums_url", "")))
	)
	meta.text = "Platform: %s   •   Published: %s   •   Package: %s   •   SHA-256: %s" % [
		str(rel.get("platform", "Windows x64")),
		str(rel.get("published_at", "—")),
		size_txt,
		"Verified metadata" if sha_ok else "Missing checksum",
	]
	meta.add_theme_font_size_override("font_size", 12)
	meta.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	outer.add_child(meta)

	var req := Label.new()
	req.text = str(rel.get("requirements", "Windows 10/11 x64"))
	req.add_theme_font_size_override("font_size", 12)
	req.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
	outer.add_child(req)

	return card


func _open_release_notes(item: Dictionary) -> void:
	var title := "%s — Release Notes" % str(item.get("name", "Hybrid Engine"))
	var meta := "Version %s  •  Channel: %s  •  Platform: %s  •  Published: %s" % [
		str(item.get("version", "")),
		str(item.get("channel", "Stable")),
		str(item.get("platform", "Windows x64")),
		str(item.get("published_at", "—")),
	]
	info_modal_requested.emit(title, meta, str(item.get("release_notes", "")), "", Callable())


func _open_install_requirements(rel: Dictionary) -> void:
	if _manager == null:
		return
	var version := str(rel.get("version", ""))
	var target_dir := _manager.registry.get_target_install_dir(version)
	var sha := str(rel.get("sha256", ""))
	var details := "Requirements:\n%s\n\nTarget installation folder:\n%s\n\nSecurity verification:\n- HTTPS-only download\n- SHA-256 integrity check (%s)\n- ZIP path-traversal validation before extraction\n- Existing engine versions will never be overwritten" % [
		str(rel.get("requirements", "Windows 10/11 x64")),
		target_dir,
		sha.left(16) + "..." if not sha.is_empty() else "MISSING",
	]
	var start_cb := func() -> void:
		var res := _manager.start_release_install(rel)
		if not bool(res["ok"]):
			status_requested.emit(StatusBanner.Level.ERROR, str(res["error"]))

	info_modal_requested.emit(
		"Install %s?" % str(rel.get("name", version)),
		"Version %s  •  Channel: %s  •  Platform: %s" % [version, str(rel.get("channel", "Stable")), str(rel.get("platform", "Windows x64"))],
		details,
		"Start Install",
		start_cb
	)


func _on_launch_pressed(engine_id: String, display_name: String) -> void:
	if _manager == null:
		return
	var res := _manager.launch_version(engine_id)
	if bool(res["ok"]):
		status_requested.emit(StatusBanner.Level.SUCCESS, "Launched %s (PID %d)." % [display_name, int(res["pid"])])
	else:
		status_requested.emit(StatusBanner.Level.ERROR, str(res["error"]))
		refresh_views()


func _on_set_default_pressed(engine_id: String) -> void:
	if _manager == null:
		return
	var res := _manager.set_default_version(engine_id)
	if bool(res["ok"]):
		status_requested.emit(StatusBanner.Level.SUCCESS, "Default engine version updated.")
	else:
		status_requested.emit(StatusBanner.Level.ERROR, str(res["error"]))


func _on_uninstall_pressed(item: Dictionary) -> void:
	if _manager == null:
		return
	var engine_id := str(item.get("id", ""))
	var is_managed := str(item.get("source", "")) == "managed"
	var body := ""
	if is_managed:
		body = "Remove %s (v%s) from:\n%s\n\nYour user projects will NEVER be deleted." % [
			str(item.get("name", "")),
			str(item.get("version", "")),
			str(item.get("install_path", "")),
		]
	else:
		body = "Unregister local build %s (v%s) from Hybrid Hub?\n\nLocal build files on disk and all user projects will remain untouched." % [
			str(item.get("name", "")),
			str(item.get("version", "")),
		]

	var do_uninstall := func() -> void:
		var res := _manager.uninstall_version(engine_id)
		if bool(res["ok"]):
			var msg := "Uninstalled %s." % str(item.get("name", "")) if bool(res["deleted_files"]) else "Unregistered %s (files preserved on disk)." % str(item.get("name", ""))
			status_requested.emit(StatusBanner.Level.SUCCESS, msg)
		else:
			status_requested.emit(StatusBanner.Level.ERROR, str(res["error"]))

	confirm_requested.emit(
		"Uninstall %s?" % str(item.get("name", "")),
		body,
		"Uninstall" if is_managed else "Unregister",
		true,
		do_uninstall
	)


func _on_check_updates_pressed() -> void:
	if _manager == null:
		return
	status_requested.emit(StatusBanner.Level.LOADING, "Checking for Hybrid Engine updates...")
	_manager.check_for_updates(false)


func _on_fetch_started() -> void:
	_fetch_btn.disabled = true
	_available_empty.set_loading(true, "Fetching releases from GitHub API...")
	status_requested.emit(StatusBanner.Level.LOADING, "Querying GitHub Releases API over HTTPS...")


func _on_fetch_finished(ok: bool, message: String) -> void:
	_fetch_btn.disabled = false
	_available_empty.set_loading(false)
	var is_not_configured := message.contains("not configured")
	var lvl := StatusBanner.Level.SUCCESS if ok else (StatusBanner.Level.WARNING if is_not_configured else StatusBanner.Level.ERROR)
	status_requested.emit(lvl, message)
	refresh_views()


func _on_install_started(release: Dictionary) -> void:
	_progress_card.visible = true
	_progress_title.text = "Installing %s (v%s)" % [str(release.get("name", "Hybrid Engine")), str(release.get("version", ""))]
	_progress_bar.value = 5.0
	_progress_detail.text = "Preparing secure temporary staging..."
	refresh_views()


func _on_install_progress(version: String, stage: String, progress_01: float, detail: String) -> void:
	_progress_card.visible = true
	_progress_title.text = "Installing v%s — %s" % [version, stage]
	_progress_bar.value = clampf(progress_01 * 100.0, 0.0, 100.0)
	_progress_detail.text = detail


func _on_install_finished(ok: bool, message: String, _entry: Dictionary) -> void:
	_progress_card.visible = false
	status_requested.emit(StatusBanner.Level.SUCCESS if ok else StatusBanner.Level.ERROR, message)
	if ok:
		set_channel_filter("All")
	set_tab("installed")
	refresh_views()


func _on_update_check_finished(has_update: bool, message: String, _latest: Dictionary) -> void:
	status_requested.emit(StatusBanner.Level.INFO if has_update else StatusBanner.Level.SUCCESS, message)


func _make_channel_badge(channel: String) -> PanelContainer:
	var fg := HubTheme.COLOR_SUCCESS
	match channel:
		"Preview":
			fg = HubTheme.COLOR_WARNING
		"Dev":
			fg = Color("#A78BFA")
	return _make_badge(channel, fg, Color(fg.r, fg.g, fg.b, 0.14))


func _make_badge(text_val: String, fg: Color, bg: Color) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", HubTheme.make_box(bg, Color(fg.r, fg.g, fg.b, 0.45), 6, 8, 3, 1))
	var lbl := Label.new()
	lbl.text = text_val
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", fg)
	pill.add_child(lbl)
	return pill
