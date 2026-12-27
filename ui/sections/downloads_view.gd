class_name DownloadsView
extends VBoxContainer

## Minimalist Downloads view with live progress, recent history, and Retry on failed transfers.

signal status_requested(level: int, message: String)

const SECTION_ID := "downloads"

var _manager: EngineVersionManager = null
var _summary_label: Label
var _clear_btn: Button
var _active_card: PanelContainer
var _active_title: Label
var _active_bar: ProgressBar
var _active_detail: Label
var _history_scroll: ScrollContainer
var _history_list: VBoxContainer
var _empty_state: EmptyStatePanel


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)

	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	add_child(toolbar)

	_summary_label = Label.new()
	_summary_label.text = "0 active"
	_summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary_label.add_theme_font_size_override("font_size", 12)
	_summary_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	toolbar.add_child(_summary_label)

	_clear_btn = Button.new()
	_clear_btn.disabled = true
	_clear_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_clear_btn.pressed.connect(_on_clear_history)
	toolbar.add_child(_clear_btn)

	_active_card = PanelContainer.new()
	_active_card.visible = false
	_active_card.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_ELEVATED, HubTheme.COLOR_ACCENT, HubTheme.RADIUS_MD, 14, 10, 1))
	add_child(_active_card)

	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 5)
	_active_card.add_child(av)

	_active_title = Label.new()
	av.add_child(_active_title)

	_active_bar = ProgressBar.new()
	_active_bar.max_value = 100.0
	_active_bar.custom_minimum_size = Vector2(0, 8)
	_active_bar.show_percentage = false
	_active_bar.add_theme_stylebox_override("background", HubTheme.make_box(HubTheme.COLOR_BG_INPUT, HubTheme.COLOR_BORDER, 4, 0, 0, 1))
	_active_bar.add_theme_stylebox_override("fill", HubTheme.make_box(HubTheme.COLOR_ACCENT, HubTheme.COLOR_ACCENT, 4, 0, 0, 0))
	av.add_child(_active_bar)

	_active_detail = Label.new()
	_active_detail.add_theme_font_size_override("font_size", 11)
	_active_detail.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	av.add_child(_active_detail)

	_history_scroll = ScrollContainer.new()
	_history_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_history_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_history_scroll.visible = false
	add_child(_history_scroll)

	_history_list = VBoxContainer.new()
	_history_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_list.add_theme_constant_override("separation", 8)
	_history_scroll.add_child(_history_list)

	_empty_state = EmptyStatePanel.new()
	_empty_state.primary_action_pressed.connect(_on_open_downloads_folder)
	add_child(_empty_state)

	apply_locale()


func apply_locale() -> void:
	_clear_btn.text = HubI18n.t("clear_history")
	_empty_state.configure("downloads", HubI18n.t("no_downloads_title"), HubI18n.t("no_downloads_desc"), HubI18n.t("open_packages"))


func get_section_title() -> String:
	return HubI18n.t("nav_downloads")


func bind_manager(manager: EngineVersionManager) -> void:
	_manager = manager
	_manager.install_started.connect(func(rel: Dictionary) -> void:
		_active_card.visible = true
		_summary_label.text = "1 active"
		_active_title.text = "Installing %s (v%s)" % [str(rel.get("name", "")), str(rel.get("version", ""))]
		_active_bar.value = 5.0
		_active_detail.text = "Starting..."
		_update_visibility()
	)
	_manager.install_progress.connect(func(version: String, stage: String, p01: float, detail: String) -> void:
		_active_card.visible = true
		_active_title.text = "v%s — %s" % [version, stage]
		_active_bar.value = clampf(p01 * 100.0, 0.0, 100.0)
		_active_detail.text = detail
		_update_visibility()
	)
	_manager.install_finished.connect(func(_ok: bool, _msg: String, _entry: Dictionary) -> void:
		_active_card.visible = false
		_summary_label.text = "0 active"
		_rebuild_history(_manager.transfer_history)
	)
	_manager.transfer_history_changed.connect(_rebuild_history)


func on_activated() -> void:
	apply_locale()
	if _manager:
		_rebuild_history(_manager.transfer_history)


func set_loading(active: bool, message: String = "Refreshing...") -> void:
	_empty_state.set_loading(active, message)


func _rebuild_history(history: Array[Dictionary]) -> void:
	for child in _history_list.get_children():
		_history_list.remove_child(child)
		child.queue_free()

	_clear_btn.disabled = history.is_empty()
	for entry in history:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ok := str(entry.get("status", "")) == "Completed"
		card.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, HubTheme.RADIUS_MD, 12, 10, 1))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var lbl := Label.new()
		lbl.text = "%s (v%s) — %s" % [str(entry.get("name", "")), str(entry.get("version", "")), str(entry.get("detail", ""))]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(lbl)

		var tag := Label.new()
		tag.text = str(entry.get("status", ""))
		tag.add_theme_font_size_override("font_size", 11)
		tag.add_theme_color_override("font_color", HubTheme.COLOR_SUCCESS if ok else HubTheme.COLOR_ERROR)
		row.add_child(tag)

		if not ok and entry.has("release") and typeof(entry["release"]) == TYPE_DICTIONARY and not (entry["release"] as Dictionary).is_empty():
			var retry_rel: Dictionary = entry["release"]
			var retry_btn := Button.new()
			retry_btn.text = HubI18n.t("retry")
			retry_btn.pressed.connect(func() -> void:
				if _manager:
					var res := _manager.start_release_install(retry_rel)
					if not bool(res["ok"]):
						status_requested.emit(StatusBanner.Level.ERROR, str(res["error"]))
			)
			row.add_child(retry_btn)

		_history_list.add_child(card)

	_update_visibility()


func _update_visibility() -> void:
	var has_history := _manager != null and not _manager.transfer_history.is_empty()
	_history_scroll.visible = has_history
	_empty_state.visible = (not _active_card.visible) and (not has_history)


func _on_clear_history() -> void:
	if _manager:
		_manager.transfer_history.clear()
		_rebuild_history(_manager.transfer_history)


func _on_open_downloads_folder() -> void:
	var dir_path := str(HubConfigStore.instance().get_value("downloads_dir", ""))
	if not DirAccess.dir_exists_absolute(dir_path):
		status_requested.emit(StatusBanner.Level.ERROR, "Folder not found: %s" % dir_path)
		return
	OS.shell_open(dir_path)
