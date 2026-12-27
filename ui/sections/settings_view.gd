class_name SettingsView
extends VBoxContainer

## Settings section — functional local configuration editor persisted via HubConfig.

signal status_requested(level: int, message: String)
signal confirm_requested(title: String, body: String, confirm_label: String, destructive: bool, on_confirm: Callable)

const SECTION_ID := "settings"
const SECTION_TITLE := "Settings"
const SECTION_SUBTITLE := "Configure workspace directories, GitHub Releases source, and local preferences."

var _projects_edit: LineEdit
var _installs_edit: LineEdit
var _templates_edit: LineEdit
var _downloads_edit: LineEdit
var _github_owner_edit: LineEdit
var _github_repo_edit: LineEdit
var _remember_section_toggle: CheckButton
var _compact_sidebar_toggle: CheckButton
var _confirm_destructive_toggle: CheckButton
var _config_path_label: Label


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 16)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 18)
	scroll.add_child(content)

	# Workspace Paths card
	var paths_card := _make_section_card("Workspace Directories", "Local paths used by Hybrid Hub for projects, engine installs, templates, and packages.")
	content.add_child(paths_card["card"])
	var paths_body: VBoxContainer = paths_card["body"]

	_projects_edit = _add_path_field(paths_body, "Projects Directory", "C:/HYBRID-ENGINE-DEV/Projects")
	_installs_edit = _add_path_field(paths_body, "Engine Installs Directory (Default: %LOCALAPPDATA%/HybridEngine/Editors)", HubConfigStore.get_default_editors_dir())
	_templates_edit = _add_path_field(paths_body, "Templates Directory", "C:/HYBRID-ENGINE-DEV/Templates")
	_downloads_edit = _add_path_field(paths_body, "Downloads / Packages Directory", "C:/HYBRID-ENGINE-DEV/Packages")

	# GitHub Releases Source card (public repo only, no tokens stored)
	var gh_card := _make_section_card(
		"GitHub Releases Source",
		"Configure a public GitHub repository to check for and install published Hybrid Engine versions over HTTPS. No private tokens are stored."
	)
	content.add_child(gh_card["card"])
	var gh_body: VBoxContainer = gh_card["body"]

	var gh_row := HBoxContainer.new()
	gh_row.add_theme_constant_override("separation", 12)
	gh_body.add_child(gh_row)

	var owner_box := VBoxContainer.new()
	owner_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gh_row.add_child(owner_box)
	_github_owner_edit = _add_path_field(owner_box, "GitHub Owner / Organization", "Leave empty until repository is published")

	var repo_box := VBoxContainer.new()
	repo_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gh_row.add_child(repo_box)
	_github_repo_edit = _add_path_field(repo_box, "GitHub Repository Name", "Leave empty until repository is published")

	# Interface & Behavior card
	var ui_card := _make_section_card("Interface & Behavior", "Control how Hybrid Hub remembers navigation state and confirms sensitive actions.")
	content.add_child(ui_card["card"])
	var ui_body: VBoxContainer = ui_card["body"]

	_remember_section_toggle = _add_toggle(ui_body, "Remember last opened section on startup")
	_compact_sidebar_toggle = _add_toggle(ui_body, "Compact sidebar mode (icons only)")
	_confirm_destructive_toggle = _add_toggle(ui_body, "Ask for confirmation before resetting settings or uninstalling versions")

	# Storage metadata card
	var meta_card := _make_section_card("Configuration File", "Preferences are stored locally as plain INI via Godot ConfigFile.")
	content.add_child(meta_card["card"])
	var meta_body: VBoxContainer = meta_card["body"]

	_config_path_label = Label.new()
	_config_path_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_config_path_label.add_theme_font_size_override("font_size", 12)
	_config_path_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	meta_body.add_child(_config_path_label)

	# Action bar
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	add_child(footer)

	var reset_btn := Button.new()
	reset_btn.text = "Reset Defaults"
	reset_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	reset_btn.pressed.connect(_on_reset_pressed)
	footer.add_child(reset_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)

	var discard_btn := Button.new()
	discard_btn.text = "Revert Unsaved"
	discard_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	discard_btn.pressed.connect(func() -> void:
		sync_from_config()
		status_requested.emit(StatusBanner.Level.INFO, "Reverted unsaved changes.")
	)
	footer.add_child(discard_btn)

	var save_btn := Button.new()
	save_btn.text = "Save Settings"
	save_btn.theme_type_variation = &"PrimaryButton"
	save_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	save_btn.pressed.connect(save_from_inputs)
	footer.add_child(save_btn)


func on_activated() -> void:
	sync_from_config()


func sync_from_config() -> void:
	var store := HubConfigStore.instance()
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
	_config_path_label.text = store.get_resolved_config_path()


func save_from_inputs() -> Error:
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
	}
	var err := HubConfigStore.instance().save_settings(payload)
	if err == OK:
		sync_from_config()
		status_requested.emit(StatusBanner.Level.SUCCESS, "Settings saved locally.")
	return err


func _on_reset_pressed() -> void:
	var store := HubConfigStore.instance()
	var do_reset := func() -> void:
		if store.reset_defaults() == OK:
			sync_from_config()
			status_requested.emit(StatusBanner.Level.SUCCESS, "Settings restored to default values.")

	if bool(store.get_value("confirm_destructive", true)):
		confirm_requested.emit(
			"Reset Settings to Defaults?",
			"All workspace paths, GitHub source settings, and UI preferences in Hybrid Hub will be restored to their default values.",
			"Reset Defaults",
			true,
			do_reset
		)
	else:
		do_reset.call()


func _make_section_card(title: String, subtitle: String) -> Dictionary:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel",
		HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, 10, 20, 18, 1)
	)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	card.add_child(body)

	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", 3)
	body.add_child(header)

	var title_lbl := Label.new()
	title_lbl.text = title
	title_lbl.add_theme_font_size_override("font_size", 16)
	header.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = subtitle
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_font_size_override("font_size", 13)
	sub_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	header.add_child(sub_lbl)

	body.add_child(HSeparator.new())
	return {"card": card, "body": body}


func _add_path_field(parent: VBoxContainer, label_text: String, placeholder: String) -> LineEdit:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 5)
	parent.add_child(group)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	group.add_child(lbl)

	var edit := LineEdit.new()
	edit.placeholder_text = placeholder
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_child(edit)
	return edit


func _add_toggle(parent: VBoxContainer, label_text: String) -> CheckButton:
	var toggle := CheckButton.new()
	toggle.text = label_text
	toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(toggle)
	return toggle
