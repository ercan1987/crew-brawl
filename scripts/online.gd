extends Node
## Online (Autoload "Online"):
## - Supabase Realtime (WebSocket, Phoenix-Protokoll) für Raumliste, Räume, Bereit-Status und Verbindungsaufbau
## - WebRTC (direkt zwischen den Browsern) für den eigentlichen Kampf: Host rechnet, Clients schicken Eingaben
## Gleiches Supabase-Projekt wie Concrete Combo, eigene Kanäle mit Präfix "cb-".

signal changed
signal go(seats: Array, cfg: Dictionary)
signal back_to_room
signal note(msg: String)

const WS := "wss://grloxlkdvvpqnyuwbrwp.supabase.co/realtime/v1/websocket?apikey=%s&vsn=1.0.0"
const KEY := "sb_publishable_moQJ0oxnzETXytKA-U4bag_YhyQHWgf"
const LOBBY := "realtime:cb-lobby"
const VERSION := 3
const MAX_PLAYERS := 8
const ICE := {"iceServers": [{"urls": ["stun:stun.l.google.com:19302", "stun:stun1.l.google.com:19302", "stun:stun.cloudflare.com:3478"]}]}

var ws := WebSocketPeer.new()
var status := "aus"           # aus, verbinde, online, fehler
var uid := ""
var my_name := ""
var my_char := 0
var _ref := 1
var _hb := 0.0
var _retry := 0.0
var chans := {}
var t := 0.0

# Raumliste
var lobby_on := false
var rooms := {}

# Raum
var topic := ""
var room_code := ""
var members := {}             # uid -> {n, c, r, j, pid, last}
var me := {"r": false, "j": 0.0, "pid": 0}
var cfg := {"mode": "brawl", "rules": "percent", "stage": "random", "stocks": 3, "items": true, "cpus": 0, "time": 0, "nm": "", "p": false}
var host_uid := ""
var in_match := false
var chat_log: Array = []

# WebRTC
var rtc: WebRTCMultiplayerPeer = null
var pcs := {}                 # pid -> WebRTCPeerConnection
var pid_uid := {}             # pid -> uid
var _rtc_host := ""
var _pending_ice := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var f := FileAccess.open("user://online.json", FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			uid = str(d.get("uid", ""))
			my_name = str(d.get("name", ""))
			my_char = int(d.get("char", 0))
	if uid == "":
		uid = _rand(10, "abcdefghijkmnpqrstuvwxyz23456789")
	if my_name.length() < 2:
		my_name = "Spieler" + uid.left(3).to_upper()
	_save()


func _save() -> void:
	var f := FileAccess.open("user://online.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"uid": uid, "name": my_name, "char": my_char}))


static func _rand(n: int, abc: String) -> String:
	var s := ""
	for i in n:
		s += abc[randi() % abc.length()]
	return s


func set_player_name(n: String) -> void:
	n = n.strip_edges().left(16)
	if n.length() >= 2:
		my_name = n
		_save()
		_refresh_meta()


func set_char(c: int) -> void:
	my_char = c
	_save()
	_refresh_meta()


# ------------------------------------------------------------------ Realtime-Socket

func _url() -> String:
	var url := WS % KEY
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mp="):
			url = a.substr(5)
	if OS.has_feature("web"):
		var dev = JavaScriptBridge.eval("(location.hostname === 'localhost' || location.hostname === '127.0.0.1') ? (new URLSearchParams(location.search).get('mp') || '') : ''", true)
		if dev != null and str(dev) != "":
			url = str(dev)
	return url


func _ensure_socket() -> void:
	var st := ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN or st == WebSocketPeer.STATE_CONNECTING:
		return
	ws = WebSocketPeer.new()
	for c in chans:
		chans[c].ref = ""
		chans[c].ok = false
	if ws.connect_to_url(_url()) == OK:
		_set_status("verbinde")
	else:
		_set_status("fehler")


func _set_status(s: String) -> void:
	if s != status:
		status = s
		changed.emit()


func _next() -> String:
	_ref += 1
	return str(_ref)


func _send(msg: Dictionary) -> void:
	if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify(msg))


func _join(tp: String, track = null) -> void:
	chans[tp] = {"ref": "", "ok": false, "track": track}
	_ensure_socket()


func _leave(tp: String) -> void:
	if chans.has(tp):
		if chans[tp].ok:
			_send({"topic": tp, "event": "phx_leave", "payload": {}, "ref": _next(), "join_ref": chans[tp].ref})
		chans.erase(tp)


func _track(tp: String, meta: Dictionary) -> void:
	if not chans.has(tp):
		return
	chans[tp].track = meta
	if chans[tp].ok:
		_send({"topic": tp, "event": "presence", "ref": _next(), "join_ref": chans[tp].ref,
			"payload": {"type": "presence", "event": "track", "payload": meta}})


func _bc(ev: String, payload: Dictionary) -> void:
	if topic == "" or not chans.has(topic) or not chans[topic].ok:
		return
	payload["i"] = uid
	_send({"topic": topic, "event": "broadcast", "payload": {"type": "broadcast", "event": ev, "payload": payload},
		"ref": _next(), "join_ref": chans[topic].ref})


func _process(dt: float) -> void:
	t += dt
	if rtc:
		rtc.poll()
		_check_rtc()
	if chans.is_empty():
		if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			ws.close()
		ws.poll()
		return
	ws.poll()
	var st := ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		for c in chans:
			var ch: Dictionary = chans[c]
			if ch.ref == "":
				ch.ref = _next()
				_send({"topic": c, "event": "phx_join", "ref": ch.ref, "join_ref": ch.ref,
					"payload": {"config": {"broadcast": {"ack": false, "self": false}, "presence": {"key": uid, "enabled": true}, "postgres_changes": [], "private": false}}})
		while ws.get_available_packet_count() > 0:
			var m = JSON.parse_string(ws.get_packet().get_string_from_utf8())
			if m is Dictionary:
				_on_msg(m)
		_hb += dt
		if _hb > 25.0:
			_hb = 0.0
			_send({"topic": "phoenix", "event": "heartbeat", "payload": {}, "ref": _next()})
	elif st == WebSocketPeer.STATE_CLOSED:
		if status != "fehler":
			_set_status("fehler")
			_retry = 2.0
		_retry -= dt
		if _retry <= 0.0:
			_retry = 4.0
			_ensure_socket()
	if topic != "" and is_host() and chans.has(topic) and chans[topic].ok and not in_match:
		_cfg_t -= dt
		if _cfg_t <= 0.0:
			_cfg_t = 3.0
			_bc("cfg", {"c": cfg, "ok": connected_pids()})
			_publish_lobby()


var _cfg_t := 0.0


func _on_msg(m: Dictionary) -> void:
	var ev := str(m.get("event", ""))
	var tp := str(m.get("topic", ""))
	var pl = m.get("payload", {})
	if not (pl is Dictionary):
		return
	if ev == "phx_reply" and chans.has(tp) and str(m.get("ref", "")) == chans[tp].ref:
		if str(pl.get("status", "")) == "ok":
			chans[tp].ok = true
			_set_status("online")
			if chans[tp].track != null:
				_track(tp, chans[tp].track)
		else:
			_set_status("fehler")
		return
	if tp == LOBBY:
		_on_lobby(ev, pl)
	elif tp == topic:
		_on_room(ev, pl)


# ------------------------------------------------------------------ Raumliste

func lobby_open() -> void:
	lobby_on = true
	rooms = {}
	if not chans.has(LOBBY):
		_join(LOBBY, null)
	else:
		_ensure_socket()


func lobby_close() -> void:
	lobby_on = false
	if chans.has(LOBBY) and chans[LOBBY].track == null:
		_leave(LOBBY)


func _on_lobby(ev: String, pl: Dictionary) -> void:
	match ev:
		"presence_state":
			rooms = {}
			for k in pl:
				_lobby_add(str(k), pl[k])
		"presence_diff":
			for k in pl.get("leaves", {}):
				if not pl.get("joins", {}).has(k):
					rooms.erase(str(k))
			for k in pl.get("joins", {}):
				_lobby_add(str(k), pl.joins[k])
	changed.emit()


func _lobby_add(k: String, v) -> void:
	if not (v is Dictionary) or v.get("metas", []).is_empty():
		return
	var mt: Dictionary = v.metas[-1]
	if int(mt.get("v", 0)) != VERSION or str(mt.get("id", "")) == "":
		return
	rooms[k] = {"id": str(mt.id).left(6), "nm": str(mt.get("nm", "Raum")).left(24), "h": str(mt.get("h", "?")).left(16),
		"m": str(mt.get("m", "brawl")), "n": clampi(int(mt.get("n", 1)), 1, MAX_PLAYERS), "s": str(mt.get("s", "lobby"))}


func _publish_lobby() -> void:
	if not is_host() or topic == "":
		return
	if cfg.get("p", false):
		if chans.has(LOBBY) and chans[LOBBY].track != null:
			_track(LOBBY, {})
			_send({"topic": LOBBY, "event": "presence", "ref": _next(), "join_ref": chans[LOBBY].ref, "payload": {"type": "presence", "event": "untrack", "payload": {}}})
			chans[LOBBY].track = null
		return
	var meta := {"v": VERSION, "id": room_code, "nm": cfg.nm, "h": my_name, "m": cfg.mode, "n": members.size() + 1 + int(cfg.cpus), "s": "kampf" if in_match else "lobby"}
	if not chans.has(LOBBY):
		_join(LOBBY, meta)
	elif chans[LOBBY].track == null or JSON.stringify(chans[LOBBY].track) != JSON.stringify(meta):
		_track(LOBBY, meta)


# ------------------------------------------------------------------ Räume

static func new_code() -> String:
	return _rand(5, "ABCDEFGHJKMNPQRSTUVWXYZ23456789")


func create_room(private := false) -> void:
	cfg = {"mode": "brawl", "rules": "percent", "stage": "random", "stocks": 3, "items": true, "cpus": 0, "time": 0, "nm": my_name + "s Raum", "p": private}
	_enter(new_code())


func join_room(code: String) -> void:
	_enter(code.strip_edges().to_upper().left(5))


func _enter(code: String) -> void:
	leave()
	room_code = code
	topic = "realtime:cb-room-" + code
	members = {}
	host_uid = ""
	in_match = false
	chat_log = []
	me = {"r": false, "j": Time.get_unix_time_from_system(), "pid": 2 + randi() % 2000000000}
	_join(topic, _meta())
	changed.emit()


func leave() -> void:
	if topic != "":
		_leave(topic)
	if chans.has(LOBBY) and chans[LOBBY].track != null:
		_leave(LOBBY)
		if lobby_on:
			_join(LOBBY, null)
	topic = ""
	room_code = ""
	members = {}
	host_uid = ""
	in_match = false
	_close_rtc()
	changed.emit()


func in_room() -> bool:
	return topic != ""


func _meta() -> Dictionary:
	return {"n": my_name, "c": my_char, "r": me.r, "j": me.j, "pid": me.pid, "v": VERSION}


func _refresh_meta() -> void:
	if topic != "":
		_track(topic, _meta())


func set_ready(r: bool) -> void:
	me.r = r
	_refresh_meta()
	changed.emit()


func is_host() -> bool:
	return topic != "" and host_uid == uid


func _host_check() -> void:
	var best := uid
	var bj: float = me.j
	for k in members:
		var j: float = float(members[k].get("j", 0.0))
		if j < bj or (j == bj and str(k) < best):
			bj = j
			best = str(k)
	if best != host_uid:
		host_uid = best
		_setup_rtc()
		changed.emit()


func _on_room(ev: String, pl: Dictionary) -> void:
	match ev:
		"presence_state":
			members = {}
			for k in pl:
				_member(str(k), pl[k])
			_host_check()
		"presence_diff":
			for k in pl.get("leaves", {}):
				if not pl.get("joins", {}).has(k) and members.has(str(k)):
					note.emit("%s hat den Raum verlassen" % members[str(k)].n)
					members.erase(str(k))
			for k in pl.get("joins", {}):
				_member(str(k), pl.joins[k])
			_host_check()
		"broadcast":
			var e := str(pl.get("event", ""))
			var p = pl.get("payload", {})
			if p is Dictionary:
				_on_bc(e, p)
	changed.emit()


func _member(k: String, v) -> void:
	if k == uid or not (v is Dictionary) or v.get("metas", []).is_empty():
		return
	var mt: Dictionary = v.metas[-1]
	var new := not members.has(k)
	members[k] = {"n": str(mt.get("n", "?")).left(16), "c": clampi(int(mt.get("c", 0)), 0, Game.characters.size() - 1),
		"r": bool(mt.get("r", false)), "j": float(mt.get("j", 0.0)), "pid": int(mt.get("pid", 0))}
	if new:
		note.emit("%s ist da" % members[k].n)


func _on_bc(e: String, p: Dictionary) -> void:
	var from := str(p.get("i", ""))
	match e:
		"cfg":
			if from == host_uid and p.get("c") is Dictionary:
				cfg = p.c
				_ok_list = p.get("ok", [])
		"sig":
			if str(p.get("to", "")) == uid:
				_on_signal(from, p)
		"go":
			if from == host_uid:
				in_match = true
				go.emit(p.get("seats", []), p.get("c", cfg))
		"back":
			if from == host_uid:
				in_match = false
				back_to_room.emit()
		"chat":
			chat_log.append({"n": members.get(from, {}).get("n", "?"), "m": str(p.get("m", "")).left(80)})
			if chat_log.size() > 8:
				chat_log.pop_front()


var _ok_list: Array = []


func set_cfg(key: String, val) -> void:
	if is_host():
		cfg[key] = val
		_cfg_t = 0.0
		changed.emit()


func send_chat(m: String) -> void:
	_bc("chat", {"m": m.left(80)})
	chat_log.append({"n": my_name, "m": m.left(80)})


## Wer ist bereit / verbunden
func all_ready() -> bool:
	for k in members:
		if not members[k].r:
			return false
	return true


func connected_pids() -> Array:
	var arr := []
	if rtc == null:
		return arr
	for pid in pcs:
		var pdat := rtc.get_peer(pid) if rtc.has_peer(pid) else {}
		if pdat.get("connected", false):
			arr.append(pid)
	return arr


func member_connected(k: String) -> bool:
	if k == host_uid:
		return host_uid != uid and _host_link_ok()
	var pid: int = members.get(k, {}).get("pid", 0)
	if is_host():
		return pid in connected_pids()
	return pid in _ok_list


func _host_link_ok() -> bool:
	if rtc == null or not rtc.has_peer(1):
		return false
	return rtc.get_peer(1).get("connected", false)


func can_start() -> String:
	if not is_host():
		return "Nur der Host kann starten"
	if members.size() + int(cfg.cpus) < 1:
		return "Mindestens 2 Kämpfer (oder CPUs dazu)"
	if not all_ready():
		return "Noch nicht alle bereit"
	for k in members:
		if not member_connected(k):
			return "Verbinde mit %s …" % members[k].n
	return ""


func host_start() -> void:
	if can_start() != "":
		return
	var seats := [{"uid": uid, "pid": 1, "c": my_char, "n": my_name}]
	var keys := members.keys()
	keys.sort_custom(func(a, b): return members[a].j < members[b].j)
	for k in keys:
		seats.append({"uid": k, "pid": members[k].pid, "c": members[k].c, "n": members[k].n})
	var used := []
	for s in seats:
		used.append(s.c)
	for i in int(cfg.cpus):
		if seats.size() >= MAX_PLAYERS:
			break
		var c := randi() % Game.characters.size()
		var tries := 0
		while c in used and tries < 40:
			c = randi() % Game.characters.size()
			tries += 1
		used.append(c)
		seats.append({"uid": "cpu", "pid": 0, "c": c, "n": "CPU", "cpu": true})
	in_match = true
	_bc("go", {"seats": seats, "c": cfg})
	_publish_lobby()
	go.emit(seats, cfg)


func host_back() -> void:
	in_match = false
	_bc("back", {})
	set_ready(false)
	back_to_room.emit()


# ------------------------------------------------------------------ WebRTC

func _close_rtc() -> void:
	if rtc:
		rtc.close()
	rtc = null
	pcs = {}
	pid_uid = {}
	_rtc_host = ""
	_pending_ice = {}


func _setup_rtc() -> void:
	if host_uid == "" or host_uid == _rtc_host:
		return
	_close_rtc()
	_rtc_host = host_uid
	rtc = WebRTCMultiplayerPeer.new()
	if is_host():
		rtc.create_server()
	else:
		rtc.create_client(me.pid)
		var pc := _new_pc(1, host_uid)
		rtc.add_peer(pc, 1)
		pc.create_offer()


func _new_pc(pid: int, to_uid: String) -> WebRTCPeerConnection:
	var pc := WebRTCPeerConnection.new()
	pc.initialize(ICE)
	pc.session_description_created.connect(func(type: String, sdp: String):
		pc.set_local_description(type, sdp)
		_bc("sig", {"to": to_uid, "k": type, "sdp": sdp, "pid": me.pid if not is_host() else 1}))
	pc.ice_candidate_created.connect(func(mid: String, index: int, cand: String):
		_bc("sig", {"to": to_uid, "k": "ice", "mid": mid, "ix": index, "c": cand, "pid": me.pid if not is_host() else 1}))
	pcs[pid] = pc
	pid_uid[pid] = to_uid
	return pc


func _on_signal(from: String, p: Dictionary) -> void:
	if rtc == null:
		return
	var k := str(p.get("k", ""))
	if is_host():
		var pid := int(p.get("pid", 0))
		if pid < 2:
			return
		if k == "offer":
			if pcs.has(pid):
				rtc.remove_peer(pid)
				pcs.erase(pid)
			var pc := _new_pc(pid, from)
			rtc.add_peer(pc, pid)
			pc.set_remote_description("offer", str(p.sdp))
			for c in _pending_ice.get(pid, []):
				pc.add_ice_candidate(c[0], c[1], c[2])
			_pending_ice.erase(pid)
		elif k == "ice":
			if pcs.has(pid):
				pcs[pid].add_ice_candidate(str(p.mid), int(p.ix), str(p.c))
			else:
				if not _pending_ice.has(pid):
					_pending_ice[pid] = []
				_pending_ice[pid].append([str(p.mid), int(p.ix), str(p.c)])
	else:
		if from != host_uid or not pcs.has(1):
			return
		if k == "answer":
			pcs[1].set_remote_description("answer", str(p.sdp))
		elif k == "ice":
			pcs[1].add_ice_candidate(str(p.mid), int(p.ix), str(p.c))


var _retry_rtc := 0.0


func _check_rtc() -> void:
	# Client: hängt die Verbindung zu lange, neu versuchen
	if not is_host() and rtc and topic != "" and not _host_link_ok():
		_retry_rtc += get_process_delta_time()
		if _retry_rtc > 10.0:
			_retry_rtc = 0.0
			_rtc_host = ""
			_setup_rtc()
	else:
		_retry_rtc = 0.0


## Pakete im Kampf
func send_packet(bytes: PackedByteArray, to_pid: int, reliable: bool) -> void:
	if rtc == null:
		return
	rtc.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	rtc.set_target_peer(to_pid)
	rtc.put_packet(bytes)


func read_packets() -> Array:
	var out := []
	if rtc == null:
		return out
	while rtc.get_available_packet_count() > 0:
		var from := rtc.get_packet_peer()
		out.append([from, rtc.get_packet()])
	return out


func peer_alive(pid: int) -> bool:
	if rtc == null or not rtc.has_peer(pid):
		return false
	return rtc.get_peer(pid).get("connected", false)
