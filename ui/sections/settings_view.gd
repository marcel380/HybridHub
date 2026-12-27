class_name SettingsView
extends VBoxContainer

## Minimalist Settings section: Appearance & 10-language selector, Folders, and GitHub Releases source.

signal status_requested(level: int, message: String)
signal confirm_requested(title: String, body: String, confirm_label: String, destructive: bool, on_confirm: Callable)

const SECTION_ID := "settings"

var _general_title: Label
var _theme_label: Label
var _lang_label: Label
var _theme_select: OptionButton
var _lang_select: OptionButton
var _folders_title: Label
var _projects_lbl: Label
var _installs_lbl: Label
var _templates_lbl: Label
var _downloads_lbl: Label
var _projects_edit: LineEdit
var _installs_edit: LineEdit
var _templates_edit: LineEdit
var _downloads_edit: LineEdit
var _github_title: Label
var _owner_lbl: Label
var _repo_lbl: Label
var _github_owner_edit: LineEdit
var _github_repo_edit: LineEdit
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

	# 1. Appearance & Language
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

	# 2. Folders
	var dir_card := _make_card("Folders")
	content.add_child(dir_card["card"])
	_folders_title = dir_card["title"]
	var dir_body: VBoxContainer = dir_card["body"]
	var f_proj := _add_field(dir_body, "Projects", HubConfigStore.get_default_projects_dir())
	_projects_lbl = f_proj["label"]
	_projects_edit = f_proj["edit"]
	var f_inst := _add_field(dir_body, "Engine Installs", HubConfigStore.get_default_editors_dir())
	_installs_lbl = f_inst["label"]
	_installs_edit = f_inst["edit"]
	var f_tpl := _add_field(dir_body, "Templates", HubConfigStore.get_default_templates_dir())
	_templates_lbl = f_tpl["label"]
	_templates_edit = f_tpl["edit"]
	var f_dl := _add_field(dir_body, "Downloads Cache", HubConfigStore.get_default_downloads_dir())
	_downloads_lbl = f_dl["label"]
	_downloads_edit = f_dl["edit"]

	# 3. GitHub Releases (Public HTTPS only, no tokens)
	var gh_card := _make_card("GitHub Releases (Public HTTPS)")
	content.add_child(gh_card["card"])
	_github_title = gh_card["title"]
	var gh_body: VBoxContainer = gh_card["body"]

	var gh_row := HBoxContainer.new()
	gh_row.add_theme_constant_override("separation", 12)
	gh_body.add_child(gh_row)

	var ob := VBoxContainer.new()
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gh_row.add_child(ob)
	var f_owner := _add_field(ob, "Owner", "marcel380")
	_owner_lbl = f_owner["label"]
	_github_owner_edit = f_owner["edit"]

	var rb := VBoxContainer.new()
	rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gh_row.add_child(rb)
	var f_repo := _add_field(rb, "Repository", "HybridEngine")
	_repo_lbl = f_repo["label"]
	_github_repo_edit = f_repo["edit"]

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
	_folders_title.text = HubI18n.t("settings_folders")
	_projects_lbl.text = HubI18n.t("settings_projects_dir")
	_installs_lbl.text = HubI18n.t("settings_installs_dir")
	_templates_lbl.text = HubI18n.t("settings_templates_dir")
	_downloads_lbl.text = HubI18n.t("settings_downloads_dir")
	_github_title.text = HubI18n.t("settings_github")
	_owner_lbl.text = HubI18n.t("settings_owner")
	_repo_lbl.text = HubI18n.t("settings_repo")
	_reset_btn.text = HubI18n.t("reset_defaults")
	_discard_btn.text = HubI18n.t("revert")
	_save_btn.text = HubI18n.t("save")
	_syncing = true
	_lang_select.select(HubI18n.get_language_index(HubI18n.lang()))
	_syncing = false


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
	_projects_edit.text = str(cfg.get("projects_dir", ""))
	_installs_edit.text = str(cfg.get("installs_dir", ""))
	_templates_edit.text = str(cfg.get("templates_dir", ""))
	_downloads_edit.text = str(cfg.get("downloads_dir", ""))
	_github_owner_edit.text = str(cfg.get("github_owner", ""))
	_github_repo_edit.text = str(cfg.get("github_repo", ""))
	_remember_section_toggle.button_pressed = bool(cfg.get("remember_last_section", true))
	_compact_sidebar_toggle.button_pressed = bool(cfg.get("compact_sidebar", false))
	_confirm_destructive_toggle.button_pressed = bool(cfg.get("confirm_destructive", true))

	var t_idx := HubConfigStore.VALID_THEMES.find(str(cfg.get("theme_name", "Graphite Dark")))
	_theme_select.select(maxi(0, t_idx))
	_lang_select.select(HubI18n.get_language_index(str(cfg.get("language", "es"))))
	_syncing = false


func _on_language_selected(index: int) -> void:
	if _syncing or index < 0 or index >= HubI18n.LANGUAGES.size():
		return
	var store := HubConfigStore.instance()
	if store != null:
		store.save_settings({"language": str(HubI18n.LANGUAGES[index]["code"])})


func save_from_inputs() -> Error:
	var lang_idx := clampi(_lang_select.selected, 0, HubI18n.LANGUAGES.size() - 1)
	var payload := {
		"projects_dir": _projects_edit.text,
		"installs_dir": _installs_edit.text,
		"templates_dir": _templates_edit.text,
		"downloads_dir": _downloads_edit.text,
		"github_owner": _github_owner_edit.text,
		"github_repo": _github_repo_edit.text,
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
	card.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, HubTheme.RADIUS_MD, 16, 14, 1))
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	card.add_child(body)
	var lbl := Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 14)
	body.add_child(lbl)
	body.add_child(HSeparator.new())
	return {"card": card, "body": body, "title": lbl}


func _add_field(parent: VBoxContainer, label_text: String, placeholder: String) -> Dictionary:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 4)
	parent.add_child(group)
	var lbl := _field_label(label_text)
	group.add_child(lbl)
	var edit := LineEdit.new()
	edit.placeholder_text = placeholder
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_child(edit)
	return {"label": lbl, "edit": edit}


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
