class_name HubInfoModal
extends Control

## Reusable scrollable modal for Release Notes and Install Requirements previews.

signal action_triggered
signal closed

var _title_label: Label
var _meta_label: Label
var _body_text: RichTextLabel
var _close_btn: Button
var _action_btn: Button
var _on_action: Callable = Callable()


func _init() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.05, 0.74)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(580, 400)
	card.add_theme_stylebox_override(
		"panel",
		HubTheme.make_box(HubTheme.COLOR_BG_ELEVATED, HubTheme.COLOR_BORDER_STRONG, 12, 24, 22, 1)
	)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 19)
	_title_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_PRIMARY)
	vbox.add_child(_title_label)

	_meta_label = Label.new()
	_meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_meta_label.add_theme_font_size_override("font_size", 12)
	_meta_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	vbox.add_child(_meta_label)

	vbox.add_child(HSeparator.new())

	var body_panel := PanelContainer.new()
	body_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_panel.add_theme_stylebox_override(
		"panel",
		HubTheme.make_box(HubTheme.COLOR_BG_INPUT, HubTheme.COLOR_BORDER, 8, 14, 12, 1)
	)
	vbox.add_child(body_panel)

	_body_text = RichTextLabel.new()
	_body_text.bbcode_enabled = false
	_body_text.selection_enabled = true
	_body_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_text.add_theme_color_override("default_color", HubTheme.COLOR_TEXT_PRIMARY)
	body_panel.add_child(_body_text)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_row)

	_close_btn = Button.new()
	_close_btn.text = "Close"
	_close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_btn.pressed.connect(close_modal)
	btn_row.add_child(_close_btn)

	_action_btn = Button.new()
	_action_btn.theme_type_variation = &"PrimaryButton"
	_action_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_action_btn.visible = false
	_action_btn.pressed.connect(_on_action_pressed)
	btn_row.add_child(_action_btn)


func open_info(
	title: String,
	meta: String,
	body: String,
	action_label: String = "",
	on_action_callback: Callable = Callable()
) -> void:
	_title_label.text = title
	_meta_label.text = meta
	_meta_label.visible = not meta.is_empty()
	_body_text.text = body if not body.strip_edges().is_empty() else "No release notes provided."
	_on_action = on_action_callback
	_action_btn.text = action_label
	_action_btn.visible = not action_label.is_empty()
	visible = true
	if _action_btn.visible:
		_action_btn.grab_focus()
	else:
		_close_btn.grab_focus()


func close_modal() -> void:
	visible = false
	_on_action = Callable()
	closed.emit()


func _on_action_pressed() -> void:
	var cb := _on_action
	visible = false
	_on_action = Callable()
	if cb.is_valid():
		cb.call()
	action_triggered.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close_modal()
		get_viewport().set_input_as_handled()
