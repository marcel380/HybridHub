class_name ActivityView
extends VBoxContainer

## Live Activity & Presence screen showing local workspace status, installed engine status,
## and recent real activity from ProjectManager & EngineVersionManager.

signal navigate_requested(section_id: String)

const SECTION_ID := "activity"

var _pm: ProjectManager = null
var _vm: EngineVersionManager = null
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

	# Left: Presence & Active Locks
	var left_card := PanelContainer.new()
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_card.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, HubTheme.RADIUS_MD, 14, 12, 1))
	split.add_child(left_card)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left_card.add_child(lv)
	var lt := Label.new()
	lt.text = "Presencia y bloqueos"
	lt.add_theme_font_size_override("font_size", 14)
	lv.add_child(lt)
	lv.add_child(HSeparator.new())

	_presence_list = VBoxContainer.new()
	_presence_list.add_theme_constant_override("separation", 8)
	lv.add_child(_presence_list)

	# Right: Recent Activity Feed
	var right_card := PanelContainer.new()
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_card.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, HubTheme.RADIUS_MD, 14, 12, 1))
	split.add_child(right_card)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	right_card.add_child(rv)
	var rt := Label.new()
	rt.text = "Actividad reciente"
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


func bind_managers(pm: ProjectManager, vm: EngineVersionManager) -> void:
	_pm = pm
	_vm = vm
	if _pm:
		_pm.projects_changed.connect(func(_i: Array[Dictionary]) -> void: refresh_view())
	if _vm:
		_vm.installed_changed.connect(func(_i: Array[Dictionary]) -> void: refresh_view())
		_vm.transfer_history_changed.connect(func(_i: Array[Dictionary]) -> void: refresh_view())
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

	var cfg := HubConfigStore.instance()
	var usr := str(cfg.get_value("team_username", "")) if cfg else ""
	var srv := str(cfg.get_value("team_server_url", "")) if cfg else ""

	# Local user presence card
	var me := PanelContainer.new()
	me.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_ELEVATED, HubTheme.COLOR_BORDER, HubTheme.RADIUS_SM, 12, 8, 1))
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 3)
	me.add_child(mv)
	var mtitle := Label.new()
	mtitle.text = "%s (Tú) — Local" % (usr if not usr.is_empty() else "Desarrollador")
	mtitle.add_theme_font_size_override("font_size", 13)
	mv.add_child(mtitle)
	var msub := Label.new()
	msub.text = ("Servidor equipo: " + srv) if not srv.is_empty() else "Sin servidor remoto conectado — presencia en tiempo real lista para Hybrid Team Server."
	msub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msub.add_theme_font_size_override("font_size", 11)
	msub.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	mv.add_child(msub)
	_presence_list.add_child(me)

	if srv.is_empty():
		var cfg_btn := Button.new()
		cfg_btn.text = "Configurar servidor Hybrid Team"
		cfg_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cfg_btn.pressed.connect(func() -> void: navigate_requested.emit("team"))
		_presence_list.add_child(cfg_btn)

	# Build real local feed from projects, engines, and transfers
	var events: Array[String] = []
	if _vm:
		for tr in _vm.transfer_history:
			events.append("[%s] %s — %s" % [str(tr.get("status", "")), str(tr.get("name", "")), str(tr.get("detail", ""))])
		for eng in _vm.get_installed():
			events.append("[MOTOR] %s v%s (%s)" % [str(eng.get("name", "")), str(eng.get("version", "")), str(eng.get("status", ""))])
	if _pm:
		for p in _pm.list_projects():
			events.append("[PROYECTO] %s — %s (%s)" % [str(p.get("name", "")), str(p.get("project_type", "")), str(p.get("last_opened", "")).left(16)])

	if events.is_empty():
		var el := Label.new()
		el.text = "Todavía no hay actividad registrada. Instala una versión o crea un proyecto."
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		el.add_theme_font_size_override("font_size", 12)
		el.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
		_feed_list.add_child(el)
		return

	for ev in events:
		var ec := PanelContainer.new()
		ec.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_ELEVATED, HubTheme.COLOR_BORDER, HubTheme.RADIUS_SM, 10, 8, 1))
		var l := Label.new()
		l.text = ev
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 12)
		ec.add_child(l)
		_feed_list.add_child(ec)
