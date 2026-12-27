extends SceneTree

## Headless smoke test for Hybrid Hub.
## Verifies HubConfig persistence/validation, all 5 sections, loading state,
## error banner, confirmation modal, and clean startup.

const TEST_CFG := "user://hybrid_hub_test_tmp.cfg"

var _failures: Array[String] = []


func _assert(cond: bool, label: String) -> void:
	if cond:
		print("[PASS] ", label)
	else:
		_failures.append(label)
		push_error("[FAIL] " + label)


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var config_node: Node = root.get_node_or_null("HubConfig")
	_assert(config_node != null, "HubConfig autoload is registered")
	if config_node == null:
		_finish()
		return

	# Isolate config test from real user config
	var orig_path: String = config_node.config_path
	if FileAccess.file_exists(TEST_CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG))

	var load_err: Error = config_node.load_settings(TEST_CFG)
	_assert(load_err == OK, "HubConfig initializes defaults on first run")
	_assert(FileAccess.file_exists(TEST_CFG), "HubConfig writes local .cfg file")

	# Validation failure test
	var bad_err: Error = config_node.save_settings({"projects_dir": ""})
	_assert(bad_err == ERR_INVALID_DATA, "HubConfig rejects empty projects_dir")
	var bad_char_err: Error = config_node.save_settings({"projects_dir": "C:/Bad|Path"})
	_assert(bad_char_err == ERR_INVALID_DATA, "HubConfig rejects illegal path characters")

	# Valid save + reload persistence test
	var save_err: Error = config_node.save_settings({
		"projects_dir": "C:/HYBRID-ENGINE-DEV/ProjectsTest",
		"compact_sidebar": true,
	})
	_assert(save_err == OK, "HubConfig saves valid settings")
	config_node.load_settings(TEST_CFG)
	_assert(config_node.get_value("projects_dir") == "C:/HYBRID-ENGINE-DEV/ProjectsTest", "HubConfig persists projects_dir across reload")
	_assert(config_node.get_value("compact_sidebar") == true, "HubConfig persists compact_sidebar across reload")

	# Instantiate MainWindow scene
	var packed: PackedScene = load("res://scenes/main.tscn")
	_assert(packed != null, "main.tscn loads cleanly")
	var inst := packed.instantiate()
	_assert(inst is MainWindow, "main.tscn root is MainWindow")
	if not (inst is MainWindow):
		_finish()
		return
	var main_win: MainWindow = inst as MainWindow
	root.add_child(main_win)
	await process_frame

	# Verify all 4 ultra-simple sidebar sections (templates live exclusively inside New Project window)
	_assert(main_win.get_section_view("templates") == null, "Templates tab is NOT in main sidebar")
	var expected_sections := ["projects", "installs", "downloads", "settings"]
	for sec_id in expected_sections:
		main_win.select_section(sec_id)
		_assert(main_win.get_active_section_id() == sec_id, "Navigation activates section: " + sec_id)
		var view := main_win.get_section_view(sec_id)
		_assert(view != null and view.visible, "Section view is visible: " + sec_id)
		for other_id in expected_sections:
			if other_id != sec_id:
				var other := main_win.get_section_view(other_id)
				_assert(not other.visible, "Non-active section hidden (%s when in %s)" % [other_id, sec_id])

	# Loading state test on Projects
	main_win.select_section("projects")
	main_win.trigger_loading_refresh(0.05)
	_assert(main_win.is_refreshing(), "Loading refresh enters active state")
	_assert(main_win.get_status_banner().visible and main_win.get_status_banner().get_level() == StatusBanner.Level.LOADING, "Loading banner visible during refresh")
	await create_timer(0.15).timeout
	_assert(not main_win.is_refreshing(), "Loading refresh completes cleanly")
	_assert(not main_win.get_status_banner().visible, "Loading banner clears when refresh ends")

	# Error banner test
	main_win.show_status(StatusBanner.Level.ERROR, "Simulated error message")
	_assert(main_win.get_status_banner().visible and main_win.get_status_banner().get_level() == StatusBanner.Level.ERROR, "Error banner displays properly")
	main_win.hide_status()
	_assert(not main_win.get_status_banner().visible, "Error banner dismisses properly")

	# Confirmation modal test (cancel + confirm)
	var confirmed_flag := [false]
	main_win.open_confirmation("Confirm Test", "Proceed?", "Yes", true, func() -> void: confirmed_flag[0] = true)
	_assert(main_win.get_confirm_dialog().visible, "Confirm dialog opens")
	main_win.get_confirm_dialog().cancel_dialog()

	# 10-language i18n completeness & RTL check
	_assert(HubI18n.LANGUAGES.size() == 10, "HubI18n provides exactly 10 languages")
	var base_keys: Array = HubI18n.STRINGS["en"].keys()
	var missing_keys: Array[String] = []
	for lang_item in HubI18n.LANGUAGES:
		var code := str(lang_item["code"])
		_assert(code in HubConfigStore.VALID_LANGUAGES, "HubConfigStore accepts language: " + code)
		var table: Dictionary = HubI18n.STRINGS.get(code, {})
		for k in base_keys:
			if not table.has(k) or str(table[k]).strip_edges().is_empty():
				missing_keys.append("%s:%s" % [code, k])
	_assert(missing_keys.is_empty(), "All 10 languages translate every UI key (%s)" % str(missing_keys))
	_assert(HubI18n.is_rtl("ar") and not HubI18n.is_rtl("fr"), "RTL detection works for Arabic and LTR for French")
	_assert(config_node.save_settings({"language": "fr"}) == OK and HubI18n.t("nav_projects") == "Projets", "Switching to French updates translations live")
	_assert(config_node.save_settings({"language": "zh"}) == OK and HubI18n.t("nav_projects") == "项目", "Switching to Chinese updates translations live")
	_assert(config_node.save_settings({"language": "ar"}) == OK and main_win.layout_direction == Control.LAYOUT_DIRECTION_RTL, "Switching to Arabic activates RTL layout")
	config_node.save_settings({"language": "es"})
	_assert(not main_win.get_confirm_dialog().visible and not confirmed_flag[0], "Confirm dialog cancel does not invoke callback")

	main_win.open_confirmation("Confirm Test", "Proceed?", "Yes", true, func() -> void: confirmed_flag[0] = true)
	main_win.get_confirm_dialog().confirm_dialog()
	_assert(not main_win.get_confirm_dialog().visible and confirmed_flag[0], "Confirm dialog confirm invokes callback")

	# Settings view save + reset test
	main_win.select_section("settings")
	var settings_view: SettingsView = main_win.get_section_view("settings") as SettingsView
	_assert(settings_view != null, "SettingsView instantiated")
	settings_view.save_from_inputs()
	_assert(main_win.get_status_banner().get_level() == StatusBanner.Level.SUCCESS, "SettingsView saves cleanly and shows feedback")

	# Cleanup temporary test file and restore real config path
	config_node.reset_defaults()
	if FileAccess.file_exists(TEST_CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG))
	config_node.load_settings(orig_path)

	main_win.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	if _failures.is_empty():
		print("=== ALL HYBRID HUB SMOKE TESTS PASSED ===")
		quit(0)
	else:
		print("=== HYBRID HUB SMOKE TESTS FAILED (%d) ===" % _failures.size())
		quit(1)
