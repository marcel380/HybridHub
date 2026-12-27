class_name WfScreensEngineGeneral
extends RefCounted

## Stage 1 Grayscale Wireframe builders for ENGINE & GENERAL screens:
## 5. Installs | 6. Templates | 7. Downloads | 8. Settings | 9. Account | 10. Help


static func build_installs(on_status: Callable) -> Control:
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 12)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	root.add_child(bar)

	var body := MarginContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	var installed_box := VBoxContainer.new()
	installed_box.add_theme_constant_override("separation", 8)
	var c1 := WfStyle.card(12, 10)
	installed_box.add_child(c1)
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 10)
	c1.add_child(r1)
	var v1 := VBoxContainer.new()
	v1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v1.add_theme_constant_override("separation", 4)
	r1.add_child(v1)
	var h1 := HBoxContainer.new()
	h1.add_theme_constant_override("separation", 6)
	v1.add_child(h1)
	h1.add_child(WfStyle.label("Hybrid Engine 0.1.0", 13))
	h1.add_child(WfStyle.tag("STABLE", true))
	h1.add_child(WfStyle.tag("DEFAULT"))
	h1.add_child(WfStyle.tag("READY"))
	v1.add_child(WfStyle.label("Windows x64  |  175 MB  |  %LOCALAPPDATA%/HybridEngine/Editors/0.1.0", 11, WfStyle.TEXT_SECONDARY))
	for act in ["Launch", "Notes", "Uninstall"]:
		var ab := Button.new()
		ab.text = act
		if act == "Launch":
			ab.theme_type_variation = &"WfPrimary"
		ab.pressed.connect(func() -> void: on_status.call("Wireframe: %s Hybrid Engine 0.1.0" % act))
		r1.add_child(ab)
	body.add_child(installed_box)

	var avail_box := VBoxContainer.new()
	avail_box.visible = false
	avail_box.add_theme_constant_override("separation", 8)
	var ch_bar := HBoxContainer.new()
	ch_bar.add_theme_constant_override("separation", 6)
	avail_box.add_child(ch_bar)
	for ch in ["All", "Stable", "Preview", "Dev"]:
		var cb := Button.new()
		cb.text = ch
		if ch == "All":
			cb.theme_type_variation = &"WfTabActive"
		ch_bar.add_child(cb)

	for rel in [
		{"name": "Hybrid Engine 0.1.0", "ch": "STABLE", "size": "90.5 MB ZIP", "date": "2026-12-27", "installed": true},
		{"name": "Hybrid Engine 0.2.0-preview.1", "ch": "PREVIEW", "size": "92.0 MB ZIP", "date": "Planned", "installed": false},
	]:
		var rc := WfStyle.card(12, 10)
		avail_box.add_child(rc)
		var rr := HBoxContainer.new()
		rr.add_theme_constant_override("separation", 10)
		rc.add_child(rr)
		var rv := VBoxContainer.new()
		rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rv.add_theme_constant_override("separation", 4)
		rr.add_child(rv)
		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 6)
		rv.add_child(rh)
		rh.add_child(WfStyle.label(str(rel["name"]), 13))
		rh.add_child(WfStyle.tag(str(rel["ch"]), true))
		rv.add_child(WfStyle.label("Windows x64  |  %s  |  Published: %s  |  HTTPS + SHA-256" % [rel["size"], rel["date"]], 11, WfStyle.TEXT_SECONDARY))
		var ib := Button.new()
		ib.text = "Installed" if bool(rel["installed"]) else "Install"
		ib.disabled = bool(rel["installed"])
		if not ib.disabled:
			ib.theme_type_variation = &"WfPrimary"
		ib.pressed.connect(func() -> void: on_status.call("Wireframe Flow 4: Download + SHA-256 + Extract " + str(rel["name"])))
		rr.add_child(ib)
	body.add_child(avail_box)

	var t_inst := Button.new()
	t_inst.text = "Installed (1)"
	t_inst.theme_type_variation = &"WfTabActive"
	var t_avail := Button.new()
	t_avail.text = "Available (2)"
	t_inst.pressed.connect(func() -> void:
		installed_box.visible = true
		avail_box.visible = false
		t_inst.theme_type_variation = &"WfTabActive"
		t_avail.theme_type_variation = &""
	)
	t_avail.pressed.connect(func() -> void:
		installed_box.visible = false
		avail_box.visible = true
		t_inst.theme_type_variation = &""
		t_avail.theme_type_variation = &"WfTabActive"
	)
	bar.add_child(t_inst)
	bar.add_child(t_avail)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	var loc := Button.new()
	loc.text = "Locate Existing"
	loc.pressed.connect(func() -> void: on_status.call("Wireframe: Locate existing Hybrid Engine executable"))
	bar.add_child(loc)
	var add_b := Button.new()
	add_b.text = "+ Add Local Build"
	add_b.theme_type_variation = &"WfPrimary"
	add_b.pressed.connect(func() -> void: on_status.call("Wireframe: Register local dev build"))
	bar.add_child(add_b)

	return root


static func build_templates(on_use_template: Callable) -> Control:
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 12)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	root.add_child(bar)

	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	root.add_child(split)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)

	var detail := WfStyle.card(14, 12, true)
	detail.size_flags_horizontal = Control.SIZE_SHRINK_END
	detail.custom_minimum_size = Vector2(300, 0)
	split.add_child(detail)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	detail.add_child(dv)

	var tpls := [
		{"id": "empty_2d", "name": "Empty 2D", "cat": "2D", "desc": "Minimal 2D starter scene with Node2D root and script.", "exp": false},
		{"id": "platformer_2d", "name": "2D Platformer", "cat": "2D", "desc": "Playable side-scroller with CharacterBody2D movement & camera.", "exp": false},
		{"id": "pixel_art_2d", "name": "2D Pixel Art", "cat": "2D", "desc": "Integer-scaled 320x180 pixel-snapped setup.", "exp": false},
		{"id": "rpg_2d", "name": "2D RPG", "cat": "RPG", "desc": "Top-down 4-directional RPG starter map.", "exp": true},
		{"id": "empty_3d", "name": "Empty 3D", "cat": "3D", "desc": "Clean 3D scene with Camera3D, Sun, and WorldEnvironment.", "exp": false},
		{"id": "starter_3d", "name": "3D Starter", "cat": "3D", "desc": "3D sandbox with CharacterBody3D controller and ground.", "exp": false},
		{"id": "rpg_3d", "name": "3D RPG", "cat": "RPG", "desc": "Third-person hero rig and starter terrain floor.", "exp": true},
	]

	var show_tpl := func(t: Dictionary) -> void:
		for ch in dv.get_children():
			dv.remove_child(ch)
			ch.queue_free()
		dv.add_child(WfStyle.label("TEMPLATE INSPECTOR", 11, WfStyle.TEXT_MUTED))
		dv.add_child(WfStyle.placeholder_box("[PREVIEW 16:9]", Vector2(0, 120)))
		dv.add_child(WfStyle.label(str(t["name"]), 14))
		var th := HBoxContainer.new()
		th.add_theme_constant_override("separation", 6)
		th.add_child(WfStyle.tag(str(t["cat"]), true))
		if bool(t["exp"]):
			th.add_child(WfStyle.tag("EXPERIMENTAL"))
		dv.add_child(th)
		var dl := WfStyle.label(str(t["desc"]), 12, WfStyle.TEXT_SECONDARY)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dv.add_child(dl)
		dv.add_child(WfStyle.label("Compatible: Hybrid Engine >= 0.1.0\nRenderers: Forward+, Mobile, Compatibility", 11, WfStyle.TEXT_MUTED))
		var use_b := Button.new()
		use_b.text = "Use Template -> New Project"
		use_b.theme_type_variation = &"WfPrimary"
		use_b.pressed.connect(func() -> void: on_use_template.call(str(t["id"])))
		dv.add_child(use_b)

	var active_cat := {"v": "All"}
	var rebuild := func() -> void:
		for ch in grid.get_children():
			grid.remove_child(ch)
			ch.queue_free()
		for t in tpls:
			if active_cat["v"] != "All" and str(t["cat"]) != active_cat["v"]:
				continue
			var tc := WfStyle.card(10, 10)
			grid.add_child(tc)
			var tv := VBoxContainer.new()
			tv.add_theme_constant_override("separation", 6)
			tc.add_child(tv)
			tv.add_child(WfStyle.placeholder_box("[TEMPLATE THUMB]", Vector2(0, 74)))
			var th := HBoxContainer.new()
			th.add_theme_constant_override("separation", 6)
			tv.add_child(th)
			var tl := WfStyle.label(str(t["name"]), 13)
			tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			th.add_child(tl)
			th.add_child(WfStyle.tag(str(t["cat"])))
			var dl := WfStyle.label(str(t["desc"]), 11, WfStyle.TEXT_SECONDARY)
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tv.add_child(dl)
			var sb := Button.new()
			sb.text = "Select"
			sb.pressed.connect(func() -> void: show_tpl.call(t))
			tv.add_child(sb)

	var cbtns := {}
	for cat in ["All", "2D", "3D", "RPG"]:
		var b := Button.new()
		b.text = cat
		b.pressed.connect(func() -> void:
			active_cat["v"] = cat
			for k in cbtns:
				(cbtns[k] as Button).theme_type_variation = &"WfTabActive" if k == cat else &""
			rebuild.call()
		)
		bar.add_child(b)
		cbtns[cat] = b
	(cbtns["All"] as Button).theme_type_variation = &"WfTabActive"

	var note := WfStyle.label("UX Decision Flag: Keep in sidebar OR inside New Project Wizard only", 11, WfStyle.TEXT_MUTED)
	bar.add_child(note)

	rebuild.call()
	show_tpl.call(tpls[1])
	return root


static func build_downloads(on_status: Callable) -> Control:
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 12)

	root.add_child(WfStyle.label("ACTIVE TRANSFERS (1)", 12, WfStyle.TEXT_SECONDARY))
	var active := WfStyle.card(14, 12, true)
	root.add_child(active)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 6)
	active.add_child(av)
	var ah := HBoxContainer.new()
	av.add_child(ah)
	var at := WfStyle.label("Hybrid Engine 0.1.0 (Windows x64) — Downloading 58.2 MB / 90.5 MB (6.4 MB/s)", 13)
	at.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ah.add_child(at)
	var cancel_b := Button.new()
	cancel_b.text = "Cancel"
	cancel_b.pressed.connect(func() -> void: on_status.call("Wireframe: Cancel active transfer"))
	ah.add_child(cancel_b)
	var pb := ProgressBar.new()
	pb.max_value = 100
	pb.value = 64
	pb.custom_minimum_size = Vector2(0, 10)
	pb.show_percentage = false
	av.add_child(pb)
	av.add_child(WfStyle.label("Stage: HTTPS Download -> Next: SHA-256 Verify -> Safe ZIP Extract", 11, WfStyle.TEXT_SECONDARY))

	root.add_child(WfStyle.label("TRANSFER HISTORY", 12, WfStyle.TEXT_SECONDARY))
	for h in [
		{"name": "Hybrid Engine 0.1.0", "status": "COMPLETED", "detail": "SHA-256 verified  |  Installed to Editors/0.1.0", "failed": false},
		{"name": "Hybrid Engine 0.2.0-preview.1", "status": "FAILED", "detail": "Network timeout during HTTPS download", "failed": true},
	]:
		var hc := WfStyle.card(12, 10)
		root.add_child(hc)
		var hr := HBoxContainer.new()
		hr.add_theme_constant_override("separation", 10)
		hc.add_child(hr)
		var hv := VBoxContainer.new()
		hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hv.add_theme_constant_override("separation", 3)
		hr.add_child(hv)
		var hh := HBoxContainer.new()
		hh.add_theme_constant_override("separation", 6)
		hv.add_child(hh)
		hh.add_child(WfStyle.label(str(h["name"]), 13))
		hh.add_child(WfStyle.tag(str(h["status"]), bool(h["failed"])))
		hv.add_child(WfStyle.label(str(h["detail"]), 11, WfStyle.TEXT_SECONDARY))
		if bool(h["failed"]):
			var rb := Button.new()
			rb.text = "Retry"
			rb.theme_type_variation = &"WfPrimary"
			rb.pressed.connect(func() -> void: on_status.call("Wireframe: Retry failed download " + str(h["name"])))
			hr.add_child(rb)

	return root


static func build_settings(on_status: Callable) -> Control:
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 12)

	var sub_bar := HBoxContainer.new()
	sub_bar.add_theme_constant_override("separation", 8)
	root.add_child(sub_bar)

	var host := MarginContainer.new()
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(host)

	var panes := {}
	var specs := [
		["General", [
			["Language (10 supported)", "Español / English / Français / 中文 / हिन्दी / العربية / বাংলা / Português / Русский / Bahasa Indonesia"],
			["Sidebar Default", "Expanded (220px) / Compact (64px)"],
			["Confirm Destructive Actions", "Enabled (Never deletes user project files)"],
		]],
		["Storage & Paths", [
			["Default Projects Directory", "C:/Users/.../Documents/HybridEngine/Projects"],
			["Engine Installs Directory", "%LOCALAPPDATA%/HybridEngine/Editors"],
			["Templates Directory", "<Hub>/Templates"],
			["Downloads Cache Directory", "%LOCALAPPDATA%/HybridEngine/Packages"],
		]],
		["Collaboration (Self-Hosted)", [
			["Hybrid Team Server URL", "https://team.mystudio.local (No GitHub)"],
			["Auto-Lock Scenes on Edit", "Enabled (20 min TTL, auto-renew while active)"],
			["Offline Sync Mode", "Create local backup ref before every sync"],
		]],
	]

	for s in specs:
		var card := WfStyle.card(14, 12)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		card.add_child(v)
		v.add_child(WfStyle.label(str(s[0]).to_upper(), 12, WfStyle.TEXT_SECONDARY))
		for row in s[1]:
			var fv := VBoxContainer.new()
			fv.add_theme_constant_override("separation", 3)
			v.add_child(fv)
			fv.add_child(WfStyle.label(str(row[0]), 12))
			var le := LineEdit.new()
			le.text = str(row[1])
			fv.add_child(le)
		card.visible = (str(s[0]) == "General")
		host.add_child(card)
		panes[str(s[0])] = card

	var tbtns := {}
	for s in specs:
		var k := str(s[0])
		var b := Button.new()
		b.text = k
		b.pressed.connect(func() -> void:
			for pk in panes:
				(panes[pk] as Control).visible = (pk == k)
				(tbtns[pk] as Button).theme_type_variation = &"WfTabActive" if pk == k else &""
		)
		sub_bar.add_child(b)
		tbtns[k] = b
	(tbtns["General"] as Button).theme_type_variation = &"WfTabActive"

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	root.add_child(foot)
	var rst := Button.new()
	rst.text = "Reset Defaults"
	foot.add_child(rst)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)
	var save := Button.new()
	save.text = "Save Changes"
	save.theme_type_variation = &"WfPrimary"
	save.pressed.connect(func() -> void: on_status.call("Wireframe: Saved settings to local hybrid_hub_settings.cfg"))
	foot.add_child(save)

	return root


static func build_account(on_status: Callable) -> Control:
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 12)

	var prof := WfStyle.card(14, 12, true)
	root.add_child(prof)
	var pr := HBoxContainer.new()
	pr.add_theme_constant_override("separation", 12)
	prof.add_child(pr)
	pr.add_child(WfStyle.placeholder_box("[AVATAR]", Vector2(56, 56)))
	var pv := VBoxContainer.new()
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.add_theme_constant_override("separation", 4)
	pr.add_child(pv)
	pv.add_child(WfStyle.label("Marcel (Self-Hosted Hybrid Team Account — Zero GitHub)", 14))
	pv.add_child(WfStyle.label("Server: https://team.mystudio.local  |  Role: ADMIN (Workspace: Core Game Studio)", 12, WfStyle.TEXT_SECONDARY))
	var so := Button.new()
	so.text = "Switch Server / Sign Out"
	so.pressed.connect(func() -> void: on_status.call("Wireframe: Disconnect from self-hosted server (local projects remain accessible offline)"))
	pr.add_child(so)

	root.add_child(WfStyle.label("ACTIVE DEVICE SESSIONS (Token Revocation)", 12, WfStyle.TEXT_SECONDARY))
	for dev in [
		{"name": "Desktop-Win10-Main (This Device)", "last": "Active now", "cur": true},
		{"name": "Laptop-Studio-Win11", "last": "Last active 1 day ago", "cur": false},
	]:
		var dc := WfStyle.card(12, 8)
		root.add_child(dc)
		var dr := HBoxContainer.new()
		dr.add_theme_constant_override("separation", 8)
		dc.add_child(dr)
		var dl := WfStyle.label("%s  |  %s" % [dev["name"], dev["last"]], 12)
		dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dr.add_child(dl)
		if bool(dev["cur"]):
			dr.add_child(WfStyle.tag("CURRENT SESSION", true))
		else:
			var rb := Button.new()
			rb.text = "Revoke Session"
			rb.pressed.connect(func() -> void: on_status.call("Wireframe: Revoked session for " + str(dev["name"])))
			dr.add_child(rb)

	return root


static func build_help(on_status: Callable) -> Control:
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 12)

	var qs := WfStyle.card(14, 12)
	root.add_child(qs)
	var qv := VBoxContainer.new()
	qv.add_theme_constant_override("separation", 6)
	qs.add_child(qv)
	qv.add_child(WfStyle.label("QUICK START CHECKLIST", 13))
	qv.add_child(WfStyle.label("1. Install Hybrid Engine in ENGINE -> Installs -> Available.", 12, WfStyle.TEXT_SECONDARY))
	qv.add_child(WfStyle.label("2. Click '+ New Project' (Ctrl+N) to choose an engine and template.", 12, WfStyle.TEXT_SECONDARY))
	qv.add_child(WfStyle.label("3. Optional: Connect to your self-hosted Hybrid Team server in WORKSPACE -> Hybrid Team.", 12, WfStyle.TEXT_SECONDARY))

	var sc := WfStyle.card(14, 12)
	root.add_child(sc)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	sc.add_child(sv)
	sv.add_child(WfStyle.label("KEYBOARD SHORTCUTS & DIAGNOSTICS", 13))
	sv.add_child(WfStyle.label("Ctrl+N: New Project  |  Ctrl+1..4: Workspace  |  Ctrl+5..7: Engine  |  Esc: Close Modal", 12, WfStyle.TEXT_SECONDARY))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	sv.add_child(h)
	var lb := Button.new()
	lb.text = "Open Logs Folder"
	lb.pressed.connect(func() -> void: on_status.call("Wireframe: Open %APPDATA%/Godot/app_userdata/Hybrid Hub/logs"))
	h.add_child(lb)
	var db := Button.new()
	db.text = "Copy System Diagnostics"
	db.pressed.connect(func() -> void: on_status.call("Wireframe: Copied Hybrid Hub v0.1.0 + Godot 4.8 diagnostics"))
	h.add_child(db)

	return root
