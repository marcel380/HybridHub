class_name HubTheme
extends RefCounted

## Neutral graphite desktop design system for Hybrid Hub.
## Single source of truth for colors, radii, spacing, and native Godot Theme variations.

# Active palette tokens (updated when switching between Graphite Dark / Midnight Slate)
static var COLOR_BG_APP := Color("#141517")
static var COLOR_BG_SIDEBAR := Color("#191B1E")
static var COLOR_BG_SURFACE := Color("#1E2024")
static var COLOR_BG_ELEVATED := Color("#25282D")
static var COLOR_BG_INPUT := Color("#131417")
static var COLOR_BG_HOVER := Color("#2B2F36")
static var COLOR_BG_ACTIVE := Color("#222B3A")

static var COLOR_BORDER := Color("#2D3138")
static var COLOR_BORDER_STRONG := Color("#3D434D")

static var COLOR_TEXT_PRIMARY := Color("#F1F3F5")
static var COLOR_TEXT_SECONDARY := Color("#9CA3AF")
static var COLOR_TEXT_MUTED := Color("#6B7280")

static var COLOR_ACCENT := Color("#3B82F6")
static var COLOR_ACCENT_DARK := Color("#2563EB")
static var COLOR_ACCENT_HOVER := Color("#4F8EF7")
static var COLOR_ACCENT_SOFT := Color(0.23, 0.51, 0.96, 0.14)

static var COLOR_SUCCESS := Color("#22C55E")
static var COLOR_WARNING := Color("#EAB308")
static var COLOR_ERROR := Color("#EF4444")
static var COLOR_ERROR_BG := Color(0.94, 0.27, 0.27, 0.12)
static var COLOR_INFO_BG := Color(0.23, 0.51, 0.96, 0.12)
static var COLOR_SUCCESS_BG := Color(0.13, 0.77, 0.37, 0.12)

const RADIUS_SM := 6
const RADIUS_MD := 8
const RADIUS_LG := 10


static func apply_palette(theme_name: String = "Graphite Dark") -> void:
	if theme_name == "Midnight Slate":
		COLOR_BG_APP = Color("#101319")
		COLOR_BG_SIDEBAR = Color("#141821")
		COLOR_BG_SURFACE = Color("#191F2B")
		COLOR_BG_ELEVATED = Color("#202736")
		COLOR_BG_INPUT = Color("#0E1117")
		COLOR_BG_HOVER = Color("#273042")
		COLOR_BG_ACTIVE = Color("#1E2D45")
		COLOR_BORDER = Color("#273142")
		COLOR_BORDER_STRONG = Color("#39465E")
	else:
		# Default: neutral graphite desktop palette
		COLOR_BG_APP = Color("#141517")
		COLOR_BG_SIDEBAR = Color("#191B1E")
		COLOR_BG_SURFACE = Color("#1E2024")
		COLOR_BG_ELEVATED = Color("#25282D")
		COLOR_BG_INPUT = Color("#131417")
		COLOR_BG_HOVER = Color("#2B2F36")
		COLOR_BG_ACTIVE = Color("#222B3A")
		COLOR_BORDER = Color("#2D3138")
		COLOR_BORDER_STRONG = Color("#3D434D")


static func build(theme_name: String = "") -> Theme:
	var chosen := theme_name
	if chosen.is_empty():
		var cfg := HubConfigStore.instance()
		chosen = str(cfg.get_value("theme_name", "Graphite Dark")) if cfg else "Graphite Dark"
	apply_palette(chosen)

	var theme := Theme.new()
	var sys_font := SystemFont.new()
	sys_font.font_names = PackedStringArray([
		"Segoe UI",
		"Microsoft YaHei UI",
		"Nirmala UI",
		"Tahoma",
		"Arial",
	])
	sys_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	sys_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	theme.default_font = sys_font
	theme.default_font_size = 13

	# Labels
	theme.set_color("font_color", "Label", COLOR_TEXT_PRIMARY)

	# Secondary Button (default)
	theme.set_stylebox("normal", "Button", make_box(COLOR_BG_ELEVATED, COLOR_BORDER, RADIUS_SM, 12, 7))
	theme.set_stylebox("hover", "Button", make_box(COLOR_BG_HOVER, COLOR_BORDER_STRONG, RADIUS_SM, 12, 7))
	theme.set_stylebox("pressed", "Button", make_box(COLOR_BG_ACTIVE, COLOR_ACCENT, RADIUS_SM, 12, 7))
	theme.set_stylebox("focus", "Button", make_box(COLOR_BG_ELEVATED, COLOR_ACCENT, RADIUS_SM, 12, 7, 2))
	theme.set_stylebox("disabled", "Button", make_box(COLOR_BG_SURFACE, COLOR_BORDER, RADIUS_SM, 12, 7))
	theme.set_color("font_color", "Button", COLOR_TEXT_PRIMARY)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", Color.WHITE)
	theme.set_color("font_focus_color", "Button", Color.WHITE)
	theme.set_color("font_disabled_color", "Button", COLOR_TEXT_MUTED)

	# PrimaryButton variation (restrained studio blue, high contrast white text)
	theme.set_type_variation("PrimaryButton", "Button")
	theme.set_stylebox("normal", "PrimaryButton", make_box(COLOR_ACCENT, COLOR_ACCENT, RADIUS_SM, 14, 7))
	theme.set_stylebox("hover", "PrimaryButton", make_box(COLOR_ACCENT_HOVER, COLOR_ACCENT_HOVER, RADIUS_SM, 14, 7))
	theme.set_stylebox("pressed", "PrimaryButton", make_box(COLOR_ACCENT_DARK, COLOR_ACCENT, RADIUS_SM, 14, 7))
	theme.set_stylebox("focus", "PrimaryButton", make_box(COLOR_ACCENT, Color.WHITE, RADIUS_SM, 14, 7, 2))
	theme.set_stylebox("disabled", "PrimaryButton", make_box(COLOR_BG_ELEVATED, COLOR_BORDER, RADIUS_SM, 14, 7))
	theme.set_color("font_color", "PrimaryButton", Color.WHITE)
	theme.set_color("font_hover_color", "PrimaryButton", Color.WHITE)
	theme.set_color("font_pressed_color", "PrimaryButton", Color.WHITE)
	theme.set_color("font_focus_color", "PrimaryButton", Color.WHITE)
	theme.set_color("font_disabled_color", "PrimaryButton", COLOR_TEXT_MUTED)

	# DangerButton variation
	theme.set_type_variation("DangerButton", "Button")
	theme.set_stylebox("normal", "DangerButton", make_box(Color("#B91C1C"), COLOR_ERROR, RADIUS_SM, 14, 7))
	theme.set_stylebox("hover", "DangerButton", make_box(Color("#DC2626"), Color("#F87171"), RADIUS_SM, 14, 7))
	theme.set_stylebox("pressed", "DangerButton", make_box(Color("#991B1B"), COLOR_ERROR, RADIUS_SM, 14, 7))
	theme.set_stylebox("focus", "DangerButton", make_box(Color("#B91C1C"), Color("#FCA5A5"), RADIUS_SM, 14, 7, 2))
	theme.set_color("font_color", "DangerButton", Color.WHITE)
	theme.set_color("font_hover_color", "DangerButton", Color.WHITE)
	theme.set_color("font_focus_color", "DangerButton", Color.WHITE)

	# GhostButton & IconButton variations
	theme.set_type_variation("GhostButton", "Button")
	theme.set_stylebox("normal", "GhostButton", make_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), RADIUS_SM, 10, 6, 0))
	theme.set_stylebox("hover", "GhostButton", make_box(COLOR_BG_HOVER, COLOR_BORDER, RADIUS_SM, 10, 6, 1))
	theme.set_stylebox("pressed", "GhostButton", make_box(COLOR_BG_ACTIVE, COLOR_ACCENT, RADIUS_SM, 10, 6, 1))
	theme.set_stylebox("focus", "GhostButton", make_box(Color(0, 0, 0, 0), COLOR_ACCENT, RADIUS_SM, 10, 6, 2))
	theme.set_color("font_color", "GhostButton", COLOR_TEXT_SECONDARY)
	theme.set_color("font_hover_color", "GhostButton", COLOR_TEXT_PRIMARY)

	theme.set_type_variation("IconButton", "GhostButton")

	# OptionButton (Dropdown)
	theme.set_stylebox("normal", "OptionButton", make_box(COLOR_BG_ELEVATED, COLOR_BORDER, RADIUS_SM, 10, 7))
	theme.set_stylebox("hover", "OptionButton", make_box(COLOR_BG_HOVER, COLOR_BORDER_STRONG, RADIUS_SM, 10, 7))
	theme.set_stylebox("focus", "OptionButton", make_box(COLOR_BG_ELEVATED, COLOR_ACCENT, RADIUS_SM, 10, 7, 2))
	theme.set_color("font_color", "OptionButton", COLOR_TEXT_PRIMARY)

	# LineEdit
	theme.set_stylebox("normal", "LineEdit", make_box(COLOR_BG_INPUT, COLOR_BORDER, RADIUS_SM, 10, 7))
	theme.set_stylebox("focus", "LineEdit", make_box(COLOR_BG_INPUT, COLOR_ACCENT, RADIUS_SM, 10, 7, 2))
	theme.set_stylebox("read_only", "LineEdit", make_box(COLOR_BG_SURFACE, COLOR_BORDER, RADIUS_SM, 10, 7))
	theme.set_color("font_color", "LineEdit", COLOR_TEXT_PRIMARY)
	theme.set_color("font_placeholder_color", "LineEdit", COLOR_TEXT_MUTED)
	theme.set_color("caret_color", "LineEdit", COLOR_ACCENT)
	theme.set_color("selection_color", "LineEdit", COLOR_ACCENT_SOFT)

	# CheckButton & CheckBox
	theme.set_color("font_color", "CheckButton", COLOR_TEXT_PRIMARY)
	theme.set_color("font_hover_color", "CheckButton", Color.WHITE)
	theme.set_color("font_color", "CheckBox", COLOR_TEXT_PRIMARY)

	# PanelContainer
	theme.set_stylebox("panel", "PanelContainer", make_box(COLOR_BG_SURFACE, COLOR_BORDER, RADIUS_MD, 14, 14))

	# PopupMenu
	theme.set_stylebox("panel", "PopupMenu", make_box(COLOR_BG_ELEVATED, COLOR_BORDER_STRONG, RADIUS_MD, 6, 6))
	theme.set_stylebox("hover", "PopupMenu", make_box(COLOR_BG_ACTIVE, COLOR_ACCENT, RADIUS_SM, 8, 5, 0))
	theme.set_color("font_color", "PopupMenu", COLOR_TEXT_PRIMARY)

	# Separators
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
	var grabber := make_box(Color("#3D434D"), Color(0, 0, 0, 0), 4, 0, 0, 0)
	var grabber_hl := make_box(Color("#525A66"), Color(0, 0, 0, 0), 4, 0, 0, 0)
	var scroll_bg := make_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 2, 2, 0)
	theme.set_stylebox("grabber", "VScrollBar", grabber)
	theme.set_stylebox("grabber_highlight", "VScrollBar", grabber_hl)
	theme.set_stylebox("grabber_pressed", "VScrollBar", grabber_hl)
	theme.set_stylebox("scroll", "VScrollBar", scroll_bg)

	return theme


static func make_box(
	bg: Color,
	border: Color,
	radius: int = RADIUS_SM,
	pad_x: int = 12,
	pad_y: int = 8,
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
