extends Node2D
## Charakterwahl für bis zu 8 Spieler. Beitreten mit der Bestätigen-Taste des eigenen Geräts.

const ControlsScript := preload("res://scripts/controls.gd")
const PCOL := [Color(1, 0.3, 0.25), Color(0.25, 0.6, 1), Color(0.3, 0.9, 0.35), Color(1, 0.85, 0.2),
	Color(1, 0.55, 0.15), Color(0.2, 0.95, 0.95), Color(1, 0.45, 0.85), Color(0.65, 0.45, 1)]
const COLS := 9
const TILE := 84.0
const GAP := 91.0
const GX := 24.0
const GY := 92.0
const MovesetScript := preload("res://scripts/moveset.gd")

var t := 0.0
var mode := "brawl"
var slots: Array = []
var keys_prev := {}
var pad_prev := {}
var max_players := 8
var start_ready := false


func setup(_args: Dictionary) -> void:
	pass


func _ready() -> void:
	mode = Game.match.get("mode", "brawl")
	max_players = {"brawl": 8, "team": 8, "street": 4, "arcade": 1, "training": 1, "boss": 7, "adventure": 4}.get(mode, 8)
	Game.play_music("menu")
	Game.announce("waehle")
	# Frühere Spieler übernehmen (z. B. nach "Charakterwahl" aus dem Match)
	for p in Game.match.get("players", []):
		if slots.size() >= max_players:
			break
		if p.get("cpu", false) and mode in ["arcade", "training"]:
			continue
		_add_slot(p.get("device", "cpu"), p.get("cpu", false), p.char)


func _n() -> int:
	return Game.characters.size()


func _tile_rect(i: int) -> Rect2:
	return Rect2(GX + (i % COLS) * GAP, GY + (i / COLS) * GAP, TILE, TILE)


func _add_slot(dev: String, cpu: bool, ch := -1) -> Dictionary:
	var c = ControlsScript.new()
	c.device = "cpu" if cpu else dev
	var s := {"device": dev, "cpu": cpu, "cursor": ch if ch >= 0 else randi() % _n(), "ready": cpu, "team": slots.size() % 2, "ctrl": c,
		"level": Game.settings.cpu_level, "nav_t": 0.0}
	if cpu and ch < 0:
		var used := []
		for o in slots:
			used.append(o.cursor)
		var tries := 0
		while s.cursor in used and tries < 50:
			s.cursor = randi() % _n()
			tries += 1
	slots.append(s)
	if not cpu:
		c.poll(0.0)
		c.clear()
	Game.play_sfx("confirm" if not cpu else "select", -4.0)
	return s


func _has_device(dev: String) -> bool:
	for s in slots:
		if s.device == dev and not s.cpu:
			return true
	return false


func _humans() -> Array:
	return slots.filter(func(s): return not s.cpu)


func _edge(name: String, now: bool) -> bool:
	var was: bool = keys_prev.get(name, false)
	keys_prev[name] = now
	return now and not was


func _process(delta: float) -> void:
	t += delta
	_join_checks()
	for s in slots:
		if s.cpu:
			continue
		var c = s.ctrl
		c.poll(delta)
		_slot_input(s, delta)
	if _humans().is_empty() and Game.menu_ctrl.back:
		Game.goto("menu")
	queue_redraw()


func _join_checks() -> void:
	if slots.size() >= max_players and not _humans().is_empty():
		return
	var C = ControlsScript
	# Tastatur
	var kb_any := _edge("kb", C._k([KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J]))
	var kb_left := _edge("kbl", C._k([KEY_F]))
	if kb_left and not _has_device("kb1"):
		for s in slots:
			if s.device == "kb_solo":
				s.device = "kb2"
				s.ctrl.device = "kb2"
		if not _has_device("kb1") and slots.size() < max_players:
			_add_slot("kb1", false)
	elif kb_any and not _has_device("kb_solo") and not _has_device("kb2") and slots.size() < max_players:
		_add_slot("kb_solo", false)
	# Gamepads
	for j in Input.get_connected_joypads():
		var now := Input.is_joy_button_pressed(j, JOY_BUTTON_A) or Input.is_joy_button_pressed(j, JOY_BUTTON_START)
		var was: bool = pad_prev.get(j, false)
		pad_prev[j] = now
		var dev := "pad:%d" % j
		if now and not was and not _has_device(dev) and slots.size() < max_players:
			var s := _add_slot(dev, false)
			s.ctrl.poll(0.0)
			s.ctrl.clear()


func _slot_input(s: Dictionary, delta: float) -> void:
	var c = s.ctrl
	var n := _n()
	if not s.ready:
		var d: Vector2i = c.dir_just
		if d == Vector2i.ZERO and c.move.length() > 0.5:
			s.nav_t += delta
			if s.nav_t > 0.35:
				s.nav_t -= 0.1
				d = Vector2i(int(signf(c.move.x)) if absf(c.move.x) > 0.5 else 0, int(signf(c.move.y)) if absf(c.move.y) > 0.5 else 0)
		else:
			if c.move.length() <= 0.5:
				s.nav_t = 0.0
		if d != Vector2i.ZERO:
			var cur: int = s.cursor
			if d.x != 0:
				cur = wrapi(cur + d.x, 0, n + 1)
			if d.y != 0:
				cur = cur + d.y * COLS
				if cur > n:
					cur = cur % COLS
				elif cur < 0:
					cur += COLS * (n / COLS + 1)
					if cur > n:
						cur -= COLS
			s.cursor = clampi(cur, 0, n)
			Game.play_sfx("move", -10.0)
		if c.take("P") or c.take("J"):
			if s.cursor >= n:
				s.cursor = randi() % n
			s.ready = true
			Game.play_sfx("confirm", -4.0)
			if not s.cpu:
				Game.announce("name_" + str(Game.characters[s.cursor].id))
			if mode in ["arcade", "training"]:
				_start()
				return
		elif c.take("K"):
			slots.erase(s)
			Game.play_sfx("back", -6.0)
			return
	else:
		if c.take("K"):
			s.ready = false
			Game.play_sfx("back", -6.0)
		elif (c.take("P") or c.take("J") or c.take("pause")) and _can_start():
			_start()
			return
	if mode in ["brawl", "team", "street", "koth", "potato", "coins", "boss", "adventure"]:
		if c.take("S") and slots.size() < max_players:
			_add_slot("cpu", true)
		elif c.take("G"):
			for i in range(slots.size() - 1, -1, -1):
				if slots[i].cpu:
					slots.remove_at(i)
					Game.play_sfx("select", -6.0)
					break
		if mode == "team" and c.take("B"):
			s.team = (s.team + 1) % 4
			Game.play_sfx("move", -6.0)


func _can_start() -> bool:
	var hum := _humans()
	if hum.is_empty():
		return false
	for s in hum:
		if not s.ready:
			return false
	if mode in ["brawl", "team", "koth", "potato", "coins"]:
		if slots.size() < 2:
			return false
		if mode == "team":
			var teams := {}
			for s in slots:
				teams[s.team] = true
			return teams.size() >= 2
	return true


func _unhandled_input(event: InputEvent) -> void:
	if not ((event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed):
		return
	var p: Vector2 = event.position
	var n := _n()
	# Start-Knopf
	if _start_rect().has_point(p) and _can_start():
		_start()
		return
	if Rect2(20, 20, 150, 50).has_point(p):
		Game.goto("menu")
		return
	if mode in ["brawl", "team", "street", "koth", "potato", "coins", "boss", "adventure"]:
		if Rect2(900, 20, 170, 50).has_point(p) and slots.size() < max_players:
			_add_slot("cpu", true)
			return
	# Karte einer CPU anklicken = Team wechseln / entfernen
	var cards := _card_rects()
	for i in cards.size():
		if cards[i].has_point(p) and slots[i].cpu:
			if mode == "team":
				slots[i].team = (slots[i].team + 1) % 4
			else:
				slots.remove_at(i)
			return
	for i in n + 1:
		if _tile_rect(i).has_point(p):
			var dev := "touch" if event is InputEventScreenTouch or DisplayServer.is_touchscreen_available() else "kb_solo"
			var hum := _humans()
			var s: Dictionary
			if hum.is_empty():
				s = _add_slot(dev, false)
			else:
				s = hum[0]
			s.cursor = i if i < n else randi() % n
			if s.ready and not (mode in ["arcade", "training"]):
				s.ready = false
			s.ready = true
			Game.play_sfx("confirm", -6.0)
			Game.announce("name_" + str(Game.characters[s.cursor].id))
			if mode in ["arcade", "training"]:
				_start()
			return


func _start_rect() -> Rect2:
	return Rect2(1080, 20, 180, 50)


func _card_rects() -> Array:
	var arr := []
	var n := slots.size()
	if n == 0:
		return arr
	var w := minf(150.0, (Game.W - 40.0) / n - 8.0)
	var total := n * (w + 8.0) - 8.0
	var x0 := (Game.W - total) * 0.5
	for i in n:
		arr.append(Rect2(x0 + i * (w + 8.0), 526, w, 172))
	return arr


func _start() -> void:
	var n := _n()
	var players := []
	for s in slots:
		var ch: int = s.cursor if s.cursor < n else randi() % n
		players.append({"device": s.device, "cpu": s.cpu, "char": ch, "team": s.team if mode == "team" else players.size(), "level": s.level})
	Game.match.players = players
	Game.match.stage = Game.settings.stage
	Game.play_sfx("gong", -4.0)
	match mode:
		"arcade":
			var me: int = players[0].char
			var pool := []
			for i in n:
				if i != me:
					pool.append(i)
			pool.shuffle()
			Game.arcade = {"ladder": pool.slice(0, 7), "round": 0, "wins": 0, "char": me, "device": players[0].device}
			Game.goto("vs")
		"adventure":
			Game.goto("adventure", {"phase": "intro"})
		"training":
			var opp: int = (players[0].char + 1 + randi() % (n - 1)) % n
			players.append({"device": "cpu", "cpu": true, "char": opp, "team": 1, "level": 3})
			Game.match.players = players
			Game.goto("arena")
		_:
			Game.goto("vs")


## Infokasten rechts: Porträt, Werte, Spezialangriffe
func _draw_info(i: int) -> void:
	var c: Dictionary = Game.characters[i]
	var box := Rect2(850, 86, 410, 404)
	Game.rrect(self, box, Color(0.03, 0.03, 0.14, 0.88), 16)
	var acc := Game.color(c, "accent", "#ffaa33")
	Game.rrect(self, Rect2(box.position, Vector2(box.size.x, 6)), acc, 3)
	var pr := Rect2(box.position.x + 14, box.position.y + 18, 128, 128)
	Game.rrect(self, pr.grow(3), acc, 10)
	Game.rrect(self, pr, Color(0.16, 0.22, 0.6), 8)
	Game.draw_fit(self, Game.portraits[i], pr, true)
	var tx := box.position.x + 156
	Game.text_wrapped(self, Vector2(tx, box.position.y + 48), str(c.name).to_upper(), 30, Color.WHITE, box.size.x - 168, 30, 6)
	Game.text(self, Vector2(tx, box.position.y + 112), "\"" + str(c.get("nickname", "")) + "\"", 20, acc.lightened(0.3), HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 168, 4)
	Game.text(self, Vector2(tx, box.position.y + 138), str(c.get("role", "")) + " · " + str(c.get("look", {}).get("stance", "")).capitalize(), 17, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 168, 3)
	# Werte
	var stats := [["KRAFT", float(c.get("power", 1.0))], ["TEMPO", float(c.get("speed", 1.0))], ["GEWICHT", float(c.get("weight", 1.0))]]
	for k in stats.size():
		var y := box.position.y + 172 + k * 26
		Game.text(self, Vector2(box.position.x + 16, y + 16), stats[k][0], 18, Color(1, 0.85, 0.4), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		var f := clampf((stats[k][1] - 0.7) / 0.65, 0.08, 1.0)
		Game.rrect(self, Rect2(box.position.x + 120, y + 2, 270, 16), Color(0.1, 0.1, 0.25), 6)
		Game.rrect(self, Rect2(box.position.x + 120, y + 2, 270 * f, 16), acc, 6)
	# Spezialangriffe
	var sp: Dictionary = c.get("specials", {})
	var sm := not (mode in ["street", "adventure"])
	var bk := "B" if sm else "S"
	var rows := [[bk, sp.get("n", {}).get("name", "-")], [("SEITE + " if sm else "VOR + ") + bk, sp.get("f", {}).get("name", "-")],
		["HOCH + " + bk, sp.get("u", {}).get("name", MovesetScript.up_special_name(c))], ["RUNTER + " + bk, sp.get("b", {}).get("name", "-")],
		["LUFT RUNTER + " + bk, sp.get("a", {}).get("name", "-")], ["FINAL" if sm else "SUPER", c.get("super", {}).get("name", "-")]]
	Game.text(self, Vector2(box.position.x + 16, box.position.y + 272), "SPEZIALANGRIFFE", 20, Color(1, 0.75, 0.2), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
	for k in rows.size():
		var y := box.position.y + 296 + k * 18
		Game.text(self, Vector2(box.position.x + 16, y + 14), rows[k][0], 15, Color(0.7, 0.85, 1.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 3)
		Game.text(self, Vector2(box.position.x + 150, y + 14), str(rows[k][1]), 16, Color.WHITE if k < 5 else Color(1, 0.85, 0.3), HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 160, 3)


func _draw() -> void:
	Game.blue_bg(self, t)
	var n := _n()
	var title: String = str(Game.MODE_NAMES.get(mode, "")).to_upper()
	Game.text(self, Vector2(180, 64), "KÄMPFERWAHL · " + title, 46, Color(1, 0.75, 0.2), HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
	Game.rrect(self, Rect2(20, 20, 150, 50), Color(0.05, 0.05, 0.2, 0.8), 12)
	Game.text(self, Vector2(20, 56), "< ZURÜCK", 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 150, 5)
	if mode in ["brawl", "team", "street", "koth", "potato", "coins", "boss", "adventure"]:
		Game.rrect(self, Rect2(900, 20, 170, 50), Color(0.05, 0.05, 0.2, 0.8), 12)
		Game.text(self, Vector2(900, 56), "+ CPU", 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 170, 5)
	# Raster
	for i in n + 1:
		var r := _tile_rect(i)
		Game.rrect(self, r.grow(4), Color(0.45, 0.5, 0.95), 10)
		if i < n:
			Game.rrect(self, r, Color(0.16, 0.22, 0.6), 8)
			Game.draw_fit(self, Game.portraits[i], r.grow(-2), true)
		else:
			Game.rrect(self, r, Color(0.15, 0.15, 0.35), 8)
			Game.text(self, r.position + Vector2(0, 60), "?", 56, Color(1, 0.8, 0.2), HORIZONTAL_ALIGNMENT_CENTER, TILE, 6)
	# Cursor
	for si in slots.size():
		var s: Dictionary = slots[si]
		if s.cpu:
			continue
		var r := _tile_rect(s.cursor).grow(6 + (si % 3) * 3)
		var col: Color = PCOL[si % PCOL.size()]
		draw_rect(r, col, false, 5.0)
		Game.text(self, r.position + Vector2(4 + (si % 2) * 40, 20), "P%d" % (si + 1), 22, col, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
	# Info zum Charakter unter dem Cursor des ersten Spielers
	var hum := _humans()
	var info_i := -1
	if not hum.is_empty() and hum[0].cursor < n:
		info_i = hum[0].cursor
	if info_i < 0 and not slots.is_empty() and slots[0].cursor < n:
		info_i = slots[0].cursor
	if info_i >= 0:
		_draw_info(info_i)
	# Karten
	var cards := _card_rects()
	for i in cards.size():
		var s: Dictionary = slots[i]
		var r: Rect2 = cards[i]
		var col: Color = PCOL[i % PCOL.size()] if not s.cpu else Color(0.6, 0.6, 0.66)
		if mode == "team":
			col = PCOL[s.team % PCOL.size()]
		Game.rrect(self, r, Color(0.03, 0.03, 0.12, 0.9), 14)
		Game.rrect(self, Rect2(r.position, Vector2(r.size.x, 8)), col, 4)
		var ch: int = s.cursor
		if ch < n:
			var b: Texture2D = Game.portraits[ch]
			var bh := minf(112.0, r.size.x - 12)
			Game.draw_fit(self, b, Rect2(r.position.x + (r.size.x - bh) * 0.5, r.position.y + 14, bh, bh), true)
			Game.text(self, Vector2(r.position.x, r.position.y + 146), str(Game.characters[ch].short).to_upper(), 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 5)
		else:
			Game.text(self, Vector2(r.position.x, r.position.y + 90), "ZUFALL", 30, Color(1, 0.8, 0.2), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 5)
		var who := ("P%d " % (i + 1)) + (Game.device_label(s.device) if not s.cpu else "CPU %d" % s.level)
		Game.text(self, Vector2(r.position.x, r.position.y + 164), who, 16, col, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 4)
		if s.ready and not s.cpu:
			Game.text(self, Vector2(r.position.x, r.position.y + 60), "BEREIT", 30, Color(0.4, 1, 0.4), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 6)
		if mode == "team":
			Game.text(self, Vector2(r.position.x, r.position.y + 34), "TEAM %d" % (s.team + 1), 22, col, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 5)
	# Hinweise
	if slots.size() < max_players:
		var hint := "Beitreten: Enter/J (Tastatur) · F (2. Spieler links) · A (Gamepad) · oder Gesicht antippen"
		if not cards.is_empty():
			hint = "Weitere Spieler: Enter/J · F · A am Gamepad      S/Y: + CPU · G/LB: – CPU" + ("      B/RB: Team" if mode == "team" else "")
		Game.text(self, Vector2(0, 716 if not cards.is_empty() else 600), hint, 17 if not cards.is_empty() else 28, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 4)
	if _can_start() and not (mode in ["arcade", "training"]):
		var r := _start_rect()
		var pulse := 0.85 + sin(t * 6.0) * 0.15
		Game.rrect(self, r, Color(1, 0.55, 0.15, pulse), 14)
		Game.text(self, Vector2(r.position.x, r.position.y + 37), "START!", 34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 6)
