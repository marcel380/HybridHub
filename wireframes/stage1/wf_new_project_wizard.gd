class_name WfNewProjectWizard
extends Control

## Stage 1 Grayscale Wireframe for the 3-Step New Project Wizard:
## Step 1: Engine Version -> Step 2: Template -> Step 3: Configure & Create

signal closed
signal created_demo(summary: String)

var _step: int = 0
var _step_tags: Array[PanelContainer] = []
var _step_panes: Array[Control] = []
var _back_btn: Button
var _next_btn: Button
var _selected_engine: String = "Hybrid Engine 0.1.0 (Stable)"
var _selected_template: String = "2D Platformer"
var _name_edit: LineEdit
var _loc_edit: LineEdit
var _summary_lbl: Label


func _init() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.1, 0.1, 0.45)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var modal := WfStyle.card(18, 16, true)
	modal.custom_minimum_size = Vector2(880, 560)
	center.add_child(modal)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	modal.add_child(root)

	# Modal Title + Stepper
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root.add_child(hdr)
	var title := WfStyle.label("NEW PROJECT WIZARD (STAGE 1 WIREFRAME)", 16)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var xbtn := Button.new()
	xbtn.text = "Close [Esc]"
	xbtn.pressed.connect(close_wizard)
	hdr.add_child(xbtn)

	var stepper := HBoxContainer.new()
	stepper.add_theme_constant_override("separation", 8)
	root.add_child(stepper)
	for s in ["1. Select Engine", "2. Select Template", "3. Configure & Review"]:
		var st := WfStyle.tag(s, false)
		stepper.add_child(st)
		_step_tags.append(st)

	root.add_child(HSeparator.new())

	var body := MarginContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	# --- STEP 1: ENGINE ---
	var s1 := VBoxContainer.new()
	s1.add_theme_constant_override("separation", 8)
	s1.add_child(WfStyle.label("Choose an installed Hybrid Engine version for this project:", 12, WfStyle.TEXT_SECONDARY))
	for eng in [
		{"name": "Hybrid Engine 0.1.0 (Stable)", "meta": "DEFAULT  |  READY  |  Editors/0.1.0"},
		{"name": "Local Dev Build (Custom)", "meta": "DEV  |  READY  |  Builds/Hybrid-0.1.0"},
	]:
		var ec := WfStyle.card(12, 10, eng["name"] == _selected_engine)
		var er := HBoxContainer.new()
		ec.add_child(er)
		var ev := VBoxContainer.new()
		ev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ev.add_child(WfStyle.label(str(eng["name"]), 13))
		ev.add_child(WfStyle.label(str(eng["meta"]), 11, WfStyle.TEXT_SECONDARY))
		er.add_child(ev)
		var sb := Button.new()
		sb.text = "Select"
		sb.pressed.connect(func() -> void: _selected_engine = str(eng["name"]))
		er.add_child(sb)
		s1.add_child(ec)
	body.add_child(s1)
	_step_panes.append(s1)

	# --- STEP 2: TEMPLATE ---
	var s2 := VBoxContainer.new()
	s2.visible = false
	s2.add_theme_constant_override("separation", 8)
	s2.add_child(WfStyle.label("Select a starting template (2D, 3D, RPG, Starter):", 12, WfStyle.TEXT_SECONDARY))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	s2.add_child(grid)
	for tpl in ["Empty 2D", "2D Platformer", "2D Pixel Art", "2D RPG [EXP]", "Empty 3D", "3D Starter"]:
		var tc := WfStyle.card(10, 8, tpl == _selected_template)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 6)
		tc.add_child(tv)
		tv.add_child(WfStyle.placeholder_box("[THUMB]", Vector2(0, 62)))
		tv.add_child(WfStyle.label(tpl, 12))
		var tb := Button.new()
		tb.text = "Use"
		tb.pressed.connect(func() -> void: _selected_template = tpl)
		tv.add_child(tb)
		grid.add_child(tc)
	body.add_child(s2)
	_step_panes.append(s2)

	# --- STEP 3: CONFIGURE ---
	var s3 := VBoxContainer.new()
	s3.visible = false
	s3.add_theme_constant_override("separation", 10)
	s3.add_child(WfStyle.label("Project Name", 12))
	_name_edit = LineEdit.new()
	_name_edit.text = "MyNewGame"
	s3.add_child(_name_edit)
	s3.add_child(WfStyle.label("Project Location", 12))
	_loc_edit = LineEdit.new()
	_loc_edit.text = "C:/HYBRID-ENGINE-DEV/Projects"
	s3.add_child(_loc_edit)
	var opts := HBoxContainer.new()
	opts.add_theme_constant_override("separation", 16)
	s3.add_child(opts)
	for o in ["Create subfolder", "Initialize Git", "Link to Hybrid Team Workspace", "Open after creation"]:
		var cb := CheckBox.new()
		cb.text = o
		cb.button_pressed = (o == "Create subfolder" or o == "Open after creation")
		opts.add_child(cb)
	var sum_card := WfStyle.card(12, 10)
	_summary_lbl = WfStyle.label("", 12, WfStyle.TEXT_SECONDARY)
	sum_card.add_child(_summary_lbl)
	s3.add_child(sum_card)
	body.add_child(s3)
	_step_panes.append(s3)

	root.add_child(HSeparator.new())

	# Footer
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	root.add_child(foot)
	_back_btn = Button.new()
	_back_btn.text = "<- Back"
	_back_btn.pressed.connect(func() -> void: set_step(_step - 1))
	foot.add_child(_back_btn)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)
	_next_btn = Button.new()
	_next_btn.theme_type_variation = &"WfPrimary"
	_next_btn.pressed.connect(_on_next_pressed)
	foot.add_child(_next_btn)

	set_step(0)


func open_wizard(start_step: int = 0) -> void:
	visible = true
	set_step(start_step)


func close_wizard() -> void:
	visible = false
	closed.emit()


func set_step(idx: int) -> void:
	_step = clampi(idx, 0, _step_panes.size() - 1)
	for i in _step_panes.size():
		_step_panes[i].visible = (i == _step)
		_step_tags[i].add_theme_stylebox_override(
			"panel",
			WfStyle.box(WfStyle.BG_ACTIVE if i == _step else WfStyle.BG_CANVAS, WfStyle.BORDER_STRONG if i <= _step else WfStyle.BORDER, 3, 8, 4, 2 if i == _step else 1)
		)
	_back_btn.visible = (_step > 0)
	_next_btn.text = "Create Project" if _step == 2 else "Next ->"
	_summary_lbl.text = "SUMMARY: Engine = %s  |  Template = %s  |  Folder = %s/%s" % [_selected_engine, _selected_template, _loc_edit.text, _name_edit.text]


func _on_next_pressed() -> void:
	if _step < 2:
		set_step(_step + 1)
	else:
		var msg := "Wireframe created '%s' (%s, %s)" % [_name_edit.text, _selected_template, _selected_engine]
		close_wizard()
		created_demo.emit(msg)
