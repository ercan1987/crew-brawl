extends RefCounted
## Geführtes Tutorial (Trainings-Arena mit Dummy): ein Schritt nach dem anderen, mit Tasten-Einblendung.
## Prüft selbst, ob der Spieler den Schritt geschafft hat, und schaltet dann weiter.

const S = preload("res://scripts/fighter.gd").S

var arena
var p              # Spieler
var d              # Dummy
var dev := "kb_solo"
var step := 0
var t := 0.0           # Zeit im aktuellen Schritt
var done_t := -1.0     # > 0: Schritt geschafft, kurze Jubelpause
var count := 0
var start_x := 0.0
var last_pct := 0.0
var flags := {}
var finished := false

const STEPS := [
	{"id": "move", "title": "LAUFEN", "text": "Lauf mit {move} hin und her"},
	{"id": "jump", "title": "SPRINGEN", "text": "Spring mit {jump} – in der Luft nochmal {jump} für den Doppelsprung"},
	{"id": "attack", "title": "ANGREIFEN", "text": "Tipp {attack} mehrmals – triff den Dummy 4-mal"},
	{"id": "smash", "title": "SMASH-ANGRIFF", "text": "Richtung halten + {attack} GEDRÜCKT HALTEN, dann loslassen"},
	{"id": "special", "title": "SPEZIALANGRIFF", "text": "{special} drücken – mit Richtung gibt's andere Spezialangriffe"},
	{"id": "recover", "title": "ZURÜCK AUF DIE BÜHNE!", "text": "Du fällst! {up} + {special} bringt dich zurück"},
	{"id": "shield", "title": "SCHILD & AUSWEICHEN", "text": "{shield} halten = Schild · dabei {left} oder {right} = Ausweichrolle"},
	{"id": "grab", "title": "GREIFEN & WERFEN", "text": "Nah ran, {shield} + {attack} = Greifen · dann Richtung = Werfen"},
	{"id": "super", "title": "SUPER-ANGRIFF", "text": "Leiste ist voll! {super} gleichzeitig drücken"},
	{"id": "ko", "title": "SO GEWINNST DU", "text": "Je höher die %, desto weiter fliegt er: Smash ({attack} halten) Richtung Rand!"},
]


func setup(a, player, dummy) -> void:
	arena = a
	p = player
	d = dummy
	if p.ctrl:
		dev = str(p.ctrl.device)
	_begin(0)


func _begin(i: int) -> void:
	step = i
	t = 0.0
	done_t = -1.0
	count = 0
	flags = {}
	if finished:
		return
	start_x = p.position.x
	last_pct = d.pct
	match STEPS[step].id:
		"attack", "smash", "grab":
			_dummy_near()
		"recover":
			_put_offstage()
		"super":
			p.meter = 100.0
		"ko":
			d.pct = 120.0
			var side: float = 1.0 if p.position.x >= arena.stage.cx else -1.0
			d.position.x = clampf(p.position.x + side * 170.0, arena.stage.stage_l + 80.0, arena.stage.stage_r - 80.0)
			if absf(d.position.x - p.position.x) < 100.0:
				d.position.x = p.position.x - side * 170.0
			d.z = 0.0
			d.vel = Vector2.ZERO
			d.kbv = Vector2.ZERO
			p.facing = 1 if d.position.x > p.position.x else -1
	Game.play_sfx("confirm", -6.0)


## Dummy direkt vor den Spieler stellen, damit Anfänger sofort treffen
func _dummy_near() -> void:
	var side: float = 1.0 if p.position.x < arena.stage.cx else -1.0
	d.position.x = p.position.x + side * 115.0
	d.z = p.z
	d.vel = Vector2.ZERO
	d.kbv = Vector2.ZERO
	p.facing = int(side)
	d.facing = -int(side)


func _put_offstage() -> void:
	p.position.x = arena.stage.stage_r + 320.0
	p.z = 120.0
	p.on_floor = false
	p.plat = -2
	p.jumps_left = 0
	p.vz = 0.0
	p.vel = Vector2.ZERO
	p.helpless = false
	p.airdodge_used = false
	p._set_state(S.AIR)


## Vom Rand gefallen: nicht K.O., sondern zurücksetzen
func respawn(f) -> void:
	if f == p:
		if STEPS[step].id == "recover" and done_t < 0.0:
			_put_offstage()
			flags.fails = int(flags.get("fails", 0)) + 1
			return
		f.position.x = arena.stage.cx - 200.0
		f.z = 300.0
		f.vz = 0.0
		f.vel = Vector2.ZERO
		f.kbv = Vector2.ZERO
		f.on_floor = false
		f._set_state(S.AIR)
	else:
		if STEPS[step].id == "ko" and done_t < 0.0:
			_done()
		f.position.x = arena.stage.cx + 200.0
		f.z = 300.0
		f.vz = 0.0
		f.vel = Vector2.ZERO
		f.kbv = Vector2.ZERO
		f.pct = 0.0
		f.on_floor = false
		f._set_state(S.AIR)


func _done() -> void:
	done_t = 0.0
	Game.play_sfx("coin", -4.0)
	arena.fx.popup(Vector2(p.position.x, 600.0 - p.z - 230.0), "SUPER!", Color(1, 0.85, 0.2), 54)


func update(delta: float) -> void:
	if finished:
		return
	t += delta
	if done_t >= 0.0:
		done_t += delta
		if done_t > 1.1:
			if step + 1 >= STEPS.size():
				finished = true
				Game.settings.tutorial_done = true
				Game.save_settings()
				arena.hud.message("GESCHAFFT!", "Du bist bereit für die Crew!", 2.4)
				Game.announce("geschafft")
			else:
				_begin(step + 1)
		return
	var id: String = str(STEPS[step].id)
	if Game.main and "--tutlog" in Game.main._args and int(t * 2.0) != int((t - delta) * 2.0):
		print("TUT ", step, " ", id, " dx=", int(d.position.x), " dp=", int(d.pct), " c=", count, " x=", int(p.position.x), " st=", p.state, " an=", p.attack_name, " floor=", p.on_floor, " j=", p.jumps_left, " fl=", flags)
	# Dummy bleibt brav und heilt sich (außer beim K.O.-Schritt)
	if id != "ko" and id != "smash":
		d.pct = minf(d.pct, 60.0)
	var hit: bool = d.pct > last_pct + 0.5
	last_pct = d.pct
	match id:
		"move":
			var px: float = p.position.x
			var dx: float = px - float(flags.get("px", px))
			flags.px = px
			if dx > 0.0:
				flags.r = float(flags.get("r", 0.0)) + dx
			else:
				flags.l = float(flags.get("l", 0.0)) - dx
			if float(flags.get("l", 0.0)) > 100.0 and float(flags.get("r", 0.0)) > 100.0:
				_done()
		"jump":
			if not p.on_floor and p.jumps_left == 0:
				_done()
		"attack":
			# Sandsack: bleibt in Reichweite statt wegzufliegen
			var side: float = signf(d.position.x - p.position.x)
			if side == 0.0:
				side = 1.0
			if absf(d.position.x - p.position.x) > 130.0:
				d.position.x = move_toward(d.position.x, p.position.x + side * 110.0, 900.0 * delta)
				d.kbv = Vector2.ZERO
				d.vel.x = 0.0
			if hit:
				count += 1
			if count >= 4:
				_done()
		"smash":
			if p.state == S.ATTACK and str(p.attack_name).ends_with("smash"):
				flags.s = true
			if flags.get("s", false):
				flags.st = float(flags.get("st", 0.0)) + delta
				if hit or p.state != S.ATTACK or float(flags.st) > 0.9:
					_done()
		"special":
			if p.state == S.ATTACK and str(p.attack_name).begins_with("sp_"):
				count += 1
				if count > 3:
					_done()
		"recover":
			if p.on_floor and absf(p.position.x - arena.stage.cx) < arena.stage.half + 40.0:
				_done()
		"shield":
			if p.state == S.BLOCK:
				flags.b = float(flags.get("b", 0.0)) + delta
			if p.state == S.DODGE:
				flags.r = true
			if float(flags.get("b", 0.0)) > 0.4 and flags.get("r", false):
				_done()
		"grab":
			d.position.x = clampf(d.position.x, arena.stage.stage_l + 200.0, arena.stage.stage_r - 200.0)
			# Dummy steht immer greifbar VOR dem Spieler (in Blickrichtung)
			if p.state != S.GRABBING and d.state in [S.IDLE, S.WALK] and p.on_floor:
				var want: float = p.position.x + float(p.facing) * 100.0
				if absf(d.position.x - want) > 30.0:
					d.position.x = move_toward(d.position.x, want, 900.0 * delta)
			if p.state == S.GRABBING:
				flags.g = true
			if flags.get("g", false) and p.state != S.GRABBING:
				_done()
		"super":
			if p.meter < 100.0 and not (p.state == S.ATTACK and p.attack_name == "super"):
				p.meter = 100.0
			if p.state == S.ATTACK and p.attack_name == "super":
				_done()
		"ko":
			d.pct = maxf(d.pct, 190.0)
			var off: bool = d.position.x < arena.stage.stage_l - 250.0 or d.position.x > arena.stage.stage_r + 250.0 or d.z > 650.0
			if off and d.state != S.IDLE:
				_done()


## Text des aktuellen Schritts mit den Tasten des Geräts
func prompt_text() -> String:
	var s: String = STEPS[step].text
	var k: Dictionary = Game.keys(dev)
	for key in k:
		s = s.replace("{" + key + "}", k[key])
	return s


func draw(c: CanvasItem, time: float) -> void:
	if finished:
		var k: Dictionary = Game.keys(dev)
		UI.panel(c, Rect2(Game.W * 0.5 - 330, 96, 660, 64), Color(0.03, 0.03, 0.14, 0.86), 14)
		UI.prompt(c, Game.W * 0.5, 128, "Weiter üben oder " + k.pause + " = Hauptmenü", 26)
		return
	var st: Dictionary = STEPS[step]
	var y := 92.0
	var r := Rect2(Game.W * 0.5 - 450, y, 900, 112)
	var pop := 1.0 + maxf(0.0, 0.2 - t) * 0.6
	c.draw_set_transform(r.get_center(), 0.0, Vector2(pop, pop))
	var rr := Rect2(-r.size * 0.5, r.size)
	UI.panel(c, rr, Color(0.03, 0.03, 0.14, 0.9), 16)
	var ok := done_t >= 0.0
	c.draw_colored_polygon(PackedVector2Array([rr.position, rr.position + Vector2(rr.size.x, 0), rr.position + Vector2(rr.size.x, 6), rr.position + Vector2(0, 6)]), Color(0.3, 0.9, 0.4) if ok else UI.ACCENT)
	Game.text(c, Vector2(rr.position.x + 22, rr.position.y + 40), "SCHRITT %d / %d" % [step + 1, STEPS.size()], 20, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
	Game.text(c, Vector2(rr.position.x, rr.position.y + 44), st.title, 34, Color(0.4, 1, 0.5) if ok else UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, 7)
	UI.prompt(c, 0.0, rr.position.y + 82, prompt_text(), 25)
	# Fortschritt
	for i in STEPS.size():
		var px := rr.position.x + rr.size.x - 22.0 - (STEPS.size() - 1 - i) * 16.0
		FD.circle(c, Vector2(px, rr.position.y + 28), 6.0, UI.INK)
		FD.circle(c, Vector2(px, rr.position.y + 28), 4.5, Color(0.3, 0.9, 0.4) if i < step or (i == step and ok) else (UI.GOLD if i == step else Color(0.35, 0.35, 0.45)))
	c.draw_set_transform(Vector2.ZERO)
	var extra := ""
	match st.id:
		"attack": extra = "%d / 4" % count
		"recover":
			if int(flags.get("fails", 0)) > 0:
				extra = "Tipp: erst {up} halten, dann {special}"
	if extra != "":
		UI.prompt(c, Game.W * 0.5, y + 140, extra.replace("{up}", Game.keys(dev).up).replace("{special}", Game.keys(dev).special), 26, UI.GOLD)
