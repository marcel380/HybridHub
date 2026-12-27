class_name SettingsView
extends VBoxContainer

## Minimalist Settings section: General preferences (Theme, 10-language selector, UI options).
## Folders and release repository remain managed automatically in HubConfigStore (removed from clutter).

signal status_requested(level: int, message: String)
signal confirm_requested(title: String, body: String, confirm_label: String, destructive: bool, on_confirm: Callable)

const SECTION_ID := "settings"

var _general_title: Label
var _theme_label: Label
var _lang_label: Label
var _theme_select: OptionButton
var _lang_select: OptionButton
var _remember_section_toggle: CheckButton
var _compact_sidebar_toggle: CheckButton
var _confirm_destructive_toggle: CheckButton
var _reset_btn: Button
var _discard_btn: Button
var _save_btn: Button
var _syncing: bool = false


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 14)
	scroll.add_child(content)

	# General Appearance & Language Card
	var app_card := _make_card("General")
	content.add_child(app_card["card"])
	_general_title = app_card["title"]
	var app_body: VBoxContainer = app_card["body"]

	var row_tl := HBoxContainer.new()
	row_tl.add_theme_constant_override("separation", 12)
	app_body.add_child(row_tl)

	var tbox := VBoxContainer.new()
	tbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tbox.add_theme_constant_override("separation", 4)
	row_tl.add_child(tbox)
	_theme_label = _field_label("Theme")
	tbox.add_child(_theme_label)
	_theme_select = OptionButton.new()
	for tn in HubConfigStore.VALID_THEMES:
		_theme_select.add_item(tn)
	_theme_select.item_selected.connect(_on_theme_selected)
	tbox.add_child(_theme_select)

	var lbox := VBoxContainer.new()
	lbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbox.add_theme_constant_override("separation", 4)
	row_tl.add_child(lbox)
	_lang_label = _field_label("Language")
	lbox.add_child(_lang_label)
	_lang_select = OptionButton.new()
	for i in HubI18n.LANGUAGES.size():
		_lang_select.add_item(str(HubI18n.LANGUAGES[i]["label"]), i)
	_lang_select.item_selected.connect(_on_language_selected)
	lbox.add_child(_lang_select)

	_compact_sidebar_toggle = _add_toggle(app_body, "Compact sidebar")
	_remember_section_toggle = _add_toggle(app_body, "Remember last section")
	_confirm_destructive_toggle = _add_toggle(app_body, "Confirm before resetting or uninstalling")

	# Footer actions
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	add_child(footer)

	_reset_btn = Button.new()
	_reset_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_reset_btn.pressed.connect(_on_reset_pressed)
	footer.add_child(_reset_btn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(sp)

	_discard_btn = Button.new()
	_discard_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_discard_btn.pressed.connect(func() -> void:
		sync_from_config()
		status_requested.emit(StatusBanner.Level.INFO, "Reverted unsaved changes.")
	)
	footer.add_child(_discard_btn)

	_save_btn = Button.new()
	_save_btn.theme_type_variation = &"PrimaryButton"
	_save_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_save_btn.pressed.connect(save_from_inputs)
	footer.add_child(_save_btn)

	apply_locale()


func apply_locale() -> void:
	_general_title.text = HubI18n.t("settings_general")
	_theme_label.text = HubI18n.t("settings_theme")
	_lang_label.text = HubI18n.t("settings_language")
	_compact_sidebar_toggle.text = HubI18n.t("settings_compact_sidebar")
	_remember_section_toggle.text = HubI18n.t("settings_remember_section")
	_confirm_destructive_toggle.text = HubI18n.t("settings_confirm_destructive")
	_reset_btn.text = HubI18n.t("reset_defaults")
	_discard_btn.text = HubI18n.t("revert")
	_save_btn.text = HubI18n.t("save")
	_syncing = true
	var t_idx := HubConfigStore.VALID_THEMES.find(HubTheme.ACTIVE_THEME_NAME)
	_theme_select.select(maxi(0, t_idx))
	_lang_select.select(HubI18n.get_language_index(HubI18n.lang()))
	_syncing = false
	_theme_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	_lang_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)


func get_section_title() -> String:
	return HubI18n.t("nav_settings")


func on_activated() -> void:
	apply_locale()
	sync_from_config()


func sync_from_config() -> void:
	var store := HubConfigStore.instance()
	if store == null:
		return
	_syncing = true
	var cfg := store.get_all()
	_remember_section_toggle.button_pressed = bool(cfg.get("remember_last_section", true))
	_compact_sidebar_toggle.button_pressed = bool(cfg.get("compact_sidebar", false))
	_confirm_destructive_toggle.button_pressed = bool(cfg.get("confirm_destructive", true))

	var t_idx := HubConfigStore.VALID_THEMES.find(str(cfg.get("theme_name", "Noir Monochrome")))
	_theme_select.select(maxi(0, t_idx))
	_lang_select.select(HubI18n.get_language_index(str(cfg.get("language", "es"))))
	_syncing = false


func _on_theme_selected(index: int) -> void:
	if _syncing or index < 0 or index >= HubConfigStore.VALID_THEMES.size():
		return
	var store := HubConfigStore.instance()
	if store != null:
		store.save_settings({"theme_name": HubConfigStore.VALID_THEMES[index]})


func _on_language_selected(index: int) -> void:
	if _syncing or index < 0 or index >= HubI18n.LANGUAGES.size():
		return
	var store := HubConfigStore.instance()
	if store != null:
		store.save_settings({"language": str(HubI18n.LANGUAGES[index]["code"])})


func save_from_inputs() -> Error:
	var lang_idx := clampi(_lang_select.selected, 0, HubI18n.LANGUAGES.size() - 1)
	var payload := {
		"remember_last_section": _remember_section_toggle.button_pressed,
		"compact_sidebar": _compact_sidebar_toggle.button_pressed,
		"confirm_destructive": _confirm_destructive_toggle.button_pressed,
		"theme_name": HubConfigStore.VALID_THEMES[clampi(_theme_select.selected, 0, HubConfigStore.VALID_THEMES.size() - 1)],
		"language": str(HubI18n.LANGUAGES[lang_idx]["code"]),
	}
	var err := HubConfigStore.instance().save_settings(payload)
	if err == OK:
		sync_from_config()
		status_requested.emit(StatusBanner.Level.SUCCESS, "Settings saved.")
	return err


func _on_reset_pressed() -> void:
	var store := HubConfigStore.instance()
	var do_reset := func() -> void:
		if store.reset_defaults() == OK:
			sync_from_config()
			status_requested.emit(StatusBanner.Level.SUCCESS, "Settings restored to defaults.")

	if bool(store.get_value("confirm_destructive", true)):
		confirm_requested.emit("Reset settings?", "Restore all Hybrid Hub preferences to default values?", HubI18n.t("reset_defaults"), true, do_reset)
	else:
		do_reset.call()


func _make_card(title: String) -> Dictionary:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	card.add_child(body)
	var lbl := Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 14)
	body.add_child(lbl)
	body.add_child(HSeparator.new())
	return {"card": card, "body": body, "title": lbl}


func _field_label(text_val: String) -> Label:
	var l := Label.new()
	l.text = text_val
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	return l


func _add_toggle(parent: VBoxContainer, text_val: String) -> CheckButton:
	var t := CheckButton.new()
	t.text = text_val
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(t)
	return t
