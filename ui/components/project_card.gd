class_name ProjectCard
extends PanelContainer

## Reusable project item component supporting both compact Unity Hub List rows and Cards.

signal open_requested(project_id: String, project_name: String)
signal explorer_requested(project_id: String)
signal remove_requested(project: Dictionary)


static func create_row(proj: Dictionary) -> ProjectCard:
	var card := ProjectCard.new()
	card._build_row(proj)
	return card


static func create_card(proj: Dictionary) -> ProjectCard:
	var card := ProjectCard.new()
	card._build_card(proj)
	return card


func _build_row(proj: Dictionary) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var is_ready := str(proj.get("status", "")) == "Ready"
	var eng_ready := bool(proj.get("engine_ready", false))
	add_theme_stylebox_override(
		"panel",
		HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER if is_ready else HubTheme.COLOR_ERROR, HubTheme.RADIUS_MD, 12, 10, 1)
	)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	add_child(hbox)

	var thumb_frame := PanelContainer.new()
	thumb_frame.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_ELEVATED, HubTheme.COLOR_BORDER, HubTheme.RADIUS_SM, 2, 2, 1))
	var thumb := TextureRect.new()
	thumb.texture = TemplateCatalog.load_cover_texture(str(proj.get("cover_path", "")))
	thumb.custom_minimum_size = Vector2(72, 44)
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	thumb_frame.add_child(thumb)
	hbox.add_child(thumb_frame)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	hbox.add_child(info)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	info.add_child(top)

	var name_lbl := Label.new()
	name_lbl.text = str(proj.get("name", "Untitled"))
	name_lbl.add_theme_font_size_override("font_size", 14)
	top.add_child(name_lbl)

	top.add_child(_make_pill(str(proj.get("project_type", "Godot")), HubTheme.COLOR_TEXT_SECONDARY, HubTheme.COLOR_BG_ELEVATED))

	var ver_text := str(proj.get("engine_version", ""))
	if ver_text.is_empty():
		ver_text = str(proj.get("engine_display", ""))
	else:
		ver_text = "v" + ver_text
	top.add_child(_make_pill(ver_text, HubTheme.COLOR_ACCENT if eng_ready else HubTheme.COLOR_WARNING, HubTheme.COLOR_ACCENT_SOFT if eng_ready else HubTheme.COLOR_WARNING_BG))

	var path_lbl := Label.new()
	var date_str := _format_date(str(proj.get("last_opened", "")))
	path_lbl.text = ("%s   |   %s" % [str(proj.get("path", "")), date_str]) if is_ready else ("Missing: " + str(proj.get("path", "")))
	path_lbl.tooltip_text = str(proj.get("path", ""))
	path_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	path_lbl.add_theme_font_size_override("font_size", 11)
	path_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED if is_ready else HubTheme.COLOR_ERROR)
	info.add_child(path_lbl)

	var pid := str(proj["id"])
	var open_btn := Button.new()
	open_btn.text = HubI18n.t("open")
	open_btn.theme_type_variation = &"PrimaryButton"
	open_btn.disabled = (not is_ready) or (not eng_ready)
	open_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	open_btn.pressed.connect(func() -> void: open_requested.emit(pid, str(proj["name"])))
	hbox.add_child(open_btn)

	var exp_btn := Button.new()
	exp_btn.text = HubI18n.t("folder")
	exp_btn.disabled = not is_ready
	exp_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	exp_btn.pressed.connect(func() -> void: explorer_requested.emit(pid))
	hbox.add_child(exp_btn)

	var rem_btn := Button.new()
	rem_btn.text = HubI18n.t("remove")
	rem_btn.theme_type_variation = &"GhostButton"
	rem_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	rem_btn.pressed.connect(func() -> void: remove_requested.emit(proj))
	hbox.add_child(rem_btn)


func _build_card(proj: Dictionary) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var is_ready := str(proj.get("status", "")) == "Ready"
	var eng_ready := bool(proj.get("engine_ready", false))
	add_theme_stylebox_override(
		"panel",
		HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER if is_ready else HubTheme.COLOR_ERROR, HubTheme.RADIUS_MD, 14, 12, 1)
	)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	add_child(vbox)

	var cover_frame := PanelContainer.new()
	cover_frame.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_ELEVATED, HubTheme.COLOR_BORDER, HubTheme.RADIUS_SM, 2, 2, 1))
	var cover := TextureRect.new()
	cover.texture = TemplateCatalog.load_cover_texture(str(proj.get("cover_path", "")))
	cover.custom_minimum_size = Vector2(0, 96)
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cover_frame.add_child(cover)
	vbox.add_child(cover_frame)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	vbox.add_child(top)

	var name_lbl := Label.new()
	name_lbl.text = str(proj.get("name", "Untitled"))
	name_lbl.add_theme_font_size_override("font_size", 15)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(name_lbl)

	top.add_child(_make_pill(str(proj.get("project_type", "Godot")), HubTheme.COLOR_TEXT_SECONDARY, HubTheme.COLOR_BG_ELEVATED))

	var meta := Label.new()
	meta.text = "%s   |   %s" % [str(proj.get("engine_display", "")), _format_date(str(proj.get("last_opened", "")))]
	meta.add_theme_font_size_override("font_size", 11)
	meta.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY if eng_ready else HubTheme.COLOR_WARNING)
	vbox.add_child(meta)

	var path_lbl := Label.new()
	path_lbl.text = str(proj.get("path", ""))
	path_lbl.tooltip_text = str(proj.get("path", ""))
	path_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	path_lbl.add_theme_font_size_override("font_size", 11)
	path_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED if is_ready else HubTheme.COLOR_ERROR)
	vbox.add_child(path_lbl)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	vbox.add_child(actions)

	var pid := str(proj["id"])
	var open_btn := Button.new()
	open_btn.text = HubI18n.t("open")
	open_btn.theme_type_variation = &"PrimaryButton"
	open_btn.disabled = (not is_ready) or (not eng_ready)
	open_btn.pressed.connect(func() -> void: open_requested.emit(pid, str(proj["name"])))
	actions.add_child(open_btn)

	var exp_btn := Button.new()
	exp_btn.text = HubI18n.t("folder")
	exp_btn.disabled = not is_ready
	exp_btn.pressed.connect(func() -> void: explorer_requested.emit(pid))
	actions.add_child(exp_btn)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(sp)

	var rem_btn := Button.new()
	rem_btn.text = HubI18n.t("remove")
	rem_btn.theme_type_variation = &"GhostButton"
	rem_btn.pressed.connect(func() -> void: remove_requested.emit(proj))
	actions.add_child(rem_btn)


static func _make_pill(text_val: String, fg: Color, bg: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", HubTheme.make_box(bg, HubTheme.COLOR_BORDER, 5, 7, 2, 1))
	var l := Label.new()
	l.text = text_val
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", fg)
	p.add_child(l)
	return p


static func _format_date(iso_str: String) -> String:
	return iso_str.replace("T", " ").left(16) if not iso_str.is_empty() else "—"
