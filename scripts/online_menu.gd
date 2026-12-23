extends Node2D
## Online-Bildschirm: Name, Raumliste, Raum erstellen / mit Code beitreten, Raum mit Charakterwahl, Bereit und Start.

var t := 0.0
var sel := 0
var ui: CanvasLayer
var name_edit: LineEdit
var code_edit: LineEdit
var notes: Array = []
var hsel := 0           # Host-Einstellungen: Zeile


func setup(_args: Dictionary) -> void:
	pass


func _ready() -> void:
	Game.play_music("menu")
	ui = CanvasLayer.new()
	ui.layer = 4
	add_child(ui)
	name_edit = _edit(Vector2(930, 30), Vector2(320, 44), Online.my_name, 16)
	name_edit.text_submitted.connect(func(s): Online.set_player_name(s); name_edit.release_focus())
	name_edit.focus_exited.connect(func(): Online.set_player_name(name_edit.text))
	code_edit = _edit(Vector2(80, 362), Vector2(200, 50), "", 5)
	code_edit.placeholder_text = "CODE"
	code_edit.text_submitted.connect(func(s): _join_code())
	Online.note.connect(_on_note)
	Online.go.connect(_on_go)
	Online.lobby_open()
	if not Online.in_room():
		sel = 0


func _exit_tree() -> void:
	if Online.note.is_connected(_on_note):
		Online.note.disconnect(_on_note)
	if Online.go.is_connected(_on_go):
		Online.go.disconnect(_on_go)


func _edit(pos: Vector2, size: Vector2, txt: String, maxlen: int) -> LineEdit:
	var e := LineEdit.new()
	e.position = pos
	e.size = size
	e.text = txt
	e.max_length = maxlen
	e.add_theme_font_override("font", Game.font)
	e.add_theme_font_size_override("font_size", 28)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.04, 0.16, 0.95)
	sb.border_color = Color(1, 0.7, 0.2)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12
	e.add_theme_stylebox_override("normal", sb)
	e.add_theme_stylebox_override("focus", sb)
	ui.add_child(e)
	return e


func _on_note(m: String) -> void:
	notes.append({"m": m, "t": 5.0})
	if notes.size() > 4:
		notes.pop_front()


func _on_go(seats: Array, cfg: Dictionary) -> void:
	var players := []
	var team_mode: bool = cfg.get("mode", "brawl") == "team"
	for i in seats.size():
		var s: Dictionary = seats[i]
		var me: bool = str(s.get("uid", "")) == Online.uid
		var cpu: bool = s.get("cpu", false)
		players.append({"char": int(s.c), "team": (i % 2) if team_mode else i, "pid": int(s.get("pid", 0)), "me": me,
			"device": "local" if me else ("cpu" if cpu else "net"), "cpu": cpu, "level": 3, "name": str(s.get("n", ""))})
	Game.settings.stocks = int(cfg.get("stocks", 3))
	Game.settings.items = bool(cfg.get("items", true))
	Game.settings.time = int(cfg.get("time", 0))
	Game.settings.rules = str(cfg.get("rules", "percent"))
	var stg: String = str(cfg.get("stage", "random"))
	if not stg in Game.STAGES:
		stg = Game.STAGES[0]
	Game.match = {"mode": cfg.get("mode", "brawl"), "players": players, "stage": stg,
		"net": "host" if Online.is_host() else "client"}
	Game.goto("vs")


# ------------------------------------------------------------------ Eingabe

func _lobby_items() -> Array:
	var arr := [["create", "RAUM ERSTELLEN"], ["create_p", "PRIVATEN RAUM ERSTELLEN"], ["code", "MIT CODE BEITRETEN"], ["back", "ZURÜCK"]]
	var keys := Online.rooms.keys()
	keys.sort()
	for k in keys:
		arr.append(["room:" + str(Online.rooms[k].id), ""])
	return arr


func _host_rows() -> Array:
	var c: Dictionary = Online.cfg
	return [
		["Modus", Game.MODE_NAMES.get(c.mode, "Brawl")],
		["Regeln", "Prozent (Smash)" if c.get("rules", "percent") == "percent" else "Lebensbalken"],
		["Arena", "Abstimmung" if c.stage == "vote" else Game.STAGE_NAMES.get(c.stage, "Zufall")],
		["Leben", str(c.stocks)],
		["Zeitlimit", "aus" if int(c.time) == 0 else "%d s" % int(c.time)],
		["Items", "an" if c.items else "aus"],
		["CPUs dazu", str(c.cpus)],
		["Sichtbar", "privat (nur Code)" if c.get("p", false) else "öffentlich"],
	] + ([["Dein Arena-Wunsch", _wish_name(Online.my_wish)]] if c.stage == "vote" else [])


func _wish_name(w: String) -> String:
	return "egal" if w == "random" else str(Game.STAGE_NAMES.get(w, w))


func _wish_step(d: int) -> void:
	var st: Array = ["random"] + Game.STAGES
	Online.set_wish(st[wrapi(st.find(Online.my_wish) + d, 0, st.size())])
	Game.play_sfx("move", -8.0)


func _host_change(i: int, d: int) -> void:
	var c: Dictionary = Online.cfg
	match i:
		0:
			var ms := ["brawl", "team", "koth", "potato", "coins", "boss"]
			Online.set_cfg("mode", ms[wrapi(ms.find(c.mode) + d, 0, ms.size())])
		1: Online.set_cfg("rules", "hp" if c.get("rules", "percent") == "percent" else "percent")
		2:
			var st: Array = ["vote", "random"] + Game.STAGES
			Online.set_cfg("stage", st[wrapi(st.find(c.stage) + d, 0, st.size())])
		3: Online.set_cfg("stocks", clampi(int(c.stocks) + d, 1, 9))
		4:
			var opts := [0, 60, 120, 180, 300]
			Online.set_cfg("time", opts[wrapi(opts.find(int(c.time)) + d, 0, opts.size())])
		5: Online.set_cfg("items", not c.items)
		6: Online.set_cfg("cpus", clampi(int(c.cpus) + d, 0, Online.MAX_PLAYERS - 1 - Online.members.size()))
		7: Online.set_cfg("p", not c.get("p", false))
		8: _wish_step(d)
	Game.play_sfx("move", -6.0)


func _process(delta: float) -> void:
	t += delta
	for n in notes:
		n.t -= delta
	notes = notes.filter(func(n): return n.t > 0.0)
	var typing := name_edit.has_focus() or code_edit.has_focus()
	code_edit.visible = not Online.in_room()
	var m = Game.menu_ctrl
	if typing:
		if Input.is_physical_key_pressed(KEY_ESCAPE):
			name_edit.release_focus()
			code_edit.release_focus()
		queue_redraw()
		return
	if not Online.in_room():
		var items := _lobby_items()
		if m.nav.y != 0:
			sel = wrapi(sel + m.nav.y, 0, items.size())
			Game.play_sfx("move", -8.0)
		if m.accept:
			_lobby_pick(items[sel][0])
		if m.back:
			_leave_screen()
	else:
		var n := Game.characters.size()
		if not Online.me.r and m.nav.x != 0 and not Online.is_host():
			Online.set_char(wrapi(Online.my_char + m.nav.x, 0, n))
			Game.play_sfx("move", -8.0)
		if not Online.is_host() and m.nav.y != 0 and Online.cfg.get("stage", "") == "vote":
			_wish_step(m.nav.y)
		if Online.is_host():
			# Host: oben/unten wählt Zeile (0 = Charakter), links/rechts ändert
			if m.nav.y != 0:
				hsel = wrapi(hsel + m.nav.y, 0, _host_rows().size() + 1)
				Game.play_sfx("move", -8.0)
			if m.nav.x != 0:
				if hsel == 0:
					Online.set_char(wrapi(Online.my_char + m.nav.x, 0, n))
				else:
					_host_change(hsel - 1, m.nav.x)
			if m.accept:
				if Online.can_start() == "":
					Game.play_sfx("gong", -4.0)
					Online.host_start()
				else:
					Game.play_sfx("select", -6.0)
		elif m.accept:
			Online.set_ready(not Online.me.r)
			Game.play_sfx("confirm" if Online.me.r else "select", -6.0)
		if m.back:
			Online.leave()
			Game.play_sfx("select", -6.0)
	queue_redraw()


func _lobby_pick(id: String) -> void:
	Game.play_sfx("confirm", -6.0)
	match id:
		"create":
			Online.create_room(false)
			hsel = 0
		"create_p":
			Online.create_room(true)
			hsel = 0
		"code":
			if code_edit.text.strip_edges().length() == 5:
				_join_code()
			else:
				code_edit.grab_focus()
		"back":
			_leave_screen()
		_:
			if id.begins_with("room:"):
				Online.join_room(id.substr(5))


func _join_code() -> void:
	var c := code_edit.text.strip_edges().to_upper()
	if c.length() == 5:
		Online.join_room(c)
	code_edit.release_focus()


func _leave_screen() -> void:
	Online.lobby_close()
	Online.leave()
	Game.goto("menu")


func _unhandled_input(event: InputEvent) -> void:
	if not ((event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed):
		return
	var p: Vector2 = event.position
	if not Online.in_room():
		var items := _lobby_items()
		for i in items.size():
			if _lobby_rect(i).has_point(p):
				sel = i
				_lobby_pick(items[i][0])
				return
		return
	# im Raum
	if Rect2(40, 640, 220, 56).has_point(p):
		Online.leave()
		return
	if Rect2(300, 300, 60, 60).has_point(p):
		Online.set_char(wrapi(Online.my_char - 1, 0, Game.characters.size()))
	elif Rect2(560, 300, 60, 60).has_point(p):
		Online.set_char(wrapi(Online.my_char + 1, 0, Game.characters.size()))
	elif _main_btn_rect().has_point(p):
		if Online.is_host():
			if Online.can_start() == "":
				Online.host_start()
		else:
			Online.set_ready(not Online.me.r)
	elif not Online.is_host() and Online.cfg.get("stage", "") == "vote" and Rect2(820, 150 + 8 * 56, 420, 48).has_point(p):
		_wish_step(1)
	elif Online.is_host():
		var rows := _host_rows()
		for i in rows.size():
			if Rect2(820, 150 + i * 56, 420, 48).has_point(p):
				hsel = i + 1
				_host_change(i, 1)


func _lobby_rect(i: int) -> Rect2:
	if i < 4:
		return Rect2(80, 150 + i * 70 + (90 if i == 3 else 0), 420, 56)
	return Rect2(560, 150 + (i - 4) * 64, 660, 56)


func _main_btn_rect() -> Rect2:
	return Rect2(300, 640, 320, 56)


# ------------------------------------------------------------------ Zeichnen

func _draw() -> void:
	Game.blue_bg(self, t)
	Game.text(self, Vector2(40, 74), "ONLINE", 72, Color(1, 0.75, 0.2), HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	var st: String = {"aus": "nicht verbunden", "verbinde": "verbinde …", "online": "online", "fehler": "keine Verbindung – versuche erneut"}.get(Online.status, Online.status)
	var stc := Color(0.4, 1, 0.5) if Online.status == "online" else Color(1, 0.7, 0.3)
	Game.text(self, Vector2(290, 70), st.to_upper(), 26, stc, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
	Game.text(self, Vector2(930, 24), "DEIN NAME", 18, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
	if not Online.in_room():
		_draw_lobby()
	else:
		_draw_room()
	for i in notes.size():
		Game.text(self, Vector2(0, 120 + i * 26), notes[i].m, 22, Color(1, 1, 1, clampf(notes[i].t, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_RIGHT, Game.W - 40, 4)


func _btn(r: Rect2, label: String, on: bool, col := Color(1, 0.55, 0.15)) -> void:
	Game.rrect(self, r, col if on else Color(0.04, 0.05, 0.2, 0.88), 14)
	Game.text(self, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 12), label, 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 6)


func _draw_lobby() -> void:
	var items := _lobby_items()
	for i in 4:
		_btn(_lobby_rect(i), items[i][1], i == sel)
	Game.text(self, Vector2(295, 396), "< Code hier eintippen", 20, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
	Game.rrect(self, Rect2(540, 110, 700, 560), Color(0.02, 0.03, 0.14, 0.7), 18)
	Game.text(self, Vector2(560, 140), "OFFENE RÄUME", 30, Color(1, 0.8, 0.3), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
	if items.size() == 4:
		Game.text(self, Vector2(560, 210), "Gerade keine offenen Räume. Erstell einen!", 26, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
	var keys := Online.rooms.keys()
	keys.sort()
	for j in keys.size():
		var r: Dictionary = Online.rooms[keys[j]]
		var rect := _lobby_rect(4 + j)
		var on := sel == 4 + j
		Game.rrect(self, rect, Color(1, 0.55, 0.15, 0.95) if on else Color(0.06, 0.08, 0.28, 0.9), 12)
		Game.text(self, rect.position + Vector2(16, 38), str(r.nm).to_upper(), 28, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 330, 5)
		var info := "%s · %d/8 · %s" % ["TEAM" if r.m == "team" else "BRAWL", r.n, "LÄUFT" if r.s == "kampf" else "WARTET"]
		Game.text(self, rect.position + Vector2(350, 38), info, 22, Color(1, 0.9, 0.6), HORIZONTAL_ALIGNMENT_RIGHT, 290, 4)
	Game.text(self, Vector2(0, Game.H - 16), "Hoch/Runter wählen · Enter/A bestätigen · Esc/B zurück · Name oben rechts anklicken zum Ändern", 20, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 4)


func _draw_room() -> void:
	var host := Online.is_host()
	Game.rrect(self, Rect2(40, 100, 250, 60), Color(0.02, 0.03, 0.14, 0.8), 12)
	Game.text(self, Vector2(40, 142), "CODE: " + Online.room_code, 34, Color(1, 0.85, 0.3), HORIZONTAL_ALIGNMENT_CENTER, 250, 6)
	# Spielerliste
	var list := [{"n": Online.my_name, "c": Online.my_char, "r": Online.me.r, "me": true, "host": host, "ok": true}]
	var keys := Online.members.keys()
	keys.sort_custom(func(a, b): return Online.members[a].j < Online.members[b].j)
	for k in keys:
		var mm: Dictionary = Online.members[k]
		list.append({"n": mm.n, "c": mm.c, "r": mm.r, "me": false, "host": k == Online.host_uid, "ok": Online.member_connected(k)})
	for i in int(Online.cfg.cpus):
		list.append({"n": "CPU", "c": -1, "r": true, "me": false, "host": false, "ok": true})
	for i in list.size():
		var e: Dictionary = list[i]
		var y := 176.0 + i * 52.0
		Game.rrect(self, Rect2(40, y, 250, 46), Color(0.04, 0.05, 0.2, 0.85) if not e.me else Color(0.25, 0.15, 0.05, 0.9), 10)
		if e.c >= 0:
			draw_texture_rect(Game.portraits[e.c], Rect2(44, y + 3, 40, 40), false)
		var tag := ("* " if e.host else "") + str(e.n)
		Game.text(self, Vector2(92, y + 32), tag, 22, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 150, 4)
		var stx := "HOST" if e.host else ("BEREIT" if e.r else "wählt")
		if not e.me and not e.host and not e.ok and e.c >= 0:
			stx = "verbinde"
		Game.text(self, Vector2(40, y + 32), stx, 16, Color(0.5, 1, 0.5) if e.r or e.host else Color(1, 0.8, 0.4), HORIZONTAL_ALIGNMENT_RIGHT, 242, 3)
	# Eigener Kämpfer
	var c: Dictionary = Game.characters[Online.my_char]
	var b: Texture2D = Game.portraits[Online.my_char]
	var h := 300.0
	var w := h * b.get_width() / b.get_height()
	draw_texture_rect(b, Rect2(460 - w * 0.5, 150, w, h), false)
	var arrow_on := host and hsel == 0
	_btn(Rect2(300, 300, 60, 60), "<", arrow_on)
	_btn(Rect2(560, 300, 60, 60), ">", arrow_on)
	Game.text(self, Vector2(300, 490), str(c.name).to_upper(), 40, Color(1, 0.8, 0.2), HORIZONTAL_ALIGNMENT_CENTER, 320, 7)
	var sp: Dictionary = c.get("specials", {})
	Game.text(self, Vector2(300, 524), "%s · %s · %s" % [sp.get("n", {}).get("name", ""), sp.get("f", {}).get("name", ""), sp.get("b", {}).get("name", "")], 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 320, 4)
	Game.text(self, Vector2(300, 550), "SUPER: " + str(c.get("super", {}).get("name", "")), 18, Color(1, 0.85, 0.5), HORIZONTAL_ALIGNMENT_CENTER, 320, 4)
	# Host-Einstellungen / Anzeige für Gäste
	var rows := _host_rows()
	Game.text(self, Vector2(820, 140), "EINSTELLUNGEN" + ("" if host else " (vom Host)"), 26, Color(1, 0.8, 0.3), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
	for i in rows.size():
		var r := Rect2(820, 150 + i * 56, 420, 48)
		var on := host and hsel == i + 1
		Game.rrect(self, r, Color(1, 0.55, 0.15, 0.95) if on else Color(0.04, 0.05, 0.2, 0.85), 10)
		Game.text(self, r.position + Vector2(14, 34), rows[i][0], 24, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		Game.text(self, r.position + Vector2(0, 34), rows[i][1], 24, Color(1, 0.9, 0.55), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 14, 4)
	# Knöpfe
	_btn(Rect2(40, 640, 220, 56), "VERLASSEN", false)
	var mr := _main_btn_rect()
	if host:
		var why := Online.can_start()
		_btn(mr, "START!" if why == "" else "START", why == "", Color(0.25, 0.75, 0.3))
		if why != "":
			Game.text(self, Vector2(mr.position.x, mr.position.y - 12), why, 20, Color(1, 0.85, 0.5), HORIZONTAL_ALIGNMENT_CENTER, mr.size.x, 4)
	else:
		_btn(mr, "BEREIT!" if Online.me.r else "BEREIT?", Online.me.r, Color(0.25, 0.75, 0.3))
	var help := "Host: Hoch/Runter Zeile · Links/Rechts ändern · Enter startet" if host else "Links/Rechts: Kämpfer · Enter/A: Bereit · Esc/B: Raum verlassen"
	if not host and Online.cfg.get("stage", "") == "vote":
		help = "Links/Rechts: Kämpfer · Hoch/Runter: Arena-Wunsch · Enter/A: Bereit"
	Game.text(self, Vector2(640, 690), help, 18, Color(1, 1, 1, 0.65), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
