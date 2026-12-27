class_name TasksView
extends VBoxContainer

## Real offline-first local Task Manager persisted to user://hybrid_hub_tasks.json.
## Supports statuses (To Do / In Progress / Review / Done), priorities, linked files, and comments.

signal status_requested(level: int, message: String)

const SECTION_ID := "tasks"
const TASKS_PATH := "user://hybrid_hub_tasks.json"
const STATUSES := ["To Do", "In Progress", "Review", "Done"]
const PRIORITIES := ["Low", "Medium", "High"]

var _tasks: Array[Dictionary] = []
var _filter_status: String = "All"
var _selected_id: String = ""
var _filter_btns: Dictionary = {}
var _list_box: VBoxContainer
var _detail_box: VBoxContainer
var _title_input: LineEdit
var _file_input: LineEdit
var _prio_select: OptionButton


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)

	# Quick-add bar
	var add_row := HBoxContainer.new()
	add_row.add_theme_constant_override("separation", 8)
	add_child(add_row)

	_title_input = LineEdit.new()
	_title_input.placeholder_text = "Nueva tarea (ej. Ajustar cámara 2D)..."
	_title_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_row.add_child(_title_input)

	_file_input = LineEdit.new()
	_file_input.placeholder_text = "Escena / archivo (opcional)"
	_file_input.custom_minimum_size = Vector2(180, 0)
	add_row.add_child(_file_input)

	_prio_select = OptionButton.new()
	for p in PRIORITIES:
		_prio_select.add_item(p)
	_prio_select.select(1)
	add_row.add_child(_prio_select)

	var add_btn := Button.new()
	add_btn.text = "+ Añadir"
	add_btn.theme_type_variation = &"PrimaryButton"
	add_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_btn.pressed.connect(_add_task)
	add_row.add_child(add_btn)

	# Status filters
	var fbar := HBoxContainer.new()
	fbar.add_theme_constant_override("separation", 6)
	add_child(fbar)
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

	# Split: Task list + Detail/Comments drawer
	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	add_child(split)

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
	detail_card.custom_minimum_size = Vector2(300, 0)
	detail_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_card.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, HubTheme.RADIUS_MD, 14, 12, 1))
	split.add_child(detail_card)

	_detail_box = VBoxContainer.new()
	_detail_box.add_theme_constant_override("separation", 8)
	detail_card.add_child(_detail_box)

	_load_tasks()
	_refresh()


func get_section_title() -> String:
	return HubI18n.t("nav_tasks")


func apply_locale() -> void:
	if _filter_btns.has("All"):
		(_filter_btns["All"] as Button).text = HubI18n.t("all")
	_refresh()


func on_activated() -> void:
	_refresh()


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


func _add_task() -> void:
	var title := _title_input.text.strip_edges()
	if title.is_empty():
		status_requested.emit(StatusBanner.Level.WARNING, "Escribe un título para la tarea.")
		return
	var tid := "task_%d" % Time.get_ticks_usec()
	_tasks.push_front({
		"id": tid,
		"title": title,
		"status": "To Do",
		"priority": PRIORITIES[clampi(_prio_select.selected, 0, PRIORITIES.size() - 1)],
		"file": _file_input.text.strip_edges(),
		"comments": [],
	})
	_title_input.text = ""
	_file_input.text = ""
	_selected_id = tid
	_save_tasks()
	_refresh()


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
		var el := Label.new()
		el.text = "Sin tareas aquí. Añade una tarea arriba (se guarda localmente para trabajar offline)."
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		el.add_theme_font_size_override("font_size", 12)
		el.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
		_list_box.add_child(el)
	else:
		if _selected_id.is_empty():
			_selected_id = str(visible_tasks[0]["id"])
		for t in visible_tasks:
			var tid := str(t["id"])
			var selected := (tid == _selected_id)
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_ELEVATED if selected else HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_ACCENT if selected else HubTheme.COLOR_BORDER, HubTheme.RADIUS_MD, 12, 9, 1))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			card.add_child(row)

			var v := VBoxContainer.new()
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var tl := Label.new()
			tl.text = "[%s] %s" % [str(t.get("status", "To Do")), str(t.get("title", ""))]
			tl.add_theme_font_size_override("font_size", 13)
			v.add_child(tl)
			var meta := "Prioridad: %s" % str(t.get("priority", "Medium"))
			if not str(t.get("file", "")).is_empty():
				meta += "  |  " + str(t["file"])
			var ml := Label.new()
			ml.text = meta
			ml.add_theme_font_size_override("font_size", 11)
			ml.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
			v.add_child(ml)
			row.add_child(v)

			var step_btn := Button.new()
			step_btn.text = "Avanzar"
			step_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			step_btn.pressed.connect(func() -> void: _cycle_status(tid))
			row.add_child(step_btn)

			var sel_btn := Button.new()
			sel_btn.text = "Ver"
			sel_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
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
		hint.text = "Selecciona una tarea para ver comentarios o cambiar su estado."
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

	var ml := Label.new()
	ml.text = "Estado: %s  |  Prioridad: %s\nArchivo: %s" % [str(current["status"]), str(current["priority"]), str(current.get("file", "")) if not str(current.get("file", "")).is_empty() else "—"]
	ml.add_theme_font_size_override("font_size", 11)
	ml.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	_detail_box.add_child(ml)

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
