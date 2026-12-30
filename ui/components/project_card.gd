class_name ProjectCard
extends PanelContainer

## Reusable project item component supporting both compact Unity Hub List rows and Cards.

signal open_requested(project_id: String, project_name: String)
signal explorer_requested(project_id: String)
signal remove_requested(project: Dictionary)
signal delete_requested(project: Dictionary)
signal version_changed(project_id: String, engine_id: String)
signal upgrade_requested(project: Dictionary, target_engine_id: String)
signal snapshot_requested(project: Dictionary)
signal package_requested(project: Dictionary)


static func create_row(proj: Dictionary, installed_engines: Array[Dictionary] = []) -> ProjectCard:
	var card := ProjectCard.new()
	card._build_row(proj, installed_engines)
	return card


static func create_card(proj: Dictionary, installed_engines: Array[Dictionary] = []) -> ProjectCard:
	var card := ProjectCard.new()
	card._build_card(proj, installed_engines)
	return card


func _build_row(proj: Dictionary, installed_engines: Array[Dictionary] = []) -> void:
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

	var pid := str(proj["id"])
	if not installed_engines.is_empty():
		top.add_child(_make_version_picker(pid, proj, installed_engines))
	else:
		var ver_text := str(proj.get("engine_version", ""))
		ver_text = ("v" + ver_text) if not ver_text.is_empty() else str(proj.get("engine_display", ""))
		top.add_child(_make_pill(ver_text, HubTheme.COLOR_ACCENT if eng_ready else HubTheme.COLOR_WARNING, HubTheme.COLOR_ACCENT_SOFT if eng_ready else HubTheme.COLOR_WARNING_BG))

	var path_lbl := Label.new()
	var date_str := _format_date(str(proj.get("last_opened", "")))
	var health_str := ""
	if is_ready:
		var latest_v := str(proj.get("upgrade_available_engine", {}).get("version", str(proj.get("engine_version", "3.0.0"))))
		var h := HubEcosystem.compute_project_health(str(proj.get("path", "")), str(proj.get("engine_version", "")), latest_v)
		health_str = "   |   %.1f MB   |   %s" % [float(h.get("size_mb", 0.0)), str(h.get("compatibility_label", ""))]
		var lb: Dictionary = h.get("last_benchmark", {})
		if lb.has("avg_fps"):
			health_str += "   |   %.0f FPS" % float(lb["avg_fps"])
	path_lbl.text = ("%s   |   %s%s" % [str(proj.get("path", "")), date_str, health_str]) if is_ready else ("Missing: " + str(proj.get("path", "")))
	path_lbl.tooltip_text = str(proj.get("path", ""))
	path_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	path_lbl.add_theme_font_size_override("font_size", 11)
	path_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED if is_ready else HubTheme.COLOR_ERROR)
	info.add_child(path_lbl)

	var upgrade_eng: Dictionary = proj.get("upgrade_available_engine", {})
	if is_ready and not upgrade_eng.is_empty():
		var up_btn := Button.new()
		up_btn.text = "↑ v%s" % str(upgrade_eng.get("version", ""))
		up_btn.tooltip_text = "Actualizar proyecto a %s (crea copia de seguridad automática)" % str(upgrade_eng.get("name", ""))
		up_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var target_eid := str(upgrade_eng.get("id", ""))
		up_btn.pressed.connect(func() -> void: upgrade_requested.emit(proj, target_eid))
		hbox.add_child(up_btn)

	var open_btn := Button.new()
	open_btn.text = HubI18n.t("open")
	open_btn.theme_type_variation = &"PrimaryButton"
	open_btn.disabled = (not is_ready) or (not eng_ready)
	open_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	open_btn.pressed.connect(func() -> void: open_requested.emit(pid, str(proj["name"])))
	hbox.add_child(open_btn)

	var snap_btn := Button.new()
	snap_btn.text = "Snapshot"
	snap_btn.tooltip_text = "Crear punto de control comprimido (.hybrid/snapshots/)"
	snap_btn.disabled = not is_ready
	snap_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	snap_btn.pressed.connect(func() -> void: snapshot_requested.emit(proj))
	hbox.add_child(snap_btn)

	var pkg_btn := Button.new()
	pkg_btn.text = "Empaquetar"
	pkg_btn.tooltip_text = "Empaquetar juego en 1 clic (ZIP distribuible)"
	pkg_btn.disabled = not is_ready
	pkg_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pkg_btn.pressed.connect(func() -> void: package_requested.emit(proj))
	hbox.add_child(pkg_btn)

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

	var del_btn := Button.new()
	del_btn.text = HubI18n.t("delete")
	del_btn.theme_type_variation = &"GhostButton"
	del_btn.disabled = not is_ready
	del_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	del_btn.pressed.connect(func() -> void: delete_requested.emit(proj))
	hbox.add_child(del_btn)


func _build_card(proj: Dictionary, installed_engines: Array[Dictionary] = []) -> void:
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

	var pid := str(proj["id"])
	if not installed_engines.is_empty():
		var ver_row := HBoxContainer.new()
		ver_row.add_theme_constant_override("separation", 6)
		vbox.add_child(ver_row)
		var picker := _make_version_picker(pid, proj, installed_engines)
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ver_row.add_child(picker)
		var dt := Label.new()
		dt.text = _format_date(str(proj.get("last_opened", "")))
		dt.add_theme_font_size_override("font_size", 11)
		dt.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
		ver_row.add_child(dt)
	else:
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

	var open_btn := Button.new()
	open_btn.text = HubI18n.t("open")
	open_btn.theme_type_variation = &"PrimaryButton"
	open_btn.disabled = (not is_ready) or (not eng_ready)
	open_btn.pressed.connect(func() -> void: open_requested.emit(pid, str(proj["name"])))
	actions.add_child(open_btn)

	var upgrade_eng: Dictionary = proj.get("upgrade_available_engine", {})
	if is_ready and not upgrade_eng.is_empty():
		var up_btn := Button.new()
		up_btn.text = "↑ v%s" % str(upgrade_eng.get("version", ""))
		up_btn.tooltip_text = "Actualizar proyecto a %s (crea copia de seguridad automática)" % str(upgrade_eng.get("name", ""))
		up_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var target_eid := str(upgrade_eng.get("id", ""))
		up_btn.pressed.connect(func() -> void: upgrade_requested.emit(proj, target_eid))
		actions.add_child(up_btn)

	var snap_btn := Button.new()
	snap_btn.text = "Snapshot"
	snap_btn.tooltip_text = "Crear punto de control comprimido (.hybrid/snapshots/)"
	snap_btn.disabled = not is_ready
	snap_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	snap_btn.pressed.connect(func() -> void: snapshot_requested.emit(proj))
	actions.add_child(snap_btn)

	var pkg_btn := Button.new()
	pkg_btn.text = "Empaquetar"
	pkg_btn.tooltip_text = "Empaquetar juego en 1 clic (ZIP distribuible)"
	pkg_btn.disabled = not is_ready
	pkg_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pkg_btn.pressed.connect(func() -> void: package_requested.emit(proj))
	actions.add_child(pkg_btn)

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

	var del_btn := Button.new()
	del_btn.text = HubI18n.t("delete")
	del_btn.theme_type_variation = &"GhostButton"
	del_btn.disabled = not is_ready
	del_btn.pressed.connect(func() -> void: delete_requested.emit(proj))
	actions.add_child(del_btn)


func _make_version_picker(project_id: String, proj: Dictionary, installed_engines: Array[Dictionary]) -> OptionButton:
	var picker := OptionButton.new()
	picker.add_theme_font_size_override("font_size", 11)
	picker.tooltip_text = HubI18n.t("engine_version")
	picker.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var assigned_id := str(proj.get("engine_id", "")).strip_edges()
	var selected_idx := -1
	var engine_ids: Array[String] = []
	for i in installed_engines.size():
		var eng: Dictionary = installed_engines[i]
		var eid := str(eng.get("id", ""))
		var label := "v%s" % str(eng.get("version", ""))
		if str(eng.get("channel", "Stable")) != "Stable":
			label += " (%s)" % str(eng["channel"])
		picker.add_item(label, i)
		engine_ids.append(eid)
		if eid == assigned_id:
			selected_idx = i
	if selected_idx == -1:
		var missing_ver := str(proj.get("engine_version", ""))
		var placeholder := ("v%s (!)" % missing_ver) if not missing_ver.is_empty() else "—"
		picker.add_item(placeholder, installed_engines.size())
		picker.set_item_disabled(installed_engines.size(), true)
		picker.select(installed_engines.size())
	else:
		picker.select(selected_idx)
	picker.item_selected.connect(func(idx: int) -> void:
		if idx >= 0 and idx < engine_ids.size():
			version_changed.emit(project_id, engine_ids[idx])
	)
	return picker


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
