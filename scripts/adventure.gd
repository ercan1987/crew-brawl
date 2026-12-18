extends Node2D
## Abenteuer-Modus: Kapitelkarte und Comic-Zwischensequenzen.
## phase: map (Kapitelauswahl) · intro (Szene vor dem Kapitel) · outro (Szene nach dem Boss)

const Data := preload("res://scripts/adventure_data.gd")
const SAVE := "user://adventure.json"

var phase := "map"
var t := 0.0
var sel := 0
var line := 0
var line_t := 0.0
var progress := {"unlocked": 1, "done": []}


func setup(args: Dictionary) -> void:
	phase = args.get("phase", "map")


func _ready() -> void:
	_load()
	sel = clampi(int(Game.adventure.get("chapter", 0)), 0, Data.CHAPTERS.size() - 1)
	if phase == "map":
		sel = clampi(progress.unlocked - 1, 0, Data.CHAPTERS.size() - 1)
	Game.play_music("menu")


func _load() -> void:
	if FileAccess.file_exists(SAVE):
		var p = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		if p is Dictionary:
			progress.unlocked = int(p.get("unlocked", 1))
			progress.done = p.get("done", [])


func _save() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(progress))


func _lines() -> Array:
	var ch: Dictionary = Data.CHAPTERS[sel]
	return ch.intro if phase == "intro" else ch.outro


func _process(delta: float) -> void:
	t += delta
	line_t += delta
	var m = Game.menu_ctrl
	match phase:
		"map":
			if m.nav.y != 0:
				sel = wrapi(sel + m.nav.y, 0, Data.CHAPTERS.size() + 1)
				Game.play_sfx("move", -6.0)
			if m.accept:
				_pick()
			if m.back:
				Game.goto("menu")
		"intro", "outro":
			if m.accept or m.any:
				_next_line()
			if m.back:
				Game.goto("adventure")
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not ((event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed):
		return
	if phase == "map":
		for i in Data.CHAPTERS.size() + 1:
			if Rect2(90, 150 + i * 92, 560, 80).has_point(event.position):
				if sel == i:
					_pick()
				else:
					sel = i
		return
	_next_line()


func _pick() -> void:
	if sel >= Data.CHAPTERS.size():
		Game.goto("menu")
		return
	if sel + 1 > progress.unlocked:
		Game.play_sfx("block", -4.0)
		return
	Game.play_sfx("confirm", -2.0)
	Game.adventure = {"chapter": sel}
	Game.match = {"mode": "adventure", "players": [], "stage": "street"}
	Game.goto("select")


func _next_line() -> void:
	if line_t < 0.25:
		return
	line_t = 0.0
	line += 1
	Game.play_sfx("select", -8.0)
	if line < _lines().size():
		return
	if phase == "intro":
		Game.goto("arena")
		return
	# Kapitel geschafft: nächstes freischalten
	if not (sel in progress.done):
		progress.done.append(sel)
	progress.unlocked = maxi(progress.unlocked, mini(sel + 2, Data.CHAPTERS.size()))
	_save()
	if sel + 1 < Data.CHAPTERS.size():
		Game.adventure = {"chapter": sel + 1}
		Game.goto("adventure", {"phase": "intro"})
	else:
		Game.goto("adventure")


## Sprecher-ID -> Figurenindex
func _speaker(id: String) -> int:
	if id == "P1":
		var pl: Array = Game.match.get("players", [])
		return int(pl[0].char) if pl.size() > 0 else 0
	for k in Game.mobs.size():
		if Game.mobs[k].id == id:
			return Game.MOB_BASE + k
	return Game.char_index(id)


# ------------------------------------------------------------------ Zeichnen

func _wrap(s: String, size: int, width: float) -> Array:
	var out := []
	var cur := ""
	for w in s.split(" "):
		var test := w if cur == "" else cur + " " + w
		if Game.font.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width and cur != "":
			out.append(cur)
			cur = w
		else:
			cur = test
	if cur != "":
		out.append(cur)
	return out


func _halftone(col: Color) -> void:
	FD.rect(self, Rect2(0, 0, Game.W, Game.H), col.darkened(0.55))
	for y in range(0, int(Game.H) + 30, 30):
		for x in range(0, int(Game.W) + 30, 30):
			var r := 3.0 + 4.0 * (float(y) / Game.H)
			FD.circle(self, Vector2(x + (15 if (y / 30) % 2 == 1 else 0), y), r, col.darkened(0.35))
	for i in 18:
		var a := TAU * i / 18.0 + t * 0.05
		FD.line(self, Vector2(Game.W * 0.5, Game.H * 0.5), Vector2(Game.W * 0.5, Game.H * 0.5) + Vector2(cos(a), sin(a)) * 1000.0, Color(1, 1, 1, 0.04), 60)


func _draw() -> void:
	if phase == "map":
		_draw_map()
	else:
		_draw_scene()


func _draw_map() -> void:
	Game.blue_bg(self, t)
	Game.text(self, Vector2(90, 100), "ABENTEUER: DIE DEADLINE DES GRAUENS", 50, Color(1, 0.75, 0.2), HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	for i in Data.CHAPTERS.size() + 1:
		var r := Rect2(90, 150 + i * 92, 560, 80)
		var on := i == sel
		var x := r.position.x + (18.0 if on else 0.0)
		if i == Data.CHAPTERS.size():
			Game.rrect(self, Rect2(x, r.position.y, r.size.x, 60), Color(1, 0.55, 0.15, 0.97) if on else Color(0.04, 0.05, 0.2, 0.85), 16)
			Game.text(self, Vector2(x + 26, r.position.y + 44), "ZURÜCK", 36, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 7)
			continue
		var ch: Dictionary = Data.CHAPTERS[i]
		var locked: bool = i + 1 > int(progress.unlocked)
		var col := Color.html(ch.col)
		Game.rrect(self, Rect2(x, r.position.y, r.size.x, r.size.y), Color(1, 0.55, 0.15, 0.97) if on else Color(0.04, 0.05, 0.2, 0.85), 16)
		Game.rrect(self, Rect2(x + 10, r.position.y + 10, 60, 60), col if not locked else Color(0.3, 0.3, 0.35), 12)
		Game.text(self, Vector2(x + 10, r.position.y + 56), str(i + 1), 44, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 60, 6)
		Game.text(self, Vector2(x + 86, r.position.y + 40), ("???" if locked else str(ch.title).to_upper()), 34, Color.WHITE if not locked else Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
		Game.text(self, Vector2(x + 86, r.position.y + 68), ("gesperrt" if locked else str(ch.place)), 22, Color(1, 0.9, 0.6, 0.85), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		if i in progress.done:
			FD.circle(self, Vector2(x + r.size.x - 34, r.position.y + 40), 20, Color(0.2, 0.85, 0.35))
			FD.line(self, Vector2(x + r.size.x - 44, r.position.y + 40), Vector2(x + r.size.x - 36, r.position.y + 48), Color.WHITE, 5)
			FD.line(self, Vector2(x + r.size.x - 36, r.position.y + 48), Vector2(x + r.size.x - 22, r.position.y + 30), Color.WHITE, 5)
	# Infobox
	var info := Rect2(700, 150, 520, 520)
	Game.rrect(self, info, Color(0.03, 0.03, 0.15, 0.78), 20)
	if sel < Data.CHAPTERS.size():
		var ch: Dictionary = Data.CHAPTERS[sel]
		var locked: bool = sel + 1 > int(progress.unlocked)
		Game.text(self, Vector2(info.position.x + 30, info.position.y + 60), "KAPITEL %d" % (sel + 1), 30, Color(1, 0.8, 0.3), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
		Game.text(self, Vector2(info.position.x + 30, info.position.y + 110), "???" if locked else str(ch.title).to_upper(), 48, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
		if locked:
			Game.text(self, Vector2(info.position.x + 30, info.position.y + 170), "Schaffe zuerst Kapitel %d." % sel, 26, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_LEFT, info.size.x - 60, 5)
		else:
			var boss_id: String = ch.waves[ch.waves.size() - 1].boss
			var bi := _speaker(boss_id)
			draw_texture_rect(Game.cportrait(bi), Rect2(info.position.x + 30, info.position.y + 150, 200, 200), false)
			Game.text(self, Vector2(info.position.x + 250, info.position.y + 190), "BOSS", 26, Color(1, 0.4, 0.3), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
			var bname: String = ch.waves[ch.waves.size() - 1].get("boss_name", Game.cdata(bi).name)
			for k in _wrap(bname.to_upper(), 32, 240).size():
				Game.text(self, Vector2(info.position.x + 250, info.position.y + 230 + k * 36), _wrap(bname.to_upper(), 32, 240)[k], 32, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
			var lines := _wrap(str(ch.place) + " · %d Wellen · Koop bis 4 Spieler" % ch.waves.size(), 24, info.size.x - 60)
			for k in lines.size():
				Game.text(self, Vector2(info.position.x + 30, info.position.y + 400 + k * 30), lines[k], 24, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
	Game.text(self, Vector2(0, Game.H - 20), "Hoch/Runter wählen · Enter/A starten · Esc/B zurück", 22, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 5)


func _draw_scene() -> void:
	var ch: Dictionary = Data.CHAPTERS[sel]
	var col := Color.html(ch.col)
	_halftone(col)
	var lines := _lines()
	if line >= lines.size():
		return
	var entry: Array = lines[line]
	var who := _speaker(entry[0])
	var villain: bool = who >= Game.MOB_BASE or entry[0] in ["SD", "MR", "NB"] and phase == "intro"
	# Titelband
	FD.rect(self, Rect2(0, 24, Game.W, 70), Color(0.03, 0.02, 0.08, 0.9))
	var head := ("KAPITEL %d · " % (sel + 1)) + str(ch.title).to_upper() + (" · " + str(ch.place).to_upper() if phase == "intro" else " · GESCHAFFT!")
	Game.text(self, Vector2(0, 76), head, 42, Color(1, 0.8, 0.25), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 8)
	# Sprecher-Bild mit Comic-Rahmen (Bösewichte rechts)
	var bx: float = 820.0 if villain else 80.0
	var pop := 1.0 + maxf(0.0, 0.15 - line_t) * 1.5
	var br := Rect2(bx, 150, 380, 380)
	br = Rect2(br.get_center() - br.size * 0.5 * pop, br.size * pop)
	FD.rect(self, br.grow(10), Color(0.03, 0.02, 0.06))
	FD.rect(self, br.grow(4), Color.WHITE)
	FD.rect(self, br, col.lightened(0.2))
	draw_texture_rect(Game.cportrait(who), br, false)
	var nm: String = str(Game.cdata(who).name).to_upper()
	Game.rrect(self, Rect2(br.position.x, br.end.y - 30, br.size.x, 56), Color(0.05, 0.03, 0.1, 0.95), 10)
	Game.text(self, Vector2(br.position.x, br.end.y + 12), nm, 34, Color(1, 0.4, 0.3) if villain else Color(1, 0.85, 0.3), HORIZONTAL_ALIGNMENT_CENTER, br.size.x, 6)
	# Sprechblase
	var bub: Rect2 = Rect2(500 if not villain else 70, 170, 700, 300)
	Game.rrect(self, bub.grow(6), Color(0.03, 0.02, 0.06), 40)
	Game.rrect(self, bub, Color(1, 1, 1), 36)
	var tip_x: float = bub.position.x + (30 if not villain else bub.size.x - 30)
	var tip_to: Vector2 = Vector2(br.end.x - 20 if not villain else br.position.x + 20, 330)
	draw_colored_polygon(PackedVector2Array([Vector2(tip_x, 290), Vector2(tip_x, 370), tip_to]), Color(1, 1, 1))
	var text: String = entry[1]
	var shown := int(line_t * 70.0)
	var wl := _wrap(text, 38, bub.size.x - 70)
	var count := 0
	for k in wl.size():
		var s: String = wl[k]
		var vis := s.substr(0, clampi(shown - count, 0, s.length()))
		count += s.length() + 1
		Game.text(self, Vector2(bub.position.x + 35, bub.position.y + 70 + k * 50), vis, 38, Color(0.08, 0.06, 0.15), HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	if int(t * 2.0) % 2 == 0:
		Game.text(self, Vector2(0, Game.H - 30), "Enter / A / Tippen = weiter", 26, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 5)
	Game.text(self, Vector2(Game.W - 140, Game.H - 30), "%d / %d" % [line + 1, lines.size()], 24, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
