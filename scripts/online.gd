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
const VERSION := 7
const MAX_PLAYERS := 8
const ICE := {"iceServers": [{"urls": ["stun:stun.l.google.com:19302", "stun:stun1.l.google.com:19302", "stun:stun.cloudflare.com:3478"]}]}

var ws := WebSocketPeer.new()
var status := "aus"           # aus, verbinde, online, fehler
var uid := ""
var my_name := ""
var my_char := 0
var my_wish := "random"       # Arena-Wunsch für die Abstimmung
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


func set_wish(w: String) -> void:
	my_wish = w
	_st_t = minf(_st_t, 0.15)


## Arena für das Match festlegen (Host): Zufall oder Abstimmung auflösen
func resolve_stage() -> String:
	var st := str(cfg.get("stage", "random"))
	if st == "vote":
		var wishes := []
		if my_wish in Game.STAGES:
			wishes.append(my_wish)
		for k in members:
			var w := str(members[k].get("w", "random"))
			if w in Game.STAGES:
				wishes.append(w)
		return wishes[randi() % wishes.size()] if wishes.size() > 0 else Game.STAGES[randi() % Game.STAGES.size()]
	if st == "random" or not st in Game.STAGES:
		return Game.STAGES[randi() % Game.STAGES.size()]
	return st


func set_char(c: int) -> void:
	my_char = c
	_save()
	_st_t = minf(_st_t, 0.15)   # gebündelt senden, auch beim schnellen Durchblättern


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


## Presence nur für langsam wechselnde Daten: Supabase erlaubt pro Kanal höchstens 5 Presence-Updates in 30 s
## und schließt sonst den Kanal (ClientPresenceRateLimitReached) – genau das hat Online-Gegner „rausfliegen“ lassen.
## Darum: höchstens 3 Updates je 30 s, alles Weitere wird zurückgehalten und später gesendet.
var _track_log := {}      # Kanal -> Zeitpunkte der letzten Presence-Updates
var _track_wait := {}     # Kanal -> zurückgehaltenes Meta


func _track(tp: String, meta: Dictionary) -> void:
	if not chans.has(tp):
		return
	chans[tp].track = meta
	if not chans[tp].ok:
		return
	var log: Array = _track_log.get(tp, [])
	log = log.filter(func(x): return t - x < 31.0)
	if log.size() >= 3:
		_track_wait[tp] = meta
		_track_log[tp] = log
		return
	log.append(t)
	_track_log[tp] = log
	_track_wait.erase(tp)
	_send({"topic": tp, "event": "presence", "ref": _next(), "join_ref": chans[tp].ref,
		"payload": {"type": "presence", "event": "track", "payload": meta}})


func _flush_tracks() -> void:
	for tp in _track_wait.keys():
		if not chans.has(tp):
			_track_wait.erase(tp)
			continue
		var log: Array = _track_log.get(tp, [])
		if log.filter(func(x): return t - x < 31.0).size() < 3:
			_track(tp, _track_wait[tp])


func _bc(ev: String, payload: Dictionary) -> void:
	_bc_to(topic, ev, payload)


func _bc_to(tp: String, ev: String, payload: Dictionary) -> void:
	if tp == "" or not chans.has(tp) or not chans[tp].ok:
		return
	payload["i"] = uid
	_send({"topic": tp, "event": "broadcast", "payload": {"type": "broadcast", "event": ev, "payload": payload},
		"ref": _next(), "join_ref": chans[tp].ref})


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
	_flush_tracks()
	# Eigener Zustand (Kämpfer, Bereit) per Broadcast, regelmäßig wiederholt für Neue im Raum
	if topic != "" and chans.has(topic) and chans[topic].ok:
		_st_t -= dt
		if _st_t <= 0.0:
			_st_t = 2.0
			_bc("st", {"c": my_char, "r": me.r, "w": my_wish})
	if topic != "" and is_host() and chans.has(topic) and chans[topic].ok and not in_match:
		_cfg_t -= dt
		if _cfg_t <= 0.0:
			_cfg_t = 3.0
			_bc("cfg", {"c": cfg, "ok": connected_pids()})
	if topic != "" and is_host():
		_lobby_t -= dt
		if _lobby_t <= 0.0:
			_lobby_t = 3.0
			_publish_lobby()
	# Raumliste: Räume, die sich nicht mehr melden, verschwinden
	if lobby_on and not rooms.is_empty():
		var gone := []
		for k in rooms:
			if t - float(rooms[k].get("seen", t)) > 9.0:
				gone.append(k)
		if not gone.is_empty():
			for k in gone:
				rooms.erase(k)
			changed.emit()


var _cfg_t := 0.0
var _st_t := 0.0
var _lobby_t := 0.0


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
	# Kanal vom Server geschlossen (z. B. Limit erreicht) -> sauber neu beitreten
	if (ev == "phx_close" or ev == "phx_error" or (ev == "system" and str(pl.get("status", "")) == "error")) and chans.has(tp):
		chans[tp].ref = ""
		chans[tp].ok = false
		_track_log.erase(tp)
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
	if chans.has(LOBBY) and not (topic != "" and is_host()):
		_leave(LOBBY)


## Raumliste läuft komplett über Broadcast (Hosts melden ihren Raum alle 3 s), nicht über Presence
func _on_lobby(ev: String, pl: Dictionary) -> void:
	if ev != "broadcast":
		return
	var e := str(pl.get("event", ""))
	var mt = pl.get("payload", {})
	if not (mt is Dictionary):
		return
	var k := str(mt.get("i", ""))
	if k == "" or k == uid:
		return
	if e == "gone":
		rooms.erase(k)
		changed.emit()
	elif e == "room":
		if int(mt.get("v", 0)) != VERSION or str(mt.get("id", "")) == "":
			return
		rooms[k] = {"id": str(mt.id).left(6), "nm": str(mt.get("nm", "Raum")).left(24), "h": str(mt.get("h", "?")).left(16),
			"m": str(mt.get("m", "brawl")), "n": clampi(int(mt.get("n", 1)), 1, MAX_PLAYERS), "s": str(mt.get("s", "lobby")), "seen": t}
		changed.emit()


var _lobby_listed := false


func _publish_lobby() -> void:
	if not is_host() or topic == "":
		return
	if not chans.has(LOBBY):
		_join(LOBBY, null)
		_lobby_t = 0.5
		return
	if cfg.get("p", false):
		if _lobby_listed:
			_bc_to(LOBBY, "gone", {})
			_lobby_listed = false
		return
	var meta := {"v": VERSION, "id": room_code, "nm": cfg.nm, "h": my_name, "m": cfg.mode, "n": members.size() + 1 + int(cfg.cpus), "s": "kampf" if in_match else "lobby"}
	_bc_to(LOBBY, "room", meta)
	_lobby_listed = chans[LOBBY].ok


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
	if _lobby_listed and chans.has(LOBBY):
		_bc_to(LOBBY, "gone", {})
	_lobby_listed = false
	if topic != "":
		_leave(topic)
	if chans.has(LOBBY) and not lobby_on:
		_leave(LOBBY)
	topic = ""
	room_code = ""
	members = {}
	host_uid = ""
	in_match = false
	_close_rtc()
	changed.emit()


func in_room() -> bool:
	return topic != ""


## Presence enthält nur, was sich (fast) nie ändert; Kämpfer und Bereit-Status gehen per Broadcast („st“)
func _meta() -> Dictionary:
	return {"n": my_name, "j": me.j, "pid": me.pid, "v": VERSION}


func _refresh_meta() -> void:
	if topic != "" and chans.has(topic) and JSON.stringify(chans[topic].track) != JSON.stringify(_meta()):
		_track(topic, _meta())
	_send_state()


func _send_state() -> void:
	if topic != "":
		_bc("st", {"c": my_char, "r": me.r, "w": my_wish})
		_st_t = 2.0


func set_ready(r: bool) -> void:
	me.r = r
	_send_state()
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
	var old: Dictionary = members.get(k, {})
	members[k] = {"n": str(mt.get("n", "?")).left(16), "c": int(old.get("c", 0)),
		"r": bool(old.get("r", false)), "j": float(mt.get("j", 0.0)), "pid": int(mt.get("pid", 0))}
	if new:
		note.emit("%s ist da" % members[k].n)
		_st_t = minf(_st_t, 0.2)   # Neuling bekommt unseren Zustand gleich
		if is_host():
			_cfg_t = minf(_cfg_t, 0.2)


func _on_bc(e: String, p: Dictionary) -> void:
	var from := str(p.get("i", ""))
	_seen[from] = t
	match e:
		"pk":
			var myp: int = 1 if is_host() else int(me.get("pid", -1))
			if int(p.get("to", -1)) == myp:
				var raw := Marshalls.base64_to_raw(str(p.get("d", "")))
				if raw.size() > 0:
					_relay_in.append([int(p.get("fp", 0)), raw])
		"st":
			if members.has(from):
				members[from].c = clampi(int(p.get("c", 0)), 0, Game.characters.size() - 1)
				members[from].r = bool(p.get("r", false))
				var w := str(p.get("w", "random"))
				members[from].w = w if w in Game.STAGES else "random"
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
	for k in members:
		var pid := _pid_of(k)
		if pid > 1 and (_rtc_ok(pid) or is_relay(pid)):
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
	return _rtc_ok(1) or is_relay(1)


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
	var c2 := cfg.duplicate()
	c2.stage = resolve_stage()
	_bc("go", {"seats": seats, "c": c2})
	_publish_lobby()
	go.emit(seats, c2)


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


func _nortc() -> bool:
	if OS.has_feature("web"):
		var v = JavaScriptBridge.eval("(location.hostname === 'localhost' && location.search.indexOf('nortc') >= 0) ? 1 : 0", true)
		return v != null and int(v) == 1
	return "--nortc" in OS.get_cmdline_user_args()


func _setup_rtc() -> void:
	if host_uid == "" or host_uid == _rtc_host:
		return
	if _nortc():
		_close_rtc()
		_rtc_host = host_uid
		_rtc_since = t
		return
	_close_rtc()
	_rtc_host = host_uid
	_rtc_since = t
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

# ------------------------------------------------------------------ Relay über den Server (Rückfall, wenn WebRTC nicht klappt)
## Manche Netze (Firmen-WLAN, Handy-Netz) lassen keine direkte Verbindung zu. Dann laufen die Kampf-Pakete
## über den Realtime-Kanal (etwas langsamer, gedrosselt). Sobald WebRTC doch klappt, wird wieder direkt gesendet.
const RELAY_AFTER := 6.0          # so lange auf die direkte Verbindung warten
var _seen := {}                   # uid -> Zeit der letzten Nachricht im Raum
var _relay_in: Array = []         # empfangene Relay-Pakete [pid, bytes]
var _relay_sent := {}             # pid -> [Zeitfenster-Start, Anzahl]
var _rtc_since := 0.0
var ping_ms := -1                 # Rundlaufzeit zum Host (Client) in ms
var _ping_t := 0.0


func _pid_of(k: String) -> int:
	if k == host_uid:
		return 1
	return int(members.get(k, {}).get("pid", 0))


func _uid_of_pid(pid: int) -> String:
	if pid == 1:
		return host_uid
	for k in members:
		if int(members[k].get("pid", 0)) == pid:
			return k
	return ""


func _rtc_ok(pid: int) -> bool:
	return rtc != null and rtc.has_peer(pid) and rtc.get_peer(pid).get("connected", false)


## Läuft die Verbindung zu pid über den Server?
func is_relay(pid: int) -> bool:
	if _rtc_ok(pid) or topic == "":
		return false
	var k := _uid_of_pid(pid)
	return k != "" and t - _rtc_since > RELAY_AFTER and t - float(_seen.get(k, -99.0)) < 6.0


func link_label() -> String:
	if is_host():
		var r := 0
		for k in members:
			if is_relay(_pid_of(k)):
				r += 1
		return "" if r == 0 else "%d über Server" % r
	if _rtc_ok(1):
		return "direkt"
	return "über Server" if is_relay(1) else "verbinde …"


func _check_rtc() -> void:
	# Client: hängt die Verbindung zu lange, neu versuchen
	if not is_host() and rtc and topic != "" and not _rtc_ok(1):
		_retry_rtc += get_process_delta_time()
		if _retry_rtc > 10.0 and not is_relay(1):
			_retry_rtc = 0.0
			_rtc_host = ""
			_setup_rtc()
	else:
		_retry_rtc = 0.0


## Pakete im Kampf
func send_packet(bytes: PackedByteArray, to_pid: int, reliable: bool) -> void:
	if not _rtc_ok(to_pid) and is_relay(to_pid):
		# gedrosselt: höchstens 15 unzuverlässige Pakete pro Sekunde und Ziel
		var w: Array = _relay_sent.get(to_pid, [t, 0])
		if t - float(w[0]) >= 1.0:
			w = [t, 0]
		if not reliable and int(w[1]) >= 15:
			return
		w[1] = int(w[1]) + 1
		_relay_sent[to_pid] = w
		_bc("pk", {"to": to_pid, "fp": 1 if is_host() else me.pid, "d": Marshalls.raw_to_base64(bytes)})
		return
	if rtc == null:
		return
	rtc.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	rtc.set_target_peer(to_pid)
	rtc.put_packet(bytes)


func read_packets() -> Array:
	var out := _relay_in
	_relay_in = []
	if rtc != null:
		while rtc.get_available_packet_count() > 0:
			var from := rtc.get_packet_peer()
			out.append([from, rtc.get_packet()])
	# Ping-Pakete (9 = Anfrage, 10 = Antwort) hier abfangen
	var res := []
	for pk in out:
		var d: PackedByteArray = pk[1]
		if d.size() == 5 and d[0] == 9:
			var a := PackedByteArray([10])
			a.append_array(d.slice(1))
			send_packet(a, int(pk[0]), false)
		elif d.size() == 5 and d[0] == 10:
			var sent := d.decode_u32(1)
			ping_ms = int((Time.get_ticks_msec() & 0x7fffffff) - sent)
		else:
			res.append(pk)
	return res


## Client: jede Sekunde den Ping zum Host messen
func ping_tick(dt: float) -> void:
	_ping_t += dt
	if _ping_t >= 1.0 and not is_host() and topic != "":
		_ping_t = 0.0
		var b := PackedByteArray([9, 0, 0, 0, 0])
		b.encode_u32(1, Time.get_ticks_msec() & 0x7fffffff)
		send_packet(b, 1, false)


func peer_alive(pid: int) -> bool:
	return _rtc_ok(pid) or is_relay(pid)
