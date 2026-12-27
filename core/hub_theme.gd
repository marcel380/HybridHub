class_name HubTheme
extends RefCounted

## Programmatic dark, minimalist theme and design tokens for Hybrid Hub.

const COLOR_BG_APP := Color("#0E1117")
const COLOR_BG_SIDEBAR := Color("#121721")
const COLOR_BG_SURFACE := Color("#161C27")
const COLOR_BG_ELEVATED := Color("#1C2433")
const COLOR_BG_INPUT := Color("#0F141D")
const COLOR_BG_HOVER := Color("#212B3D")
const COLOR_BG_ACTIVE := Color("#1B2A44")

const COLOR_BORDER := Color("#253044")
const COLOR_BORDER_STRONG := Color("#33425E")

const COLOR_TEXT_PRIMARY := Color("#EDF2F7")
const COLOR_TEXT_SECONDARY := Color("#94A3B8")
const COLOR_TEXT_MUTED := Color("#64748B")

const COLOR_ACCENT := Color("#38BDF8")
const COLOR_ACCENT_DARK := Color("#0284C7")
const COLOR_ACCENT_HOVER := Color("#56CAF9")
const COLOR_ACCENT_SOFT := Color(0.22, 0.74, 0.97, 0.14)

const COLOR_SUCCESS := Color("#10B981")
const COLOR_WARNING := Color("#F59E0B")
const COLOR_ERROR := Color("#EF4444")
const COLOR_ERROR_BG := Color(0.94, 0.27, 0.27, 0.14)
const COLOR_INFO_BG := Color(0.22, 0.74, 0.97, 0.12)
const COLOR_SUCCESS_BG := Color(0.06, 0.73, 0.51, 0.14)


static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 14

	# Labels
	theme.set_color("font_color", "Label", COLOR_TEXT_PRIMARY)

	# Secondary Button (default)
	theme.set_stylebox("normal", "Button", make_box(COLOR_BG_ELEVATED, COLOR_BORDER, 8, 14, 9))
	theme.set_stylebox("hover", "Button", make_box(COLOR_BG_HOVER, COLOR_BORDER_STRONG, 8, 14, 9))
	theme.set_stylebox("pressed", "Button", make_box(COLOR_BG_ACTIVE, COLOR_ACCENT, 8, 14, 9))
	theme.set_stylebox("focus", "Button", make_box(COLOR_BG_ELEVATED, COLOR_ACCENT, 8, 14, 9, 2))
	theme.set_stylebox("disabled", "Button", make_box(COLOR_BG_SURFACE, COLOR_BORDER, 8, 14, 9))
	theme.set_color("font_color", "Button", COLOR_TEXT_PRIMARY)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", Color.WHITE)
	theme.set_color("font_disabled_color", "Button", COLOR_TEXT_MUTED)

	# Primary Button variation
	theme.set_type_variation("PrimaryButton", "Button")
	theme.set_stylebox("normal", "PrimaryButton", make_box(COLOR_ACCENT_DARK, COLOR_ACCENT, 8, 16, 9))
	theme.set_stylebox("hover", "PrimaryButton", make_box(COLOR_ACCENT, COLOR_ACCENT_HOVER, 8, 16, 9))
	theme.set_stylebox("pressed", "PrimaryButton", make_box(Color("#0369A1"), COLOR_ACCENT, 8, 16, 9))
	theme.set_stylebox("focus", "PrimaryButton", make_box(COLOR_ACCENT_DARK, Color.WHITE, 8, 16, 9, 2))
	theme.set_color("font_color", "PrimaryButton", Color("#081018"))
	theme.set_color("font_hover_color", "PrimaryButton", Color("#060C12"))
	theme.set_color("font_pressed_color", "PrimaryButton", Color.WHITE)

	# Danger Button variation
	theme.set_type_variation("DangerButton", "Button")
	theme.set_stylebox("normal", "DangerButton", make_box(Color("#991B1B"), COLOR_ERROR, 8, 16, 9))
	theme.set_stylebox("hover", "DangerButton", make_box(Color("#DC2626"), Color("#F87171"), 8, 16, 9))
	theme.set_stylebox("pressed", "DangerButton", make_box(Color("#7F1D1D"), COLOR_ERROR, 8, 16, 9))
	theme.set_stylebox("focus", "DangerButton", make_box(Color("#B91C1C"), Color("#FCA5A5"), 8, 16, 9, 2))
	theme.set_color("font_color", "DangerButton", Color.WHITE)
	theme.set_color("font_hover_color", "DangerButton", Color.WHITE)
	theme.set_color("font_focus_color", "DangerButton", Color.WHITE)

	# Ghost Button variation
	theme.set_type_variation("GhostButton", "Button")
	theme.set_stylebox("normal", "GhostButton", make_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 8, 10, 6))
	theme.set_stylebox("hover", "GhostButton", make_box(COLOR_BG_HOVER, COLOR_BORDER, 8, 10, 6))
	theme.set_stylebox("pressed", "GhostButton", make_box(COLOR_BG_ACTIVE, COLOR_ACCENT, 8, 10, 6))
	theme.set_color("font_color", "GhostButton", COLOR_TEXT_SECONDARY)
	theme.set_color("font_hover_color", "GhostButton", COLOR_TEXT_PRIMARY)

	# LineEdit
	theme.set_stylebox("normal", "LineEdit", make_box(COLOR_BG_INPUT, COLOR_BORDER, 8, 12, 9))
	theme.set_stylebox("focus", "LineEdit", make_box(COLOR_BG_INPUT, COLOR_ACCENT, 8, 12, 9, 2))
	theme.set_stylebox("read_only", "LineEdit", make_box(COLOR_BG_SURFACE, COLOR_BORDER, 8, 12, 9))
	theme.set_color("font_color", "LineEdit", COLOR_TEXT_PRIMARY)
	theme.set_color("font_placeholder_color", "LineEdit", COLOR_TEXT_MUTED)
	theme.set_color("caret_color", "LineEdit", COLOR_ACCENT)
	theme.set_color("selection_color", "LineEdit", COLOR_ACCENT_SOFT)

	# CheckButton & CheckBox
	theme.set_color("font_color", "CheckButton", COLOR_TEXT_PRIMARY)
	theme.set_color("font_hover_color", "CheckButton", Color.WHITE)
	theme.set_color("font_color", "CheckBox", COLOR_TEXT_PRIMARY)

	# PanelContainer
	theme.set_stylebox("panel", "PanelContainer", make_box(COLOR_BG_SURFACE, COLOR_BORDER, 10, 16, 16))

	# Separator
	var sep := StyleBoxFlat.new()
	sep.bg_color = COLOR_BORDER
	sep.content_margin_top = 1
	sep.content_margin_bottom = 0
	theme.set_stylebox("separator", "HSeparator", sep)

	var vsep := StyleBoxFlat.new()
	vsep.bg_color = COLOR_BORDER
	vsep.content_margin_left = 1
	vsep.content_margin_right = 0
	theme.set_stylebox("separator", "VSeparator", vsep)

	# ScrollBar
	var grabber := make_box(Color("#334155"), Color(0, 0, 0, 0), 4, 0, 0, 0)
	var grabber_hl := make_box(Color("#475569"), Color(0, 0, 0, 0), 4, 0, 0, 0)
	var scroll_bg := make_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 2, 2, 0)
	theme.set_stylebox("grabber", "VScrollBar", grabber)
	theme.set_stylebox("grabber_highlight", "VScrollBar", grabber_hl)
	theme.set_stylebox("grabber_pressed", "VScrollBar", grabber_hl)
	theme.set_stylebox("scroll", "VScrollBar", scroll_bg)

	return theme


static func make_box(
	bg: Color,
	border: Color,
	radius: int = 8,
	pad_x: int = 12,
	pad_y: int = 10,
	border_width: int = 1
) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.border_width_left = border_width
	box.border_width_top = border_width
	box.border_width_right = border_width
	box.border_width_bottom = border_width
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_right = radius
	box.corner_radius_bottom_left = radius
	box.content_margin_left = pad_x
	box.content_margin_right = pad_x
	box.content_margin_top = pad_y
	box.content_margin_bottom = pad_y
	return box
