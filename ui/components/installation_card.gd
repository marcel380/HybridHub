class_name InstallationCard
extends PanelContainer

## Reusable compact engine card for Installed and Available versions.

signal launch_requested(engine_id: String, name: String)
signal set_default_requested(engine_id: String)
signal release_notes_requested(item: Dictionary)
signal uninstall_requested(item: Dictionary)
signal install_requested(release: Dictionary)


static func create_installed(item: Dictionary) -> InstallationCard:
	var card := InstallationCard.new()
	card._build_installed(item)
	return card


static func create_available(rel: Dictionary, already_installed: bool, busy: bool) -> InstallationCard:
	var card := InstallationCard.new()
	card._build_available(rel, already_installed, busy)
	return card


func _build_installed(item: Dictionary) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var is_default := bool(item.get("is_default", false))
	var status := str(item.get("status", "Ready"))
	add_theme_stylebox_override(
		"panel",
		HubTheme.make_box(
			HubTheme.COLOR_BG_SURFACE,
			HubTheme.COLOR_ACCENT if is_default else HubTheme.COLOR_BORDER,
			HubTheme.RADIUS_MD, 14, 12, 1
		)
	)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 5)
	add_child(outer)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	outer.add_child(top)

	var title := Label.new()
	title.text = str(item.get("name", "Hybrid Engine"))
	title.add_theme_font_size_override("font_size", 14)
	top.add_child(title)

	top.add_child(_badge("v" + str(item.get("version", "")), HubTheme.COLOR_TEXT_PRIMARY, HubTheme.COLOR_BG_ELEVATED))
	top.add_child(_channel_badge(str(item.get("channel", "Stable"))))

	var st_col := HubTheme.COLOR_SUCCESS if status == "Ready" else HubTheme.COLOR_ERROR
	top.add_child(_badge(status, st_col, Color(st_col.r, st_col.g, st_col.b, 0.12)))
	if is_default:
		top.add_child(_badge("Default", HubTheme.COLOR_ACCENT, HubTheme.COLOR_ACCENT_SOFT))

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)

	var eid := str(item.get("id", ""))
	var launch_btn := Button.new()
	launch_btn.text = HubI18n.t("launch")
	launch_btn.theme_type_variation = &"PrimaryButton"
	launch_btn.disabled = (status != "Ready")
	launch_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	launch_btn.pressed.connect(func() -> void: launch_requested.emit(eid, str(item.get("name", ""))))
	top.add_child(launch_btn)

	if not is_default:
		var def_btn := Button.new()
		def_btn.text = HubI18n.t("set_default")
		def_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		def_btn.pressed.connect(func() -> void: set_default_requested.emit(eid))
		top.add_child(def_btn)

	var notes_btn := Button.new()
	notes_btn.text = HubI18n.t("notes")
	notes_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	notes_btn.pressed.connect(func() -> void: release_notes_requested.emit(item))
	top.add_child(notes_btn)

	var uninst_btn := Button.new()
	uninst_btn.text = HubI18n.t("uninstall")
	uninst_btn.theme_type_variation = &"GhostButton"
	uninst_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	uninst_btn.pressed.connect(func() -> void: uninstall_requested.emit(item))
	top.add_child(uninst_btn)

	var path_lbl := Label.new()
	path_lbl.text = "%s   |   %s   |   %s" % [
		str(item.get("platform", "Windows x64")),
		str(item.get("published_at", "—")),
		str(item.get("install_path", "")),
	]
	path_lbl.tooltip_text = str(item.get("executable_path", ""))
	path_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	path_lbl.add_theme_font_size_override("font_size", 11)
	path_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
	outer.add_child(path_lbl)


func _build_available(rel: Dictionary, already_installed: bool, busy: bool) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, HubTheme.RADIUS_MD, 14, 12, 1))

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 5)
	add_child(outer)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	outer.add_child(top)

	var title := Label.new()
	title.text = str(rel.get("name", "Hybrid Engine"))
	title.add_theme_font_size_override("font_size", 14)
	top.add_child(title)

	top.add_child(_badge("v" + str(rel.get("version", "")), HubTheme.COLOR_TEXT_PRIMARY, HubTheme.COLOR_BG_ELEVATED))
	top.add_child(_channel_badge(str(rel.get("channel", "Stable"))))
	if already_installed:
		top.add_child(_badge("Installed", HubTheme.COLOR_SUCCESS, HubTheme.COLOR_SUCCESS_BG))

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)

	var notes_btn := Button.new()
	notes_btn.text = HubI18n.t("notes")
	notes_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	notes_btn.pressed.connect(func() -> void: release_notes_requested.emit(rel))
	top.add_child(notes_btn)

	var inst_btn := Button.new()
	inst_btn.text = HubI18n.t("installed") if already_installed else HubI18n.t("install")
	inst_btn.theme_type_variation = &"" if already_installed else &"PrimaryButton"
	inst_btn.disabled = already_installed or busy
	inst_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	inst_btn.pressed.connect(func() -> void: install_requested.emit(rel))
	top.add_child(inst_btn)

	var size_mb := float(rel.get("size_bytes", 0)) / 1048576.0
	var size_txt := "%.1f MB" % size_mb if size_mb > 0.05 else "—"
	var sha_ok := (
		PackageSecurity.is_valid_sha256_hex(str(rel.get("sha256", "")))
		or PackageSecurity.is_https_url(str(rel.get("release_manifest_url", "")))
		or PackageSecurity.is_https_url(str(rel.get("sha256sums_url", "")))
	)
	var meta := Label.new()
	meta.text = "%s   |   %s   |   %s   |   SHA-256: %s" % [
		str(rel.get("platform", "Windows x64")),
		str(rel.get("published_at", "—")),
		size_txt,
		"OK" if sha_ok else "Missing",
	]
	meta.add_theme_font_size_override("font_size", 11)
	meta.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
	outer.add_child(meta)


static func _channel_badge(channel: String) -> PanelContainer:
	var fg := HubTheme.COLOR_SUCCESS
	var bg := HubTheme.COLOR_SUCCESS_BG
	if channel == "Preview":
		fg = HubTheme.COLOR_WARNING
		bg = HubTheme.COLOR_WARNING_BG
	elif channel == "Dev":
		fg = HubTheme.COLOR_DEV
		bg = Color(fg.r, fg.g, fg.b, 0.13)
	return _badge(channel, fg, bg)


static func _badge(text_val: String, fg: Color, bg: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", HubTheme.make_box(bg, Color(fg.r, fg.g, fg.b, 0.35), 5, 7, 2, 1))
	var l := Label.new()
	l.text = text_val
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", fg)
	p.add_child(l)
	return p
