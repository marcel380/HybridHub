class_name TemplatesView
extends VBoxContainer

## Templates section — displays verified modular templates from the external
## Templates folder with category filtering and direct New Project Wizard launch.

signal status_requested(level: int, message: String)
signal use_template_requested(template_id: String)

const SECTION_ID := "templates"
const SECTION_TITLE := "Templates"
const SECTION_SUBTITLE := "Verified, independently updatable project blueprints for 2D and 3D."

const CATEGORIES := ["All", "2D", "3D", "Experimental"]

var _manager: ProjectManager = null
var _category_buttons: Dictionary = {}
var _selected_category: String = "All"
var _scroll: ScrollContainer
var _grid: GridContainer
var _empty_state: EmptyStatePanel


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)

	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 8)
	add_child(filter_row)

	for cat in CATEGORIES:
		var btn := Button.new()
		btn.text = cat
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(func() -> void: select_category(cat))
		filter_row.add_child(btn)
		_category_buttons[cat] = btn

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_row.add_child(spacer)

	var open_dir_btn := Button.new()
	open_dir_btn.text = "Open Templates Folder"
	open_dir_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	open_dir_btn.pressed.connect(_on_open_templates_folder)
	filter_row.add_child(open_dir_btn)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.visible = false
	add_child(_scroll)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	_scroll.add_child(_grid)

	_empty_state = EmptyStatePanel.new()
	_empty_state.configure(
		"T",
		"No Verified Templates Found",
		"Add modular template folders (template.json + cover + files/) inside your Templates directory.",
		"Open Templates Folder"
	)
	_empty_state.primary_action_pressed.connect(_on_open_templates_folder)
	add_child(_empty_state)

	select_category("All")


func bind_manager(pm: ProjectManager) -> void:
	_manager = pm
	_manager.templates_changed.connect(func(_items: Array[Dictionary]) -> void: refresh_templates())
	refresh_templates()


func select_category(category: String) -> void:
	_selected_category = category
	for cat in _category_buttons:
		var btn: Button = _category_buttons[cat]
		btn.theme_type_variation = &"PrimaryButton" if cat == _selected_category else &""
	refresh_templates()


func on_activated() -> void:
	if _manager:
		_manager.reload_templates()
	refresh_templates()


func set_loading(active: bool, message: String = "Scanning and verifying templates...") -> void:
	_empty_state.set_loading(active, message)
	if not active and _manager:
		_manager.reload_templates()


func refresh_templates() -> void:
	var dir_path := str(HubConfigStore.instance().get_value("templates_dir", "")) if HubConfigStore.instance() else ""
	_empty_state.set_meta_text("Templates folder: %s" % dir_path)

	for child in _grid.get_children():
		child.queue_free()

	if _manager == null:
		return

	var all_tpls := _manager.template_catalog.get_all()
	var filtered: Array[Dictionary] = []
	for tpl in all_tpls:
		if _selected_category == "All":
			filtered.append(tpl)
		elif _selected_category == "Experimental":
			if bool(tpl["experimental"]):
				filtered.append(tpl)
		elif str(tpl["category"]) == _selected_category:
			filtered.append(tpl)

	_scroll.visible = not filtered.is_empty()
	_empty_state.visible = filtered.is_empty()

	for tpl in filtered:
		_grid.add_child(_build_template_card(tpl))


func _build_template_card(tpl: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", HubTheme.make_box(HubTheme.COLOR_BG_SURFACE, HubTheme.COLOR_BORDER, 12, 16, 14, 1))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	var cover := TextureRect.new()
	cover.texture = TemplateCatalog.load_cover_texture(str(tpl["cover_path"]))
	cover.custom_minimum_size = Vector2(0, 118)
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	vbox.add_child(cover)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vbox.add_child(head)

	var title := Label.new()
	title.text = str(tpl["name"])
	title.add_theme_font_size_override("font_size", 16)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	var cat := Label.new()
	cat.text = "[%s]" % str(tpl["category"])
	cat.add_theme_font_size_override("font_size", 11)
	cat.add_theme_color_override("font_color", HubTheme.COLOR_ACCENT)
	head.add_child(cat)

	if bool(tpl["experimental"]):
		var exp := Label.new()
		exp.text = "[EXPERIMENTAL]"
		exp.add_theme_font_size_override("font_size", 11)
		exp.add_theme_color_override("font_color", HubTheme.COLOR_WARNING)
		head.add_child(exp)

	var desc := Label.new()
	desc.text = str(tpl["description"])
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	vbox.add_child(desc)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	vbox.add_child(foot)

	var compat := Label.new()
	compat.text = "Compatible: v%s – v%s" % [str(tpl["min_engine_version"]), str(tpl["max_engine_version"])]
	compat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	compat.add_theme_font_size_override("font_size", 12)
	compat.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_MUTED)
	foot.add_child(compat)

	var tpl_id := str(tpl["id"])
	var use_btn := Button.new()
	use_btn.text = "Use Template"
	use_btn.theme_type_variation = &"PrimaryButton"
	use_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	use_btn.pressed.connect(func() -> void: use_template_requested.emit(tpl_id))
	foot.add_child(use_btn)

	return card


func _on_open_templates_folder() -> void:
	var dir_path := str(HubConfigStore.instance().get_value("templates_dir", "")) if HubConfigStore.instance() else ""
	if dir_path.is_empty() or not DirAccess.dir_exists_absolute(dir_path):
		status_requested.emit(StatusBanner.Level.ERROR, "Templates folder not found: %s" % dir_path)
		return
	OS.shell_open(dir_path)
