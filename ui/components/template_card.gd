class_name TemplateCard
extends PanelContainer

## Reusable visual template selection card used exclusively inside New Project window.

signal selected(template_id: String)

var template_id: String = ""
var _compatible: bool = true
var _is_selected: bool = false
var _select_btn: Button


static func create(tpl: Dictionary, compatible: bool, is_selected: bool) -> TemplateCard:
	var card := TemplateCard.new()
	card._build(tpl, compatible, is_selected)
	return card


func _build(tpl: Dictionary, compatible: bool, is_selected: bool) -> void:
	template_id = str(tpl.get("id", ""))
	_compatible = compatible
	_is_selected = is_selected
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var bg := HubTheme.COLOR_BG_ACTIVE if is_selected else HubTheme.COLOR_BG_SURFACE
	var border := HubTheme.COLOR_ACCENT if is_selected else HubTheme.COLOR_BORDER
	add_theme_stylebox_override("panel", HubTheme.make_box(bg, border, HubTheme.RADIUS_MD, 10, 10, 2 if is_selected else 1))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	add_child(vbox)

	var cover_frame := PanelContainer.new()
	cover_frame.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_ELEVATED, HubTheme.COLOR_BORDER, HubTheme.RADIUS_SM, 2, 2, 1))
	var cover := TextureRect.new()
	cover.texture = TemplateCatalog.load_cover_texture(str(tpl.get("cover_path", "")))
	cover.custom_minimum_size = Vector2(0, 82)
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cover_frame.add_child(cover)
	vbox.add_child(cover_frame)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	vbox.add_child(head)

	var name_lbl := Label.new()
	name_lbl.text = str(tpl.get("name", ""))
	name_lbl.add_theme_font_size_override("font_size", 14)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_lbl)

	var cat_lbl := Label.new()
	cat_lbl.text = str(tpl.get("category", "2D"))
	cat_lbl.add_theme_font_size_override("font_size", 11)
	cat_lbl.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
	head.add_child(cat_lbl)

	if bool(tpl.get("experimental", false)):
		var exp_lbl := Label.new()
		exp_lbl.text = "Exp"
		exp_lbl.add_theme_font_size_override("font_size", 11)
		exp_lbl.add_theme_color_override("font_color", HubTheme.COLOR_WARNING)
		head.add_child(exp_lbl)

	var desc := Label.new()
	desc.text = str(tpl.get("description", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 11)
	desc.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(desc)

	_select_btn = Button.new()
	_select_btn.text = "Seleccionada" if (is_selected and HubI18n.lang() == "es") else ("Selected" if is_selected else ("Elegir" if HubI18n.lang() == "es" else "Select"))
	if not compatible:
		_select_btn.text = "Incompatible"
	_select_btn.theme_type_variation = &"PrimaryButton" if is_selected else &""
	_select_btn.disabled = not compatible
	_select_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_select_btn.pressed.connect(func() -> void: selected.emit(template_id))
	vbox.add_child(_select_btn)
