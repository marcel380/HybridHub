class_name StatusBanner
extends PanelContainer

## Reusable inline status/error/loading feedback banner.

signal dismissed

enum Level { INFO, SUCCESS, WARNING, ERROR, LOADING }

var _tag_label: Label
var _message_label: Label
var _dismiss_btn: Button
var _current_level: Level = Level.INFO


func _init() -> void:
	visible = false
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	add_child(hbox)

	_tag_label = Label.new()
	_tag_label.add_theme_font_size_override("font_size", 12)
	hbox.add_child(_tag_label)

	_message_label = Label.new()
	_message_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hbox.add_child(_message_label)

	_dismiss_btn = Button.new()
	_dismiss_btn.text = "Dismiss"
	_dismiss_btn.theme_type_variation = &"GhostButton"
	_dismiss_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_dismiss_btn.pressed.connect(hide_banner)
	hbox.add_child(_dismiss_btn)


func show_message(level: Level, message: String) -> void:
	_current_level = level
	_message_label.text = message
	_dismiss_btn.visible = (level != Level.LOADING)

	var bg := HubTheme.COLOR_INFO_BG
	var border := HubTheme.COLOR_ACCENT
	var tag := "INFO"

	match level:
		Level.SUCCESS:
			bg = HubTheme.COLOR_SUCCESS_BG
			border = HubTheme.COLOR_SUCCESS
			tag = "SAVED"
		Level.WARNING:
			bg = Color(0.96, 0.62, 0.04, 0.14)
			border = HubTheme.COLOR_WARNING
			tag = "WARNING"
		Level.ERROR:
			bg = HubTheme.COLOR_ERROR_BG
			border = HubTheme.COLOR_ERROR
			tag = "ERROR"
		Level.LOADING:
			bg = HubTheme.COLOR_INFO_BG
			border = HubTheme.COLOR_ACCENT
			tag = "LOADING"

	_tag_label.text = "[%s]" % tag
	_tag_label.add_theme_color_override("font_color", border)
	add_theme_stylebox_override("panel", HubTheme.make_box(bg, border, 8, 14, 10, 1))
	visible = true


func hide_banner() -> void:
	visible = false
	dismissed.emit()


func get_level() -> Level:
	return _current_level


func get_message() -> String:
	return _message_label.text
