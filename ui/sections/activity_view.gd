class_name ActivityView
extends VBoxContainer

## Live Activity & Presence screen.
## NEVER invents fake users or simulated activity: displays real local user presence,
## real connected WebSocket peers (when self-hosted backend is online), pending offline sync queue,
## conflict alerts, and real chronological activity events.

signal navigate_requested(section_id: String)

const SECTION_ID := "activity"

var _pm: ProjectManager = null
var _vm: EngineVersionManager = null
var _team: HybridTeamClient = null
var _presence_list: VBoxContainer
var _feed_list: VBoxContainer


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)

	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	add_child(split)

	# Left: Real Presence, Offline Sync Queue & Conflicts
	var left_card := PanelContainer.new()
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(left_card)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left_card.add_child(lv)
	var lt := Label.new()
	lt.text = "Presencia y estado de sincronización"
	lt.add_theme_font_size_override("font_size", 14)
	lv.add_child(lt)
	lv.add_child(HSeparator.new())

	var lscroll := ScrollContainer.new()
	lscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(lscroll)

	_presence_list = VBoxContainer.new()
	_presence_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_presence_list.add_theme_constant_override("separation", 8)
	lscroll.add_child(_presence_list)

	# Right: Real Chronological Activity Feed
	var right_card := PanelContainer.new()
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(right_card)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	right_card.add_child(rv)
	var rt := Label.new()
	rt.text = "Registro real de actividad"
	rt.add_theme_font_size_override("font_size", 14)
	rv.add_child(rt)
	rv.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(scroll)

	_feed_list = VBoxContainer.new()
	_feed_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feed_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_feed_list)


func bind_managers(pm: ProjectManager, vm: EngineVersionManager, team_client: HybridTeamClient = null) -> void:
	_pm = pm
	_vm = vm
	_team = team_client
	if _pm:
		_pm.projects_changed.connect(func(_i: Array[Dictionary]) -> void: refresh_view())
	if _vm:
		_vm.installed_changed.connect(func(_i: Array[Dictionary]) -> void: refresh_view())
		_vm.transfer_history_changed.connect(func(_i: Array[Dictionary]) -> void: refresh_view())
	if _team:
		_team.state_changed.connect(refresh_view)
	refresh_view()


func get_section_title() -> String:
	return HubI18n.t("nav_activity")


func apply_locale() -> void:
	refresh_view()


func on_activated() -> void:
	refresh_view()


func refresh_view() -> void:
	for ch in _presence_list.get_children():
		_presence_list.remove_child(ch)
		ch.queue_free()
	for ch in _feed_list.get_children():
		_feed_list.remove_child(ch)
		ch.queue_free()

	var conn_label := _team.get_connection_label() if _team else "LOCAL"
	var conn_detail := _team.get_connection_detail() if _team else "Modo local"
	var pending := _team.get_pending_sync_count() if _team else 0
	var local_user := _team.get_local_user_name() if _team else "Local Dev"

	# 1. Explicit Backend / Local State Banner (Honest — never invents remote users)
	_presence_list.add_child(_make_info_box(
		"[%s] %s (Tú)" % [conn_label, local_user],
		conn_detail
	))

	# 2. Pending Offline Sync Queue
	if pending > 0:
		_presence_list.add_child(_make_info_box(
			"Cola offline: %d cambio(s) pendiente(s)" % pending,
			"Tus acciones están guardadas de forma segura en disco y se sincronizarán al conectar con tu servidor Hybrid Team."
		))

	# 3. Real Conflicts (if detected by Git scan)
	if _team:
		for cf in _team.get_conflicts():
			_presence_list.add_child(_make_info_box(
				"[CONFLICTO] %s" % str(cf.get("project", "")),
				"Archivos en conflicto: %s" % ", ".join(cf.get("files", []))
			))

	# 4. Real Connected Remote Peers (only shown if a real WebSocket server sent presence)
	var peers: Array[Dictionary] = _team.get_remote_peers() if _team else []
	if peers.is_empty():
		var note := Label.new()
		note.text = "Estado de desarrollo / local: no hay otros miembros remotos conectados (no se simulan usuarios ficticios)."
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.add_theme_font_size_override("font_size", 11)
		note.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
		_presence_list.add_child(note)

		var btn := Button.new()
		btn.text = "Ir a Hybrid Team"
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(func() -> void: navigate_requested.emit("team"))
		_presence_list.add_child(btn)
	else:
		for peer in peers:
			_presence_list.add_child(_make_info_box(
				"[ONLINE] %s" % str(peer.get("name", "Miembro")),
				"%s — %s" % [str(peer.get("project", "")), str(peer.get("file", "En Hub"))]
			))

	# 5. Real Chronological Feed (Team client events + real transfers + real projects)
	var events: Array[String] = []
	if _team:
		for ev in _team.get_activity():
			var ts := str(ev.get("timestamp", "")).replace("T", " ").left(16)
			events.append("[%s] %s (%s)" % [str(ev.get("category", "INFO")), str(ev.get("summary", "")), ts])
	if _vm:
		for tr in _vm.transfer_history:
			events.append("[DESCARGA: %s] %s — %s" % [str(tr.get("status", "")), str(tr.get("name", "")), str(tr.get("detail", ""))])
	if _pm:
		for p in _pm.list_projects():
			events.append("[PROYECTO] %s (%s) — último acceso: %s" % [str(p.get("name", "")), str(p.get("project_type", "")), str(p.get("last_opened", "")).replace("T", " ").left(16)])

	if events.is_empty():
		var el := Label.new()
		el.text = "Sin actividad registrada todavía. Crea un proyecto, instala una versión o añade una tarea."
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		el.add_theme_font_size_override("font_size", 12)
		el.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
		_feed_list.add_child(el)
		return

	for txt in events:
		var ec := PanelContainer.new()
		ec.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.NOIR_BLACK, HubTheme.COLOR_BORDER, HubTheme.RADIUS_SM, 10, 8, 1))
		var l := Label.new()
		l.text = txt
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 12)
		ec.add_child(l)
		_feed_list.add_child(ec)


func _make_info_box(title_txt: String, desc_txt: String) -> PanelContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.NOIR_BLACK, HubTheme.COLOR_BORDER, HubTheme.RADIUS_SM, 12, 9, 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	box.add_child(v)
	var tl := Label.new()
	tl.text = title_txt
	tl.add_theme_font_size_override("font_size", 12)
	v.add_child(tl)
	var dl := Label.new()
	dl.text = desc_txt
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dl.add_theme_font_size_override("font_size", 11)
	dl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	v.add_child(dl)
	return box
