extends Node2D
## Hauptmenü mit Spielmodi und Einstellungen.

const MODES := [
	{"id": "quick", "name": "SCHNELLSTART", "desc": "Sofort los: dein letzter Kämpfer gegen 3 CPUs in einer Zufalls-Arena"},
	{"id": "tutorial", "name": "TUTORIAL", "desc": "Die Steuerung in 2 Minuten lernen · Schritt für Schritt"},
	{"id": "brawl", "name": "BRAWL", "desc": "Jeder gegen jeden · bis zu 8 Spieler und CPUs"},
	{"id": "online", "name": "ONLINE", "desc": "Übers Internet · bis zu 8 Spieler · Raum erstellen oder beitreten"},
	{"id": "team", "name": "TEAM-BRAWL", "desc": "Teams gegeneinander · bis zu 8 Spieler"},
	{"id": "party", "name": "PARTY-MODI", "desc": "King of the Hill · Heisse Kartoffel · Münzjagd · Chef-Kampf"},
	{"id": "adventure", "name": "ABENTEUER", "desc": "Story-Kampagne in 5 Kapiteln · Koop bis 4 · Bosse und Comic-Szenen"},
	{"id": "arcade", "name": "ARCADE", "desc": "1 gegen 1 im Tekken-Stil · Runden · Leiter bis zum Boss"},
	{"id": "street", "name": "STRASSEN-MODUS", "desc": "Koop bis 4 · Gegnerwellen auf der Straße · Endboss"},
	{"id": "training", "name": "TRAINING", "desc": "Moves üben · Eingabeanzeige · Dummy einstellbar"},
	{"id": "daily", "name": "TAGESAUFGABE", "desc": ""},
	{"id": "records", "name": "REKORDE & ERFOLGE", "desc": "Deine Kämpfe, Siegquoten und Erfolge · jeder Erfolg schaltet ein neues Outfit frei"},
	{"id": "settings", "name": "EINSTELLUNGEN", "desc": "Leben, Zeit, Items, CPU-Stärke, Arena, Vibration, Lautstärke"},
]

const AchMenu := preload("res://scripts/achievements.gd")
var t := 0.0
var sel := 0
var in_settings := false
var in_party := false
var in_records := false
var rec_page := 0
var psel := 0
const PARTY := [
	{"id": "koth", "name": "KING OF THE HILL", "desc": "Bleib allein in der Zone. Wer zuerst 45 Sekunden schafft, gewinnt. Die Zone wandert!"},
	{"id": "potato", "name": "HEISSE KARTOFFEL", "desc": "Einer trägt die Bombe. Per Treffer gibst du sie weiter. Wer sie hat, wenn sie hochgeht, verliert ein Leben."},
	{"id": "coins", "name": "MÜNZJAGD", "desc": "Jeder Treffer lässt Münzen fliegen. Sammeln! Wer rausfliegt, verliert die Hälfte. Meiste Münzen gewinnt."},
	{"id": "boss", "name": "CHEF-KAMPF", "desc": "Alle zusammen gegen einen riesigen Chef mit dickem Lebensbalken."},
]
var ssel := 0


func setup(_args: Dictionary) -> void:
	pass


func _ready() -> void:
	Game.play_music("menu")
	sel = 1 if Game.settings.tutorial_done else 0


const SET_KEYS := ["controls", "gfx", "stocks", "time", "items", "cpu_level", "stage", "rules", "events", "tap_jump", "rumble", "vol_music", "vol_sfx", "vol_voice"]


func _settings_rows() -> Array:
	var s: Dictionary = Game.settings
	var rows := []
	for k in SET_KEYS:
		match k:
			"controls": rows.append(["Steuerung", "EINFACH (4 Tasten)" if s.controls == "simple" else "PROFI (Smash-Belegung)"])
			"gfx": rows.append(["Grafik", {"auto": "Automatisch", "high": "Hoch", "mid": "Mittel", "low": "Niedrig"}[s.get("gfx", "auto")]])
			"stocks": rows.append(["Leben (Brawl)", str(s.stocks)])
			"time": rows.append(["Zeitlimit", "aus" if s.time == 0 else "%d s" % s.time])
			"items": rows.append(["Gegenstände", ["aus", "wenig", "normal", "viel"][_item_lvl()]])
			"cpu_level": rows.append(["CPU-Stärke", "%d / 5" % s.cpu_level])
			"stage": rows.append(["Arena", Game.STAGE_NAMES.get(s.stage, s.stage)])
			"rules": rows.append(["Regeln (Brawl/Party)", "Prozent (Smash)" if s.rules == "percent" else "Lebensbalken"])
			"events": rows.append(["Arena-Ereignisse", "an" if s.events else "aus"])
			"tap_jump": rows.append(["Stick hoch = Sprung (Profi)", "an" if s.tap_jump else "aus"])
			"rumble": rows.append(["Gamepad-Vibration", "an" if s.rumble else "aus"])
			"vol_music": rows.append(["Musik", _bar(s.vol_music)])
			"vol_sfx": rows.append(["Effekte", _bar(s.vol_sfx)])
			"vol_voice": rows.append(["Ansager", _bar(s.vol_voice)])
	rows.append(["Zurück", ""])
	return rows


func _bar(v: int) -> String:
	return "aus" if v <= 0 else "|".repeat(v) + " %d" % (v * 10) + "%"


func _change(i: int, d: int) -> void:
	var s: Dictionary = Game.settings
	match SET_KEYS[i]:
		"controls": s.controls = "pro" if s.controls == "simple" else "simple"
		"gfx":
			var g := ["auto", "high", "mid", "low"]
			s.gfx = g[wrapi(g.find(s.get("gfx", "auto")) + d, 0, g.size())]
			if s.gfx == "auto":
				s.gfx_auto = 2
			Game.apply_gfx()
		"stocks": s.stocks = clampi(s.stocks + d, 1, 9)
		"time":
			var opts := [0, 60, 120, 180, 300]
			s.time = opts[wrapi(opts.find(s.time) + d, 0, opts.size())]
		"items":
			var lv := wrapi(_item_lvl() + d, 0, 4)
			s.items_level = lv
			s.items = lv > 0
		"cpu_level": s.cpu_level = clampi(s.cpu_level + d, 1, 5)
		"stage":
			var st: Array = ["random"] + Game.STAGES
			s.stage = st[wrapi(st.find(s.stage) + d, 0, st.size())]
		"rumble": s.rumble = not s.rumble
		"rules": s.rules = "hp" if s.rules == "percent" else "percent"
		"events": s.events = not s.events
		"tap_jump": s.tap_jump = not s.tap_jump
		"vol_music":
			s.vol_music = wrapi(s.vol_music + d, 0, 11)
			Game._process(0.0)
		"vol_sfx": s.vol_sfx = wrapi(s.vol_sfx + d, 0, 11)
		"vol_voice":
			s.vol_voice = wrapi(s.vol_voice + d, 0, 11)
			Game.announce("kampf")
	Game.save_settings()
	Game.play_sfx("move" if SET_KEYS[i] != "vol_sfx" else "hit_med", -4.0)


func _process(delta: float) -> void:
	t += delta
	var m = Game.menu_ctrl
	if in_records:
		if m.nav.x != 0:
			rec_page = 1 - rec_page
			Game.play_sfx("move", -6.0)
		if m.accept or m.back:
			in_records = false
			rec_page = 0
		queue_redraw()
		return
	if in_party:
		if m.nav.y != 0:
			psel = wrapi(psel + m.nav.y, 0, PARTY.size() + 1)
			Game.play_sfx("move", -6.0)
		if m.accept:
			_pick_party(psel)
		if m.back:
			in_party = false
		queue_redraw()
		return
	if in_settings:
		var rows := _settings_rows()
		if m.nav.y != 0:
			ssel = wrapi(ssel + m.nav.y, 0, rows.size())
			Game.play_sfx("move", -6.0)
		if m.nav.x != 0 and ssel < rows.size() - 1:
			_change(ssel, m.nav.x)
		if m.accept:
			if ssel == rows.size() - 1:
				in_settings = false
			else:
				_change(ssel, 1)
		if m.back:
			in_settings = false
	else:
		if m.nav.y != 0:
			sel = wrapi(sel + m.nav.y, 0, MODES.size())
			Game.play_sfx("move", -6.0)
		if m.accept:
			_pick(sel)
		if m.back:
			Game.goto("title")
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not ((event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed):
		return
	var p: Vector2 = event.position
	if in_records:
		# Tippen: erst Erfolge zeigen, dann zurück
		if rec_page == 0:
			rec_page = 1
		else:
			in_records = false
			rec_page = 0
		return
	if in_party:
		for i in PARTY.size() + 1:
			if Rect2(80, 170 + i * 80, 520, 66).has_point(p):
				if psel == i:
					_pick_party(i)
				else:
					psel = i
		return
	if in_settings:
		var rows := _settings_rows()
		for i in rows.size():
			var r := Rect2(340, 112 + i * 36, 600, 32)
			if r.has_point(p):
				ssel = i
				if i == rows.size() - 1:
					in_settings = false
				else:
					_change(i, 1)
		return
	for i in MODES.size():
		if _mode_rect(i).has_point(p):
			if sel == i:
				_pick(i)
			else:
				sel = i
				Game.play_sfx("move", -6.0)


func _pick(i: int) -> void:
	var id: String = MODES[i].id
	Game.play_sfx("confirm", -2.0)
	if id == "records":
		in_records = true
		return
	if id == "settings":
		in_settings = true
		ssel = 0
		return
	if id == "online":
		Game.goto("online")
		return
	if id == "party":
		in_party = true
		psel = 0
		return
	if id == "adventure":
		Game.goto("adventure")
		return
	if id == "tutorial":
		start_tutorial()
		return
	if id == "quick":
		start_quick()
		return
	if id == "daily":
		AchMenu.start_daily(_dev())
		return
	Game.match = {"mode": id, "players": [], "stage": Game.settings.stage}
	Game.goto("select")


## Schnellstart: letzter Kämpfer (sonst zufällig) gegen 3 CPUs, Zufalls-Arena
static func _dev() -> String:
	var dev := "kb_solo"
	if DisplayServer.is_touchscreen_available() and (OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")):
		dev = "touch"
	elif Input.get_connected_joypads().size() > 0 and Game.last_device.begins_with("pad"):
		dev = "pad:%d" % Input.get_connected_joypads()[0]
	return dev


static func start_quick() -> void:
	var dev := "kb_solo"
	if DisplayServer.is_touchscreen_available() and (OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")):
		dev = "touch"
	elif Input.get_connected_joypads().size() > 0 and Game.last_device.begins_with("pad"):
		dev = "pad:%d" % Input.get_connected_joypads()[0]
	var n := Game.characters.size()
	var me := int(Game.settings.get("last_char", randi() % n)) % n
	var used := [me]
	var players := [{"char": me, "device": dev, "team": 0}]
	var lvl := int(Game.settings.get("cpu_level", 3))
	for i in 3:
		var c := randi() % n
		while c in used:
			c = randi() % n
		used.append(c)
		players.append({"char": c, "cpu": true, "level": clampi(lvl + randi_range(-1, 1), 1, 5), "team": i + 1})
	Game.match = {"mode": "brawl", "players": players, "stage": Game.STAGES[randi() % Game.STAGES.size()]}
	Game.goto("vs")


## Tutorial direkt starten: Gerät erkennen, zufälliger Kämpfer, Dummy daneben
static func start_tutorial() -> void:
	var dev := "kb_solo"
	if DisplayServer.is_touchscreen_available() and (OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")):
		dev = "touch"
	elif Input.get_connected_joypads().size() > 0 and Game.last_device.begins_with("pad"):
		dev = "pad:%d" % Input.get_connected_joypads()[0]
	var n := Game.characters.size()
	var a := randi() % n
	var b := (a + 1 + randi() % (n - 1)) % n
	Game.match = {"mode": "training", "tutorial": true, "stage": "studio",
		"players": [{"char": a, "device": dev, "team": 0}, {"char": b, "cpu": true, "level": 1, "team": 1}]}
	Game.goto("arena")


func _pick_party(i: int) -> void:
	Game.play_sfx("confirm", -2.0)
	if i >= PARTY.size():
		in_party = false
		return
	Game.match = {"mode": PARTY[i].id, "players": [], "stage": Game.settings.stage}
	Game.goto("select")


func _draw() -> void:
	Game.blue_bg(self, t)
	UI.logo(self, Vector2(70, 112), "CREW BRAWL", 84, UI.GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	if in_party:
		Game.text(self, Vector2(640, 110), "PARTY-MODI", 60, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
		for i in PARTY.size() + 1:
			var r := Rect2(80, 170 + i * 80, 520, 66)
			var on := i == psel
			var x := r.position.x + (18.0 if on else 0.0)
			UI.bar(self, Rect2(x, r.position.y, r.size.x, r.size.y), on, t)
			Game.text(self, Vector2(x + 30, r.position.y + 48), PARTY[i].name if i < PARTY.size() else "ZURÜCK", 40, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
		if psel < PARTY.size():
			var info := Rect2(660, 170, 560, 320)
			Game.rrect(self, info, Color(0.03, 0.03, 0.15, 0.75), 20)
			Game.text(self, Vector2(info.position.x + 30, info.position.y + 70), PARTY[psel].name, 46, Color(1, 0.78, 0.2), HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
			Game.text_wrapped(self, Vector2(info.position.x + 30, info.position.y + 125), PARTY[psel].desc, 28, Color.WHITE, info.size.x - 60, 34)
			Game.text(self, Vector2(info.position.x + 30, info.position.y + 280), "Regeln: " + ("Prozent (Smash)" if Game.settings.rules == "percent" else "Lebensbalken") + " · änderbar in den Einstellungen", 20, Color(1, 1, 1, 0.65), HORIZONTAL_ALIGNMENT_LEFT, info.size.x - 60, 4)
		return
	if in_records:
		if rec_page == 1:
			_draw_ach()
		else:
			_draw_records()
		return
	if in_settings:
		Game.text(self, Vector2(0, 108), "EINSTELLUNGEN", 54, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, Game.W, 10)
		var rows := _settings_rows()
		for i in rows.size():
			var r := Rect2(340, 112 + i * 36, 600, 32)
			UI.bar(self, r, i == ssel, t, 10.0)
			Game.text(self, Vector2(r.position.x + 24, r.position.y + 28), rows[i][0], 24, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
			if rows[i][1] != "":
				Game.text(self, Vector2(r.position.x, r.position.y + 28), "< " + rows[i][1] + " >", 24, Color(1, 0.9, 0.5), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 24, 6)
		UI.footer(self, "Links/Rechts ändern · Enter/A bestätigen · Esc/B zurück")
		return
	for i in MODES.size():
		var r := _mode_rect(i)
		var on := i == sel
		var x := r.position.x + (18.0 if on else 0.0)
		UI.bar(self, Rect2(x, r.position.y, r.size.x, r.size.y), on, t)
		Game.text(self, Vector2(x + 30, r.position.y + r.size.y * 0.5 + 10), MODES[i].name, 27, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
		if MODES[i].id == "tutorial" and not Game.settings.tutorial_done:
			var bx := x + 300.0
			UI.panel(self, Rect2(bx, r.position.y + 7, 92, 28), Color(0.25, 0.85, 0.35), 8)
			Game.text(self, Vector2(bx, r.position.y + 30), "NEU HIER?", 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 92, 4)
	# Infobox rechts
	var info := Rect2(660, 170, 560, 480)
	Game.rrect(self, info, Color(0.03, 0.03, 0.15, 0.75), 20)
	Game.text(self, Vector2(info.position.x + 30, info.position.y + 70), MODES[sel].name, 56, Color(1, 0.78, 0.2), HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
	var dsc: String = MODES[sel].desc if MODES[sel].id != "daily" else "Jeden Tag neu, für alle gleich – " + AchMenu.daily_text()
	Game.text_wrapped(self, Vector2(info.position.x + 30, info.position.y + 115), dsc, 24, Color.WHITE, info.size.x - 60, 28)
	if Game.settings.controls == "simple":
		Game.text(self, Vector2(info.position.x + 30, info.position.y + 215), "STEUERUNG (EINFACH)", 30, Color(1, 0.85, 0.5), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
		var k: Dictionary = Game.keys("pad:0" if Game.last_device == "pad" else "kb_solo")
		var rows := [k.move + " Laufen   " + k.jump + " Springen", k.attack + " Angriff · halten = Smash", k.special + " Spezial · " + k.up + " + " + k.special + " = zurück",
			k.shield + " Schild · + " + k.attack + " = Greifen", k.super + " = Super (Leiste voll)"]
		for i in rows.size():
			UI.prompt(self, info.position.x + 30, info.position.y + 258 + i * 42, rows[i], 22, Color.WHITE, true)
		Game.text(self, Vector2(info.position.x + 30, info.position.y + 470), "Profi-Belegung wie Smash: Einstellungen > Steuerung", 18, Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
	else:
		var lines := [
			"STEUERUNG (PROFI, WIE SMASH)",
			"Tastatur: WASD/Pfeile · J Angriff · K Smash · L Sprung",
			"U Spezial · I Schild · O Greifen · Esc Pause",
			"2 Spieler: links WASD + F G Leer H R T · rechts Pfeile + J K L U I O",
			"Gamepad: rechts Angriff · unten Spezial · oben/links Sprung",
			"R Schild · L Greifen · rechter Stick Smash · Stick schnippen + Angriff = Smash",
		]
		for i in lines.size():
			Game.text(self, Vector2(info.position.x + 30, info.position.y + 210 + i * 40), lines[i], 24 if i > 0 else 30, Color(1, 0.85, 0.5) if i == 0 else Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_LEFT, info.size.x - 50, 5)
	UI.footer(self, "Hoch/Runter wählen · Enter/A bestätigen")


func _item_lvl() -> int:
	if not Game.settings.items:
		return 0
	return clampi(int(Game.settings.get("items_level", 2)), 1, 3)


func _mode_rect(i: int) -> Rect2:
	var step := minf(46.0, 560.0 / MODES.size())
	return Rect2(80, 136 + i * step, 520, step - 4)


func _draw_ach() -> void:
	Game.text(self, Vector2(0, 108), "ERFOLGE  %d / %d" % [AchMenu.unlocked().size(), AchMenu.LIST.size()], 50, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, Game.W, 10)
	for i in AchMenu.LIST.size():
		var a: Dictionary = AchMenu.LIST[i]
		var got := AchMenu.has(a.id)
		var r := Rect2(90 + (i % 2) * 560, 136 + int(i / 2) * 64, 540, 56)
		UI.panel(self, r, Color(0.25, 0.18, 0.04, 0.9) if got else Color(0.05, 0.05, 0.12, 0.75), 10)
		Game.text(self, r.position + Vector2(16, 26), str(a.name).to_upper() + ("" if got else "  (offen)"), 22, UI.GOLD if got else Color(0.7, 0.7, 0.75), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
		var ot := "  ·  Outfit „%s“" % AchMenu.OUTFITS[mini(i + 1, AchMenu.OUTFITS.size() - 1)].name
		Game.text(self, r.position + Vector2(16, 48), str(a.desc) + ot, 16, Color(1, 1, 1, 0.8 if got else 0.5), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 30, 3)
	UI.footer(self, "Links/Rechts: Rekorde · Esc/B zurück · Outfits in der Kämpferwahl mit I / RB wechseln")


func _draw_records() -> void:
	Game.text(self, Vector2(0, 108), "REKORDE", 54, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, Game.W, 10)
	var st: Dictionary = Game.stats
	var list := []
	var tot_w := 0
	var tot_ko := 0
	for cid in st.chars:
		var c: Dictionary = st.chars[cid]
		var idx := Game.char_index(cid)
		if idx < 0:
			continue
		list.append([idx, int(c.p), int(c.w), int(c.ko)])
		tot_w += int(c.w)
		tot_ko += int(c.ko)
	list.sort_custom(func(a, b): return a[1] > b[1] or (a[1] == b[1] and a[2] > b[2]))
	var box := Rect2(180, 140, 920, 500)
	Game.rrect(self, box, Color(0.03, 0.03, 0.15, 0.78), 20)
	var sums := ["KÄMPFE  %d" % int(st.matches), "SIEGE  %d" % tot_w, "KOs  %d" % tot_ko]
	for i in 3:
		Game.text(self, Vector2(box.position.x + 40 + i * 290, box.position.y + 54), sums[i], 34, UI.GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, 7)
	if list.is_empty():
		Game.text_wrapped(self, Vector2(box.position.x + 40, box.position.y + 160), "Noch keine Kämpfe gespeichert. Spiel eine Runde Brawl, Team, Party oder Arcade – deine Ergebnisse landen hier.", 28, Color.WHITE, box.size.x - 80, 36)
	else:
		Game.text(self, Vector2(box.position.x + 40, box.position.y + 104), "LIEBLINGSKÄMPFER", 22, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		var hx := [470.0, 590.0, 700.0, 800.0]
		var hs := ["GESPIELT", "SIEGE", "QUOTE", "KOs"]
		for i in 4:
			Game.text(self, Vector2(box.position.x + hx[i], box.position.y + 104), hs[i], 22, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, 100, 4)
		for i in mini(list.size(), 8):
			var e: Array = list[i]
			var y := box.position.y + 120 + i * 46
			var ch: Dictionary = Game.characters[e[0]]
			UI.bar(self, Rect2(box.position.x + 30, y, box.size.x - 60, 40), i == 0, t, 10.0)
			Game.draw_fit(self, Game.chead(e[0]), Rect2(box.position.x + 44, y + 2, 36, 36))
			Game.text(self, Vector2(box.position.x + 92, y + 30), "%d. %s" % [i + 1, str(ch.get("name", ch.get("short", "?")))], 26, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 330, 6)
			var vals := [str(e[1]), str(e[2]), "%d%%" % roundi(100.0 * e[2] / maxf(1.0, e[1])), str(e[3])]
			for k in 4:
				Game.text(self, Vector2(box.position.x + hx[k], y + 30), vals[k], 26, Color(1, 0.9, 0.5) if k == 2 else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 100, 6)
	UI.footer(self, "Rechts: Erfolge · Esc/B zurück · Rekorde werden nur auf diesem Gerät gespeichert")
