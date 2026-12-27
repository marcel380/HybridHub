class_name WfStyle
extends RefCounted

## Stage 1 STRICT GRAYSCALE WIREFRAME STYLING ONLY.
## Every color has R == G == B (zero hue, zero gradients, zero animations, zero final typography/icons).

const BG_CANVAS := Color("#F2F2F2")
const BG_SIDEBAR := Color("#E8E8E8")
const BG_SURFACE := Color("#FFFFFF")
const BG_MUTED := Color("#E0E0E0")
const BG_PLACEHOLDER := Color("#D6D6D6")
const BG_ACTIVE := Color("#D0D0D0")
const BG_PRIMARY_BTN := Color("#333333")
const BG_PRIMARY_HOVER := Color("#1F1F1F")

const BORDER := Color("#BFBFBF")
const BORDER_STRONG := Color("#555555")

const TEXT_PRIMARY := Color("#1A1A1A")
const TEXT_SECONDARY := Color("#555555")
const TEXT_MUTED := Color("#767676")
const TEXT_ON_DARK := Color("#FFFFFF")


static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 12

	t.set_color("font_color", "Label", TEXT_PRIMARY)

	# Default Secondary Wireframe Button
	t.set_stylebox("normal", "Button", box(BG_SURFACE, BORDER, 4, 10, 6, 1))
	t.set_stylebox("hover", "Button", box(BG_MUTED, BORDER_STRONG, 4, 10, 6, 1))
	t.set_stylebox("pressed", "Button", box(BG_ACTIVE, BORDER_STRONG, 4, 10, 6, 2))
	t.set_stylebox("focus", "Button", box(BG_SURFACE, TEXT_PRIMARY, 4, 10, 6, 2))
	t.set_stylebox("disabled", "Button", box(BG_CANVAS, BORDER, 4, 10, 6, 1))
	t.set_color("font_color", "Button", TEXT_PRIMARY)
	t.set_color("font_hover_color", "Button", TEXT_PRIMARY)
	t.set_color("font_pressed_color", "Button", TEXT_PRIMARY)
	t.set_color("font_focus_color", "Button", TEXT_PRIMARY)
	t.set_color("font_disabled_color", "Button", TEXT_MUTED)

	# Primary Wireframe CTA (dark neutral gray fill, white text)
	t.set_type_variation("WfPrimary", "Button")
	t.set_stylebox("normal", "WfPrimary", box(BG_PRIMARY_BTN, BG_PRIMARY_BTN, 4, 12, 6, 1))
	t.set_stylebox("hover", "WfPrimary", box(BG_PRIMARY_HOVER, BG_PRIMARY_HOVER, 4, 12, 6, 1))
	t.set_stylebox("pressed", "WfPrimary", box(TEXT_PRIMARY, TEXT_PRIMARY, 4, 12, 6, 1))
	t.set_stylebox("focus", "WfPrimary", box(BG_PRIMARY_BTN, TEXT_PRIMARY, 4, 12, 6, 2))
	t.set_color("font_color", "WfPrimary", TEXT_ON_DARK)
	t.set_color("font_hover_color", "WfPrimary", TEXT_ON_DARK)
	t.set_color("font_pressed_color", "WfPrimary", TEXT_ON_DARK)
	t.set_color("font_focus_color", "WfPrimary", TEXT_ON_DARK)

	# Active Tab Wireframe Button
	t.set_type_variation("WfTabActive", "Button")
	t.set_stylebox("normal", "WfTabActive", box(BG_ACTIVE, BORDER_STRONG, 4, 10, 6, 2))
	t.set_stylebox("hover", "WfTabActive", box(BG_ACTIVE, BORDER_STRONG, 4, 10, 6, 2))
	t.set_color("font_color", "WfTabActive", TEXT_PRIMARY)

	# Inputs & Dropdowns
	t.set_stylebox("normal", "LineEdit", box(BG_SURFACE, BORDER, 4, 8, 6, 1))
	t.set_stylebox("focus", "LineEdit", box(BG_SURFACE, BORDER_STRONG, 4, 8, 6, 2))
	t.set_color("font_color", "LineEdit", TEXT_PRIMARY)
	t.set_color("font_placeholder_color", "LineEdit", TEXT_MUTED)
	t.set_color("caret_color", "LineEdit", TEXT_PRIMARY)

	t.set_stylebox("normal", "OptionButton", box(BG_SURFACE, BORDER, 4, 10, 6, 1))
	t.set_stylebox("hover", "OptionButton", box(BG_MUTED, BORDER_STRONG, 4, 10, 6, 1))
	t.set_color("font_color", "OptionButton", TEXT_PRIMARY)

	t.set_stylebox("panel", "PopupMenu", box(BG_SURFACE, BORDER_STRONG, 4, 6, 6, 1))
	t.set_stylebox("hover", "PopupMenu", box(BG_ACTIVE, BORDER_STRONG, 4, 6, 4, 0))
	t.set_color("font_color", "PopupMenu", TEXT_PRIMARY)

	t.set_color("font_color", "CheckButton", TEXT_PRIMARY)
	t.set_color("font_hover_color", "CheckButton", TEXT_PRIMARY)
	t.set_color("font_color", "CheckBox", TEXT_PRIMARY)

	t.set_stylebox("panel", "PanelContainer", box(BG_SURFACE, BORDER, 4, 12, 10, 1))

	var sep := StyleBoxFlat.new()
	sep.bg_color = BORDER
	sep.content_margin_top = 1
	t.set_stylebox("separator", "HSeparator", sep)

	var vsep := StyleBoxFlat.new()
	vsep.bg_color = BORDER
	vsep.content_margin_left = 1
	t.set_stylebox("separator", "VSeparator", vsep)

	t.set_stylebox("background", "ProgressBar", box(BG_MUTED, BORDER, 2, 0, 0, 1))
	t.set_stylebox("fill", "ProgressBar", box(BORDER_STRONG, BORDER_STRONG, 2, 0, 0, 0))

	return t


static func box(bg: Color, border: Color, radius: int = 4, px: int = 12, py: int = 10, bw: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = bw
	sb.border_width_top = bw
	sb.border_width_right = bw
	sb.border_width_bottom = bw
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_right = radius
	sb.corner_radius_bottom_left = radius
	sb.content_margin_left = px
	sb.content_margin_right = px
	sb.content_margin_top = py
	sb.content_margin_bottom = py
	return sb


static func label(text_val: String, size: int = 12, color: Color = TEXT_PRIMARY) -> Label:
	var l := Label.new()
	l.text = text_val
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func tag(text_val: String, strong: bool = false) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(BG_MUTED if strong else BG_CANVAS, BORDER_STRONG if strong else BORDER, 3, 6, 2, 1))
	var l := label(text_val, 10, TEXT_PRIMARY if strong else TEXT_SECONDARY)
	p.add_child(l)
	return p


static func placeholder_box(tag_text: String, min_size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = min_size
	p.add_theme_stylebox_override("panel", box(BG_PLACEHOLDER, BORDER, 2, 4, 4, 1))
	var c := CenterContainer.new()
	p.add_child(c)
	c.add_child(label(tag_text, 10, TEXT_SECONDARY))
	return p


static func card(pad_x: int = 14, pad_y: int = 12, strong_border: bool = false) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", box(BG_SURFACE, BORDER_STRONG if strong_border else BORDER, 4, pad_x, pad_y, 2 if strong_border else 1))
	return p
