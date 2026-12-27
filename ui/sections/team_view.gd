class_name TeamView
extends Control

## Final Stage 3 Hybrid Team MVP UI (ZERO GitHub dependency, ZERO invented activity).
## Every extra action opens a dedicated modal window: Create Team, Join Team, Invite Member.

signal status_requested(level: int, message: String)
signal navigate_requested(section_id: String)

const SECTION_ID := "team"

var _pm: ProjectManager = null
var _team: HybridTeamClient = null

var _conn_badge_lbl: Label
var _status_lbl: Label
var _team_select: OptionButton
var _tab_btns: Dictionary = {}
var _panes: Dictionary = {}
var _projects_list: VBoxContainer
var _members_list: VBoxContainer
var _invites_list: VBoxContainer
var _admin_health_lbl: Label

# Modal 1: Create Team
var _create_modal: Control
var _cm_card: PanelContainer
var _cm_name: LineEdit
var _cm_desc: LineEdit
var _cm_url: LineEdit
var _cm_user: LineEdit
var _cm_err: Label

# Modal 2: Join Team
var _join_modal: Control
var _jm_card: PanelContainer
var _jm_code: LineEdit
var _jm_url: LineEdit
var _jm_user: LineEdit
var _jm_err: Label

# Modal 3: Invite Member
var _invite_modal: Control
var _im_card: PanelContainer
var _im_contact: LineEdit
var _im_role: OptionButton
var _im_err: Label


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	var main := VBoxContainer.new()
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.add_theme_constant_override("separation", 12)
	add_child(main)

	# Connection & Workspace Strip
	var strip := PanelContainer.new()
	main.add_child(strip)

	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 10)
	strip.add_child(sr)

	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.NOIR_BLACK, HubTheme.COLOR_BORDER_STRONG, 4, 8, 3, 1))
	_conn_badge_lbl = Label.new()
	_conn_badge_lbl.text = "LOCAL"
	_conn_badge_lbl.add_theme_font_size_override("font_size", 10)
	badge.add_child(_conn_badge_lbl)
	sr.add_child(badge)

	_status_lbl = Label.new()
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	sr.add_child(_status_lbl)

	var join_btn := Button.new()
	join_btn.text = "Unirse con código"
	join_btn.tooltip_text = "Unirse a un equipo con código de invitación HYB-XXXX-XXXX"
	join_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	join_btn.pressed.connect(open_join_modal)
	sr.add_child(join_btn)

	var create_btn := Button.new()
	create_btn.text = "+ Crear equipo"
	create_btn.theme_type_variation = &"PrimaryButton"
	create_btn.tooltip_text = "Crear un nuevo espacio de trabajo Hybrid Team"
	create_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	create_btn.pressed.connect(open_create_modal)
	sr.add_child(create_btn)

	# Team Selector + Sub-tabs
	var nav_row := HBoxContainer.new()
	nav_row.add_theme_constant_override("separation", 8)
	main.add_child(nav_row)

	_team_select = OptionButton.new()
	_team_select.custom_minimum_size = Vector2(200, 0)
	_team_select.item_selected.connect(_on_team_selected)
	nav_row.add_child(_team_select)

	for td in [["projects", "Proyectos"], ["members", "Miembros y roles"], ["invites", "Invitaciones"]]:
		var tid := str(td[0])
		var b := Button.new()
		b.text = str(td[1])
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func() -> void: _set_tab(tid))
		nav_row.add_child(b)
		_tab_btns[tid] = b

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_row.add_child(sp)

	var probe_btn := Button.new()
	probe_btn.text = "Comprobar conexión"
	probe_btn.tooltip_text = "Probar conexión con el servidor propio de Hybrid Team"
	probe_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	probe_btn.pressed.connect(func() -> void:
		if _team != null:
			_team.probe_configured_server()
			status_requested.emit(StatusBanner.Level.INFO, _team.get_connection_detail())
	)
	nav_row.add_child(probe_btn)

	# Tab Content Host
	var host := MarginContainer.new()
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(host)

	# Pane 1: Team Projects + Git Conflict Check
	var p_scroll := ScrollContainer.new()
	p_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_projects_list = VBoxContainer.new()
	_projects_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_projects_list.add_theme_constant_override("separation", 8)
	p_scroll.add_child(_projects_list)
	host.add_child(p_scroll)
	_panes["projects"] = p_scroll

	# Pane 2: Members & RBAC Roles
	var m_box := VBoxContainer.new()
	m_box.visible = false
	m_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m_box.add_theme_constant_override("separation", 8)
	var m_hdr := HBoxContainer.new()
	m_box.add_child(m_hdr)
	_admin_health_lbl = Label.new()
	_admin_health_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_admin_health_lbl.add_theme_font_size_override("font_size", 12)
	_admin_health_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	m_hdr.add_child(_admin_health_lbl)
	var inv_btn := Button.new()
	inv_btn.text = "+ Invitar miembro"
	inv_btn.theme_type_variation = &"PrimaryButton"
	inv_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	inv_btn.pressed.connect(open_invite_modal)
	m_hdr.add_child(inv_btn)

	var m_scroll := ScrollContainer.new()
	m_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_members_list = VBoxContainer.new()
	_members_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_members_list.add_theme_constant_override("separation", 8)
	m_scroll.add_child(_members_list)
	m_box.add_child(m_scroll)
	host.add_child(m_box)
	_panes["members"] = m_box

	# Pane 3: Invitations
	var i_box := VBoxContainer.new()
	i_box.visible = false
	i_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	i_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	i_box.add_theme_constant_override("separation", 8)
	var i_hdr := HBoxContainer.new()
	i_box.add_child(i_hdr)
	var ih_lbl := Label.new()
	ih_lbl.text = "Invitaciones pendientes (sin GitHub — códigos propios de Hybrid Team)"
	ih_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ih_lbl.add_theme_font_size_override("font_size", 12)
	ih_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	i_hdr.add_child(ih_lbl)
	var inv_btn2 := Button.new()
	inv_btn2.text = "+ Nueva invitación"
	inv_btn2.theme_type_variation = &"PrimaryButton"
	inv_btn2.pressed.connect(open_invite_modal)
	i_hdr.add_child(inv_btn2)

	var i_scroll := ScrollContainer.new()
	i_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	i_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_invites_list = VBoxContainer.new()
	_invites_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_invites_list.add_theme_constant_override("separation", 8)
	i_scroll.add_child(_invites_list)
	i_box.add_child(i_scroll)
	host.add_child(i_box)
	_panes["invites"] = i_box

	_build_create_modal()
	_build_join_modal()
	_build_invite_modal()
	_set_tab("projects")


func bind_managers(pm: ProjectManager, team_client: HybridTeamClient) -> void:
	_pm = pm
	_team = team_client
	if _pm:
		_pm.projects_changed.connect(func(_i: Array[Dictionary]) -> void: refresh_view())
	if _team:
		_team.state_changed.connect(refresh_view)
	refresh_view()


func get_section_title() -> String:
	return HubI18n.t("nav_team")


func apply_locale() -> void:
	refresh_view()


func on_activated() -> void:
	refresh_view()


func has_open_modal() -> bool:
	return _create_modal.visible or _join_modal.visible or _invite_modal.visible


func close_any_modal() -> void:
	_create_modal.visible = false
	_join_modal.visible = false
	_invite_modal.visible = false


func open_create_modal() -> void:
	_cm_name.text = ""
	_cm_desc.text = ""
	_cm_url.text = _team.get_configured_server_url() if _team else ""
	_cm_user.text = _team.get_local_user_name() if _team else ""
	_cm_err.visible = false
	_create_modal.visible = true
	_animate_modal(_create_modal)
	_cm_name.grab_focus()


func open_join_modal() -> void:
	_jm_code.text = ""
	_jm_url.text = _team.get_configured_server_url() if _team else ""
	_jm_user.text = _team.get_local_user_name() if _team else ""
	_jm_err.visible = false
	_join_modal.visible = true
	_animate_modal(_join_modal)
	_jm_code.grab_focus()


func open_invite_modal() -> void:
	if _team == null or _team.get_active_team().is_empty():
		status_requested.emit(StatusBanner.Level.WARNING, "Primero crea un equipo para generar invitaciones.")
		open_create_modal()
		return
	_im_contact.text = ""
	_im_role.select(2)
	_im_err.visible = false
	_invite_modal.visible = true
	_animate_modal(_invite_modal)
	_im_contact.grab_focus()


func _set_tab(tab_id: String) -> void:
	for k in _panes:
		(_panes[k] as Control).visible = (k == tab_id)
		(_tab_btns[k] as Button).theme_type_variation = &"PrimaryButton" if k == tab_id else &""


func _on_team_selected(idx: int) -> void:
	if _team == null:
		return
	var teams := _team.get_teams()
	if idx >= 0 and idx < teams.size():
		_team.set_active_team(str(teams[idx]["id"]))


func refresh_view() -> void:
	if _team == null:
		return
	_conn_badge_lbl.text = _team.get_connection_label()
	_status_lbl.text = _team.get_connection_detail()

	var teams := _team.get_teams()
	var active := _team.get_active_team()
	var active_id := str(active.get("id", ""))
	_team_select.clear()
	if teams.is_empty():
		_team_select.add_item("Sin equipos todavía")
		_team_select.disabled = true
	else:
		_team_select.disabled = false
		var sel := 0
		for i in teams.size():
			_team_select.add_item(str(teams[i]["name"]))
			if str(teams[i]["id"]) == active_id:
				sel = i
		_team_select.select(sel)

	_rebuild_projects(active)
	_rebuild_members(active)
	_rebuild_invites(active)


func _rebuild_projects(active: Dictionary) -> void:
	for ch in _projects_list.get_children():
		_projects_list.remove_child(ch)
		ch.queue_free()

	if active.is_empty():
		var emp := EmptyStatePanel.new()
		emp.configure("team", "Ningún equipo creado todavía", "Crea un equipo propio (offline-first, sin GitHub) o únete con un código de invitación.", "+ Crear equipo", "Unirse con código")
		emp.primary_action_pressed.connect(open_create_modal)
		emp.secondary_action_pressed.connect(open_join_modal)
		_projects_list.add_child(emp)
		return

	var tid := str(active["id"])
	var linked_ids: Array = active.get("project_ids", [])
	var projects: Array[Dictionary] = _pm.list_projects() if _pm else []
	if projects.is_empty():
		var p_emp := EmptyStatePanel.new()
		p_emp.configure("projects", "Sin proyectos locales para vincular", "Crea o importa un proyecto primero en Proyectos para añadirlo a '%s'." % str(active["name"]), HubI18n.t("nav_projects"))
		p_emp.primary_action_pressed.connect(func() -> void: navigate_requested.emit("projects"))
		_projects_list.add_child(p_emp)
		return

	for p in projects:
		var pid := str(p["id"])
		var pname := str(p["name"])
		var ppath := str(p["path"])
		var is_linked := pid in linked_ids

		var card := PanelContainer.new()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nl := Label.new()
		nl.text = ("%s  [EN EQUIPO]" % pname) if is_linked else pname
		nl.add_theme_font_size_override("font_size", 13)
		info.add_child(nl)
		var pl := Label.new()
		pl.text = ppath
		pl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pl.add_theme_font_size_override("font_size", 11)
		pl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
		info.add_child(pl)
		row.add_child(info)

		if not is_linked:
			var link_b := Button.new()
			link_b.text = "Vincular al equipo"
			link_b.pressed.connect(func() -> void:
				_team.link_project_to_team(tid, pid, pname)
				status_requested.emit(StatusBanner.Level.SUCCESS, "Proyecto '%s' vinculado." % pname)
			)
			row.add_child(link_b)
		else:
			var chk_b := Button.new()
			chk_b.text = "Comprobar conflictos"
			chk_b.tooltip_text = "Inspecciona el repositorio local Git en busca de archivos en conflicto"
			chk_b.pressed.connect(func() -> void:
				var confs := _team.scan_project_conflicts(pname, ppath)
				if confs.is_empty():
					status_requested.emit(StatusBanner.Level.SUCCESS, "Sin conflictos locales en '%s'." % pname)
				else:
					status_requested.emit(StatusBanner.Level.WARNING, "Conflictos detectados en '%s': %s" % [pname, ", ".join(confs)])
			)
			row.add_child(chk_b)

		var open_b := Button.new()
		open_b.text = HubI18n.t("open")
		open_b.theme_type_variation = &"PrimaryButton"
		open_b.pressed.connect(func() -> void:
			if _pm:
				var res := _pm.open_project(pid)
				if bool(res["ok"]):
					_team.record_activity("OPEN", "Editor abierto para '%s'" % pname)
					status_requested.emit(StatusBanner.Level.SUCCESS, "Abriendo '%s'..." % pname)
				else:
					status_requested.emit(StatusBanner.Level.ERROR, str(res["error"]))
		)
		row.add_child(open_b)
		_projects_list.add_child(card)


func _rebuild_members(active: Dictionary) -> void:
	for ch in _members_list.get_children():
		_members_list.remove_child(ch)
		ch.queue_free()

	if active.is_empty():
		_admin_health_lbl.text = "Crea un equipo para gestionar miembros y permisos."
		return

	var tid := str(active["id"])
	var admins := _team.count_admins(tid)
	_admin_health_lbl.text = "Administradores: %d (%s)" % [admins, "OK >= 2 Admins" if admins >= 2 else "Recomendado: nombrar un 2.º Admin para evitar bloqueos"]

	for m in active.get("members", []):
		var mid := str(m.get("id", ""))
		var mname := str(m.get("name", ""))
		var mrole := str(m.get("role", "Developer"))
		var card := PanelContainer.new()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var nl := Label.new()
		nl.text = "%s%s" % [mname, " (Tú)" if bool(m.get("is_local", false)) else ""]
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.add_theme_font_size_override("font_size", 13)
		row.add_child(nl)

		var role_dd := OptionButton.new()
		for r in HybridTeamClient.ROLES:
			role_dd.add_item(r)
		role_dd.select(maxi(0, HybridTeamClient.ROLES.find(mrole)))
		role_dd.item_selected.connect(func(ridx: int) -> void:
			var res := _team.set_member_role(tid, mid, HybridTeamClient.ROLES[ridx])
			if not bool(res["ok"]):
				status_requested.emit(StatusBanner.Level.WARNING, str(res["error"]))
				refresh_view()
		)
		row.add_child(role_dd)
		_members_list.add_child(card)


func _rebuild_invites(active: Dictionary) -> void:
	for ch in _invites_list.get_children():
		_invites_list.remove_child(ch)
		ch.queue_free()

	if active.is_empty():
		return
	var tid := str(active["id"])
	var invs: Array = active.get("invitations", [])
	if invs.is_empty():
		var el := Label.new()
		el.text = "Sin invitaciones pendientes. Pulsa '+ Nueva invitación' para generar un código HYB-XXXX-XXXX."
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		el.add_theme_font_size_override("font_size", 12)
		el.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
		_invites_list.add_child(el)
		return

	for inv in invs:
		var code := str(inv.get("code", ""))
		var card := PanelContainer.new()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var lbl := Label.new()
		lbl.text = "%s  |  %s  |  Rol: %s" % [code, str(inv.get("contact", "")), str(inv.get("role", "Developer"))]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(lbl)

		var copy_b := Button.new()
		copy_b.text = "Copiar código"
		copy_b.pressed.connect(func() -> void:
			DisplayServer.clipboard_set(code)
			status_requested.emit(StatusBanner.Level.SUCCESS, "Código %s copiado." % code)
		)
		row.add_child(copy_b)

		var rev_b := Button.new()
		rev_b.text = "Revocar"
		rev_b.theme_type_variation = &"GhostButton"
		rev_b.pressed.connect(func() -> void:
			_team.revoke_invitation(tid, code)
			status_requested.emit(StatusBanner.Level.INFO, "Invitación %s revocada." % code)
		)
		row.add_child(rev_b)
		_invites_list.add_child(card)


func _build_create_modal() -> void:
	var pair := _make_modal_shell("Crear equipo (Hybrid Team)", Vector2(520, 410))
	_create_modal = pair["root"]
	_cm_card = pair["card"]
	var v: VBoxContainer = pair["body"]

	_cm_name = _add_field(v, "Nombre del equipo *", "Ej. Core Game Studio")
	_cm_desc = _add_field(v, "Descripción (opcional)", "Juego principal 2D/3D")
	_cm_url = _add_field(v, "Servidor propio HTTPS (opcional — vacío para modo local)", "https://team.mystudio.local")
	_cm_user = _add_field(v, "Tu nombre / usuario (Admin)", "marcel")
	_cm_err = _err_lbl(v)
	v.add_child(HSeparator.new())
	var foot := _modal_footer(v, func() -> void: _create_modal.visible = false, "Crear equipo", func() -> void:
		var res := _team.create_team(_cm_name.text, _cm_url.text, _cm_user.text, _cm_desc.text)
		if bool(res["ok"]):
			_create_modal.visible = false
			status_requested.emit(StatusBanner.Level.SUCCESS, "Equipo '%s' creado." % _cm_name.text.strip_edges())
		else:
			_cm_err.text = str(res["error"])
			_cm_err.visible = true
	)
	assert(foot != null)


func _build_join_modal() -> void:
	var pair := _make_modal_shell("Unirse a un equipo", Vector2(480, 340))
	_join_modal = pair["root"]
	_jm_card = pair["card"]
	var v: VBoxContainer = pair["body"]

	_jm_code = _add_field(v, "Código de invitación *", "HYB-XXXX-XXXX")
	_jm_url = _add_field(v, "URL del servidor (solo si es servidor remoto)", "https://team.mystudio.local")
	_jm_user = _add_field(v, "Tu nombre", "alex")
	_jm_err = _err_lbl(v)
	v.add_child(HSeparator.new())
	_modal_footer(v, func() -> void: _join_modal.visible = false, "Unirse", func() -> void:
		var res := _team.join_team_with_code(_jm_url.text, _jm_code.text, _jm_user.text)
		if bool(res["ok"]):
			_join_modal.visible = false
			status_requested.emit(StatusBanner.Level.SUCCESS, "Te has unido al equipo.")
		else:
			_jm_err.text = str(res["error"])
			_jm_err.visible = true
	)


func _build_invite_modal() -> void:
	var pair := _make_modal_shell("Invitar miembro al equipo", Vector2(460, 290))
	_invite_modal = pair["root"]
	_im_card = pair["card"]
	var v: VBoxContainer = pair["body"]

	_im_contact = _add_field(v, "Usuario o correo *", "elena@studio.local")
	var rl := Label.new()
	rl.text = "Rol inicial"
	rl.add_theme_font_size_override("font_size", 11)
	rl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	v.add_child(rl)
	_im_role = OptionButton.new()
	for r in HybridTeamClient.ROLES:
		_im_role.add_item(r)
	v.add_child(_im_role)
	_im_err = _err_lbl(v)
	v.add_child(HSeparator.new())
	_modal_footer(v, func() -> void: _invite_modal.visible = false, "Generar código", func() -> void:
		var tid := str(_team.get_active_team().get("id", ""))
		var res := _team.create_invitation(tid, _im_contact.text, HybridTeamClient.ROLES[_im_role.selected])
		if bool(res["ok"]):
			_invite_modal.visible = false
			_set_tab("invites")
			var code := str(res["invitation"]["code"])
			DisplayServer.clipboard_set(code)
			status_requested.emit(StatusBanner.Level.SUCCESS, "Invitación %s generada y copiada." % code)
		else:
			_im_err.text = str(res["error"])
			_im_err.visible = true
	)


func _make_modal_shell(title_txt: String, min_sz: Vector2) -> Dictionary:
	var mroot := Control.new()
	mroot.visible = false
	mroot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mroot.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(mroot)

	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.04, 0.04, 0.72)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	mroot.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mroot.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = min_sz
	card.add_theme_stylebox_override("panel", HubTheme.make_modal_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER_STRONG, HubTheme.RADIUS_LG, 20, 18, 1))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var tl := Label.new()
	tl.text = title_txt
	tl.add_theme_font_size_override("font_size", 15)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(tl)
	var cx := Button.new()
	cx.text = HubI18n.t("close")
	cx.pressed.connect(func() -> void: mroot.visible = false)
	hdr.add_child(cx)
	v.add_child(HSeparator.new())
	return {"root": mroot, "card": card, "body": v}


func _modal_footer(parent: VBoxContainer, on_cancel: Callable, ok_label: String, on_ok: Callable) -> HBoxContainer:
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 8)
	parent.add_child(foot)
	var cb := Button.new()
	cb.text = HubI18n.t("cancel")
	cb.pressed.connect(on_cancel)
	foot.add_child(cb)
	var ob := Button.new()
	ob.text = ok_label
	ob.theme_type_variation = &"PrimaryButton"
	ob.pressed.connect(on_ok)
	foot.add_child(ob)
	return foot


func _add_field(parent: VBoxContainer, lbl_txt: String, ph: String) -> LineEdit:
	var l := Label.new()
	l.text = lbl_txt
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	parent.add_child(l)
	var e := LineEdit.new()
	e.placeholder_text = ph
	parent.add_child(e)
	return e


func _err_lbl(parent: VBoxContainer) -> Label:
	var l := Label.new()
	l.visible = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 11)
	parent.add_child(l)
	return l


func _animate_modal(node: Control) -> void:
	if DisplayServer.get_name() == "headless":
		return
	node.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(node, "modulate:a", 1.0, 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
