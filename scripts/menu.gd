extends Node2D
## Hauptmenü mit Spielmodi und Einstellungen.

const MODES := [
	{"id": "brawl", "name": "BRAWL", "desc": "Jeder gegen jeden · bis zu 8 Spieler und CPUs"},
	{"id": "online", "name": "ONLINE", "desc": "Räume erstellen oder beitreten · bis zu 8 Spieler übers Internet · CPUs auffüllen"},
	{"id": "team", "name": "TEAM-BRAWL", "desc": "Teams gegeneinander · bis zu 8 Spieler"},
	{"id": "arcade", "name": "ARCADE", "desc": "1 gegen 1 im Tekken-Stil · Runden · Leiter bis zum Boss"},
	{"id": "street", "name": "STRASSEN-MODUS", "desc": "Koop bis 4 · Gegnerwellen auf der Straße · Endboss"},
	{"id": "training", "name": "TRAINING", "desc": "Moves üben · Eingabeanzeige · Dummy einstellbar"},
	{"id": "settings", "name": "EINSTELLUNGEN", "desc": "Leben, Zeit, Items, CPU-Stärke, Arena, Vibration"},
]

var t := 0.0
var sel := 0
var in_settings := false
var ssel := 0


func setup(_args: Dictionary) -> void:
	pass


func _ready() -> void:
	Game.play_music("menu")


func _settings_rows() -> Array:
	var s: Dictionary = Game.settings
	return [
		["Leben (Brawl)", str(s.stocks)],
		["Zeitlimit", "aus" if s.time == 0 else "%d s" % s.time],
		["Items", "an" if s.items else "aus"],
		["CPU-Stärke", "%d / 5" % s.cpu_level],
		["Arena", {"random": "Zufall", "studio": "H+R Studio", "strasse": "Straße", "dach": "Dach (Ring-out)"}[s.stage]],
		["Gamepad-Vibration", "an" if s.rumble else "aus"],
		["Zurück", ""],
	]


func _change(i: int, d: int) -> void:
	var s: Dictionary = Game.settings
	match i:
		0: s.stocks = clampi(s.stocks + d, 1, 9)
		1:
			var opts := [0, 60, 120, 180, 300]
			s.time = opts[wrapi(opts.find(s.time) + d, 0, opts.size())]
		2: s.items = not s.items
		3: s.cpu_level = clampi(s.cpu_level + d, 1, 5)
		4:
			var st := ["random", "studio", "strasse", "dach"]
			s.stage = st[wrapi(st.find(s.stage) + d, 0, st.size())]
		5: s.rumble = not s.rumble
	Game.play_sfx("move", -4.0)


func _process(delta: float) -> void:
	t += delta
	var m = Game.menu_ctrl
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
	if in_settings:
		var rows := _settings_rows()
		for i in rows.size():
			var r := Rect2(340, 150 + i * 66, 600, 56)
			if r.has_point(p):
				ssel = i
				if i == rows.size() - 1:
					in_settings = false
				else:
					_change(i, 1)
		return
	for i in MODES.size():
		if Rect2(80, 160 + i * 72, 520, 62).has_point(p):
			if sel == i:
				_pick(i)
			else:
				sel = i
				Game.play_sfx("move", -6.0)


func _pick(i: int) -> void:
	var id: String = MODES[i].id
	Game.play_sfx("confirm", -2.0)
	if id == "settings":
		in_settings = true
		ssel = 0
		return
	if id == "online":
		Game.goto("online")
		return
	Game.match = {"mode": id, "players": [], "stage": Game.settings.stage}
	Game.goto("select")


func _draw() -> void:
	Game.blue_bg(self, t)
	Game.text(self, Vector2(80, 110), "CREW BRAWL", 84, Color(1, 0.72, 0.15), HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	if in_settings:
		Game.text(self, Vector2(0, 120), "EINSTELLUNGEN", 60, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, Game.W, 10)
		var rows := _settings_rows()
		for i in rows.size():
			var r := Rect2(340, 150 + i * 66, 600, 56)
			Game.rrect(self, r, Color(1, 0.6, 0.2, 0.95) if i == ssel else Color(0.05, 0.05, 0.2, 0.85), 14)
			Game.text(self, Vector2(r.position.x + 24, r.position.y + 40), rows[i][0], 32, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
			if rows[i][1] != "":
				Game.text(self, Vector2(r.position.x, r.position.y + 40), "< " + rows[i][1] + " >", 32, Color(1, 0.9, 0.5), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 24, 6)
		Game.text(self, Vector2(0, Game.H - 24), "Links/Rechts ändern · Enter/A bestätigen · Esc/B zurück", 24, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 5)
		return
	for i in MODES.size():
		var r := Rect2(80, 160 + i * 72, 520, 62)
		var on := i == sel
		var x := r.position.x + (18.0 if on else 0.0)
		Game.rrect(self, Rect2(x, r.position.y, r.size.x, r.size.y), Color(1, 0.55, 0.15, 0.97) if on else Color(0.04, 0.05, 0.2, 0.85), 16)
		Game.text(self, Vector2(x + 26, r.position.y + 46), MODES[i].name, 40, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
	# Infobox rechts
	var info := Rect2(660, 170, 560, 480)
	Game.rrect(self, info, Color(0.03, 0.03, 0.15, 0.75), 20)
	Game.text(self, Vector2(info.position.x + 30, info.position.y + 70), MODES[sel].name, 56, Color(1, 0.78, 0.2), HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
	Game.text(self, Vector2(info.position.x + 30, info.position.y + 120), MODES[sel].desc, 26, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, info.size.x - 60, 5)
	var lines := [
		"STEUERUNG",
		"Tastatur: WASD/Pfeile · J Schlag · K Tritt · L Sprung",
		"U Spezial · I Block · O Griff · B+S Super · Esc Pause",
		"2 Spieler: links WASD + F G H R T · rechts Pfeile + J K L U I O",
		"Gamepad: X Schlag · B Tritt · A Sprung · Y Spezial",
		"RB Block · LB Griff · RB+Y Super · Start Pause",
	]
	for i in lines.size():
		Game.text(self, Vector2(info.position.x + 30, info.position.y + 210 + i * 40), lines[i], 24 if i > 0 else 30, Color(1, 0.85, 0.5) if i == 0 else Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_LEFT, info.size.x - 50, 5)
	Game.text(self, Vector2(0, Game.H - 20), "Hoch/Runter wählen · Enter/A bestätigen", 22, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 5)
