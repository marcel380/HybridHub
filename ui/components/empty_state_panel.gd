class_name EmptyStatePanel
extends CenterContainer

## Minimalist centered empty-state and loading component for Hybrid Hub.

signal primary_action_pressed
signal secondary_action_pressed

var _card: PanelContainer
var _badge_panel: PanelContainer
var _icon_rect: TextureRect
var _title_label: Label
var _desc_label: Label
var _meta_label: Label
var _actions_row: HBoxContainer
var _primary_btn: Button
var _secondary_btn: Button
var _loading_row: VBoxContainer
var _loading_bar: ProgressBar
var _loading_label: Label

var _is_loading: bool = false
var _loading_phase: float = 0.0


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(400, 0)
	_card.add_theme_stylebox_override(
		"panel",
		HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, HubTheme.RADIUS_LG, 28, 26, 1)
	)
	add_child(_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_card.add_child(vbox)

	var icon_center := CenterContainer.new()
	vbox.add_child(icon_center)

	_badge_panel = PanelContainer.new()
	_badge_panel.custom_minimum_size = Vector2(44, 44)
	_badge_panel.add_theme_stylebox_override(
		"panel",
		HubTheme.make_box(HubTheme.COLOR_BG_ELEVATED, HubTheme.COLOR_BORDER, HubTheme.RADIUS_MD, 10, 10, 1)
	)
	icon_center.add_child(_badge_panel)

	_icon_rect = TextureRect.new()
	_icon_rect.custom_minimum_size = Vector2(20, 20)
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_badge_panel.add_child(_icon_rect)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 16)
	_title_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_PRIMARY)
	vbox.add_child(_title_label)

	_desc_label = Label.new()
	_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.add_theme_font_size_override("font_size", 13)
	_desc_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	vbox.add_child(_desc_label)

	_meta_label = Label.new()
	_meta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_meta_label.add_theme_font_size_override("font_size", 11)
	_meta_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
	_meta_label.visible = false
	vbox.add_child(_meta_label)

	_loading_row = VBoxContainer.new()
	_loading_row.add_theme_constant_override("separation", 6)
	_loading_row.visible = false
	vbox.add_child(_loading_row)

	_loading_bar = ProgressBar.new()
	_loading_bar.show_percentage = false
	_loading_bar.custom_minimum_size = Vector2(240, 5)
	_loading_bar.max_value = 100.0
	_loading_bar.add_theme_stylebox_override("background", HubTheme.make_box(HubTheme.COLOR_BG_INPUT, HubTheme.COLOR_BORDER, 3, 0, 0, 1))
	_loading_bar.add_theme_stylebox_override("fill", HubTheme.make_box(HubTheme.COLOR_ACCENT, HubTheme.COLOR_ACCENT, 3, 0, 0, 0))
	_loading_row.add_child(_loading_bar)

	_loading_label = Label.new()
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_label.add_theme_font_size_override("font_size", 12)
	_loading_label.add_theme_color_override("font_color", HubTheme.COLOR_ACCENT)
	_loading_row.add_child(_loading_label)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 4)
	vbox.add_child(spacer)

	_actions_row = HBoxContainer.new()
	_actions_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_actions_row.add_theme_constant_override("separation", 8)
	vbox.add_child(_actions_row)

	_primary_btn = Button.new()
	_primary_btn.theme_type_variation = &"PrimaryButton"
	_primary_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_primary_btn.pressed.connect(func() -> void: primary_action_pressed.emit())
	_actions_row.add_child(_primary_btn)

	_secondary_btn = Button.new()
	_secondary_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_secondary_btn.pressed.connect(func() -> void: secondary_action_pressed.emit())
	_actions_row.add_child(_secondary_btn)


func configure(
	icon_name: String,
	title: String,
	description: String,
	primary_label: String = "",
	secondary_label: String = "",
	meta_text: String = ""
) -> void:
	_card.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, HubTheme.RADIUS_LG, 28, 26, 1))
	_badge_panel.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_ELEVATED, HubTheme.COLOR_BORDER, HubTheme.RADIUS_MD, 10, 10, 1))
	_title_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_PRIMARY)
	_desc_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	_meta_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
	_loading_bar.add_theme_stylebox_override("background", HubTheme.make_box(HubTheme.COLOR_BG_INPUT, HubTheme.COLOR_BORDER, 3, 0, 0, 1))
	_loading_bar.add_theme_stylebox_override("fill", HubTheme.make_box(HubTheme.COLOR_ACCENT, HubTheme.COLOR_ACCENT, 3, 0, 0, 0))
	_loading_label.add_theme_color_override("font_color", HubTheme.COLOR_ACCENT)
	var tex := HubIcons.get_icon(icon_name, HubTheme.COLOR_TEXT_SECONDARY)
	_icon_rect.texture = tex if tex != null else HubIcons.get_icon("projects", HubTheme.COLOR_TEXT_SECONDARY)
	_title_label.text = title
	_desc_label.text = description
	_primary_btn.text = primary_label
	_primary_btn.visible = not primary_label.is_empty()
	_secondary_btn.text = secondary_label
	_secondary_btn.visible = not secondary_label.is_empty()
	_actions_row.visible = _primary_btn.visible or _secondary_btn.visible
	set_meta_text(meta_text)


func set_meta_text(meta_text: String) -> void:
	_meta_label.text = meta_text
	_meta_label.visible = not meta_text.is_empty()


func set_loading(active: bool, message: String = "Loading...") -> void:
	_is_loading = active
	_loading_row.visible = active
	_loading_label.text = message
	_actions_row.visible = (not active) and (_primary_btn.visible or _secondary_btn.visible)
	set_process(active)


func is_loading() -> bool:
	return _is_loading


func _process(delta: float) -> void:
	if not _is_loading:
		return
	_loading_phase = fmod(_loading_phase + delta * 140.0, 200.0)
	_loading_bar.value = _loading_phase if _loading_phase <= 100.0 else (200.0 - _loading_phase)
