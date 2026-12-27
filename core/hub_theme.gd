class_name HubTheme
extends RefCounted

## Stage 2 Hybrid Hub Design System — STRICT 3-COLOR NOIR MONOCHROME.
## Uses EXCLUSIVELY 3 colors (zero blue, zero purple, zero green, zero red, zero amber):
##   1. NOIR_BLACK    (#0A0A0A) — Deep black canvas, inputs, primary CTA text
##   2. NOIR_CHARCOAL (#1F1F1F) — Elevated cards, panels, sidebar surface, secondary buttons
##   3. NOIR_SILVER   (#D9D9D9) — Primary text, icons, primary CTA fill, focus/active emphasis

static var ACTIVE_THEME_NAME: String = "Noir Monochrome"

const NOIR_BLACK := Color("#0A0A0A")
const NOIR_CHARCOAL := Color("#1F1F1F")
const NOIR_SILVER := Color("#D9D9D9")

static var COLOR_BG_APP := NOIR_BLACK
static var COLOR_BG_SIDEBAR := NOIR_BLACK
static var COLOR_BG_SURFACE := NOIR_CHARCOAL
static var COLOR_BG_ELEVATED := NOIR_CHARCOAL
static var COLOR_BG_INPUT := NOIR_BLACK
static var COLOR_BG_HOVER := Color(NOIR_SILVER.r, NOIR_SILVER.g, NOIR_SILVER.b, 0.10)
static var COLOR_BG_ACTIVE := NOIR_CHARCOAL
static var COLOR_BG_PLACEHOLDER := NOIR_BLACK

static var COLOR_BORDER := Color(NOIR_SILVER.r, NOIR_SILVER.g, NOIR_SILVER.b, 0.16)
static var COLOR_BORDER_STRONG := Color(NOIR_SILVER.r, NOIR_SILVER.g, NOIR_SILVER.b, 0.42)

static var COLOR_TEXT_PRIMARY := NOIR_SILVER
static var COLOR_TEXT_SECONDARY := Color(NOIR_SILVER.r, NOIR_SILVER.g, NOIR_SILVER.b, 0.66)
static var COLOR_TEXT_MUTED := Color(NOIR_SILVER.r, NOIR_SILVER.g, NOIR_SILVER.b, 0.44)

static var COLOR_ACCENT := NOIR_SILVER
static var COLOR_ACCENT_DARK := Color(NOIR_SILVER.r, NOIR_SILVER.g, NOIR_SILVER.b, 0.78)
static var COLOR_ACCENT_HOVER := Color(NOIR_SILVER.r, NOIR_SILVER.g, NOIR_SILVER.b, 0.90)
static var COLOR_ACCENT_SOFT := Color(NOIR_SILVER.r, NOIR_SILVER.g, NOIR_SILVER.b, 0.12)

static var COLOR_SUCCESS := NOIR_SILVER
static var COLOR_WARNING := NOIR_SILVER
static var COLOR_ERROR := NOIR_SILVER
static var COLOR_DEV := NOIR_SILVER
static var COLOR_ERROR_BG := NOIR_CHARCOAL
static var COLOR_INFO_BG := NOIR_CHARCOAL
static var COLOR_SUCCESS_BG := NOIR_CHARCOAL
static var COLOR_WARNING_BG := NOIR_CHARCOAL

const RADIUS_SM := 6
const RADIUS_MD := 8
const RADIUS_LG := 10


static func is_light_theme() -> bool:
	return false


static func apply_palette(_theme_name: String = "Noir Monochrome") -> void:
	ACTIVE_THEME_NAME = "Noir Monochrome"
	COLOR_BG_APP = NOIR_BLACK
	COLOR_BG_SIDEBAR = NOIR_BLACK
	COLOR_BG_SURFACE = NOIR_CHARCOAL
	COLOR_BG_ELEVATED = NOIR_CHARCOAL
	COLOR_BG_INPUT = NOIR_BLACK
	COLOR_BG_HOVER = Color(NOIR_SILVER.r, NOIR_SILVER.g, NOIR_SILVER.b, 0.10)
	COLOR_BG_ACTIVE = NOIR_CHARCOAL
	COLOR_BG_PLACEHOLDER = NOIR_BLACK
	COLOR_BORDER = Color(NOIR_SILVER.r, NOIR_SILVER.g, NOIR_SILVER.b, 0.16)
	COLOR_BORDER_STRONG = Color(NOIR_SILVER.r, NOIR_SILVER.g, NOIR_SILVER.b, 0.42)
	COLOR_TEXT_PRIMARY = NOIR_SILVER
	COLOR_TEXT_SECONDARY = Color(NOIR_SILVER.r, NOIR_SILVER.g, NOIR_SILVER.b, 0.66)
	COLOR_TEXT_MUTED = Color(NOIR_SILVER.r, NOIR_SILVER.g, NOIR_SILVER.b, 0.44)
	COLOR_ACCENT = NOIR_SILVER
	COLOR_ACCENT_DARK = Color(NOIR_SILVER.r, NOIR_SILVER.g, NOIR_SILVER.b, 0.78)
	COLOR_ACCENT_HOVER = Color(NOIR_SILVER.r, NOIR_SILVER.g, NOIR_SILVER.b, 0.90)
	COLOR_ACCENT_SOFT = Color(NOIR_SILVER.r, NOIR_SILVER.g, NOIR_SILVER.b, 0.12)
	COLOR_SUCCESS = NOIR_SILVER
	COLOR_WARNING = NOIR_SILVER
	COLOR_ERROR = NOIR_SILVER
	COLOR_DEV = NOIR_SILVER
	COLOR_ERROR_BG = NOIR_CHARCOAL
	COLOR_INFO_BG = NOIR_CHARCOAL
	COLOR_SUCCESS_BG = NOIR_CHARCOAL
	COLOR_WARNING_BG = NOIR_CHARCOAL


static func build(theme_name: String = "") -> Theme:
	apply_palette(theme_name)

	var theme := Theme.new()
	var sys_font := SystemFont.new()
	sys_font.font_names = PackedStringArray([
		"Segoe UI Variable",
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

	# Secondary Button (charcoal fill, subtle border, silver text)
	theme.set_stylebox("normal", "Button", make_box(NOIR_CHARCOAL, COLOR_BORDER, RADIUS_SM, 12, 7))
	theme.set_stylebox("hover", "Button", make_box(NOIR_CHARCOAL, COLOR_BORDER_STRONG, RADIUS_SM, 12, 7))
	theme.set_stylebox("pressed", "Button", make_box(NOIR_BLACK, NOIR_SILVER, RADIUS_SM, 12, 7))
	theme.set_stylebox("focus", "Button", make_box(NOIR_CHARCOAL, NOIR_SILVER, RADIUS_SM, 12, 7, 2))
	theme.set_stylebox("disabled", "Button", make_box(NOIR_BLACK, COLOR_BORDER, RADIUS_SM, 12, 7))
	theme.set_color("font_color", "Button", NOIR_SILVER)
	theme.set_color("font_hover_color", "Button", NOIR_SILVER)
	theme.set_color("font_pressed_color", "Button", NOIR_SILVER)
	theme.set_color("font_focus_color", "Button", NOIR_SILVER)
	theme.set_color("font_disabled_color", "Button", COLOR_TEXT_MUTED)

	# PrimaryButton (high-contrast silver fill + deep black text — strictly 3-color noir)
	theme.set_type_variation("PrimaryButton", "Button")
	theme.set_stylebox("normal", "PrimaryButton", make_box(NOIR_SILVER, NOIR_SILVER, RADIUS_SM, 14, 7))
	theme.set_stylebox("hover", "PrimaryButton", make_box(COLOR_ACCENT_HOVER, NOIR_SILVER, RADIUS_SM, 14, 7))
	theme.set_stylebox("pressed", "PrimaryButton", make_box(COLOR_ACCENT_DARK, NOIR_SILVER, RADIUS_SM, 14, 7))
	theme.set_stylebox("focus", "PrimaryButton", make_box(NOIR_SILVER, NOIR_BLACK, RADIUS_SM, 14, 7, 2))
	theme.set_stylebox("disabled", "PrimaryButton", make_box(NOIR_CHARCOAL, COLOR_BORDER, RADIUS_SM, 14, 7))
	theme.set_color("font_color", "PrimaryButton", NOIR_BLACK)
	theme.set_color("font_hover_color", "PrimaryButton", NOIR_BLACK)
	theme.set_color("font_pressed_color", "PrimaryButton", NOIR_BLACK)
	theme.set_color("font_focus_color", "PrimaryButton", NOIR_BLACK)
	theme.set_color("font_disabled_color", "PrimaryButton", COLOR_TEXT_MUTED)

	# DangerButton (noir black fill + crisp 2px silver outline — zero red)
	theme.set_type_variation("DangerButton", "Button")
	theme.set_stylebox("normal", "DangerButton", make_box(NOIR_BLACK, NOIR_SILVER, RADIUS_SM, 14, 7, 2))
	theme.set_stylebox("hover", "DangerButton", make_box(NOIR_SILVER, NOIR_SILVER, RADIUS_SM, 14, 7, 2))
	theme.set_stylebox("pressed", "DangerButton", make_box(NOIR_CHARCOAL, NOIR_SILVER, RADIUS_SM, 14, 7, 2))
	theme.set_stylebox("focus", "DangerButton", make_box(NOIR_BLACK, NOIR_SILVER, RADIUS_SM, 14, 7, 2))
	theme.set_color("font_color", "DangerButton", NOIR_SILVER)
	theme.set_color("font_hover_color", "DangerButton", NOIR_BLACK)
	theme.set_color("font_pressed_color", "DangerButton", NOIR_SILVER)
	theme.set_color("font_focus_color", "DangerButton", NOIR_SILVER)

	# GhostButton & IconButton
	theme.set_type_variation("GhostButton", "Button")
	theme.set_stylebox("normal", "GhostButton", make_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), RADIUS_SM, 10, 6, 0))
	theme.set_stylebox("hover", "GhostButton", make_box(NOIR_CHARCOAL, COLOR_BORDER, RADIUS_SM, 10, 6, 1))
	theme.set_stylebox("pressed", "GhostButton", make_box(NOIR_BLACK, NOIR_SILVER, RADIUS_SM, 10, 6, 1))
	theme.set_stylebox("focus", "GhostButton", make_box(Color(0, 0, 0, 0), NOIR_SILVER, RADIUS_SM, 10, 6, 2))
	theme.set_color("font_color", "GhostButton", COLOR_TEXT_SECONDARY)
	theme.set_color("font_hover_color", "GhostButton", NOIR_SILVER)

	theme.set_type_variation("IconButton", "GhostButton")

	# OptionButton
	theme.set_stylebox("normal", "OptionButton", make_box(NOIR_CHARCOAL, COLOR_BORDER, RADIUS_SM, 10, 7))
	theme.set_stylebox("hover", "OptionButton", make_box(NOIR_CHARCOAL, COLOR_BORDER_STRONG, RADIUS_SM, 10, 7))
	theme.set_stylebox("focus", "OptionButton", make_box(NOIR_CHARCOAL, NOIR_SILVER, RADIUS_SM, 10, 7, 2))
	theme.set_color("font_color", "OptionButton", NOIR_SILVER)
	theme.set_color("font_hover_color", "OptionButton", NOIR_SILVER)

	# LineEdit & TextEdit
	theme.set_stylebox("normal", "LineEdit", make_box(NOIR_BLACK, COLOR_BORDER, RADIUS_SM, 10, 7))
	theme.set_stylebox("focus", "LineEdit", make_box(NOIR_BLACK, NOIR_SILVER, RADIUS_SM, 10, 7, 2))
	theme.set_stylebox("read_only", "LineEdit", make_box(NOIR_CHARCOAL, COLOR_BORDER, RADIUS_SM, 10, 7))
	theme.set_color("font_color", "LineEdit", NOIR_SILVER)
	theme.set_color("font_placeholder_color", "LineEdit", COLOR_TEXT_MUTED)
	theme.set_color("caret_color", "LineEdit", NOIR_SILVER)
	theme.set_color("selection_color", "LineEdit", COLOR_ACCENT_SOFT)

	theme.set_stylebox("normal", "TextEdit", make_box(NOIR_BLACK, COLOR_BORDER, RADIUS_SM, 10, 8))
	theme.set_stylebox("focus", "TextEdit", make_box(NOIR_BLACK, NOIR_SILVER, RADIUS_SM, 10, 8, 2))
	theme.set_color("font_color", "TextEdit", NOIR_SILVER)
	theme.set_color("font_placeholder_color", "TextEdit", COLOR_TEXT_MUTED)
	theme.set_color("caret_color", "TextEdit", NOIR_SILVER)
	theme.set_color("selection_color", "TextEdit", COLOR_ACCENT_SOFT)

	# CheckButton & CheckBox
	theme.set_color("font_color", "CheckButton", NOIR_SILVER)
	theme.set_color("font_hover_color", "CheckButton", NOIR_SILVER)
	theme.set_color("font_color", "CheckBox", NOIR_SILVER)

	# PanelContainer
	theme.set_stylebox("panel", "PanelContainer", make_box(NOIR_CHARCOAL, COLOR_BORDER, RADIUS_MD, 14, 14))

	# PopupMenu
	theme.set_stylebox("panel", "PopupMenu", make_modal_box(NOIR_CHARCOAL, COLOR_BORDER_STRONG, RADIUS_MD, 6, 6))
	theme.set_stylebox("hover", "PopupMenu", make_box(NOIR_BLACK, COLOR_BORDER_STRONG, RADIUS_SM, 8, 5, 1))
	theme.set_color("font_color", "PopupMenu", NOIR_SILVER)
	theme.set_color("font_hover_color", "PopupMenu", NOIR_SILVER)

	# Separators
	var sep := StyleBoxFlat.new()
	sep.bg_color = COLOR_BORDER
	sep.content_margin_top = 1
	theme.set_stylebox("separator", "HSeparator", sep)

	var vsep := StyleBoxFlat.new()
	vsep.bg_color = COLOR_BORDER
	vsep.content_margin_left = 1
	theme.set_stylebox("separator", "VSeparator", vsep)

	# ProgressBar
	theme.set_stylebox("background", "ProgressBar", make_box(NOIR_BLACK, COLOR_BORDER, 4, 0, 0, 1))
	theme.set_stylebox("fill", "ProgressBar", make_box(NOIR_SILVER, NOIR_SILVER, 4, 0, 0, 0))

	# ScrollBar
	var grabber := make_box(COLOR_BORDER_STRONG, Color(0, 0, 0, 0), 4, 0, 0, 0)
	var grabber_hl := make_box(NOIR_SILVER, Color(0, 0, 0, 0), 4, 0, 0, 0)
	var scroll_bg := make_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 2, 2, 0)
	theme.set_stylebox("grabber", "VScrollBar", grabber)
	theme.set_stylebox("grabber_highlight", "VScrollBar", grabber_hl)
	theme.set_stylebox("grabber_pressed", "VScrollBar", grabber_hl)
	theme.set_stylebox("scroll", "VScrollBar", scroll_bg)

	return theme


static func make_modal_box(
	bg: Color,
	border: Color,
	radius: int = RADIUS_LG,
	pad_x: int = 20,
	pad_y: int = 18,
	border_width: int = 1
) -> StyleBoxFlat:
	var box := make_box(bg, border, radius, pad_x, pad_y, border_width)
	box.shadow_color = Color(NOIR_BLACK.r, NOIR_BLACK.g, NOIR_BLACK.b, 0.65)
	box.shadow_size = 22
	box.shadow_offset = Vector2(0, 8)
	return box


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
