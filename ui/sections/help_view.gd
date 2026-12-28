class_name HelpView
extends VBoxContainer

## Quick start, keyboard shortcuts, and real local diagnostics actions.

signal status_requested(level: int, message: String)
signal navigate_requested(section_id: String)

const SECTION_ID := "help"

var _updater: HubUpdater = null


func bind_updater(updater: HubUpdater) -> void:
	_updater = updater
	if _updater != null:
		_updater.up_to_date.connect(func(v: String) -> void:
			status_requested.emit(StatusBanner.Level.INFO, "Hybrid Hub v%s ya está actualizado." % v)
		)


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)

	var qs := PanelContainer.new()
	add_child(qs)
	var qv := VBoxContainer.new()
	qv.add_theme_constant_override("separation", 6)
	qs.add_child(qv)
	var qt := Label.new()
	qt.text = "Inicio rápido"
	qt.add_theme_font_size_override("font_size", 14)
	qv.add_child(qt)
	for step in [
		"1. Ve a MOTOR → Versiones → Disponibles e instala Hybrid Engine 0.1.0.",
		"2. Pulsa '+ Nuevo proyecto' (Ctrl+N) para elegir motor, plantilla y carpeta.",
		"3. En Ajustes puedes cambiar entre 10 idiomas y tema oscuro en vivo.",
	]:
		var l := Label.new()
		l.text = step
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 12)
		l.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
		qv.add_child(l)

	var diag := PanelContainer.new()
	add_child(diag)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	diag.add_child(dv)
	var dt := Label.new()
	dt.text = "Atajos y diagnóstico"
	dt.add_theme_font_size_override("font_size", 14)
	dv.add_child(dt)
	var sc := Label.new()
	sc.text = "Ctrl+N: Nuevo proyecto  |  Ctrl+1..4: Espacio de trabajo  |  Ctrl+5..7: Motor  |  Esc: Cerrar ventana"
	sc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sc.add_theme_font_size_override("font_size", 12)
	sc.add_theme_color_override("font_color", HubTheme.COLOR_TEXT_SECONDARY)
	dv.add_child(sc)

	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 8)
	dv.add_child(brow)

	var logs_btn := Button.new()
	logs_btn.text = "Abrir carpeta de logs"
	logs_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	logs_btn.pressed.connect(func() -> void:
		var logs_dir := ProjectSettings.globalize_path("user://logs")
		DirAccess.make_dir_recursive_absolute(logs_dir)
		OS.shell_open(logs_dir)
	)
	brow.add_child(logs_btn)

	var upd_btn := Button.new()
	upd_btn.text = "Buscar actualización del Hub"
	upd_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	upd_btn.pressed.connect(func() -> void:
		if _updater != null:
			status_requested.emit(StatusBanner.Level.LOADING, "Comprobando actualizaciones de Hybrid Hub...")
			_updater.check_for_updates()
	)
	brow.add_child(upd_btn)

	var copy_btn := Button.new()
	copy_btn.text = "Copiar diagnóstico"
	copy_btn.theme_type_variation = &"PrimaryButton"
	copy_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	copy_btn.pressed.connect(func() -> void:
		var info := "Hybrid Hub v%s | Godot %s | OS: %s | Config: %s" % [
			HubUpdater.get_current_version(),
			Engine.get_version_info().get("string", "4.8"),
			OS.get_name(),
			HubConfigStore.instance().get_resolved_config_path() if HubConfigStore.instance() else "",
		]
		DisplayServer.clipboard_set(info)
		status_requested.emit(StatusBanner.Level.SUCCESS, "Diagnóstico copiado al portapapeles.")
	)
	brow.add_child(copy_btn)


func get_section_title() -> String:
	return HubI18n.t("nav_help")


func apply_locale() -> void:
	pass


func on_activated() -> void:
	pass
