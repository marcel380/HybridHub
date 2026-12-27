class_name TeamView
extends VBoxContainer

## Hybrid Team self-hosted collaboration workspace (zero GitHub dependency).
## Connects to team server settings in HubConfigStore and lists local projects ready for team sync.

signal status_requested(level: int, message: String)
signal navigate_requested(section_id: String)

const SECTION_ID := "team"

var _pm: ProjectManager = null
var _server_label: Label
var _tab_btns: Dictionary = {}
var _panes: Dictionary = {}
var _projects_list: VBoxContainer
var _server_input: LineEdit
var _workspace_input: LineEdit
var _user_input: LineEdit


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)

	# Top Self-Hosted Server Strip
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, HubTheme.RADIUS_MD, 14, 10, 1))
	add_child(strip)

	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 10)
	strip.add_child(sr)

	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_ACCENT_SOFT, HubTheme.COLOR_ACCENT, 4, 8, 3, 1))
	var bl := Label.new()
	bl.text = "SELF-HOSTED (NO GITHUB)"
	bl.add_theme_font_size_override("font_size", 10)
	bl.add_theme_color_override("font_color", HubTheme.COLOR_ACCENT_HOVER)
	badge.add_child(bl)
	sr.add_child(badge)

	_server_label = Label.new()
	_server_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_server_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_server_label.add_theme_font_size_override("font_size", 12)
	_server_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	sr.add_child(_server_label)

	var acct_btn := Button.new()
	acct_btn.text = HubI18n.t("nav_account")
	acct_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	acct_btn.pressed.connect(func() -> void: navigate_requested.emit("account"))
	sr.add_child(acct_btn)

	# Sub-tabs
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	add_child(tabs)

	var host := MarginContainer.new()
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(host)

	# Tab 1: Shared / Local Projects
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_projects_list = VBoxContainer.new()
	_projects_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_projects_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_projects_list)
	host.add_child(scroll)
	_panes["projects"] = scroll

	# Tab 2: Server & Workspace Setup
	var setup_card := PanelContainer.new()
	setup_card.visible = false
	setup_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	setup_card.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, HubTheme.RADIUS_MD, 16, 14, 1))
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	setup_card.add_child(sv)

	var stitle := Label.new()
	stitle.text = "Hybrid Team Server (VPS / Dedicated / NAS + Forgejo)"
	stitle.add_theme_font_size_override("font_size", 14)
	sv.add_child(stitle)

	var sdesc := Label.new()
	sdesc.text = "Conecta a tu propio servidor Hybrid Team sin depender de GitHub. Tu copia local siempre funciona offline."
	sdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sdesc.add_theme_font_size_override("font_size", 12)
	sdesc.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	sv.add_child(sdesc)

	_server_input = _add_field(sv, "Server URL (HTTPS)", "https://team.mystudio.local")
	_workspace_input = _add_field(sv, "Workspace", "Core Studio")
	_user_input = _add_field(sv, "Member Handle", "marcel")

	var save_row := HBoxContainer.new()
	save_row.alignment = BoxContainer.ALIGNMENT_END
	var save_btn := Button.new()
	save_btn.text = HubI18n.t("save")
	save_btn.theme_type_variation = &"PrimaryButton"
	save_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	save_btn.pressed.connect(_save_team_config)
	save_row.add_child(save_btn)
	sv.add_child(save_row)

	host.add_child(setup_card)
	_panes["setup"] = setup_card

	# Tab 3: Governance & Roles
	var gov_card := PanelContainer.new()
	gov_card.visible = false
	gov_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gov_card.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, HubTheme.RADIUS_MD, 16, 14, 1))
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 8)
	gov_card.add_child(gv)
	var gt := Label.new()
	gt.text = "Roles & Anti-Lockout Policy (>= 2 Admins)"
	gt.add_theme_font_size_override("font_size", 14)
	gv.add_child(gt)
	for line in [
		"• Admin (mínimo 2 recomendados): gestiona miembros, permisos, backups y desbloqueo de emergencia.",
		"• Maintainer: crea proyectos y puede liberar bloqueos expirados.",
		"• Developer: sincroniza checkpoints, bloquea escenas (.tscn) y gestiona tareas.",
		"• Viewer: acceso de lectura e inspección de actividad.",
		"• Arquitectura lista en Documentation/HybridTeam/ (pendiente despliegue del servidor Fase 0).",
	]:
		var l := Label.new()
		l.text = line
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 12)
		l.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
		gv.add_child(l)
	host.add_child(gov_card)
	_panes["roles"] = gov_card

	var tab_defs := [
		["projects", "Proyectos del equipo"],
		["setup", "Conectar servidor"],
		["roles", "Roles y permisos"],
	]
	for td in tab_defs:
		var tid := str(td[0])
		var b := Button.new()
		b.text = str(td[1])
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func() -> void: _set_tab(tid))
		tabs.add_child(b)
		_tab_btns[tid] = b

	_set_tab("projects")


func bind_manager(pm: ProjectManager) -> void:
	_pm = pm
	_pm.projects_changed.connect(func(_items: Array[Dictionary]) -> void: refresh_view())
	refresh_view()


func get_section_title() -> String:
	return HubI18n.t("nav_team")


func apply_locale() -> void:
	refresh_view()


func on_activated() -> void:
	refresh_view()


func _set_tab(tab_id: String) -> void:
	for k in _panes:
		(_panes[k] as Control).visible = (k == tab_id)
		(_tab_btns[k] as Button).theme_type_variation = &"PrimaryButton" if k == tab_id else &""


func refresh_view() -> void:
	var cfg := HubConfigStore.instance()
	var url := str(cfg.get_value("team_server_url", "")) if cfg else ""
	var ws := str(cfg.get_value("team_workspace", "")) if cfg else ""
	var usr := str(cfg.get_value("team_username", "")) if cfg else ""

	if url.is_empty():
		_server_label.text = "Modo local (sin servidor conectado) — Configura tu servidor VPS/NAS en 'Conectar servidor'"
	else:
		_server_label.text = "%s  |  Workspace: %s  |  Usuario: %s" % [url, ws if not ws.is_empty() else "Default", usr if not usr.is_empty() else "local"]

	_server_input.text = url
	_workspace_input.text = ws
	_user_input.text = usr

	for ch in _projects_list.get_children():
		_projects_list.remove_child(ch)
		ch.queue_free()

	var projects: Array[Dictionary] = _pm.list_projects() if _pm != null else []
	if projects.is_empty():
		var empty := EmptyStatePanel.new()
		empty.configure("team", "Sin proyectos vinculados todavía", "Crea un proyecto en Proyectos o conecta tu servidor propio de Hybrid Team.", HubI18n.t("nav_projects"), "Conectar servidor")
		empty.primary_action_pressed.connect(func() -> void: navigate_requested.emit("projects"))
		empty.secondary_action_pressed.connect(func() -> void: _set_tab("setup"))
		_projects_list.add_child(empty)
		return

	for p in projects:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, HubTheme.RADIUS_MD, 14, 10, 1))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nl := Label.new()
		nl.text = str(p.get("name", ""))
		nl.add_theme_font_size_override("font_size", 13)
		info.add_child(nl)
		var pl := Label.new()
		pl.text = "%s  |  %s" % [str(p.get("path", "")), "Listo para sincronizar" if not url.is_empty() else "Solo local (offline-first)"]
		pl.add_theme_font_size_override("font_size", 11)
		pl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
		info.add_child(pl)
		row.add_child(info)
		var open_b := Button.new()
		open_b.text = HubI18n.t("open")
		open_b.theme_type_variation = &"PrimaryButton"
		open_b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var pid := str(p.get("id", ""))
		open_b.pressed.connect(func() -> void:
			if _pm != null:
				var res := _pm.open_project(pid)
				status_requested.emit(StatusBanner.Level.SUCCESS if bool(res["ok"]) else StatusBanner.Level.ERROR, "Abriendo editor..." if bool(res["ok"]) else str(res["error"]))
		)
		row.add_child(open_b)
		_projects_list.add_child(card)


func _save_team_config() -> void:
	var cfg := HubConfigStore.instance()
	if cfg == null:
		return
	var url := _server_input.text.strip_edges()
	if not url.is_empty() and not url.begins_with("https://") and not url.begins_with("http://127.0.0.1") and not url.begins_with("http://localhost"):
		status_requested.emit(StatusBanner.Level.ERROR, "Usa https:// para tu servidor Hybrid Team (o localhost en desarrollo).")
		return
	cfg.save_settings({
		"team_server_url": url,
		"team_workspace": _workspace_input.text.strip_edges(),
		"team_username": _user_input.text.strip_edges(),
	})
	status_requested.emit(StatusBanner.Level.SUCCESS, "Configuración de Hybrid Team guardada localmente.")
	refresh_view()


func _add_field(parent: VBoxContainer, label_txt: String, ph: String) -> LineEdit:
	var l := Label.new()
	l.text = label_txt
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	parent.add_child(l)
	var le := LineEdit.new()
	le.placeholder_text = ph
	parent.add_child(le)
	return le
