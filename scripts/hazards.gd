extends Node2D
## Arena-Ereignisse: Studio (fallender Scheinwerfer, Kamerakran), Straße (Lieferwagen), Dach (Windböe, Hubschrauber).
## Der Host/offline berechnet Treffer; Online-Clients bekommen nur den Start und zeigen dasselbe an.

const S := Fighter.S

var arena = null
var stage := ""
var t := 0.0
var next := 14.0
var list: Array = []
var remote := false
var top: Node2D
var slow := 1.0

## Fahrende/rollende Ereignisse quer über die Bühne
const SWEEP := {
	"crane": {"dur": 2.0, "dmg": 12.0, "knock": 600.0, "launch": 480.0, "band": 45.0, "zmax": 200.0, "label": "KAMERAKRAN!", "col": Color(1, 0.8, 0.2), "sfx": "whoosh"},
	"van": {"dur": 1.6, "dmg": 20.0, "knock": 950.0, "launch": 620.0, "band": 55.0, "zmax": 120.0, "label": "ACHTUNG, LIEFERWAGEN!", "col": Color(1, 0.4, 0.2), "sfx": "gong"},
	"coaster": {"dur": 1.3, "dmg": 18.0, "knock": 900.0, "launch": 700.0, "band": 60.0, "zmax": 140.0, "label": "ACHTERBAHN!", "col": Color(1, 0.35, 0.6), "sfx": "coaster"},
	"zamboni": {"dur": 4.0, "dmg": 8.0, "knock": 520.0, "launch": 380.0, "band": 60.0, "zmax": 90.0, "label": "EISMASCHINE!", "col": Color(0.6, 0.85, 1.0), "sfx": "engine"},
	"barrel": {"dur": 2.2, "dmg": 14.0, "knock": 700.0, "launch": 520.0, "band": 50.0, "zmax": 80.0, "label": "FASS ROLLT!", "col": Color(1, 0.7, 0.3), "sfx": "crash"},
	"boar": {"dur": 1.8, "dmg": 16.0, "knock": 820.0, "launch": 560.0, "band": 50.0, "zmax": 70.0, "label": "WILDSCHWEIN!", "col": Color(0.85, 0.6, 0.35), "sfx": "crash"},
	"ball": {"dur": 2.4, "dmg": 13.0, "knock": 760.0, "launch": 760.0, "band": 70.0, "zmax": 330.0, "label": "RIESENBALL!", "col": Color(1, 1, 1), "sfx": "whoosh_heavy"},
	"chair": {"dur": 2.0, "dmg": 10.0, "knock": 620.0, "launch": 420.0, "band": 50.0, "zmax": 70.0, "label": "BÜROSTUHL!", "col": Color(0.5, 0.8, 1.0), "sfx": "whoosh"},
}
## Herabfallende Ereignisse auf markierte Stellen
const DROP := {
	"spot": {"n": 1, "gap": 0.0, "dmg": 16.0, "r": 120.0, "label": "", "sfx": "explode"},
	"pallet": {"n": 2, "gap": 0.7, "dmg": 15.0, "r": 120.0, "label": "PALETTE FÄLLT!", "sfx": "crash"},
	"firework": {"n": 3, "gap": 0.55, "dmg": 12.0, "r": 110.0, "label": "FEUERWERK!", "sfx": "firework"},
	"snowball": {"n": 4, "gap": 0.4, "dmg": 8.0, "r": 95.0, "label": "SCHNEEBALLSCHLACHT!", "sfx": "hit_kick"},
	"block": {"n": 3, "gap": 0.5, "dmg": 12.0, "r": 100.0, "label": "PIXEL-BLÖCKE!", "sfx": "land"},
}


func setup(a) -> void:
	arena = a
	stage = a.stage_name
	remote = a.net_role == "client"
	if Game.main and "--hz" in Game.main._args:
		next = 3.0
	if Game.main and "--hzslow" in Game.main._args:
		slow = 6.0
	top = Node2D.new()
	top.z_index = 44
	top.draw.connect(_draw_top)
	add_child(top)


func update(delta: float) -> void:
	next -= delta
	if next > 0.0:
		return
	next = randf_range(14.0, 22.0)
	var kinds: Array = {"studio": ["spot", "crane"], "strasse": ["van"], "dach": ["wind", "heli"], "buero": ["spot", "chair"], "rheinturm": ["wind", "heli"],
		"stadion": ["ball", "spot"], "flughafen": ["wind", "heli"], "baustelle": ["pallet", "crane"], "medienhafen": ["wind", "heli"], "eishalle": ["zamboni", "spot"],
		"kirmes": ["coaster", "firework"], "japantag": ["firework"], "weihnachtsmarkt": ["snowball"], "brauerei": ["barrel"], "wald": ["boar"],
		"retro": ["block"], "rhein": ["wind"], "karneval": ["firework"], "ubahn": ["wind"], "server": ["spot"]}.get(stage, [])
	if arena.stage and arena.stage.calm:
		return
	if kinds.is_empty():
		return
	var k: String = kinds[randi() % kinds.size()]
	var p := {}
	match k:
		"spot", "pallet", "firework", "snowball", "block":
			var xs := []
			for i in int(DROP[k].n):
				var tgt = _random_fighter()
				var pos: Vector2 = tgt.position if tgt else Vector2(arena.aw * 0.5, 560)
				xs.append(pos.x + randf_range(-60, 60))
			p = {"x": xs[0], "xs": xs, "y": 600.0}
		"crane", "van", "coaster", "zamboni", "barrel", "boar", "ball", "chair":
			p = {"dir": 1 if randf() < 0.5 else -1, "y": randf_range(480.0, 650.0)}
		"wind":
			p = {"dir": 1 if randf() < 0.5 else -1}
		"heli":
			p = {"dir": 1 if randf() < 0.5 else -1, "drops": [randf_range(0.3, 0.45), randf_range(0.55, 0.7)]}
	if arena.smash:
		if p.has("y"):
			p.y = 600.0
		if p.has("xs"):
			for i in p.xs.size():
				p.xs[i] = clampf(p.xs[i], arena.stage.stage_l + 60.0, arena.stage.stage_r - 60.0)
			p.x = p.xs[0]
	start(k, p)


func _random_fighter():
	var c := []
	for f in arena.fighters:
		if is_instance_valid(f) and f.visible and not f.dying:
			c.append(f)
	return c[randi() % c.size()] if c.size() > 0 else null


func start(k: String, p: Dictionary) -> void:
	var h := p.duplicate()
	h["k"] = k
	h["t"] = 0.0
	h["hit"] = {}
	list.append(h)
	if arena.net_role == "host":
		arena.net_events.append(["hz", k, p])
	if not h.has("xs") and DROP.has(k):
		h.xs = [h.x]
	if DROP.has(k):
		Game.play_sfx("whoosh", -6.0, 0.6)
		if str(DROP[k].label) != "":
			arena.hud.message(DROP[k].label, "", 0.9)
	elif SWEEP.has(k):
		var cf: Dictionary = SWEEP[k]
		arena.fx.popup(Vector2(arena.cam.position.x + h.dir * -420.0, h.y - 220.0), cf.label, cf.col, 34)
		Game.play_sfx(cf.sfx, -5.0, 1.8 if k == "van" else 1.0)
	match k:
		"wind":
			arena.hud.message("WINDBÖE!", "<<<" if h.dir < 0 else ">>>", 0.9)
			Game.play_sfx("whoosh", -2.0, 0.5)
		"heli":
			Game.play_sfx("whoosh", -6.0, 0.4)


func _process(delta: float) -> void:
	t += delta
	for h in list:
		h.t += delta
		match h.k:
			"spot", "pallet", "firework", "snowball", "block":
				var cf: Dictionary = DROP[h.k]
				for i in h.xs.size():
					var key := "b%d" % i
					if h.t >= 1.4 + i * float(cf.gap) and not h.has(key):
						h[key] = true
						var c := Vector2(h.xs[i], h.y)
						if h.k == "snowball":
							arena.fx.debris(c + Vector2(0, -20), Color(0.95, 0.97, 1.0))
						else:
							arena.fx.explosion(c)
							arena.fx.debris(c + Vector2(0, -20), Color(0.7, 0.7, 0.75) if h.k != "firework" else Color(1, 0.6, 0.3))
						arena.add_shake(6.0 if h.k == "snowball" else 12.0)
						Game.play_sfx(cf.sfx, -3.0, 1.2 if h.k == "spot" else 1.0)
						if not remote:
							for f in _fighters():
								if Vector2(f.position.x - c.x, (f.position.y - c.y) * 1.8).length() < float(cf.r) and f.z < 160.0:
									var dm: float = cf.dmg
									_hit(f, {"dmg": dm, "knock": 360.0, "launch": 720.0 * dm / 16.0, "heavy": dm > 10.0, "unblockable": true}, 1 if f.position.x >= c.x else -1)
				if h.t > 2.0 + h.xs.size() * float(cf.gap):
					h.done = true
			"crane", "van", "coaster", "zamboni", "barrel", "boar", "ball", "chair":
				var cf: Dictionary = SWEEP[h.k]
				var dur := 1.3 + float(cf.dur) * slow
				var x := _sweep_x(h)
				var yy: float = h.y - _sweep_lift(h)
				if not remote and h.t > 1.2:
					for f in _fighters():
						if h.hit.has(f):
							continue
						var dy: float = absf(f.position.y - h.y)
						if absf(f.position.x - x) < 90.0 and dy < float(cf.band) and absf(f.z - (h.y - yy)) < float(cf.zmax):
							h.hit[f] = true
							_hit(f, {"dmg": cf.dmg, "knock": cf.knock, "launch": cf.launch, "heavy": true, "unblockable": true}, h.dir)
				if h.t > dur:
					h.done = true
			"wind":
				if h.t > 0.5 and h.t < 4.5 and not remote:
					for f in _fighters():
						var push := 130.0 * (0.5 if f.state == S.BLOCK else 1.0) * (1.6 if f.z > 5.0 else 1.0)
						f.position.x += h.dir * push * delta
				if h.t > 4.8:
					h.done = true
			"heli":
				if not remote:
					for i in h.drops.size():
						var key := "d%d" % i
						if h.t / 6.0 > h.drops[i] and not h.has(key):
							h[key] = true
							var x := _heli_x(h)
							var kinds: Array = ItemScriptKinds()
							arena.spawn_item(kinds[randi() % kinds.size()], arena.clamp_item(Vector2(x, randf_range(500, 640))), true)
				if h.t > 6.0:
					h.done = true
	list = list.filter(func(h): return not h.get("done", false))
	queue_redraw()
	top.queue_redraw()


func ItemScriptKinds() -> Array:
	return load("res://scripts/item.gd").KINDS.keys()


func _fighters() -> Array:
	var arr := []
	for f in arena.fighters:
		if is_instance_valid(f) and f.visible and not f.dying and f.invuln <= 0.0 and f.state != S.FALLING:
			arr.append(f)
	return arr


func _hit(f, info: Dictionary, dir: int) -> void:
	var res: String = f.take_hit(info, dir, null)
	if res == "parried":
		return
	f.hitlag = maxf(f.hitlag, 0.1)
	var p: Vector2 = f.position + Vector2(0, -110.0 - f.z)
	arena.fx.impact(p, Color(1, 0.7, 0.2), true)
	arena.fx.spark(p, true)
	arena.add_shake(9.0)
	Game.play_sfx("hit_heavy", -1.0)


## Höhe über dem Boden (springender Ball)
func _sweep_lift(h: Dictionary) -> float:
	if h.k == "ball":
		return absf(sin(maxf(0.0, h.t - 1.2) * 4.5)) * 260.0
	return 0.0


func _sweep_x(h: Dictionary) -> float:
	var x0: float = -500.0 if h.dir > 0 else arena.aw + 500.0
	var x1: float = arena.aw + 500.0 if h.dir > 0 else -500.0
	var dur := float(SWEEP.get(h.k, SWEEP.van).dur) * slow
	return lerpf(x0, x1, clampf((h.t - 1.2) / dur, 0.0, 1.0))


func _heli_x(h: Dictionary) -> float:
	var x0: float = -600.0 if h.dir > 0 else arena.aw + 600.0
	var x1: float = arena.aw + 600.0 if h.dir > 0 else -600.0
	return lerpf(x0, x1, h.t / 6.0)


# ------------------------------------------------------------------ Zeichnen

func _draw() -> void:
	# Warnungen auf dem Boden
	for h in list:
		if DROP.has(h.k):
			var cf: Dictionary = DROP[h.k]
			for i in h.xs.size():
				var tt: float = h.t - i * float(cf.gap)
				if tt < 1.4:
					var a := 0.25 + 0.25 * sin(h.t * 25.0)
					var r: float = cf.r
					FD.ellipse(self, Vector2(h.xs[i], h.y), Vector2(r, r * 0.3) * (0.6 + maxf(tt, 0.0) / 3.5), Color(1, 0.15, 0.1, a))
					FD.xf3(self, Vector2(h.xs[i], h.y), 0.0, Vector2(1, 0.3))
					FD.arc(self, Vector2.ZERO, r, 0, TAU, 30, Color(1, 0.2, 0.1, 0.9), 6.0)
					FD.xf3(self, Vector2.ZERO)
		elif SWEEP.has(h.k) and h.t < 1.3:
			var lane_col := Color(1, 0.8, 0.1, 0.18 + 0.12 * sin(h.t * 20.0))
			FD.rect(self, Rect2(-600, h.y - 40, arena.aw + 1200, 80), lane_col)


func _draw_top() -> void:
	for h in list:
		if DROP.has(h.k):
			for i in h.xs.size():
				var tt: float = h.t - i * float(DROP[h.k].gap)
				if tt >= 0.0 and tt < 1.4:
					_drop_art(h.k, h.xs[i], lerpf(-700.0, h.y - 40.0, pow(tt / 1.4, 2.0)))
		elif SWEEP.has(h.k) and not h.k in ["crane", "van"]:
			_sweep_art(h, _sweep_x(h), h.y - _sweep_lift(h))
		match h.k:
			"crane":
				var x := _sweep_x(h)
				var y: float = h.y - 150.0
				FD.line(top, Vector2(x - h.dir * 900.0, y - 300.0), Vector2(x, y), Color(0.08, 0.08, 0.1), 22.0)
				FD.line(top, Vector2(x - h.dir * 900.0, y - 300.0), Vector2(x, y), Color(0.85, 0.75, 0.2), 12.0)
				FD.rect(top, Rect2(x - 50, y - 36, 100, 72), Color(0.08, 0.08, 0.1))
				FD.rect(top, Rect2(x - 44, y - 30, 88, 60), Color(0.25, 0.25, 0.3))
				FD.circle(top, Vector2(x + h.dir * 50.0, y), 24.0, Color(0.08, 0.08, 0.1))
				FD.circle(top, Vector2(x + h.dir * 50.0, y), 14.0, Color(0.3, 0.5, 1.0))
				if int(t * 6.0) % 2 == 0:
					FD.circle(top, Vector2(x - h.dir * 30.0, y - 22), 6.0, Color(1, 0.2, 0.2))
			"van":
				var x := _sweep_x(h)
				var y: float = h.y
				var d: float = h.dir
				FD.ellipse(top, Vector2(x, y + 6), Vector2(150, 24), Color(0, 0, 0, 0.35))
				FD.rect(top, Rect2(x - 150, y - 170, 300, 150), Color(0.05, 0.05, 0.08))
				FD.rect(top, Rect2(x - 144, y - 164, 300 - 12, 138), Color(0.95, 0.95, 0.97))
				FD.rect(top, Rect2(x - 144, y - 110, 288, 22), Color(1, 0.45, 0.1))
				FD.rect(top, Rect2(x + d * 80.0 - 40, y - 156, 80, 50), Color(0.35, 0.6, 0.9))
				for wx in [-95.0, 95.0]:
					FD.circle(top, Vector2(x + wx, y - 20), 28.0, Color(0.05, 0.05, 0.08))
					FD.circle(top, Vector2(x + wx, y - 20), 13.0, Color(0.6, 0.6, 0.65))
				FD.circle(top, Vector2(x + d * 146.0, y - 50), 10.0, Color(1, 1, 0.7))
				for i in 4:
					FD.line(top, Vector2(x - d * (170.0 + i * 30.0), y - 140 + i * 30), Vector2(x - d * (260.0 + i * 50.0), y - 140 + i * 30), Color(1, 1, 1, 0.5), 4.0)
			"wind":
				if h.t > 0.3 and h.t < 4.6:
					var cx: float = arena.cam.position.x
					for i in 24:
						var wx := cx - 900.0 + fmod(i * 157.0 + h.t * 1400.0 * h.dir, 1800.0) * (1 if h.dir > 0 else 1)
						if h.dir < 0:
							wx = cx + 900.0 - fmod(i * 157.0 + h.t * 1400.0, 1800.0)
						var wy := 260.0 + fmod(i * 61.0, 460.0)
						FD.line(top, Vector2(wx, wy), Vector2(wx - h.dir * 90.0, wy), Color(1, 1, 1, 0.35), 3.0)
			"heli":
				var x := _heli_x(h)
				var y := -60.0 + sin(h.t * 2.0) * 20.0
				var d: float = h.dir
				FD.line(top, Vector2(x - d * 60.0, y), Vector2(x - d * 170.0, y - 14), Color(0.1, 0.1, 0.14), 12.0)
				FD.ellipse(top, Vector2(x, y), Vector2(80, 42), Color(0.1, 0.1, 0.14))
				FD.ellipse(top, Vector2(x, y), Vector2(74, 36), Color(0.85, 0.25, 0.2))
				FD.ellipse(top, Vector2(x + d * 30.0, y - 8), Vector2(28, 18), Color(0.5, 0.8, 1.0))
				var rw := 150.0 * absf(sin(t * 40.0))
				FD.line(top, Vector2(x - rw, y - 46), Vector2(x + rw, y - 46), Color(0.1, 0.1, 0.14, 0.8), 6.0)
				FD.line(top, Vector2(x, y - 42), Vector2(x, y - 30), Color(0.1, 0.1, 0.14), 6.0)


func _drop_art(k: String, x: float, y: float) -> void:
	var ink := Color(0.06, 0.06, 0.08)
	match k:
		"spot":
			FD.line(top, Vector2(x, -900), Vector2(x, y - 40), Color(0.1, 0.1, 0.12), 4.0)
			FD.rect(top, Rect2(x - 46, y - 70, 92, 70), ink)
			FD.rect(top, Rect2(x - 40, y - 64, 80, 58), Color(0.3, 0.3, 0.34))
			FD.circle(top, Vector2(x, y - 6), 30.0, Color(1, 0.95, 0.7))
		"pallet":
			FD.line(top, Vector2(x - 40, -900), Vector2(x - 40, y - 80), Color(0.1, 0.1, 0.12), 3.0)
			FD.line(top, Vector2(x + 40, -900), Vector2(x + 40, y - 80), Color(0.1, 0.1, 0.12), 3.0)
			FD.rect(top, Rect2(x - 70, y - 90, 140, 90), ink)
			for i in 3:
				FD.rect(top, Rect2(x - 64, y - 84 + i * 28, 128, 22), Color(0.75, 0.55, 0.3))
			FD.rect(top, Rect2(x - 50, y - 120, 100, 34), Color(0.8, 0.8, 0.82))
		"firework":
			FD.line(top, Vector2(x, y - 120), Vector2(x, y - 20), ink, 10.0)
			FD.line(top, Vector2(x, y - 120), Vector2(x, y - 20), Color(1, 0.3, 0.3), 6.0)
			FD.glow(top, Vector2(x, y - 130), 40.0, Color(1, 0.8, 0.3, 0.8))
			for i in 4:
				FD.line(top, Vector2(x, y - 130), Vector2(x + sin(i * 1.7) * 18.0, y - 170 - i * 20.0), Color(1, 0.9, 0.5, 0.6), 3.0)
		"snowball":
			FD.circle(top, Vector2(x, y - 30), 32.0, ink)
			FD.circle(top, Vector2(x, y - 30), 27.0, Color(0.96, 0.97, 1.0))
			FD.circle(top, Vector2(x - 8, y - 40), 8.0, Color(1, 1, 1))
		"block":
			FD.rect(top, Rect2(x - 56, y - 112, 112, 112), ink)
			FD.rect(top, Rect2(x - 50, y - 106, 100, 100), Color(0.75, 0.38, 0.2))
			FD.rect(top, Rect2(x - 50, y - 106, 100, 12), Color(0.9, 0.55, 0.3))
			FD.rect(top, Rect2(x - 50, y - 58, 100, 4), Color(0.4, 0.2, 0.1))


func _sweep_art(h: Dictionary, x: float, y: float) -> void:
	var ink := Color(0.06, 0.06, 0.08)
	var d: float = h.dir
	match h.k:
		"coaster":
			for j in 3:
				var cx2 := x - d * j * 170.0
				FD.rect(top, Rect2(cx2 - 80, y - 120, 160, 100), ink)
				FD.rect(top, Rect2(cx2 - 74, y - 114, 148, 88), [Color(0.95, 0.3, 0.5), Color(0.3, 0.6, 1.0), Color(1, 0.8, 0.25)][j])
				FD.circle(top, Vector2(cx2, y - 132), 18.0, Color(0.95, 0.8, 0.65))
				FD.line(top, Vector2(cx2 - 20, y - 140), Vector2(cx2 - 34, y - 180), Color(0.95, 0.8, 0.65), 7.0)
				for wx: float in [-50.0, 50.0]:
					FD.circle(top, Vector2(cx2 + wx, y - 18), 16.0, ink)
		"zamboni":
			FD.rect(top, Rect2(x - 130, y - 150, 260, 130), ink)
			FD.rect(top, Rect2(x - 124, y - 144, 248, 118), Color(0.95, 0.96, 0.98))
			FD.rect(top, Rect2(x - 124, y - 100, 248, 18), Color(0.2, 0.45, 0.85))
			FD.rect(top, Rect2(x - d * 40.0 - 40, y - 210, 80, 66), Color(0.3, 0.55, 0.85))
			FD.circle(top, Vector2(x - d * 40.0, y - 222), 20.0, Color(0.95, 0.8, 0.65))
			for wx: float in [-80.0, 80.0]:
				FD.circle(top, Vector2(x + wx, y - 18), 22.0, ink)
		"barrel":
			var rot: float = h.t * 9.0 * d
			FD.circle(top, Vector2(x, y - 70), 72.0, ink)
			FD.circle(top, Vector2(x, y - 70), 66.0, Color(0.6, 0.38, 0.18))
			for i in 4:
				var a: float = rot + i * PI * 0.5
				FD.line(top, Vector2(x, y - 70) + Vector2(cos(a), sin(a)) * 20.0, Vector2(x, y - 70) + Vector2(cos(a), sin(a)) * 62.0, Color(0.3, 0.2, 0.1), 5.0)
			FD.arc(top, Vector2(x, y - 70), 50.0, 0, TAU, 24, Color(0.35, 0.33, 0.32), 6.0)
		"boar":
			FD.ellipse(top, Vector2(x, y - 70), Vector2(110, 58), ink)
			FD.ellipse(top, Vector2(x, y - 70), Vector2(104, 52), Color(0.4, 0.28, 0.2))
			FD.ellipse(top, Vector2(x + d * 100.0, y - 76), Vector2(44, 32), Color(0.35, 0.24, 0.17))
			FD.circle(top, Vector2(x + d * 136.0, y - 72), 12.0, Color(0.5, 0.35, 0.3))
			FD.line(top, Vector2(x + d * 128.0, y - 64), Vector2(x + d * 150.0, y - 92), Color(0.95, 0.92, 0.85), 5.0)
			FD.circle(top, Vector2(x + d * 108.0, y - 90), 5.0, ink)
			for lx: float in [-60.0, -30.0, 40.0, 70.0]:
				var sw := sin(h.t * 30.0 + lx) * 12.0
				FD.line(top, Vector2(x + lx, y - 30), Vector2(x + lx + sw, y), ink, 10.0)
		"ball":
			var rot2: float = h.t * 8.0 * d
			FD.circle(top, Vector2(x, y - 90), 92.0, ink)
			FD.circle(top, Vector2(x, y - 90), 86.0, Color(0.97, 0.97, 0.97))
			for i in 5:
				var a2: float = rot2 + i * TAU / 5.0
				FD.circle(top, Vector2(x, y - 90) + Vector2(cos(a2), sin(a2)) * 52.0, 20.0, Color(0.1, 0.1, 0.12))
			FD.circle(top, Vector2(x, y - 90), 22.0, Color(0.1, 0.1, 0.12))
			FD.ellipse(top, Vector2(x, h.y + 6), Vector2(80, 16) * (1.0 - (h.y - y) / 400.0), Color(0, 0, 0, 0.3))
		"chair":
			FD.rect(top, Rect2(x - d * 30.0 - 14, y - 190, 28, 100), ink)
			FD.rect(top, Rect2(x - d * 30.0 - 10, y - 186, 20, 92), Color(0.2, 0.3, 0.5))
			FD.rect(top, Rect2(x - 60, y - 100, 120, 24), Color(0.2, 0.3, 0.5))
			FD.line(top, Vector2(x, y - 76), Vector2(x, y - 24), ink, 8.0)
			for wx: float in [-50.0, 0.0, 50.0]:
				FD.circle(top, Vector2(x + wx, y - 14), 12.0, ink)
