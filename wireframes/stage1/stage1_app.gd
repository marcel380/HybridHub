class_name Stage1WireframeApp
extends Control

## Stage 1 Low-Fidelity Navigable Grayscale Prototype for Hybrid Hub.
## Strictly grayscale wireframes — zero final colors, typography, icons, gradients, or animations.

const NAV_GROUPS := [
	{"group": "WORKSPACE", "items": [
		{"id": "projects", "label": "Projects", "badge": ""},
		{"id": "team", "label": "Hybrid Team", "badge": ""},
		{"id": "activity", "label": "Live Activity", "badge": "2"},
		{"id": "tasks", "label": "Tasks", "badge": "3"},
	]},
	{"group": "ENGINE", "items": [
		{"id": "installs", "label": "Installs", "badge": "1"},
		{"id": "templates", "label": "Templates", "badge": ""},
		{"id": "downloads", "label": "Downloads", "badge": "1"},
	]},
	{"group": "GENERAL", "items": [
		{"id": "settings", "label": "Settings", "badge": ""},
		{"id": "account", "label": "Account", "badge": ""},
		{"id": "help", "label": "Help", "badge": ""},
	]},
]

var _sidebar: PanelContainer
var _nav_buttons: Dictionary = {}
var _screens: Dictionary = {}
var _screen_titles: Dictionary = {}
var _active_id: String = "projects"
var _title_lbl: Label
var _status_lbl: Label
var _status_bar: PanelContainer
var _wizard: WfNewProjectWizard
var _compact: bool = false


func _ready() -> void:
	theme = WfStyle.build_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = WfStyle.BG_CANVAS
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var shell := HBoxContainer.new()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shell.add_theme_constant_override("separation", 0)
	add_child(shell)

	# --- LEFT SIDEBAR ---
	_sidebar = PanelContainer.new()
	_sidebar.custom_minimum_size = Vector2(220, 0)
	_sidebar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb_box := WfStyle.box(WfStyle.BG_SIDEBAR, WfStyle.BORDER, 0, 10, 12, 0)
	sb_box.border_width_right = 1
	_sidebar.add_theme_stylebox_override("panel", sb_box)
	shell.add_child(_sidebar)

	var sb_v := VBoxContainer.new()
	sb_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sb_v.add_theme_constant_override("separation", 8)
	_sidebar.add_child(sb_v)

	# Wireframe Brand Slot
	var brand := HBoxContainer.new()
	brand.add_theme_constant_override("separation", 8)
	sb_v.add_child(brand)
	brand.add_child(WfStyle.placeholder_box("[H]", Vector2(28, 28)))
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 0)
	bv.add_child(WfStyle.label("Hybrid Hub", 13))
	bv.add_child(WfStyle.label("STAGE 1 WIREFRAME", 9, WfStyle.TEXT_MUTED))
	brand.add_child(bv)

	sb_v.add_child(HSeparator.new())

	# Grouped Navigation
	var nav_scroll := ScrollContainer.new()
	nav_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sb_v.add_child(nav_scroll)

	var nav_list := VBoxContainer.new()
	nav_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_list.add_theme_constant_override("separation", 4)
	nav_scroll.add_child(nav_list)

	for grp in NAV_GROUPS:
		var gl := WfStyle.label(str(grp["group"]), 10, WfStyle.TEXT_MUTED)
		nav_list.add_child(gl)
		for item in grp["items"]:
			var id := str(item["id"])
			var lbl := str(item["label"])
			var badge := str(item["badge"])
			_screen_titles[id] = lbl
			var btn := Button.new()
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.text = ("[ ] %s  [%s]" % [lbl, badge]) if not badge.is_empty() else ("[ ] " + lbl)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.pressed.connect(func() -> void: select_screen(id))
			nav_list.add_child(btn)
			_nav_buttons[id] = btn
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 6)
		nav_list.add_child(gap)

	sb_v.add_child(HSeparator.new())

	# Footer Server Status + Collapse Toggle
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	sb_v.add_child(foot)
	var srv_tag := WfStyle.tag("TEAM: SELF-HOSTED", false)
	srv_tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(srv_tag)
	var col_btn := Button.new()
	col_btn.text = "<"
	col_btn.pressed.connect(func() -> void:
		_compact = not _compact
		_sidebar.custom_minimum_size.x = 120 if _compact else 220
		col_btn.text = ">" if _compact else "<"
	)
	foot.add_child(col_btn)

	# --- MAIN CONTENT PANE ---
	var main_margin := MarginContainer.new()
	main_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_margin.add_theme_constant_override("margin_left", 20)
	main_margin.add_theme_constant_override("margin_right", 20)
	main_margin.add_theme_constant_override("margin_top", 14)
	main_margin.add_theme_constant_override("margin_bottom", 14)
	shell.add_child(main_margin)

	var main_v := VBoxContainer.new()
	main_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_v.add_theme_constant_override("separation", 10)
	main_margin.add_child(main_v)

	# Top Bar (52px)
	var top := HBoxContainer.new()
	top.custom_minimum_size = Vector2(0, 38)
	top.add_theme_constant_override("separation", 10)
	main_v.add_child(top)
	_title_lbl = WfStyle.label("Projects", 20)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title_lbl)
	top.add_child(WfStyle.tag("STAGE 1: GRAYSCALE STRUCTURE ONLY"))
	var wiz_btn := Button.new()
	wiz_btn.text = "Open New Project Wizard"
	wiz_btn.pressed.connect(func() -> void: open_wizard(0))
	top.add_child(wiz_btn)

	main_v.add_child(HSeparator.new())

	# Feedback Banner
	_status_bar = WfStyle.card(10, 6)
	_status_bar.visible = false
	main_v.add_child(_status_bar)
	var st_row := HBoxContainer.new()
	_status_bar.add_child(st_row)
	_status_lbl = WfStyle.label("", 11, WfStyle.TEXT_SECONDARY)
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_row.add_child(_status_lbl)
	var st_x := Button.new()
	st_x.text = "Dismiss"
	st_x.pressed.connect(func() -> void: _status_bar.visible = false)
	st_row.add_child(st_x)

	# Screen Host
	var host := MarginContainer.new()
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_v.add_child(host)

	var screens_def := {
		"projects": WfScreensWorkspace.build_projects(func() -> void: open_wizard(0), func() -> void: select_screen("installs"), show_status),
		"team": WfScreensWorkspace.build_hybrid_team(show_status),
		"activity": WfScreensWorkspace.build_live_activity(show_status),
		"tasks": WfScreensWorkspace.build_tasks(show_status),
		"installs": WfScreensEngineGeneral.build_installs(show_status),
		"templates": WfScreensEngineGeneral.build_templates(func(_tid: String) -> void: open_wizard(2)),
		"downloads": WfScreensEngineGeneral.build_downloads(show_status),
		"settings": WfScreensEngineGeneral.build_settings(show_status),
		"account": WfScreensEngineGeneral.build_account(show_status),
		"help": WfScreensEngineGeneral.build_help(show_status),
	}
	for id in screens_def:
		var ctrl: Control = screens_def[id]
		ctrl.visible = false
		host.add_child(ctrl)
		_screens[id] = ctrl

	_wizard = WfNewProjectWizard.new()
	_wizard.created_demo.connect(show_status)
	add_child(_wizard)

	select_screen("projects")


func select_screen(id: String) -> void:
	if not _screens.has(id):
		return
	_active_id = id
	for k in _screens:
		(_screens[k] as Control).visible = (k == id)
	for k in _nav_buttons:
		(_nav_buttons[k] as Button).theme_type_variation = &"WfTabActive" if k == id else &""
	_title_lbl.text = str(_screen_titles.get(id, id.capitalize()))


func open_wizard(step_idx: int = 0) -> void:
	_wizard.open_wizard(step_idx)


func close_wizard() -> void:
	_wizard.close_wizard()


func show_status(msg: String) -> void:
	_status_lbl.text = msg
	_status_bar.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and _wizard.visible:
			_wizard.close_wizard()
		elif event.ctrl_pressed and event.keycode == KEY_N:
			open_wizard(0)
