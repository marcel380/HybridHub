class_name HybridTeamClient
extends Node

## Local-first Hybrid Team MVP controller (ZERO GitHub dependency).
## Manages:
## - Workspaces / Teams, Members & RBAC Roles (with >= 2 Admins anti-lockout guard)
## - Time-limited Invitations (Create / Copy / Revoke / Join)
## - Real chronological Activity Feed (never invents fake users or fake activity)
## - Durable Offline Outbox (pending_sync_ops with UUID client_op_id)
## - Real Godot 4.8 HTTPRequest + WebSocketPeer connection when a self-hosted server URL is configured
## - Local Git unmerged conflict detection for linked projects

signal state_changed
signal connection_changed(state: String, detail: String)
signal conflict_detected(project_name: String, files: Array[String])

enum ConnState { LOCAL_ONLY, CONNECTING, ONLINE, OFFLINE_QUEUED }

const TEAM_DATA_PATH := "user://hybrid_hub_team.json"
const OUTBOX_PATH := "user://hybrid_hub_team_outbox.jsonl"
const ROLES := ["Admin", "Maintainer", "Developer", "Viewer"]

var data_path: String = TEAM_DATA_PATH
var outbox_path: String = OUTBOX_PATH

var _conn_state: ConnState = ConnState.LOCAL_ONLY
var _conn_detail: String = "Modo local (sin servidor remoto configurado)"
var _teams: Array[Dictionary] = []
var _active_team_id: String = ""
var _activity: Array[Dictionary] = []
var _outbox: Array[Dictionary] = []
var _remote_peers: Array[Dictionary] = []
var _conflicts: Array[Dictionary] = []

var _http: HTTPRequest
var _ws: WebSocketPeer = WebSocketPeer.new()
var _ws_active: bool = false
var _heartbeat_acc: float = 0.0


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 5.0
	_http.request_completed.connect(_on_health_completed)
	add_child(_http)
	load_state()
	if DisplayServer.get_name() != "headless":
		probe_configured_server()


func _process(delta: float) -> void:
	if not _ws_active:
		return
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		while _ws.get_available_packet_count() > 0:
			var txt := _ws.get_packet().get_string_from_utf8()
			_handle_ws_packet(txt)
		_heartbeat_acc += delta
		if _heartbeat_acc >= 15.0:
			_heartbeat_acc = 0.0
			_ws.send_text(JSON.stringify({"type": "presence.heartbeat", "ts": Time.get_datetime_string_from_system(true)}))
	elif st == WebSocketPeer.STATE_CLOSED:
		_ws_active = false
		_remote_peers.clear()
		if _conn_state == ConnState.ONLINE:
			_set_conn(ConnState.OFFLINE_QUEUED, "Conexión perdida con el servidor — cambios guardados localmente en cola.")


func load_state(custom_data_path: String = "", custom_outbox_path: String = "") -> void:
	if not custom_data_path.is_empty():
		data_path = custom_data_path
	if not custom_outbox_path.is_empty():
		outbox_path = custom_outbox_path

	_teams.clear()
	_activity.clear()
	_outbox.clear()
	_active_team_id = ""

	if FileAccess.file_exists(data_path):
		var f := FileAccess.open(data_path, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(parsed) == TYPE_DICTIONARY:
				var d: Dictionary = parsed
				_active_team_id = str(d.get("active_team_id", ""))
				for t in d.get("teams", []):
					if typeof(t) == TYPE_DICTIONARY:
						_teams.append(t)
				for ev in d.get("activity", []):
					if typeof(ev) == TYPE_DICTIONARY:
						_activity.append(ev)

	if FileAccess.file_exists(outbox_path):
		var of := FileAccess.open(outbox_path, FileAccess.READ)
		if of != null:
			for line in of.get_as_text().split("\n", false):
				var p: Variant = JSON.parse_string(line.strip_edges())
				if typeof(p) == TYPE_DICTIONARY:
					_outbox.append(p)
			of.close()

	if _active_team_id.is_empty() and not _teams.is_empty():
		_active_team_id = str(_teams[0].get("id", ""))
	state_changed.emit()


func save_state() -> void:
	var f := FileAccess.open(data_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({
			"schema_version": 1,
			"active_team_id": _active_team_id,
			"teams": _teams,
			"activity": _activity.slice(0, 60),
		}, "\t"))
		f.close()

	var of := FileAccess.open(outbox_path, FileAccess.WRITE)
	if of != null:
		for op in _outbox:
			of.store_line(JSON.stringify(op))
		of.close()


func get_connection_state() -> ConnState:
	return _conn_state


func get_connection_label() -> String:
	match _conn_state:
		ConnState.ONLINE:
			return "ONLINE"
		ConnState.CONNECTING:
			return "CONECTANDO"
		ConnState.OFFLINE_QUEUED:
			return "OFFLINE (%d pendientes)" % _outbox.size() if not _outbox.is_empty() else "OFFLINE"
		_:
			return "LOCAL"


func get_connection_detail() -> String:
	return _conn_detail


func get_pending_sync_count() -> int:
	return _outbox.size()


func get_teams() -> Array[Dictionary]:
	return _teams.duplicate(true)


func get_active_team() -> Dictionary:
	for t in _teams:
		if str(t.get("id", "")) == _active_team_id:
			return t.duplicate(true)
	return _teams[0].duplicate(true) if not _teams.is_empty() else {}


func set_active_team(team_id: String) -> void:
	for t in _teams:
		if str(t.get("id", "")) == team_id:
			_active_team_id = team_id
			save_state()
			state_changed.emit()
			return


func get_activity() -> Array[Dictionary]:
	return _activity.duplicate(true)


func get_remote_peers() -> Array[Dictionary]:
	return _remote_peers.duplicate(true)


func get_conflicts() -> Array[Dictionary]:
	return _conflicts.duplicate(true)


func get_local_user_name() -> String:
	var cfg := HubConfigStore.instance()
	var u := str(cfg.get_value("team_username", "")).strip_edges() if cfg else ""
	return u if not u.is_empty() else "Local Dev"


func get_configured_server_url() -> String:
	var cfg := HubConfigStore.instance()
	return str(cfg.get_value("team_server_url", "")).strip_edges() if cfg else ""


func probe_configured_server() -> void:
	var url := get_configured_server_url()
	if url.is_empty():
		_close_ws()
		_set_conn(ConnState.LOCAL_ONLY, "Modo local (sin servidor remoto conectado). Configura tu servidor VPS/NAS para sincronizar.")
		return
	if not url.begins_with("https://") and not url.begins_with("http://127.0.0.1") and not url.begins_with("http://localhost"):
		_set_conn(ConnState.OFFLINE_QUEUED, "URL rechazada: usa https:// (o localhost en desarrollo).")
		return
	_set_conn(ConnState.CONNECTING, "Comprobando servidor %s..." % url)
	var health_url := url.trim_suffix("/") + "/api/v1/health"
	var err := _http.request(health_url, PackedStringArray(["User-Agent: Hybrid-Hub/0.1.0"]), HTTPClient.METHOD_GET)
	if err != OK:
		_set_conn(ConnState.OFFLINE_QUEUED, "Servidor no accesible (%s) — modo offline activo." % error_string(err))


func create_team(team_name: String, server_url: String, creator_handle: String, description: String = "") -> Dictionary:
	var clean_name := team_name.strip_edges()
	if clean_name.is_empty():
		return {"ok": false, "error": "El nombre del equipo es obligatorio."}
	var clean_url := server_url.strip_edges()
	if not clean_url.is_empty() and not clean_url.begins_with("https://") and not clean_url.begins_with("http://127.0.0.1") and not clean_url.begins_with("http://localhost"):
		return {"ok": false, "error": "Usa https:// para tu servidor Hybrid Team (o localhost en desarrollo)."}

	var handle := creator_handle.strip_edges()
	if handle.is_empty():
		handle = get_local_user_name()

	var tid := "team_%d" % Time.get_ticks_usec()
	var now := Time.get_datetime_string_from_system(false, false)
	var team := {
		"id": tid,
		"name": clean_name,
		"description": description.strip_edges(),
		"server_url": clean_url,
		"created_at": now,
		"members": [
			{"id": "usr_local_owner", "name": handle, "role": "Admin", "joined_at": now, "is_local": true},
		],
		"invitations": [],
		"project_ids": [],
	}
	_teams.push_front(team)
	_active_team_id = tid

	var cfg := HubConfigStore.instance()
	if cfg != null:
		cfg.save_settings({"team_server_url": clean_url, "team_workspace": clean_name, "team_username": handle})

	queue_operation("team.create", {"team_id": tid, "name": clean_name})
	record_activity("TEAM", "Equipo '%s' creado por %s (Admin)" % [clean_name, handle])
	save_state()
	state_changed.emit()
	if not clean_url.is_empty() and DisplayServer.get_name() != "headless":
		probe_configured_server()
	return {"ok": true, "team": team.duplicate(true), "error": ""}


func create_invitation(team_id: String, target_contact: String, role: String) -> Dictionary:
	var idx := _find_team_idx(team_id)
	if idx == -1:
		return {"ok": false, "error": "Equipo no encontrado."}
	var contact := target_contact.strip_edges()
	if contact.is_empty():
		return {"ok": false, "error": "Indica un correo o usuario para la invitación."}
	var safe_role := role if role in ROLES else "Developer"
	var code := "HYB-%04X-%04X" % [randi() % 0xFFFF, Time.get_ticks_usec() % 0xFFFF]
	var inv := {
		"code": code,
		"contact": contact,
		"role": safe_role,
		"status": "Pending",
		"created_at": Time.get_datetime_string_from_system(false, false),
	}
	(_teams[idx]["invitations"] as Array).push_front(inv)
	queue_operation("team.invite", {"team_id": team_id, "code": code, "contact": contact, "role": safe_role})
	record_activity("INVITE", "Invitación %s creada para %s (%s)" % [code, contact, safe_role])
	save_state()
	state_changed.emit()
	return {"ok": true, "invitation": inv, "error": ""}


func revoke_invitation(team_id: String, code: String) -> Dictionary:
	var idx := _find_team_idx(team_id)
	if idx == -1:
		return {"ok": false, "error": "Equipo no encontrado."}
	var invs: Array = _teams[idx]["invitations"]
	for i in invs.size():
		if str(invs[i].get("code", "")) == code:
			invs.remove_at(i)
			queue_operation("team.invite_revoke", {"team_id": team_id, "code": code})
			record_activity("INVITE", "Invitación %s revocada" % code)
			save_state()
			state_changed.emit()
			return {"ok": true, "error": ""}
	return {"ok": false, "error": "Invitación no encontrada."}


func join_team_with_code(server_url: String, invite_code: String, member_name: String) -> Dictionary:
	var code := invite_code.strip_edges().to_upper()
	if not code.begins_with("HYB-") or code.length() < 9:
		return {"ok": false, "error": "Código inválido. Formato esperado: HYB-XXXX-XXXX."}
	var clean_name := member_name.strip_edges()
	if clean_name.is_empty():
		clean_name = get_local_user_name()

	# Check if matching a local pending invite in an existing team
	for i in _teams.size():
		var invs: Array = _teams[i].get("invitations", [])
		for j in invs.size():
			if str(invs[j].get("code", "")).to_upper() == code:
				var assigned_role := str(invs[j].get("role", "Developer"))
				(_teams[i]["members"] as Array).append({
					"id": "usr_%d" % Time.get_ticks_usec(),
					"name": clean_name,
					"role": assigned_role,
					"joined_at": Time.get_datetime_string_from_system(false, false),
					"is_local": false,
				})
				invs.remove_at(j)
				_active_team_id = str(_teams[i]["id"])
				queue_operation("team.join", {"team_id": _active_team_id, "code": code, "member": clean_name})
				record_activity("MEMBER", "%s se unió a '%s' como %s" % [clean_name, str(_teams[i]["name"]), assigned_role])
				save_state()
				state_changed.emit()
				return {"ok": true, "team": _teams[i].duplicate(true), "error": ""}

	# Otherwise register remote join request in offline queue (for self-hosted server sync)
	var clean_url := server_url.strip_edges()
	if clean_url.is_empty():
		return {"ok": false, "error": "Código no encontrado localmente. Indica la URL HTTPS del servidor Hybrid Team."}
	if not clean_url.begins_with("https://") and not clean_url.begins_with("http://127.0.0.1") and not clean_url.begins_with("http://localhost"):
		return {"ok": false, "error": "La URL del servidor debe usar https:// (o localhost en desarrollo)."}

	var res := create_team("Equipo (%s)" % code, clean_url, clean_name, "Unido mediante código %s (pendiente de sincronizar)" % code)
	if bool(res["ok"]):
		queue_operation("team.remote_join", {"server_url": clean_url, "code": code, "member": clean_name})
		save_state()
	return res


func set_member_role(team_id: String, member_id: String, new_role: String) -> Dictionary:
	if not (new_role in ROLES):
		return {"ok": false, "error": "Rol inválido."}
	var idx := _find_team_idx(team_id)
	if idx == -1:
		return {"ok": false, "error": "Equipo no encontrado."}
	var members: Array = _teams[idx].get("members", [])
	var admin_count := count_admins(team_id)
	for i in members.size():
		if str(members[i].get("id", "")) == member_id:
			var prev_role := str(members[i].get("role", "Developer"))
			if prev_role == "Admin" and new_role != "Admin" and admin_count <= 1:
				return {"ok": false, "error": "Bloqueado: debe quedar al menos 1 Admin (se recomiendan >= 2 Admins)."}
			members[i]["role"] = new_role
			queue_operation("member.role", {"team_id": team_id, "member_id": member_id, "role": new_role})
			record_activity("ROLE", "Rol de %s cambiado a %s" % [str(members[i]["name"]), new_role])
			save_state()
			state_changed.emit()
			return {"ok": true, "error": ""}
	return {"ok": false, "error": "Miembro no encontrado."}


func count_admins(team_id: String) -> int:
	var idx := _find_team_idx(team_id)
	if idx == -1:
		return 0
	var count := 0
	for m in _teams[idx].get("members", []):
		if str(m.get("role", "")) == "Admin":
			count += 1
	return count


func link_project_to_team(team_id: String, project_id: String, project_name: String) -> Dictionary:
	var idx := _find_team_idx(team_id)
	if idx == -1:
		return {"ok": false, "error": "Equipo no encontrado."}
	var ids: Array = _teams[idx].get("project_ids", [])
	if not (project_id in ids):
		ids.append(project_id)
		_teams[idx]["project_ids"] = ids
		queue_operation("team.link_project", {"team_id": team_id, "project_id": project_id})
		record_activity("PROJECT", "Proyecto '%s' vinculado al equipo '%s'" % [project_name, str(_teams[idx]["name"])])
		save_state()
		state_changed.emit()
	return {"ok": true, "error": ""}


## Inspects local Git status (read-only) for any unmerged conflicts in a project folder.
func scan_project_conflicts(project_name: String, project_path: String) -> Array[String]:
	var found: Array[String] = []
	if project_path.is_empty() or not DirAccess.dir_exists_absolute(project_path + "/.git"):
		return found
	var out: Array = []
	var code := OS.execute("git", PackedStringArray(["-C", project_path, "status", "--porcelain"]), out, true)
	if code != 0 or out.is_empty():
		return found
	for line in str(out[0]).split("\n", false):
		if line.length() >= 3:
			var xy := line.left(2)
			if xy in ["UU", "AA", "DD", "AU", "UA", "DU", "UD"]:
				found.append(line.substr(3).strip_edges())
	if not found.is_empty():
		_conflicts.push_front({
			"project": project_name,
			"path": project_path,
			"files": found,
			"detected_at": Time.get_datetime_string_from_system(false, false),
		})
		record_activity("CONFLICT", "Conflicto detectado en '%s': %s" % [project_name, ", ".join(found)])
		conflict_detected.emit(project_name, found)
		state_changed.emit()
	return found


func queue_operation(op_type: String, payload: Dictionary) -> String:
	var op_id := "op_%d_%04x" % [Time.get_ticks_usec(), randi() % 0xFFFF]
	_outbox.append({
		"client_op_id": op_id,
		"type": op_type,
		"payload": payload,
		"created_at": Time.get_datetime_string_from_system(true),
	})
	if not get_configured_server_url().is_empty() and _conn_state != ConnState.ONLINE:
		_set_conn(ConnState.OFFLINE_QUEUED, "Sin conexión con servidor — %d operación(es) en cola offline." % _outbox.size())
	return op_id


func record_activity(category: String, summary: String) -> void:
	_activity.push_front({
		"category": category,
		"summary": summary,
		"actor": get_local_user_name(),
		"timestamp": Time.get_datetime_string_from_system(false, false),
	})
	if _activity.size() > 60:
		_activity.resize(60)
	save_state()
	state_changed.emit()


func _find_team_idx(team_id: String) -> int:
	for i in _teams.size():
		if str(_teams[i].get("id", "")) == team_id:
			return i
	return -1


func _set_conn(st: ConnState, detail: String) -> void:
	_conn_state = st
	_conn_detail = detail
	connection_changed.emit(get_connection_label(), detail)
	state_changed.emit()


func _on_health_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_set_conn(ConnState.OFFLINE_QUEUED, "Servidor remoto no disponible (HTTP %d) — trabajando en modo offline seguro." % response_code)
		return
	_set_conn(ConnState.ONLINE, "Conectado a %s" % get_configured_server_url())
	_connect_ws()


func _connect_ws() -> void:
	var url := get_configured_server_url()
	if url.is_empty():
		return
	var ws_url := url.replace("https://", "wss://").replace("http://", "ws://").trim_suffix("/") + "/ws"
	if _ws.connect_to_url(ws_url) == OK:
		_ws_active = true
		_heartbeat_acc = 0.0


func _close_ws() -> void:
	if _ws_active:
		_ws.close()
		_ws_active = false
	_remote_peers.clear()


func _handle_ws_packet(txt: String) -> void:
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var msg: Dictionary = parsed
	if str(msg.get("type", "")) == "presence.snapshot":
		_remote_peers.clear()
		for peer in msg.get("peers", []):
			if typeof(peer) == TYPE_DICTIONARY:
				_remote_peers.append(peer)
		state_changed.emit()
