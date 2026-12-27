class_name TasksView
extends Control

## Real offline-first local Task Manager persisted to user://hybrid_hub_tasks.json.
## Extra actions (creating a task) open a dedicated centered modal window with all fields.

signal status_requested(level: int, message: String)

const SECTION_ID := "tasks"
const TASKS_PATH := "user://hybrid_hub_tasks.json"
const STATUSES := ["To Do", "In Progress", "Review", "Done"]
const PRIORITIES := ["Low", "Medium", "High"]

var _pm: ProjectManager = null
var _team: HybridTeamClient = null
var _tasks: Array[Dictionary] = []
var _filter_status: String = "All"
var _selected_id: String = ""
var _filter_btns: Dictionary = {}
var _list_box: VBoxContainer
var _detail_box: VBoxContainer

# Dedicated Create Task Modal Window
var _create_modal: Control
var _m_card: PanelContainer
var _m_title: LineEdit
var _m_desc: TextEdit
var _m_project: OptionButton
var _m_file: LineEdit
var _m_prio: OptionButton
var _m_status: OptionButton
var _m_assignee: LineEdit
var _m_due: LineEdit
var _m_error: Label


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	var main := VBoxContainer.new()
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.add_theme_constant_override("separation", 12)
	add_child(main)

	# Clean Toolbar: Status Filters (left) + "+ New Task" Modal Trigger (right)
	var fbar := HBoxContainer.new()
	fbar.add_theme_constant_override("separation", 6)
	main.add_child(fbar)
	for st in ["All", "To Do", "In Progress", "Review", "Done"]:
		var fb := Button.new()
		fb.text = HubI18n.t("all") if st == "All" else st
		fb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		fb.pressed.connect(func() -> void:
			_filter_status = st
			_refresh()
		)
		fbar.add_child(fb)
		_filter_btns[st] = fb

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fbar.add_child(sp)

	var new_btn := Button.new()
	new_btn.text = "+ Nueva tarea"
	new_btn.theme_type_variation = &"PrimaryButton"
	new_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	new_btn.pressed.connect(open_create_modal)
	fbar.add_child(new_btn)

	# Split: Task list (left) + Task Detail & Comments Drawer (right)
	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	main.add_child(split)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_box)

	var detail_card := PanelContainer.new()
	detail_card.custom_minimum_size = Vector2(310, 0)
	detail_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(detail_card)

	var dscroll := ScrollContainer.new()
	dscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_card.add_child(dscroll)

	_detail_box = VBoxContainer.new()
	_detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_box.add_theme_constant_override("separation", 8)
	dscroll.add_child(_detail_box)

	_build_create_modal()
	_load_tasks()
	_refresh()


func bind_manager(pm: ProjectManager, team_client: HybridTeamClient = null) -> void:
	_pm = pm
	_team = team_client


func has_open_modal() -> bool:
	return _create_modal.visible


func get_section_title() -> String:
	return HubI18n.t("nav_tasks")


func apply_locale() -> void:
	if _filter_btns.has("All"):
		(_filter_btns["All"] as Button).text = HubI18n.t("all")
	_refresh()


func on_activated() -> void:
	_refresh()


func open_create_modal() -> void:
	_m_title.text = ""
	_m_desc.text = ""
	_m_file.text = ""
	_m_assignee.text = str(HubConfigStore.instance().get_value("team_username", "")) if HubConfigStore.instance() else ""
	_m_due.text = ""
	_m_prio.select(1)
	_m_status.select(0)
	_m_error.visible = false

	_m_project.clear()
	_m_project.add_item("General (Sin proyecto)")
	if _pm != null:
		for p in _pm.list_projects():
			_m_project.add_item(str(p.get("name", "")))
	_m_project.select(0)

	_m_card.add_theme_stylebox_override("panel", HubTheme.make_modal_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER_STRONG, HubTheme.RADIUS_LG, 20, 18, 1))
	_create_modal.visible = true
	if DisplayServer.get_name() != "headless":
		_create_modal.modulate.a = 0.0
		create_tween().tween_property(_create_modal, "modulate:a", 1.0, 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_m_title.grab_focus()


func close_create_modal() -> void:
	_create_modal.visible = false


func _build_create_modal() -> void:
	_create_modal = Control.new()
	_create_modal.visible = false
	_create_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_create_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_create_modal)

	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.1, 0.1, 0.45)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_create_modal.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_create_modal.add_child(center)

	_m_card = PanelContainer.new()
	_m_card.custom_minimum_size = Vector2(560, 480)
	_m_card.add_theme_stylebox_override("panel", HubTheme.make_modal_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER_STRONG, HubTheme.RADIUS_LG, 20, 18, 1))
	center.add_child(_m_card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_m_card.add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var htitle := Label.new()
	htitle.text = "Nueva tarea"
	htitle.add_theme_font_size_override("font_size", 16)
	htitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(htitle)
	var close_x := Button.new()
	close_x.text = HubI18n.t("close")
	close_x.pressed.connect(close_create_modal)
	hdr.add_child(close_x)

	v.add_child(HSeparator.new())

	_m_title = _add_line(v, "Título *", "Ej. Ajustar salto y cámara del jugador")

	v.add_child(_lbl("Descripción"))
	_m_desc = TextEdit.new()
	_m_desc.placeholder_text = "Detalles, objetivos y pasos a comprobar..."
	_m_desc.custom_minimum_size = Vector2(0, 74)
	_m_desc.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	v.add_child(_m_desc)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 10)
	v.add_child(row1)

	var pcol := VBoxContainer.new()
	pcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pcol.add_theme_constant_override("separation", 3)
	pcol.add_child(_lbl("Proyecto"))
	_m_project = OptionButton.new()
	pcol.add_child(_m_project)
	row1.add_child(pcol)

	var fcol := VBoxContainer.new()
	fcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fcol.add_theme_constant_override("separation", 3)
	_m_file = _add_line(fcol, "Escena / Archivo vinculado", "scenes/main.tscn")
	row1.add_child(fcol)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	v.add_child(row2)

	var pr_col := VBoxContainer.new()
	pr_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pr_col.add_theme_constant_override("separation", 3)
	pr_col.add_child(_lbl("Prioridad"))
	_m_prio = OptionButton.new()
	for p in PRIORITIES:
		_m_prio.add_item(p)
	pr_col.add_child(_m_prio)
	row2.add_child(pr_col)

	var st_col := VBoxContainer.new()
	st_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_col.add_theme_constant_override("separation", 3)
	st_col.add_child(_lbl("Estado inicial"))
	_m_status = OptionButton.new()
	for s in STATUSES:
		_m_status.add_item(s)
	st_col.add_child(_m_status)
	row2.add_child(st_col)

	var row3 := HBoxContainer.new()
	row3.add_theme_constant_override("separation", 10)
	v.add_child(row3)

	var a_col := VBoxContainer.new()
	a_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a_col.add_theme_constant_override("separation", 3)
	_m_assignee = _add_line(a_col, "Asignado a", "Nombre o miembro del equipo")
	row3.add_child(a_col)

	var d_col := VBoxContainer.new()
	d_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_col.add_theme_constant_override("separation", 3)
	_m_due = _add_line(d_col, "Fecha límite (opcional)", "YYYY-MM-DD")
	row3.add_child(d_col)

	_m_error = Label.new()
	_m_error.visible = false
	_m_error.add_theme_font_size_override("font_size", 11)
	_m_error.add_theme_color_override("font_color", HubTheme.COLOR_ERROR)
	v.add_child(_m_error)

	v.add_child(HSeparator.new())

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 8)
	v.add_child(foot)

	var cancel_btn := Button.new()
	cancel_btn.text = HubI18n.t("cancel")
	cancel_btn.pressed.connect(close_create_modal)
	foot.add_child(cancel_btn)

	var create_btn := Button.new()
	create_btn.text = "Crear tarea"
	create_btn.theme_type_variation = &"PrimaryButton"
	create_btn.pressed.connect(_submit_create_modal)
	foot.add_child(create_btn)


func _submit_create_modal() -> void:
	var title := _m_title.text.strip_edges()
	if title.is_empty():
		_m_error.text = "El título de la tarea es obligatorio."
		_m_error.visible = true
		return
	var tid := "task_%d" % Time.get_ticks_usec()
	var proj_label := _m_project.get_item_text(_m_project.selected) if _m_project.selected > 0 else ""
	_tasks.push_front({
		"id": tid,
		"title": title,
		"description": _m_desc.text.strip_edges(),
		"project": proj_label,
		"file": _m_file.text.strip_edges(),
		"priority": PRIORITIES[clampi(_m_prio.selected, 0, PRIORITIES.size() - 1)],
		"status": STATUSES[clampi(_m_status.selected, 0, STATUSES.size() - 1)],
		"assignee": _m_assignee.text.strip_edges(),
		"due_date": _m_due.text.strip_edges(),
		"comments": [],
	})
	_selected_id = tid
	_save_tasks()
	if _team != null:
		_team.queue_operation("task.create", {"id": tid, "title": title, "project": proj_label})
		_team.record_activity("TASK", "Tarea creada: '%s'" % title)
	close_create_modal()
	_refresh()
	status_requested.emit(StatusBanner.Level.SUCCESS, "Tarea '%s' creada." % title)


func _load_tasks() -> void:
	_tasks.clear()
	if not FileAccess.file_exists(TASKS_PATH):
		return
	var f := FileAccess.open(TASKS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_ARRAY:
		for item in parsed:
			if typeof(item) == TYPE_DICTIONARY:
				_tasks.append(item)


func _save_tasks() -> void:
	var f := FileAccess.open(TASKS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_tasks, "\t"))
		f.close()


func _refresh() -> void:
	for st in _filter_btns:
		(_filter_btns[st] as Button).theme_type_variation = &"PrimaryButton" if st == _filter_status else &""

	for ch in _list_box.get_children():
		_list_box.remove_child(ch)
		ch.queue_free()

	var visible_tasks: Array[Dictionary] = []
	for t in _tasks:
		if _filter_status == "All" or str(t.get("status", "")) == _filter_status:
			visible_tasks.append(t)

	if visible_tasks.is_empty():
		var empty := EmptyStatePanel.new()
		empty.configure("tasks", "Sin tareas todavía", "Pulsa '+ Nueva tarea' para abrir la ventana de creación con todos los campos.", "+ Nueva tarea")
		empty.primary_action_pressed.connect(open_create_modal)
		_list_box.add_child(empty)
	else:
		if _selected_id.is_empty():
			_selected_id = str(visible_tasks[0]["id"])
		for t in visible_tasks:
			var tid := str(t["id"])
			var selected := (tid == _selected_id)
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_ACTIVE if selected else HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER_STRONG if selected else HubTheme.COLOR_BORDER, HubTheme.RADIUS_MD, 12, 9, 2 if selected else 1))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			card.add_child(row)

			var v := VBoxContainer.new()
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var tl := Label.new()
			tl.text = "[%s] %s" % [str(t.get("status", "To Do")), str(t.get("title", ""))]
			tl.add_theme_font_size_override("font_size", 13)
			v.add_child(tl)
			var parts: Array[String] = ["Prio: " + str(t.get("priority", "Medium"))]
			if not str(t.get("project", "")).is_empty():
				parts.append(str(t["project"]))
			if not str(t.get("assignee", "")).is_empty():
				parts.append("@" + str(t["assignee"]))
			if not str(t.get("file", "")).is_empty():
				parts.append(str(t["file"]))
			var ml := Label.new()
			ml.text = "  |  ".join(parts)
			ml.add_theme_font_size_override("font_size", 11)
			ml.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
			v.add_child(ml)
			row.add_child(v)

			var step_btn := Button.new()
			step_btn.text = "Avanzar"
			step_btn.pressed.connect(func() -> void: _cycle_status(tid))
			row.add_child(step_btn)

			var sel_btn := Button.new()
			sel_btn.text = "Ver"
			sel_btn.pressed.connect(func() -> void:
				_selected_id = tid
				_refresh()
			)
			row.add_child(sel_btn)
			_list_box.add_child(card)

	_rebuild_detail()


func _rebuild_detail() -> void:
	for ch in _detail_box.get_children():
		_detail_box.remove_child(ch)
		ch.queue_free()

	var current: Dictionary = {}
	for t in _tasks:
		if str(t["id"]) == _selected_id:
			current = t
			break

	var head := Label.new()
	head.text = "Detalle y comentarios"
	head.add_theme_font_size_override("font_size", 13)
	_detail_box.add_child(head)
	_detail_box.add_child(HSeparator.new())

	if current.is_empty():
		var hint := Label.new()
		hint.text = "Selecciona una tarea para inspeccionar su descripción, proyecto, archivo y comentarios."
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.add_theme_font_size_override("font_size", 12)
		hint.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
		_detail_box.add_child(hint)
		return

	var tid := str(current["id"])
	var tl := Label.new()
	tl.text = str(current["title"])
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.add_theme_font_size_override("font_size", 14)
	_detail_box.add_child(tl)

	var desc_txt := str(current.get("description", ""))
	if not desc_txt.is_empty():
		var dl := Label.new()
		dl.text = desc_txt
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.add_theme_font_size_override("font_size", 12)
		_detail_box.add_child(dl)

	var ml := Label.new()
	ml.text = "Estado: %s  |  Prioridad: %s\nProyecto: %s\nArchivo: %s\nAsignado: %s  |  Límite: %s" % [
		str(current.get("status", "To Do")),
		str(current.get("priority", "Medium")),
		str(current.get("project", "")) if not str(current.get("project", "")).is_empty() else "—",
		str(current.get("file", "")) if not str(current.get("file", "")).is_empty() else "—",
		str(current.get("assignee", "")) if not str(current.get("assignee", "")).is_empty() else "—",
		str(current.get("due_date", "")) if not str(current.get("due_date", "")).is_empty() else "—",
	]
	ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ml.add_theme_font_size_override("font_size", 11)
	ml.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	_detail_box.add_child(ml)

	_detail_box.add_child(HSeparator.new())
	var comments: Array = current.get("comments", [])
	for c in comments:
		var cp := PanelContainer.new()
		cp.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_ELEVATED, HubTheme.COLOR_BORDER, 4, 8, 6, 1))
		var cl := Label.new()
		cl.text = str(c)
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cl.add_theme_font_size_override("font_size", 11)
		cp.add_child(cl)
		_detail_box.add_child(cp)

	var cin := LineEdit.new()
	cin.placeholder_text = "Añadir comentario..."
	_detail_box.add_child(cin)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	_detail_box.add_child(actions)

	var cbtn := Button.new()
	cbtn.text = "Comentar"
	cbtn.theme_type_variation = &"PrimaryButton"
	cbtn.pressed.connect(func() -> void:
		var txt := cin.text.strip_edges()
		if txt.is_empty():
			return
		for i in _tasks.size():
			if str(_tasks[i]["id"]) == tid:
				(_tasks[i]["comments"] as Array).append(txt)
				break
		_save_tasks()
		_refresh()
	)
	actions.add_child(cbtn)

	var del_btn := Button.new()
	del_btn.text = HubI18n.t("remove")
	del_btn.theme_type_variation = &"GhostButton"
	del_btn.pressed.connect(func() -> void:
		for i in _tasks.size():
			if str(_tasks[i]["id"]) == tid:
				_tasks.remove_at(i)
				break
		_selected_id = ""
		_save_tasks()
		_refresh()
	)
	actions.add_child(del_btn)


func _cycle_status(tid: String) -> void:
	for i in _tasks.size():
		if str(_tasks[i]["id"]) == tid:
			var idx := STATUSES.find(str(_tasks[i].get("status", "To Do")))
			_tasks[i]["status"] = STATUSES[(idx + 1) % STATUSES.size()]
			break
	_save_tasks()
	_refresh()


func _lbl(txt: String) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	return l


func _add_line(parent: VBoxContainer, lbl_txt: String, ph: String) -> LineEdit:
	parent.add_child(_lbl(lbl_txt))
	var le := LineEdit.new()
	le.placeholder_text = ph
	parent.add_child(le)
	return le
