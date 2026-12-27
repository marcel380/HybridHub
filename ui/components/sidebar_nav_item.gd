class_name SidebarNavItem
extends Button

## Reusable minimalist sidebar navigation button with monochrome vector icon.

signal nav_selected(section_id: String)

var section_id: String = ""
var _full_label: String = ""
var _icon_name: String = ""
var _shortcut_hint: String = ""
var _is_active: bool = false
var _is_compact: bool = false
var _accent_bar: ColorRect


func setup(id: String, title: String, icon_name: String, shortcut_hint: String = "") -> void:
	section_id = id
	_full_label = title
	_icon_name = icon_name
	_shortcut_hint = shortcut_hint
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	custom_minimum_size = Vector2(0, 38)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("h_separation", 10)

	_accent_bar = ColorRect.new()
	_accent_bar.color = HubTheme.COLOR_ACCENT
	_accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_accent_bar.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_accent_bar.offset_left = 0
	_accent_bar.offset_right = 3
	_accent_bar.offset_top = 7
	_accent_bar.offset_bottom = -7
	_accent_bar.visible = false
	add_child(_accent_bar)

	pressed.connect(_on_pressed)
	_apply_visuals()


func set_label(title: String) -> void:
	_full_label = title
	_apply_visuals()


func set_active(active: bool) -> void:
	_is_active = active
	_apply_visuals()


func is_active() -> bool:
	return _is_active


func set_compact(compact: bool) -> void:
	_is_compact = compact
	_apply_visuals()


func refresh_theme() -> void:
	_apply_visuals()


func _apply_visuals() -> void:
	tooltip_text = "%s (%s)" % [_full_label, _shortcut_hint] if not _shortcut_hint.is_empty() else _full_label
	var icon_color := HubTheme.COLOR_ACCENT if _is_active else HubTheme.COLOR_TEXT_SECONDARY
	icon = HubIcons.get_icon(_icon_name, icon_color)

	if _is_compact:
		text = ""
		alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		text = _full_label
		alignment = HORIZONTAL_ALIGNMENT_LEFT

	if _accent_bar:
		_accent_bar.color = HubTheme.COLOR_ACCENT
		_accent_bar.visible = _is_active

	var bg := HubTheme.COLOR_BG_ACTIVE if _is_active else Color(0, 0, 0, 0)
	var border := HubTheme.COLOR_BORDER_STRONG if _is_active else Color(0, 0, 0, 0)
	var pad_x := 10 if _is_compact else 12
	var normal_box := HubTheme.make_box(bg, border, HubTheme.RADIUS_SM, pad_x, 7, 1 if _is_active else 0)
	var hover_box := HubTheme.make_box(
		HubTheme.COLOR_BG_ACTIVE if _is_active else HubTheme.COLOR_BG_HOVER,
		HubTheme.COLOR_BORDER if not _is_active else HubTheme.COLOR_BORDER_STRONG,
		HubTheme.RADIUS_SM, pad_x, 7, 1
	)
	var focus_box := HubTheme.make_box(bg, HubTheme.COLOR_ACCENT, HubTheme.RADIUS_SM, pad_x, 7, 2)
	add_theme_stylebox_override("normal", normal_box)
	add_theme_stylebox_override("hover", hover_box)
	add_theme_stylebox_override("pressed", hover_box)
	add_theme_stylebox_override("focus", focus_box)
	add_theme_color_override("font_color", HubTheme.COLOR_TEXT_PRIMARY if _is_active else HubTheme.COLOR_TEXT_SECONDARY)
	add_theme_color_override("font_hover_color", HubTheme.COLOR_TEXT_PRIMARY)


func _on_pressed() -> void:
	nav_selected.emit(section_id)
