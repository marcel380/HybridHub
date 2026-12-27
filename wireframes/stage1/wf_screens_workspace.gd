class_name WfScreensWorkspace
extends RefCounted

## Stage 1 Grayscale Wireframe builders for WORKSPACE screens:
## 1. Projects | 2. Hybrid Team | 3. Live Activity | 4. Tasks


static func build_projects(on_new_project: Callable, on_go_installs: Callable, on_status: Callable) -> Control:
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 12)

	# First-run onboarding strip (structural wireframe)
	var onboard := WfStyle.card(14, 10, true)
	root.add_child(onboard)
	var ob_row := HBoxContainer.new()
	ob_row.add_theme_constant_override("separation", 12)
	onboard.add_child(ob_row)
	var ob_txt := VBoxContainer.new()
	ob_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob_txt.add_theme_constant_override("separation", 2)
	ob_row.add_child(ob_txt)
	ob_txt.add_child(WfStyle.label("FIRST-RUN ONBOARDING STRIP (Shown when 0 engines installed)", 12))
	ob_txt.add_child(WfStyle.label("Step 1: Install Hybrid Engine 0.1.0  ->  Step 2: Create or Import your first project.", 11, WfStyle.TEXT_SECONDARY))
	var ob_btn := Button.new()
	ob_btn.text = "Install Recommended Engine ->"
	ob_btn.theme_type_variation = &"WfPrimary"
	ob_btn.pressed.connect(on_go_installs)
	ob_row.add_child(ob_btn)

	# Filter tabs + Search + Sort + View toggle
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	root.add_child(bar)

	var list_box := VBoxContainer.new()
	var filter_state := {"tab": "Recent", "query": ""}
	var sample_projects := [
		{"name": "Horizon 3D", "path": "C:/Projects/Horizon3D", "type": "3D Starter", "engine": "v0.1.0", "team": "TEAM: Core Studio [SYNCED]", "opened": "Today 19:10", "recent": true},
		{"name": "Pixel Odyssey", "path": "C:/Projects/PixelOdyssey", "type": "2D Pixel Art", "engine": "v0.1.0", "team": "LOCAL ONLY", "opened": "Yesterday", "recent": true},
		{"name": "Dungeon Prototype", "path": "C:/Projects/DungeonProto", "type": "2D RPG", "engine": "v0.1.0", "team": "TEAM: Core Studio [1 LOCK]", "opened": "3 days ago", "recent": false},
	]

	var rebuild := func() -> void:
		for ch in list_box.get_children():
			list_box.remove_child(ch)
			ch.queue_free()
		for p in sample_projects:
			if filter_state["tab"] == "Recent" and not bool(p["recent"]):
				continue
			if filter_state["tab"] == "Team" and not str(p["team"]).begins_with("TEAM"):
				continue
			if not str(filter_state["query"]).is_empty() and not str(p["name"]).to_lower().contains(str(filter_state["query"]).to_lower()):
				continue
			var row_card := WfStyle.card(12, 10)
			list_box.add_child(row_card)
			var r := HBoxContainer.new()
			r.add_theme_constant_override("separation", 12)
			row_card.add_child(r)
			r.add_child(WfStyle.placeholder_box("[THUMB]", Vector2(64, 42)))

			var info := VBoxContainer.new()
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.add_theme_constant_override("separation", 4)
			r.add_child(info)
			var top := HBoxContainer.new()
			top.add_theme_constant_override("separation", 8)
			info.add_child(top)
			top.add_child(WfStyle.label(str(p["name"]), 13))
			top.add_child(WfStyle.tag(str(p["type"])))
			top.add_child(WfStyle.tag(str(p["engine"]), true))
			top.add_child(WfStyle.tag(str(p["team"])))
			info.add_child(WfStyle.label("%s  |  Last opened: %s" % [p["path"], p["opened"]], 11, WfStyle.TEXT_SECONDARY))

			var open_b := Button.new()
			open_b.text = "Open"
			open_b.theme_type_variation = &"WfPrimary"
			open_b.pressed.connect(func() -> void: on_status.call("Wireframe action: Open '%s' with Hybrid Engine %s" % [p["name"], p["engine"]]))
			r.add_child(open_b)

			var dir_b := Button.new()
			dir_b.text = "Folder"
			dir_b.pressed.connect(func() -> void: on_status.call("Wireframe action: Show '%s' in Explorer" % p["path"]))
			r.add_child(dir_b)

			var rem_b := Button.new()
			rem_b.text = "Remove"
			rem_b.pressed.connect(func() -> void: on_status.call("Wireframe action: Remove '%s' from list (files untouched)" % p["name"]))
			r.add_child(rem_b)

	var tab_btns := {}
	for tname in ["Recent", "All", "Team"]:
		var tb := Button.new()
		tb.text = tname
		tb.pressed.connect(func() -> void:
			filter_state["tab"] = tname
			for k in tab_btns:
				(tab_btns[k] as Button).theme_type_variation = &"WfTabActive" if k == tname else &""
			rebuild.call()
		)
		bar.add_child(tb)
		tab_btns[tname] = tb
	(tab_btns["Recent"] as Button).theme_type_variation = &"WfTabActive"

	var search := LineEdit.new()
	search.placeholder_text = "Search projects..."
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.text_changed.connect(func(v: String) -> void:
		filter_state["query"] = v
		rebuild.call()
	)
	bar.add_child(search)

	var sort_dd := OptionButton.new()
	for s in ["Sort: Last Opened", "Sort: Name A-Z", "Sort: Engine Version"]:
		sort_dd.add_item(s)
	bar.add_child(sort_dd)

	var imp_btn := Button.new()
	imp_btn.text = "Import"
	imp_btn.pressed.connect(func() -> void: on_status.call("Wireframe action: Open Import Project Modal (read-only project.godot scan)"))
	bar.add_child(imp_btn)

	var new_btn := Button.new()
	new_btn.text = "+ New Project"
	new_btn.theme_type_variation = &"WfPrimary"
	new_btn.pressed.connect(on_new_project)
	bar.add_child(new_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(list_box)

	rebuild.call()
	return root


static func build_hybrid_team(on_status: Callable) -> Control:
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 12)

	# Server connection & multi-admin health strip (Zero GitHub)
	var srv := WfStyle.card(14, 10)
	root.add_child(srv)
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 10)
	srv.add_child(sr)
	sr.add_child(WfStyle.tag("SELF-HOSTED SERVER (NO GITHUB)", true))
	var srv_lbl := WfStyle.label("team.mystudio.local  |  Workspace: Core Game Studio  |  Admins: 2/2 OK", 12)
	srv_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sr.add_child(srv_lbl)
	var join_btn := Button.new()
	join_btn.text = "Join Team"
	join_btn.pressed.connect(func() -> void: on_status.call("Wireframe Flow 8: Enter self-hosted server URL + Invite Code"))
	sr.add_child(join_btn)
	var create_btn := Button.new()
	create_btn.text = "+ Create Team"
	create_btn.theme_type_variation = &"WfPrimary"
	create_btn.pressed.connect(func() -> void: on_status.call("Wireframe Flow 6: Create Workspace + Prompt for 2nd Admin"))
	sr.add_child(create_btn)

	# Sub-tabs: Shared Projects | Members & Roles | Invitations
	var sub_bar := HBoxContainer.new()
	sub_bar.add_theme_constant_override("separation", 8)
	root.add_child(sub_bar)

	var body_host := MarginContainer.new()
	body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body_host)

	var panes := {}

	# Pane A: Shared Projects
	var p_proj := VBoxContainer.new()
	p_proj.add_theme_constant_override("separation", 8)
	for sp in [
		{"name": "Horizon 3D", "repo": "forgejo://core/horizon-3d", "members": "4 members", "status": "LOCAL COPY SYNCED", "locks": "1 Active Lock (scenes/forest.tscn)"},
		{"name": "Dungeon Prototype", "repo": "forgejo://core/dungeon-proto", "members": "3 members", "status": "NOT CLONED ON THIS PC", "locks": "0 Locks"},
	]:
		var c := WfStyle.card(12, 10)
		p_proj.add_child(c)
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 12)
		c.add_child(r)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 4)
		r.add_child(v)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		v.add_child(h)
		h.add_child(WfStyle.label(str(sp["name"]), 13))
		h.add_child(WfStyle.tag(str(sp["status"]), true))
		h.add_child(WfStyle.tag(str(sp["members"])))
		v.add_child(WfStyle.label("%s  |  %s" % [sp["repo"], sp["locks"]], 11, WfStyle.TEXT_SECONDARY))
		var act := Button.new()
		act.text = "Open / Sync" if str(sp["status"]).begins_with("LOCAL") else "Clone Locally"
		act.theme_type_variation = &"WfPrimary"
		act.pressed.connect(func() -> void: on_status.call("Wireframe Flow 9: %s '%s' via self-hosted Forgejo" % [act.text, sp["name"]]))
		r.add_child(act)
	body_host.add_child(p_proj)
	panes["Shared Projects"] = p_proj

	# Pane B: Members & Permissions
	var p_mem := VBoxContainer.new()
	p_mem.visible = false
	p_mem.add_theme_constant_override("separation", 8)
	var mem_hdr := HBoxContainer.new()
	p_mem.add_child(mem_hdr)
	var mh_lbl := WfStyle.label("Workspace Members (Minimum 2 Administrators enforced)", 12, WfStyle.TEXT_SECONDARY)
	mh_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mem_hdr.add_child(mh_lbl)
	var inv_btn := Button.new()
	inv_btn.text = "+ Invite Member"
	inv_btn.theme_type_variation = &"WfPrimary"
	inv_btn.pressed.connect(func() -> void: on_status.call("Wireframe Flow 7: Generate time-limited invite code + role"))
	mem_hdr.add_child(inv_btn)

	for m in [
		{"name": "Marcel (You)", "role": "ADMIN", "state": "ONLINE"},
		{"name": "Elena R.", "role": "ADMIN", "state": "ONLINE"},
		{"name": "Alex M.", "role": "DEVELOPER", "state": "ONLINE"},
		{"name": "Sam K.", "role": "VIEWER", "state": "OFFLINE (2h ago)"},
	]:
		var mc := WfStyle.card(12, 8)
		p_mem.add_child(mc)
		var mr := HBoxContainer.new()
		mr.add_theme_constant_override("separation", 10)
		mc.add_child(mr)
		mr.add_child(WfStyle.placeholder_box("[AV]", Vector2(30, 30)))
		var ml := WfStyle.label(str(m["name"]), 13)
		ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mr.add_child(ml)
		mr.add_child(WfStyle.tag(str(m["role"]), str(m["role"]) == "ADMIN"))
		mr.add_child(WfStyle.tag(str(m["state"])))
		var role_b := Button.new()
		role_b.text = "Role..."
		role_b.pressed.connect(func() -> void: on_status.call("Wireframe: Change RBAC role for %s (blocked if last Admin)" % m["name"]))
		mr.add_child(role_b)
	body_host.add_child(p_mem)
	panes["Members & Roles"] = p_mem

	# Pane C: Invitations
	var p_inv := VBoxContainer.new()
	p_inv.visible = false
	p_inv.add_theme_constant_override("separation", 8)
	var ic := WfStyle.card(12, 10)
	p_inv.add_child(ic)
	var ir := HBoxContainer.new()
	ir.add_theme_constant_override("separation", 10)
	ic.add_child(ir)
	var il := WfStyle.label("Pending Invite: artist@studio.local  |  Role: DEVELOPER  |  Expires in 48h", 12)
	il.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ir.add_child(il)
	var cp := Button.new()
	cp.text = "Copy Code"
	cp.pressed.connect(func() -> void: on_status.call("Wireframe: Copied self-hosted invite code"))
	ir.add_child(cp)
	var rv := Button.new()
	rv.text = "Revoke"
	rv.pressed.connect(func() -> void: on_status.call("Wireframe: Revoked pending invitation"))
	ir.add_child(rv)
	body_host.add_child(p_inv)
	panes["Invitations"] = p_inv

	var tbtns := {}
	for tname in ["Shared Projects", "Members & Roles", "Invitations"]:
		var b := Button.new()
		b.text = tname
		b.pressed.connect(func() -> void:
			for k in panes:
				(panes[k] as Control).visible = (k == tname)
				(tbtns[k] as Button).theme_type_variation = &"WfTabActive" if k == tname else &""
		)
		sub_bar.add_child(b)
		tbtns[tname] = b
	(tbtns["Shared Projects"] as Button).theme_type_variation = &"WfTabActive"

	return root


static func build_live_activity(on_status: Callable) -> Control:
	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)

	# Left Pane: Online Presence & Active Locks
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.0
	left.add_theme_constant_override("separation", 8)
	split.add_child(left)

	left.add_child(WfStyle.label("LIVE PRESENCE & FILE LOCKS (WebSocket TTL: 45s)", 12, WfStyle.TEXT_SECONDARY))
	var members := [
		{"name": "Alex M.", "status": "ONLINE", "proj": "Horizon 3D", "file": "scenes/levels/forest.tscn", "act": "Editing Scene", "lock": "LOCKED (TTL 16m)"},
		{"name": "Elena R.", "status": "ONLINE", "proj": "Horizon 3D", "file": "scripts/player_controller.gd", "act": "Editing Script", "lock": "NO LOCK (Mergeable .gd)"},
		{"name": "Sam K.", "status": "OFFLINE", "proj": "Dungeon Prototype", "file": "Last active 2h ago", "act": "Offline", "lock": "LOCKS AUTO-EXPIRED"},
	]
	for m in members:
		var c := WfStyle.card(12, 10)
		left.add_child(c)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		c.add_child(v)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		v.add_child(h)
		h.add_child(WfStyle.tag(str(m["status"]), str(m["status"]) == "ONLINE"))
		h.add_child(WfStyle.label(str(m["name"]), 13))
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(sp)
		h.add_child(WfStyle.tag(str(m["lock"])))
		v.add_child(WfStyle.label("%s  ->  %s  (%s)" % [m["proj"], m["file"], m["act"]], 11, WfStyle.TEXT_SECONDARY))

	# Right Pane: Recent Activity & Checkpoints Feed
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.1
	right.add_theme_constant_override("separation", 8)
	split.add_child(right)

	var rh := HBoxContainer.new()
	right.add_child(rh)
	var rlbl := WfStyle.label("RECENT TEAM ACTIVITY & CHECKPOINTS", 12, WfStyle.TEXT_SECONDARY)
	rlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rh.add_child(rlbl)
	var sync_btn := Button.new()
	sync_btn.text = "Sync Now"
	sync_btn.theme_type_variation = &"WfPrimary"
	sync_btn.pressed.connect(func() -> void: on_status.call("Wireframe: Sync checkpoints from self-hosted Forgejo"))
	rh.add_child(sync_btn)

	for ev in [
		{"time": "19:24", "text": "Alex M. locked scenes/levels/forest.tscn (TTL 20m)", "tag": "LOCK"},
		{"time": "19:12", "text": "Elena R. synced checkpoint #42: 'Fix wall-jump coyote time' (scripts/player.gd)", "tag": "SYNC"},
		{"time": "18:45", "text": "Marcel created task: 'Optimize shadow cascades in Forest'", "tag": "TASK"},
		{"time": "18:10", "text": "System auto-expired Sam K.'s lock on assets/hero.glb after disconnect", "tag": "TTL"},
	]:
		var ec := WfStyle.card(12, 8)
		right.add_child(ec)
		var er := HBoxContainer.new()
		er.add_theme_constant_override("separation", 8)
		ec.add_child(er)
		er.add_child(WfStyle.label(str(ev["time"]), 11, WfStyle.TEXT_MUTED))
		er.add_child(WfStyle.tag(str(ev["tag"])))
		var et := WfStyle.label(str(ev["text"]), 12)
		et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		et.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		er.add_child(et)

	return split


static func build_tasks(on_status: Callable) -> Control:
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 12)

	# Toolbar
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	root.add_child(bar)
	for f in ["Assigned to Me", "All Tasks", "To Do", "In Progress", "Done"]:
		var b := Button.new()
		b.text = f
		if f == "All Tasks":
			b.theme_type_variation = &"WfTabActive"
		bar.add_child(b)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	var add_t := Button.new()
	add_t.text = "+ New Task"
	add_t.theme_type_variation = &"WfPrimary"
	add_t.pressed.connect(func() -> void: on_status.call("Wireframe: Create task (queued in offline outbox if disconnected)"))
	bar.add_child(add_t)

	# Master-Detail Split: Task List (left) | Task Detail & Comments Drawer (right)
	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	root.add_child(split)

	var list_col := VBoxContainer.new()
	list_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_col.add_theme_constant_override("separation", 8)
	split.add_child(list_col)

	var detail_card := WfStyle.card(14, 12, true)
	detail_card.size_flags_horizontal = Control.SIZE_SHRINK_END
	detail_card.custom_minimum_size = Vector2(320, 0)
	split.add_child(detail_card)
	var detail_v := VBoxContainer.new()
	detail_v.add_theme_constant_override("separation", 8)
	detail_card.add_child(detail_v)

	var tasks := [
		{"title": "Blockout Forest Boss Arena", "status": "IN PROGRESS", "prio": "HIGH", "who": "Alex M.", "file": "scenes/levels/forest.tscn", "comments": ["Elena: Split lighting into sub-scene before Friday.", "Alex: Done, locked forest.tscn for 20m."]},
		{"title": "Tune Jump & Coyote Time", "status": "REVIEW", "prio": "MED", "who": "Elena R.", "file": "scripts/player_controller.gd", "comments": ["Marcel: Feels crisp at 60 FPS."]},
		{"title": "Import Ambient Forest Audio", "status": "TO DO", "prio": "LOW", "who": "Sam K.", "file": "assets/audio/forest_wind.ogg", "comments": ["Use Git LFS (.ogg tracked automatically)."]},
	]

	var show_detail := func(t: Dictionary) -> void:
		for ch in detail_v.get_children():
			detail_v.remove_child(ch)
			ch.queue_free()
		detail_v.add_child(WfStyle.label("TASK DETAILS & COMMENTS", 11, WfStyle.TEXT_MUTED))
		detail_v.add_child(WfStyle.label(str(t["title"]), 14))
		var tags := HBoxContainer.new()
		tags.add_theme_constant_override("separation", 6)
		tags.add_child(WfStyle.tag(str(t["status"]), true))
		tags.add_child(WfStyle.tag("PRIO: " + str(t["prio"])))
		detail_v.add_child(tags)
		detail_v.add_child(WfStyle.label("Assignee: " + str(t["who"]), 12, WfStyle.TEXT_SECONDARY))
		detail_v.add_child(WfStyle.label("Linked File: " + str(t["file"]), 11, WfStyle.TEXT_SECONDARY))
		detail_v.add_child(HSeparator.new())
		detail_v.add_child(WfStyle.label("Comments (%d)" % (t["comments"] as Array).size(), 12))
		for cm in t["comments"]:
			var cc := WfStyle.card(8, 6)
			var cl := WfStyle.label(str(cm), 11, WfStyle.TEXT_SECONDARY)
			cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cc.add_child(cl)
			detail_v.add_child(cc)
		var c_in := LineEdit.new()
		c_in.placeholder_text = "Add comment..."
		detail_v.add_child(c_in)

	for t in tasks:
		var tc := WfStyle.card(12, 10)
		list_col.add_child(tc)
		var tr := HBoxContainer.new()
		tr.add_theme_constant_override("separation", 8)
		tc.add_child(tr)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 4)
		tr.add_child(tv)
		var th := HBoxContainer.new()
		th.add_theme_constant_override("separation", 6)
		tv.add_child(th)
		th.add_child(WfStyle.tag(str(t["status"]), true))
		th.add_child(WfStyle.tag(str(t["prio"])))
		th.add_child(WfStyle.label(str(t["title"]), 13))
		tv.add_child(WfStyle.label("Assignee: %s  |  File: %s" % [t["who"], t["file"]], 11, WfStyle.TEXT_SECONDARY))
		var sel := Button.new()
		sel.text = "Inspect"
		sel.pressed.connect(func() -> void: show_detail.call(t))
		tr.add_child(sel)

	show_detail.call(tasks[0])
	return root
