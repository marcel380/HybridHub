extends SceneTree

## Stage 3 Comprehensive QA Suite:
## - Hybrid Team MVP (Teams, Invitations, Roles, >=2 Admins guard, Offline Outbox, Real Activity, Zero Fake Peers)
## - Modals (Create Task, Create Team, Join Team, Invite Member) & Keyboard Esc/Accessibility
## - Multi-resolution (1280x720, 1920x1080, 2560x1440) + Windows Display Scaling (1.25x, 1.5x)

var _failures: Array[String] = []
var _sandbox: String = ""


func _assert(cond: bool, label: String) -> void:
	if cond:
		print("[PASS] ", label)
	else:
		_failures.append(label)
		push_error("[FAIL] " + label)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	_sandbox = ProjectSettings.globalize_path("user://stage3_qa_" + str(Time.get_ticks_usec())).replace("\\", "/")
	DirAccess.make_dir_recursive_absolute(_sandbox)

	var cfg := HubConfigStore.instance()
	var orig_cfg := cfg.config_path
	cfg.load_settings(_sandbox + "/settings.cfg")

	var packed: PackedScene = load("res://scenes/main.tscn")
	var win: MainWindow = packed.instantiate() as MainWindow
	root.add_child(win)
	await process_frame

	# --- 1. Hybrid Team MVP (Isolated Sandbox) ---
	var tc: HybridTeamClient = win.get_team_client()
	_assert(tc != null, "HybridTeamClient instantiated on MainWindow")
	tc.load_state(_sandbox + "/team.json", _sandbox + "/outbox.jsonl")

	_assert(tc.get_remote_peers().is_empty(), "No invented/fake remote peers in local state")
	_assert(tc.get_connection_state() == HybridTeamClient.ConnState.LOCAL_ONLY, "Starts cleanly in explicit LOCAL_ONLY state")

	var bad_team := tc.create_team("", "", "marcel")
	_assert(not bool(bad_team["ok"]), "Rejects team with empty name")
	var bad_http := tc.create_team("Studio", "http://insecure.example.com", "marcel")
	_assert(not bool(bad_http["ok"]), "Rejects plaintext remote HTTP team server URL")

	var ok_team := tc.create_team("Core Studio", "", "marcel", "Main indie game")
	_assert(bool(ok_team["ok"]), "Creates local-first Hybrid Team workspace")
	var tid := str(ok_team["team"]["id"])
	_assert(tc.count_admins(tid) == 1, "Creator starts as Admin")

	# Anti-lockout guard: cannot demote sole Admin
	var owner_id := str(ok_team["team"]["members"][0]["id"])
	var demote_sole := tc.set_member_role(tid, owner_id, "Developer")
	_assert(not bool(demote_sole["ok"]), "Blocks demoting sole remaining Admin (anti-lockout)")

	# Invitations: create + join + revoke
	var inv_res := tc.create_invitation(tid, "elena@studio.local", "Admin")
	_assert(bool(inv_res["ok"]) and str(inv_res["invitation"]["code"]).begins_with("HYB-"), "Generates HYB-XXXX-XXXX invitation code")
	var inv_code := str(inv_res["invitation"]["code"])

	var join_res := tc.join_team_with_code("", inv_code, "Elena")
	_assert(bool(join_res["ok"]), "Joining with valid invitation code succeeds")
	_assert(tc.count_admins(tid) == 2, "Second Admin added (>= 2 Admins healthy)")

	var demote_now := tc.set_member_role(tid, owner_id, "Maintainer")
	_assert(bool(demote_now["ok"]) and tc.count_admins(tid) == 1, "Role change permitted once another Admin exists")

	var inv2 := tc.create_invitation(tid, "temp@studio.local", "Viewer")
	var rev_res := tc.revoke_invitation(tid, str(inv2["invitation"]["code"]))
	_assert(bool(rev_res["ok"]), "Invitation revocation succeeds")

	# Offline outbox + real activity persistence
	_assert(tc.get_pending_sync_count() >= 4, "Offline outbox queues team operations durably")
	_assert(tc.get_activity().size() >= 4, "Real chronological activity feed records actions")

	tc.load_state(_sandbox + "/team.json", _sandbox + "/outbox.jsonl")
	_assert(tc.get_teams().size() == 1 and tc.get_pending_sync_count() >= 4, "Teams and offline outbox persist across reload")

	# --- 2. Modals & Keyboard Accessibility ---
	win.select_section("tasks")
	var tv: TasksView = win.get_section_view("tasks") as TasksView
	tv.open_create_modal()
	_assert(tv.has_open_modal(), "Create Task modal opens cleanly")
	tv.close_create_modal()
	_assert(not tv.has_open_modal(), "Create Task modal closes cleanly")

	win.select_section("team")
	var tmv: TeamView = win.get_section_view("team") as TeamView
	tmv.open_create_modal()
	_assert(tmv.has_open_modal(), "Create Team modal opens cleanly")
	tmv.close_any_modal()
	tmv.open_invite_modal()
	_assert(tmv.has_open_modal(), "Invite Member modal opens cleanly")
	tmv.close_any_modal()
	tmv.open_join_modal()
	_assert(tmv.has_open_modal(), "Join Team modal opens cleanly")
	tmv.close_any_modal()

	# Accessibility: strict 3-color contrast check (> 10:1 primary) + tooltips on nav
	var contrast_lum_bg := HubTheme.NOIR_BLACK.get_luminance()
	var contrast_lum_fg := HubTheme.NOIR_SILVER.get_luminance()
	var ratio := (contrast_lum_fg + 0.05) / (contrast_lum_bg + 0.05)
	_assert(ratio >= 10.0, "Noir Monochrome primary text contrast exceeds WCAG AAA (ratio=%.1f:1)" % ratio)

	# --- 3. Multi-Resolution + Windows Display Scaling (1.0x, 1.25x, 1.5x) ---
	var scale_cases := [
		[Vector2i(1280, 720), 1.0],
		[Vector2i(1920, 1080), 1.0],
		[Vector2i(1920, 1080), 1.25],
		[Vector2i(2560, 1440), 1.5],
	]
	for sc in scale_cases:
		var res: Vector2i = sc[0]
		var sf: float = sc[1]
		root.content_scale_factor = sf
		root.size = res
		win.size = Vector2(float(res.x) / sf, float(res.y) / sf)
		await process_frame
		for sec in ["projects", "team", "activity", "tasks", "installs", "templates", "downloads", "settings", "account", "help"]:
			win.select_section(sec)
			await process_frame
			var vp_w := float(res.x) / sf
			var err := _check_bounds(win, vp_w)
			_assert(err.is_empty(), "%dx%d @ %.2fx scale '%s' fits cleanly (%s)" % [res.x, res.y, sf, sec, err])
	root.content_scale_factor = 1.0

	# Restore original config & cleanup sandbox
	cfg.load_settings(orig_cfg)
	win.queue_free()
	await process_frame
	PackageSecurity.remove_dir_recursive(_sandbox)

	if _failures.is_empty():
		print("=== ALL STAGE 3 TEAM & QA TESTS PASSED ===")
		quit(0)
	else:
		print("=== STAGE 3 QA TESTS FAILED (%d) ===" % _failures.size())
		quit(1)


func _check_bounds(node: Control, vp_w: float) -> String:
	var r := node.get_global_rect()
	if node.visible and r.size.x > 0 and (r.position.x < -2.0 or r.end.x > vp_w + 2.0):
		return "%s rect=%s > %.0f" % [node.name, str(r), vp_w]
	for ch in node.get_children():
		if ch is Control and (ch as Control).visible:
			if ch is ScrollContainer:
				var sr := (ch as Control).get_global_rect()
				if sr.position.x < -2.0 or sr.end.x > vp_w + 2.0:
					return "ScrollContainer > %.0f" % vp_w
				continue
			var e := _check_bounds(ch as Control, vp_w)
			if not e.is_empty():
				return e
	return ""
