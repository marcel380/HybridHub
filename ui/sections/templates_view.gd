class_name TemplatesView
extends VBoxContainer

## Modular Templates catalog with 2D / 3D / RPG filtering and right-hand Template Inspector.
## Connected directly to ProjectManager.template_catalog and New Project Wizard.

signal new_project_with_template_requested(template_id: String)

const SECTION_ID := "templates"

var _pm: ProjectManager = null
var _cat_filter: String = "All"
var _selected_tpl: Dictionary = {}
var _cat_btns: Dictionary = {}
var _grid: GridContainer
var _inspector_box: VBoxContainer


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	add_child(bar)

	for cat in ["All", "2D", "3D", "RPG"]:
		var b := Button.new()
		b.text = HubI18n.t("all") if cat == "All" else cat
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func() -> void:
			_cat_filter = cat
			refresh_view()
		)
		bar.add_child(b)
		_cat_btns[cat] = b

	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	add_child(split)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)

	var insp_card := PanelContainer.new()
	insp_card.custom_minimum_size = Vector2(300, 0)
	insp_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	insp_card.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, HubTheme.RADIUS_MD, 14, 14, 1))
	split.add_child(insp_card)

	_inspector_box = VBoxContainer.new()
	_inspector_box.add_theme_constant_override("separation", 10)
	insp_card.add_child(_inspector_box)


func bind_manager(pm: ProjectManager) -> void:
	_pm = pm
	_pm.templates_changed.connect(func(_i: Array[Dictionary]) -> void: refresh_view())
	refresh_view()


func get_section_title() -> String:
	return HubI18n.t("nav_templates")


func apply_locale() -> void:
	if _cat_btns.has("All"):
		(_cat_btns["All"] as Button).text = HubI18n.t("all")
	refresh_view()


func on_activated() -> void:
	if _pm:
		_pm.reload_templates()
	refresh_view()


func refresh_view() -> void:
	for k in _cat_btns:
		(_cat_btns[k] as Button).theme_type_variation = &"PrimaryButton" if k == _cat_filter else &""

	for ch in _grid.get_children():
		_grid.remove_child(ch)
		ch.queue_free()

	var all_tpls: Array[Dictionary] = _pm.template_catalog.get_all() if _pm != null else []
	var filtered: Array[Dictionary] = []
	for t in all_tpls:
		var cat := str(t.get("category", ""))
		var is_rpg := str(t.get("id", "")).contains("rpg")
		if _cat_filter == "All" or (_cat_filter == "RPG" and is_rpg) or (_cat_filter == cat and not is_rpg):
			filtered.append(t)

	if not filtered.is_empty() and (_selected_tpl.is_empty() or not _contains_id(filtered, str(_selected_tpl.get("id", "")))):
		_selected_tpl = filtered[0]

	var sel_id := str(_selected_tpl.get("id", ""))
	for t in filtered:
		var card := TemplateCard.create(t, true, str(t.get("id", "")) == sel_id)
		card.selected.connect(func(_tid: String) -> void:
			_selected_tpl = t
			refresh_view()
		)
		_grid.add_child(card)

	_rebuild_inspector()


func _rebuild_inspector() -> void:
	for ch in _inspector_box.get_children():
		_inspector_box.remove_child(ch)
		ch.queue_free()

	if _selected_tpl.is_empty():
		var el := Label.new()
		el.text = "Selecciona una plantilla."
		el.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
		_inspector_box.add_child(el)
		return

	var cover_path := str(_selected_tpl.get("cover_path", ""))
	if not cover_path.is_empty() and FileAccess.file_exists(cover_path):
		var img := Image.new()
		var loaded := false
		if cover_path.to_lower().ends_with(".svg"):
			loaded = img.load_svg_from_buffer(FileAccess.get_file_as_bytes(cover_path), 1.0) == OK
		else:
			loaded = img.load(cover_path) == OK
		if loaded:
			var tr := TextureRect.new()
			tr.texture = ImageTexture.create_from_image(img)
			tr.custom_minimum_size = Vector2(0, 120)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_inspector_box.add_child(tr)

	var name_lbl := Label.new()
	name_lbl.text = str(_selected_tpl.get("name", ""))
	name_lbl.add_theme_font_size_override("font_size", 15)
	_inspector_box.add_child(name_lbl)

	var desc := Label.new()
	desc.text = str(_selected_tpl.get("description", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 12)
	desc.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	_inspector_box.add_child(desc)

	var meta := Label.new()
	meta.text = "Categoría: %s\nMotor compatible: >= %s" % [str(_selected_tpl.get("category", "")), str(_selected_tpl.get("min_engine_version", "0.1.0"))]
	meta.add_theme_font_size_override("font_size", 11)
	meta.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
	_inspector_box.add_child(meta)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inspector_box.add_child(sp)

	var use_btn := Button.new()
	use_btn.text = HubI18n.t("new_project")
	use_btn.theme_type_variation = &"PrimaryButton"
	use_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var tid := str(_selected_tpl.get("id", ""))
	use_btn.pressed.connect(func() -> void: new_project_with_template_requested.emit(tid))
	_inspector_box.add_child(use_btn)


static func _contains_id(items: Array[Dictionary], id: String) -> bool:
	for it in items:
		if str(it.get("id", "")) == id:
			return true
	return false
