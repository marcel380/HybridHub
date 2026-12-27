class_name AccountView
extends VBoxContainer

## Self-hosted Hybrid Team Account view (zero GitHub auth dependency).

signal status_requested(level: int, message: String)

const SECTION_ID := "account"

var _name_edit: LineEdit
var _server_edit: LineEdit
var _workspace_edit: LineEdit
var _summary_lbl: Label


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, HubTheme.RADIUS_MD, 18, 16, 1))
	add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	var title := Label.new()
	title.text = "Cuenta local / Hybrid Team (independiente de GitHub)"
	title.add_theme_font_size_override("font_size", 15)
	v.add_child(title)

	_summary_lbl = Label.new()
	_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_lbl.add_theme_font_size_override("font_size", 12)
	_summary_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	v.add_child(_summary_lbl)
	v.add_child(HSeparator.new())

	_name_edit = _field(v, "Nombre de usuario", "marcel")
	_server_edit = _field(v, "Servidor Hybrid Team (HTTPS)", "https://team.mystudio.local")
	_workspace_edit = _field(v, "Espacio de trabajo", "Core Studio")

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)

	var clear_btn := Button.new()
	clear_btn.text = "Desconectar servidor"
	clear_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clear_btn.pressed.connect(func() -> void:
		var cfg := HubConfigStore.instance()
		if cfg:
			cfg.save_settings({"team_server_url": "", "team_workspace": ""})
		sync_from_config()
		status_requested.emit(StatusBanner.Level.INFO, "Servidor desconectado. Tus proyectos locales siguen intactos.")
	)
	row.add_child(clear_btn)

	var save_btn := Button.new()
	save_btn.text = HubI18n.t("save")
	save_btn.theme_type_variation = &"PrimaryButton"
	save_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	save_btn.pressed.connect(func() -> void:
		var cfg := HubConfigStore.instance()
		if cfg:
			cfg.save_settings({
				"team_username": _name_edit.text.strip_edges(),
				"team_server_url": _server_edit.text.strip_edges(),
				"team_workspace": _workspace_edit.text.strip_edges(),
			})
		sync_from_config()
		status_requested.emit(StatusBanner.Level.SUCCESS, "Perfil guardado localmente.")
	)
	row.add_child(save_btn)

	sync_from_config()


func get_section_title() -> String:
	return HubI18n.t("nav_account")


func apply_locale() -> void:
	sync_from_config()


func on_activated() -> void:
	sync_from_config()


func sync_from_config() -> void:
	var cfg := HubConfigStore.instance()
	if cfg == null:
		return
	var u := str(cfg.get_value("team_username", ""))
	var s := str(cfg.get_value("team_server_url", ""))
	var w := str(cfg.get_value("team_workspace", ""))
	_name_edit.text = u
	_server_edit.text = s
	_workspace_edit.text = w
	_summary_lbl.text = ("Conectado a %s (%s)" % [s, w if not w.is_empty() else "Default"]) if not s.is_empty() else "Sesión local activa. No se requiere cuenta externa ni GitHub para usar Hybrid Hub."


func _field(parent: VBoxContainer, lbl: String, ph: String) -> LineEdit:
	var l := Label.new()
	l.text = lbl
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	parent.add_child(l)
	var e := LineEdit.new()
	e.placeholder_text = ph
	parent.add_child(e)
	return e
