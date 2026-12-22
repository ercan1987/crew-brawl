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
	var kinds: Array = {"studio": ["spot", "crane"], "strasse": ["van"], "dach": ["wind", "heli"], "buero": ["spot"], "rheinturm": ["wind"],
		"stadion": ["spot"], "flughafen": ["wind", "heli"], "baustelle": ["crane", "spot"], "medienhafen": ["wind"], "eishalle": ["spot"]}.get(stage, [])
	if kinds.is_empty():
		return
	var k: String = kinds[randi() % kinds.size()]
	var p := {}
	match k:
		"spot":
			var tgt = _random_fighter()
			var pos: Vector2 = tgt.position if tgt else Vector2(arena.aw * 0.5, 560)
			p = {"x": pos.x + randf_range(-40, 40), "y": pos.y}
		"crane":
			p = {"dir": 1 if randf() < 0.5 else -1, "y": randf_range(480.0, 650.0)}
		"van":
			p = {"dir": 1 if randf() < 0.5 else -1, "y": randf_range(480.0, 650.0)}
		"wind":
			p = {"dir": 1 if randf() < 0.5 else -1}
		"heli":
			p = {"dir": 1 if randf() < 0.5 else -1, "drops": [randf_range(0.3, 0.45), randf_range(0.55, 0.7)]}
	if arena.smash:
		if p.has("y"):
			p.y = 600.0
		if p.has("x"):
			p.x = clampf(p.x, arena.stage.stage_l + 60.0, arena.stage.stage_r - 60.0)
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
	match k:
		"spot":
			Game.play_sfx("whoosh", -6.0, 0.6)
		"crane":
			arena.fx.popup(Vector2(arena.cam.position.x + h.dir * -420.0, h.y - 220.0), "KAMERAKRAN!", Color(1, 0.8, 0.2), 34)
		"van":
			arena.fx.popup(Vector2(arena.cam.position.x + h.dir * -420.0, h.y - 220.0), "ACHTUNG, LIEFERWAGEN!", Color(1, 0.4, 0.2), 34)
			Game.play_sfx("gong", -6.0, 1.8)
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
			"spot":
				if h.t >= 1.4 and not h.get("boom", false):
					h.boom = true
					var c := Vector2(h.x, h.y)
					arena.fx.explosion(c)
					arena.fx.debris(c + Vector2(0, -20), Color(0.7, 0.7, 0.75))
					arena.add_shake(12.0)
					Game.play_sfx("explode", -3.0, 1.2)
					if not remote:
						for f in _fighters():
							if Vector2(f.position.x - c.x, (f.position.y - c.y) * 1.8).length() < 120.0 and f.z < 160.0:
								_hit(f, {"dmg": 16.0, "knock": 360.0, "launch": 720.0, "heavy": true, "unblockable": true}, 1 if f.position.x >= c.x else -1)
			"crane", "van":
				var dur := 1.3 + (2.0 if h.k == "crane" else 1.6) * slow
				var x := _sweep_x(h)
				if not remote and h.t > 1.2:
					for f in _fighters():
						if h.hit.has(f):
							continue
						var dy: float = absf(f.position.y - h.y)
						if absf(f.position.x - x) < 90.0 and dy < (55.0 if h.k == "van" else 45.0) and f.z < (120.0 if h.k == "van" else 200.0):
							h.hit[f] = true
							if h.k == "van":
								_hit(f, {"dmg": 20.0, "knock": 950.0, "launch": 620.0, "heavy": true, "unblockable": true}, h.dir)
							else:
								_hit(f, {"dmg": 12.0, "knock": 600.0, "launch": 480.0, "heavy": true, "unblockable": true}, h.dir)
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
		if h.k == "spot" and h.t > 2.0:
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


func _sweep_x(h: Dictionary) -> float:
	var x0: float = -500.0 if h.dir > 0 else arena.aw + 500.0
	var x1: float = arena.aw + 500.0 if h.dir > 0 else -500.0
	var dur := (2.0 if h.k == "crane" else 1.6) * slow
	return lerpf(x0, x1, clampf((h.t - 1.2) / dur, 0.0, 1.0))


func _heli_x(h: Dictionary) -> float:
	var x0: float = -600.0 if h.dir > 0 else arena.aw + 600.0
	var x1: float = arena.aw + 600.0 if h.dir > 0 else -600.0
	return lerpf(x0, x1, h.t / 6.0)


# ------------------------------------------------------------------ Zeichnen

func _draw() -> void:
	# Warnungen auf dem Boden
	for h in list:
		match h.k:
			"spot":
				if h.t < 1.4:
					var a := 0.25 + 0.25 * sin(h.t * 25.0)
					FD.ellipse(self, Vector2(h.x, h.y), Vector2(120, 36) * (0.6 + h.t / 3.5), Color(1, 0.15, 0.1, a))
					FD.xf3(self, Vector2(h.x, h.y), 0.0, Vector2(1, 0.3))
					FD.arc(self, Vector2.ZERO, 120.0, 0, TAU, 30, Color(1, 0.2, 0.1, 0.9), 6.0)
					FD.xf3(self, Vector2.ZERO)
			"crane", "van":
				if h.t < 1.3:
					var lane_col := Color(1, 0.8, 0.1, 0.18 + 0.12 * sin(h.t * 20.0))
					FD.rect(self, Rect2(-600, h.y - 40, arena.aw + 1200, 80), lane_col)


func _draw_top() -> void:
	for h in list:
		match h.k:
			"spot":
				if h.t < 1.4:
					var y: float = lerpf(-700.0, h.y - 40.0, pow(h.t / 1.4, 2.0))
					FD.line(top, Vector2(h.x, -900), Vector2(h.x, y - 40), Color(0.1, 0.1, 0.12), 4.0)
					FD.rect(top, Rect2(h.x - 46, y - 70, 92, 70), Color(0.06, 0.06, 0.08))
					FD.rect(top, Rect2(h.x - 40, y - 64, 80, 58), Color(0.3, 0.3, 0.34))
					FD.circle(top, Vector2(h.x, y - 6), 30.0, Color(1, 0.95, 0.7))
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
