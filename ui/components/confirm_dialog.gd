class_name HubConfirmDialog
extends Control

## Reusable styled confirmation modal overlay for Hybrid Hub.

signal confirmed
signal cancelled

var _title_label: Label
var _body_label: Label
var _cancel_btn: Button
var _confirm_btn: Button
var _on_confirm: Callable = Callable()


func _init() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.05, 0.72)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(440, 0)
	card.add_theme_stylebox_override(
		"panel",
		HubTheme.make_box(HubTheme.COLOR_BG_ELEVATED, HubTheme.COLOR_BORDER_STRONG, 12, 24, 22, 1)
	)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 18)
	_title_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_PRIMARY)
	vbox.add_child(_title_label)

	_body_label = Label.new()
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	vbox.add_child(_body_label)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_row)

	_cancel_btn = Button.new()
	_cancel_btn.text = "Cancel"
	_cancel_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_cancel_btn.pressed.connect(cancel_dialog)
	btn_row.add_child(_cancel_btn)

	_confirm_btn = Button.new()
	_confirm_btn.text = "Confirm"
	_confirm_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_confirm_btn.pressed.connect(confirm_dialog)
	btn_row.add_child(_confirm_btn)


func open_dialog(
	title: String,
	body: String,
	confirm_label: String = "Confirm",
	destructive: bool = false,
	on_confirm_callback: Callable = Callable()
) -> void:
	_title_label.text = title
	_body_label.text = body
	_confirm_btn.text = confirm_label
	_confirm_btn.theme_type_variation = &"DangerButton" if destructive else &"PrimaryButton"
	_on_confirm = on_confirm_callback
	visible = true
	_confirm_btn.grab_focus()


func confirm_dialog() -> void:
	visible = false
	var cb := _on_confirm
	_on_confirm = Callable()
	if cb.is_valid():
		cb.call()
	confirmed.emit()


func cancel_dialog() -> void:
	visible = false
	_on_confirm = Callable()
	cancelled.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		cancel_dialog()
		get_viewport().set_input_as_handled()
