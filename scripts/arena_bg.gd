extends Node2D
## Arena-Hintergründe im 2.5D-Comic-Look. layer: far / mid / floor / lights. stage: studio / strasse / dach

var stage := "studio"
var layer := "far"
var aw := 2000.0
var y0 := 430.0     # Bodenkante hinten
var y1 := 690.0     # Bodenkante vorne
var t := 0.0
var rng := RandomNumberGenerator.new()
var hype := 0.0          # Publikum jubelt nach harten Treffern
var rows: Array = []
var gl: Array = []        # Leuchtquellen dieser Ebene, additiv gezeichnet (Bloom)
var glo: Node2D


func _ready() -> void:
	if layer == "crowd":
		_build_crowd()
	glo = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glo.material = m
	glo.draw.connect(_draw_glo)
	add_child(glo)
	queue_redraw()


## Leuchtquelle merken: k = "glow" (r: float), "ell" (r: Vector2), "ring", "cone" (p = Spitze, r = Vector3(x links, x rechts, y unten))
func _g(k: String, p: Vector2, r, col: Color) -> void:
	gl.append([k, p, r, col])


func _draw_glo() -> void:
	for e in gl:
		var col: Color = e[3]
		match e[0]:
			"glow":
				FD.glow(glo, e[1], e[2], col)
			"ell":
				FD.glow_e(glo, e[1], e[2], col)
			"ring":
				FD.ring(glo, e[1], e[2], col)
			"cone":
				var b: Vector3 = e[2]
				FD.cone(glo, e[1], b.x, b.y, b.z, col)


func _process(delta: float) -> void:
	t += delta
	hype = maxf(0.0, hype - delta * 0.5)
	if layer in ["lights", "anim"]:
		queue_redraw()
	elif layer == "crowd":
		for i in rows.size():
			var r: Node2D = rows[i]
			var sp := 5.0 + hype * 6.0 + (i % 2) * 1.3
			var amp := 2.0 + hype * 9.0
			r.position.y = -absf(sin(t * sp + i * 1.7)) * amp


## Publikum als statische Reihen, die nur als Ganzes wippen (kostet fast nichts)
func _build_crowd() -> void:
	var L := -700.0
	var R := aw + 700.0
	for row in 3:
		for half in 2:
			var n := Node2D.new()
			var y := 352.0 + row * 30.0
			var seed_v := row * 10 + half
			n.draw.connect(func():
				var r := RandomNumberGenerator.new()
				r.seed = 4711 + seed_v
				var x := L + half * 17.0
				var shade := 0.55 + row * 0.18
				while x < R:
					var skin: Color = [Color(0.93, 0.76, 0.62), Color(0.8, 0.6, 0.45), Color(0.55, 0.38, 0.28), Color(0.98, 0.84, 0.72)][r.randi() % 4]
					var hair: Color = [Color(0.15, 0.1, 0.08), Color(0.45, 0.3, 0.15), Color(0.85, 0.7, 0.35), Color(0.6, 0.2, 0.1), Color(0.2, 0.2, 0.22)][r.randi() % 5]
					var shirt := Color.from_hsv(r.randf(), 0.55, 0.75)
					var hx := x + r.randf_range(-3, 3)
					FD.rect(n, Rect2(hx - 14, y + 10, 28, 40), (shirt * shade).darkened(0.1))
					FD.circle(n, Vector2(hx, y), 12.0, skin * shade)
					FD.rect(n, Rect2(hx - 12, y - 13, 24, 8), hair * shade)
					if r.randf() < 0.18:
						# Arme hoch
						FD.line(n, Vector2(hx - 12, y + 14), Vector2(hx - 20, y - 18), skin * shade, 6.0)
						FD.line(n, Vector2(hx + 12, y + 14), Vector2(hx + 20, y - 18), skin * shade, 6.0)
					x += 34.0)
			add_child(n)
			rows.append(n)


func _grad(r: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))


func _draw() -> void:
	rng.seed = hash(stage + layer)
	gl.clear()
	match stage:
		"studio":
			_studio()
		"strasse":
			_strasse()
		"dach":
			_dach()
		"rhein":
			_rhein()
		"karneval":
			_karneval()
		"server":
			_server()
	if glo:
		glo.visible = Game.gfx_level >= 2 or (Game.gfx_level == 1 and layer != "lights")
		glo.queue_redraw()


# ------------------------------------------------------------------ Studio

func _studio() -> void:
	var L := -1600.0
	var R := aw + 1600.0
	match layer:
		"far":
			_grad(Rect2(L, -900, R - L, 1500), Color(0.02, 0.02, 0.06), Color(0.08, 0.06, 0.16))
			# Publikumsränge im Dunkeln
			_g("ell", Vector2(aw * 0.5, 260), Vector2(2200, 260), Color(0.35, 0.15, 0.55, 0.35))
			for row in 4:
				var y := 300.0 + row * 34.0
				var x := L
				while x < R:
					FD.circle(self, Vector2(x, y), 13.0, Color(0.05, 0.05, 0.1))
					FD.rect(self, Rect2(x - 15, y + 8, 30, 30), Color(0.05, 0.05, 0.1))
					x += 34.0 + rng.randf_range(-4, 4)
		"mid":
			# Rückwand mit LED-Wand
			_grad(Rect2(-400, -300, aw + 800, 640), Color(0.08, 0.07, 0.15), Color(0.14, 0.12, 0.24))
			var wall := Rect2(aw * 0.5 - 620, -120, 1240, 400)
			FD.rect(self, wall.grow(14), Color(0.03, 0.03, 0.05))
			_grad(wall, Color(0.15, 0.25, 0.85), Color(0.55, 0.15, 0.65))
			for i in 40:
				FD.line(self, Vector2(wall.position.x + i * 31.0, wall.position.y), Vector2(wall.position.x + i * 31.0, wall.end.y), Color(0, 0, 0, 0.18), 2.0)
			for i in 13:
				FD.line(self, Vector2(wall.position.x, wall.position.y + i * 31.0), Vector2(wall.end.x, wall.position.y + i * 31.0), Color(0, 0, 0, 0.18), 2.0)
			Game.text(self, Vector2(wall.position.x, wall.position.y + 210), "CREW BRAWL", 150, Color(1, 0.78, 0.2), HORIZONTAL_ALIGNMENT_CENTER, wall.size.x, 16)
			Game.text(self, Vector2(wall.position.x, wall.position.y + 280), "LIVE AUS DÜSSELDORF", 44, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, wall.size.x, 8)
			FD.fade(self, Rect2(wall.position.x, wall.position.y, wall.size.x, 120), Color(1, 1, 1, 0.12))
			_g("ell", wall.get_center(), wall.size * 0.75, Color(0.4, 0.25, 0.9, 0.5))
			_g("ell", Vector2(wall.get_center().x, wall.position.y + 190), Vector2(520, 110), Color(1, 0.6, 0.15, 0.35))
			# Seitliche Monitore
			for side in [-1, 1]:
				var cx: float = aw * 0.5 + side * 860.0
				FD.rect(self, Rect2(cx - 120, -40, 240, 150).grow(10), Color(0.03, 0.03, 0.05))
				_grad(Rect2(cx - 120, -40, 240, 150), Color(0.9, 0.3, 0.4), Color(0.3, 0.2, 0.7))
				Game.text(self, Vector2(cx - 120, 50), "REC", 40, Color(1, 0.25, 0.25), HORIZONTAL_ALIGNMENT_CENTER, 240, 6)
				_g("ell", Vector2(cx, 35), Vector2(230, 150), Color(0.8, 0.25, 0.6, 0.4))
			# Traverse oben
			FD.rect(self, Rect2(-400, -340, aw + 800, 26), Color(0.25, 0.25, 0.3))
			for i in 60:
				var x := -400.0 + i * 50.0
				FD.line(self, Vector2(x, -340), Vector2(x + 25, -314), Color(0.15, 0.15, 0.2), 4.0)
			# Kameras auf Stativen am Rand
			for cx in [120.0, aw - 120.0]:
				_camera_rig(Vector2(cx, 400))
		"floor":
			# glänzender Studioboden mit Perspektive
			_grad(Rect2(-1600, y0 - 10, aw + 3200, 900), Color(0.24, 0.2, 0.4), Color(0.08, 0.07, 0.16))
			var vp := Vector2(aw * 0.5, -600.0)
			var x := -1600.0
			while x <= aw + 1600.0:
				var top := Vector2(x, y0)
				var dirv := (top - vp).normalized()
				FD.line(self, top, top + dirv * ((y1 + 200 - y0) / dirv.y), Color(0.5, 0.6, 1.0, 0.2), 2.0)
				x += 110.0
			for i in 7:
				var yy := y0 + pow(i / 6.0, 1.4) * (y1 + 120 - y0)
				FD.line(self, Vector2(-1600, yy), Vector2(aw + 1600, yy), Color(0.5, 0.6, 1.0, 0.18), 2.0)
			# Mittelkreis mit Logo-Farbe
			FD.xf3(self, Vector2(aw * 0.5, (y0 + y1) * 0.5 + 20), 0.0, Vector2(1.0, 0.28))
			FD.arc(self, Vector2.ZERO, 330.0, 0, TAU, 48, Color(1, 0.75, 0.2, 0.35), 10.0)
			FD.arc(self, Vector2.ZERO, 300.0, 0, TAU, 48, Color(1, 0.4, 0.8, 0.2), 4.0)
			FD.xf3(self, Vector2.ZERO)
			# Spiegelung der LED-Wand
			_grad(Rect2(aw * 0.5 - 620, y0, 1240, 160), Color(0.35, 0.25, 0.8, 0.18), Color(0.35, 0.25, 0.8, 0.0))
			# LED-Kante vorne + Wände
			FD.rect(self, Rect2(-1600, y1 + 26, aw + 3200, 8), Color(1, 0.7, 0.2, 0.8))
			_walls(Color(0.18, 0.16, 0.26), Color(1, 0.7, 0.2))
		"anim":
			# LED-Wand: Equalizer + Farbpuls
			var wall := Rect2(aw * 0.5 - 620, -120, 1240, 400)
			var pulse := 0.06 + 0.05 * sin(t * 2.0) + hype * 0.12
			FD.rect(self, wall, Color.from_hsv(fmod(t * 0.05, 1.0), 0.7, 1.0, pulse))
			for i in 40:
				var h := (0.25 + 0.75 * absf(sin(t * (3.0 + i * 0.37) + i))) * (45.0 + hype * 70.0)
				FD.rect(self, Rect2(wall.position.x + 8 + i * 31.0, wall.end.y - h, 22, h), Color.from_hsv(fmod(i / 40.0 + t * 0.1, 1.0), 0.75, 1.0, 0.38))
			# Handylichter im Publikum
			for i in 26:
				var x := -500.0 + fmod(i * 197.0, aw + 1000.0)
				var y := 330.0 + (i % 3) * 30.0 + sin(t * 3.0 + i) * 4.0
				var ph := 0.5 + 0.4 * sin(t * 6.0 + i)
				FD.circle(self, Vector2(x + sin(t * 1.5 + i) * 10.0, y), 4.0, Color(1, 1, 0.85, ph))
				_g("glow", Vector2(x + sin(t * 1.5 + i) * 10.0, y), 22.0, Color(1, 0.95, 0.7, ph * 0.6))
			_g("ell", wall.get_center() + Vector2(0, 120), Vector2(640, 140), Color.from_hsv(fmod(t * 0.05, 1.0), 0.7, 1.0, 0.25 + hype * 0.3))
		"lights":
			for i in 6:
				var x := aw * 0.5 + (i - 2.5) * 330.0
				var sway := sin(t * 0.8 + i) * 160.0
				var c := Color.from_hsv(fmod(i * 0.17 + t * 0.03, 1.0), 0.55, 1.0, 0.3 + hype * 0.15)
				_g("cone", Vector2(x, -316), Vector3(x + sway - 190, x + sway + 190, y1 + 40), c)
				_g("ell", Vector2(x + sway, y1 - 60), Vector2(200, 40), Color(c, 0.25))
				FD.circle(self, Vector2(x, -316), 18.0, Color(0.03, 0.03, 0.05))
				FD.circle(self, Vector2(x, -316), 13.0, Color(1, 0.97, 0.88))
				_g("glow", Vector2(x, -316), 70.0, Color(c, 0.9))


func _camera_rig(p: Vector2) -> void:
	var o := Color(0.03, 0.03, 0.05)
	FD.line(self, p, p + Vector2(-40, 0), o, 6)
	FD.line(self, p + Vector2(0, -150), p + Vector2(-45, 0), o, 6)
	FD.line(self, p + Vector2(0, -150), p + Vector2(45, 0), o, 6)
	FD.line(self, p + Vector2(0, -150), p + Vector2(0, 0), o, 6)
	FD.rect(self, Rect2(p.x - 60, p.y - 210, 110, 64), o)
	FD.rect(self, Rect2(p.x + 50, p.y - 196, 30, 36), o)
	FD.circle(self, Vector2(p.x - 40, p.y - 176), 8, Color(1, 0.2, 0.2))
	_g("glow", Vector2(p.x - 40, p.y - 176), 40.0, Color(1, 0.2, 0.15, 0.8))


func _walls(col: Color, accent: Color) -> void:
	for side in [0, 1]:
		var x := -60.0 if side == 0 else aw
		draw_colored_polygon(PackedVector2Array([Vector2(x, y0 - 260), Vector2(x + 60, y0 - 260), Vector2(x + 60, y1 + 40), Vector2(x, y1 + 40)]), col)
		FD.rect(self, Rect2(x + (52 if side == 0 else 0), y0 - 260, 8, y1 - y0 + 300), accent)


# ------------------------------------------------------------------ Straße

func _strasse() -> void:
	match layer:
		"far":
			_grad(Rect2(-1600, -900, aw + 3200, 1360), Color(0.03, 0.04, 0.16), Color(0.32, 0.2, 0.45))
			for i in 160:
				FD.circle(self, Vector2(rng.randf_range(-1600, aw + 1600), rng.randf_range(-900, 150)), rng.randf_range(0.8, 2.2), Color(1, 1, 1, rng.randf_range(0.3, 0.9)))
			_g("glow", Vector2(aw * 0.3, -200), 320.0, Color(0.55, 0.6, 0.9, 0.45))
			FD.circle(self, Vector2(aw * 0.3, -200), 52, Color(1, 0.96, 0.82))
			FD.circle(self, Vector2(aw * 0.3 + 14, -212), 12, Color(0.85, 0.8, 0.7))
			FD.circle(self, Vector2(aw * 0.3 - 18, -186), 8, Color(0.88, 0.84, 0.74))
			_g("ell", Vector2(aw * 0.5, 400), Vector2(aw + 2400, 260), Color(1, 0.45, 0.35, 0.3))
			var x := -1600.0
			while x < aw + 1600.0:
				var w := rng.randf_range(60, 150)
				var h := rng.randf_range(160, 420)
				FD.rect(self, Rect2(x, 420 - h, w, h + 60), Color(0.1, 0.09, 0.25))
				for wy in range(int(420 - h + 14), 410, 20):
					for wx in range(int(x + 8), int(x + w - 8), 16):
						if rng.randf() < 0.2:
							FD.rect(self, Rect2(wx, wy, 6, 8), Color(1, 0.85, 0.45, 0.55))
				x += w + rng.randf_range(-10, 20)
		"mid":
			var signs := ["DÖNER", "SPÄTI", "KIOSK", "MERCH", "PIZZA", "BAR", "GYM", "IMBISS"]
			var palette := [Color(0.25, 0.16, 0.3), Color(0.18, 0.2, 0.32), Color(0.3, 0.2, 0.22), Color(0.2, 0.24, 0.26)]
			var neon := [Color(1, 0.3, 0.6), Color(0.3, 0.9, 1), Color(1, 0.8, 0.2), Color(0.5, 1, 0.4)]
			var x := -1200.0
			var i := 0
			while x < aw + 1200.0:
				var w := rng.randf_range(240, 360)
				var h := rng.randf_range(380, 560)
				var top := 420.0 - h
				var c: Color = palette[i % palette.size()]
				FD.rect(self, Rect2(x, top, w, h + 20), c)
				FD.rect(self, Rect2(x, top, w * 0.25, h + 20), c.darkened(0.15))
				for wy in range(int(top + 30), 280, 52):
					for wx in range(int(x + 22), int(x + w - 40), 58):
						FD.rect(self, Rect2(wx - 3, wy - 3, 36, 36), c.darkened(0.45))
						FD.rect(self, Rect2(wx, wy, 30, 30), Color(1, 0.82, 0.45) if rng.randf() < 0.45 else Color(0.12, 0.12, 0.2))
				FD.rect(self, Rect2(x + 20, 320, w - 40, 100), Color(0.08, 0.08, 0.14))
				FD.rect(self, Rect2(x + 30, 336, (w - 60) * 0.55, 84), Color(0.95, 0.85, 0.55, 0.35))
				_g("ell", Vector2(x + 30 + (w - 60) * 0.275, 378), Vector2((w - 60) * 0.4, 60), Color(1, 0.75, 0.4, 0.3))
				FD.fade(self, Rect2(x, top, w, 140), Color(1, 1, 1, 0.07))
				var nc: Color = neon[i % neon.size()]
				var sr := Rect2(x + 26, 276, w - 52, 36)
				FD.rect(self, sr.grow(5), Color(nc, 0.25))
				FD.rect(self, sr, Color(0.06, 0.05, 0.1))
				draw_string(Game.font, Vector2(sr.position.x, sr.position.y + 30), signs[i % signs.size()], HORIZONTAL_ALIGNMENT_CENTER, sr.size.x, 32, nc)
				_g("ell", sr.get_center(), Vector2(sr.size.x * 0.75, 60), Color(nc, 0.55))
				x += w + 8
				i += 1
		"floor":
			FD.rect(self, Rect2(-1600, 400, aw + 3200, 40), Color(0.42, 0.4, 0.45))
			FD.rect(self, Rect2(-1600, 436, aw + 3200, 8), Color(0.6, 0.58, 0.62))
			_grad(Rect2(-1600, 444, aw + 3200, 700), Color(0.17, 0.16, 0.22), Color(0.08, 0.07, 0.12))
			var x := -1600.0
			while x < aw + 1600.0:
				FD.rect(self, Rect2(x, 570, 100, 8), Color(0.85, 0.8, 0.5, 0.6))
				x += 200.0
			for k in 14:
				var p := Vector2(rng.randf_range(0, aw), rng.randf_range(470, 690))
				var pts := PackedVector2Array()
				for a in 16:
					var ang := TAU * a / 16.0
					pts.append(p + Vector2(cos(ang) * 50.0, sin(ang) * 11.0))
				draw_colored_polygon(pts, Color(0.35, 0.5, 0.8, 0.16))
			_barrier(-60.0)
			_barrier(aw)
		"anim":
			# Suchscheinwerfer am Himmel + Flugzeug
			for i in 2:
				var bx := aw * (0.2 + i * 0.6)
				var ang := -PI * 0.5 + sin(t * 0.35 + i * 2.0) * 0.5
				var tip := Vector2(bx, 300) + Vector2(cos(ang), sin(ang)) * 1300.0
				_g("cone", Vector2(bx, 300), Vector3(tip.x - 110, tip.x + 110, tip.y), Color(0.6, 0.7, 1.0, 0.16))
			var px := fmod(t * 60.0, aw + 3000.0) - 1500.0
			if fmod(t, 1.2) < 0.25:
				FD.circle(self, Vector2(px, -420), 4.0, Color(1, 0.3, 0.3))
				_g("glow", Vector2(px, -420), 30.0, Color(1, 0.3, 0.3, 0.8))
			FD.circle(self, Vector2(px + 14, -420), 2.5, Color(1, 1, 1, 0.8))
		"lights":
			# leichter Regen
			for i in 90:
				var rx := fmod(i * 173.0 + t * 260.0, aw + 1200.0) - 600.0
				var ry := fmod(i * 97.0 + t * 900.0, 1300.0) - 500.0
				FD.line(self, Vector2(rx, ry), Vector2(rx - 6, ry + 24), Color(0.7, 0.8, 1.0, 0.22), 1.6)
			for i in 4:
				var x := 200.0 + i * 540.0
				FD.rect(self, Rect2(x - 4, 200, 8, 230), Color(0.12, 0.12, 0.16))
				FD.rect(self, Rect2(x - 4, 200, 40, 7), Color(0.12, 0.12, 0.16))
				FD.circle(self, Vector2(x + 30, 212), 11, Color(1, 0.92, 0.65))
				var fl := 0.32 + sin(t * 3.0 + i) * 0.02
				_g("cone", Vector2(x + 30, 214), Vector3(x - 90, x + 150, 700), Color(1, 0.85, 0.5, fl))
				_g("glow", Vector2(x + 30, 212), 80.0, Color(1, 0.85, 0.5, 0.8))
				_g("ell", Vector2(x + 30, 660), Vector2(150, 30), Color(1, 0.85, 0.5, 0.18))


func _barrier(x: float) -> void:
	for k in 5:
		var y := 430.0 + k * 55.0
		FD.rect(self, Rect2(x, y - 70, 60, 70), Color(0.07, 0.05, 0.1))
		FD.rect(self, Rect2(x + 4, y - 66, 52, 62), Color(0.85, 0.85, 0.85))
		for s in 3:
			FD.line(self, Vector2(x + 4 + s * 20, y - 66), Vector2(x + 18 + s * 20, y - 4), Color(0.85, 0.15, 0.15), 8.0)


# ------------------------------------------------------------------ Dach

func _dach() -> void:
	var edge_l := 140.0
	var edge_r := aw - 140.0
	match layer:
		"far":
			_grad(Rect2(-1600, -900, aw + 3200, 800), Color(0.25, 0.12, 0.38), Color(0.98, 0.55, 0.3))
			_grad(Rect2(-1600, -100, aw + 3200, 1400), Color(0.98, 0.55, 0.3), Color(0.35, 0.15, 0.3))
			_g("glow", Vector2(aw * 0.55, 120), 700.0, Color(1, 0.55, 0.25, 0.55))
			_g("glow", Vector2(aw * 0.55, 120), 260.0, Color(1, 0.8, 0.45, 0.7))
			FD.circle(self, Vector2(aw * 0.55, 120), 115, Color(1, 0.9, 0.6))
			FD.circle(self, Vector2(aw * 0.55, 120), 90, Color(1, 0.96, 0.8))
			var x := -1600.0
			while x < aw + 1600.0:
				var w := rng.randf_range(80, 170)
				var h := rng.randf_range(150, 380)
				FD.rect(self, Rect2(x, 430 - h, w, h + 700), Color(0.22, 0.12, 0.28))
				FD.rect(self, Rect2(x, 430 - h, 3, h + 700), Color(1, 0.6, 0.4, 0.25))
				x += w + rng.randf_range(0, 25)
		"mid":
			var x := -1200.0
			while x < aw + 1200.0:
				var w := rng.randf_range(160, 260)
				var h := rng.randf_range(80, 260)
				FD.rect(self, Rect2(x, 460 - h, w, h + 700), Color(0.14, 0.08, 0.2))
				for wy in range(int(460 - h + 20), 1000, 30):
					for wx in range(int(x + 10), int(x + w - 10), 22):
						if rng.randf() < 0.25:
							FD.rect(self, Rect2(wx, wy, 8, 10), Color(1, 0.8, 0.4, 0.6))
							if rng.randf() < 0.3:
								_g("glow", Vector2(wx + 4, wy + 5), 18.0, Color(1, 0.7, 0.35, 0.4))
				x += w + rng.randf_range(10, 40)
		"floor":
			# Dachfläche
			_grad(Rect2(edge_l, y0 - 30, edge_r - edge_l, y1 - y0 + 70), Color(0.45, 0.4, 0.42), Color(0.3, 0.26, 0.3))
			var x := edge_l
			while x < edge_r:
				FD.line(self, Vector2(x, y0 - 30), Vector2(x, y1 + 40), Color(0.25, 0.22, 0.26), 2.0)
				x += 90.0
			for k in 4:
				var yy := y0 - 30 + k * 75.0
				FD.line(self, Vector2(edge_l, yy), Vector2(edge_r, yy), Color(0.25, 0.22, 0.26), 2.0)
			# Vorderkante (Fassade nach unten)
			_grad(Rect2(edge_l, y1 + 40, edge_r - edge_l, 600), Color(0.2, 0.14, 0.2), Color(0.1, 0.06, 0.12))
			FD.rect(self, Rect2(edge_l, y1 + 36, edge_r - edge_l, 10), Color(0.6, 0.55, 0.58))
			# Kanten mit Warnstreifen
			for ex in [edge_l, edge_r]:
				FD.rect(self, Rect2(ex - 6, y0 - 30, 12, y1 - y0 + 76), Color(0.07, 0.05, 0.1))
				for k in 8:
					FD.rect(self, Rect2(ex - 6, y0 - 30 + k * 36, 12, 18), Color(1, 0.8, 0.1))
			# Lüftungsgeräte hinten
			for k in 3:
				var bx := edge_l + 200.0 + k * 560.0
				FD.rect(self, Rect2(bx, y0 - 120, 160, 100), Color(0.07, 0.05, 0.1))
				FD.rect(self, Rect2(bx + 4, y0 - 116, 152, 92), Color(0.55, 0.55, 0.6))
				FD.circle(self, Vector2(bx + 80, y0 - 70), 32, Color(0.3, 0.3, 0.35))
			Game.text(self, Vector2(edge_l - 40, y0 - 160), "VORSICHT KANTE!", 40, Color(1, 0.8, 0.1), HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
		"anim":
			# ziehende Wolken, Vögel, blinkende Antennen
			for i in 7:
				var cx := fmod(i * 640.0 + t * (14.0 + i * 3.0), aw + 3000.0) - 1500.0
				var cy := -320.0 + (i % 3) * 90.0
				for k in 4:
					FD.ellipse(self, Vector2(cx + k * 55.0, cy + sin(k * 1.3) * 10.0), Vector2(70.0, 26.0), Color(1, 0.8, 0.7, 0.16))
			for i in 9:
				var bx := fmod(i * 230.0 + t * 70.0, aw + 2000.0) - 1000.0
				var by := -120.0 + sin(t * 0.7 + i) * 40.0 + (i % 3) * 22.0
				var w := sin(t * 10.0 + i) * 7.0
				FD.line(self, Vector2(bx - 10, by - w), Vector2(bx, by), Color(0.15, 0.06, 0.15, 0.8), 2.5)
				FD.line(self, Vector2(bx, by), Vector2(bx + 10, by - w), Color(0.15, 0.06, 0.15, 0.8), 2.5)
			for i in 6:
				var ax := -900.0 + i * 700.0
				if fmod(t + i * 0.4, 1.6) < 0.5:
					FD.circle(self, Vector2(ax, 160.0 + (i % 2) * 60.0), 6.0, Color(1, 0.2, 0.2, 0.9))
					_g("glow", Vector2(ax, 160.0 + (i % 2) * 60.0), 34.0, Color(1, 0.2, 0.15, 0.8))
		"lights":
			for i in 3:
				var x := aw * 0.55 + (i - 1) * 300.0 + sin(t * 0.3 + i) * 40.0
				_g("cone", Vector2(aw * 0.55, 120), Vector3(x - 300, x + 300, y1 + 100), Color(1, 0.75, 0.45, 0.07))


# ------------------------------------------------------------------ Rheinufer (Abendstimmung, Rheinturm, Brücke, Wasser)

func _rhein() -> void:
	match layer:
		"far":
			_grad(Rect2(-1600, -900, aw + 3200, 900), Color(0.12, 0.1, 0.32), Color(0.95, 0.45, 0.35))
			_grad(Rect2(-1600, 0, aw + 3200, 440), Color(0.95, 0.45, 0.35), Color(1, 0.72, 0.45))
			_g("glow", Vector2(aw * 0.3, 360), 620.0, Color(1, 0.5, 0.25, 0.55))
			FD.circle(self, Vector2(aw * 0.3, 380), 90, Color(1, 0.8, 0.5))
			# Skyline mit Rheinturm
			var x := -1600.0
			while x < aw + 1600.0:
				var w := rng.randf_range(70, 150)
				var h := rng.randf_range(60, 190)
				FD.rect(self, Rect2(x, 440 - h, w, h + 10), Color(0.24, 0.14, 0.3))
				x += w + rng.randf_range(5, 40)
			var tx := aw * 0.62
			FD.rect(self, Rect2(tx - 14, 0, 28, 440), Color(0.2, 0.12, 0.26))
			FD.ellipse(self, Vector2(tx, 70), Vector2(46, 26), Color(0.2, 0.12, 0.26))
			FD.rect(self, Rect2(tx - 4, -150, 8, 150), Color(0.2, 0.12, 0.26))
			for k in 6:
				FD.circle(self, Vector2(tx, 120 + k * 50), 4, Color(1, 0.85, 0.5, 0.9))
				_g("glow", Vector2(tx, 120 + k * 50), 18.0, Color(1, 0.7, 0.3, 0.6))
			# Brücke (Schrägseil)
			var bx := aw * 0.95
			FD.rect(self, Rect2(-1600, 372, aw + 3200, 12), Color(0.18, 0.1, 0.24))
			for side: int in [-1, 1]:
				var px: float = bx + side * 600.0
				FD.rect(self, Rect2(px - 8, 180, 16, 200), Color(0.18, 0.1, 0.24))
				for k in 6:
					FD.line(self, Vector2(px, 190), Vector2(px + (k - 2.5) * 90.0, 375), Color(0.25, 0.15, 0.3), 2.0)
			# Wasser mit Spiegelung
			_grad(Rect2(-1600, 440, aw + 3200, 900), Color(0.55, 0.32, 0.45), Color(0.12, 0.1, 0.3))
			for k in 14:
				var yy := 450.0 + k * 22.0
				FD.rect(self, Rect2(aw * 0.3 - 120 + k * 4, yy, 240 - k * 8, 4), Color(1, 0.8, 0.5, 0.35 - k * 0.02))
			FD.fade(self, Rect2(-1600, 300, aw + 3200, 160), Color(1, 0.7, 0.55, 0.0))
		"mid":
			# Rheinpromenade: Bäume und Laternen
			var x := -1200.0
			while x < aw + 1200.0:
				var tr := rng.randf_range(60, 95)
				FD.rect(self, Rect2(x - 6, 380, 12, 90), Color(0.12, 0.08, 0.14))
				FD.circle(self, Vector2(x, 360), tr, Color(0.16, 0.12, 0.2))
				FD.circle(self, Vector2(x - tr * 0.4, 330), tr * 0.7, Color(0.2, 0.14, 0.24))
				x += rng.randf_range(260, 380)
			for i in 9:
				var lx := -800.0 + i * 420.0
				FD.rect(self, Rect2(lx - 3, 300, 6, 170), Color(0.1, 0.07, 0.12))
				FD.circle(self, Vector2(lx, 300), 9, Color(1, 0.9, 0.6))
				_g("glow", Vector2(lx, 300), 60.0, Color(1, 0.8, 0.45, 0.6))
			FD.rect(self, Rect2(-1200, 466, aw + 2400, 12), Color(0.35, 0.3, 0.38))
		"anim":
			# Ausflugsschiff und Möwen
			var sx := fmod(t * 40.0, aw + 2600.0) - 1300.0
			var sy := 470.0
			FD.rect(self, Rect2(sx - 150, sy - 18, 300, 26), Color(0.92, 0.92, 0.96))
			FD.rect(self, Rect2(sx - 150, sy + 4, 300, 10), Color(0.2, 0.3, 0.6))
			FD.rect(self, Rect2(sx - 90, sy - 46, 160, 30), Color(0.85, 0.87, 0.92))
			for k in 6:
				FD.rect(self, Rect2(sx - 80 + k * 25, sy - 40, 14, 12), Color(1, 0.85, 0.5))
			_g("ell", Vector2(sx, sy - 30), Vector2(170, 40), Color(1, 0.8, 0.4, 0.25))
			for i in 7:
				var mx := fmod(i * 330.0 + t * 55.0, aw + 2000.0) - 1000.0
				var my := 60.0 + sin(t * 0.8 + i) * 30.0 + (i % 3) * 30.0
				var w := sin(t * 9.0 + i) * 8.0
				FD.line(self, Vector2(mx - 11, my - w), Vector2(mx, my), Color(1, 1, 1, 0.8), 2.5)
				FD.line(self, Vector2(mx, my), Vector2(mx + 11, my - w), Color(1, 1, 1, 0.8), 2.5)
			# Glitzern auf dem Wasser
			for i in 24:
				var gx := fmod(i * 173.0, aw + 2400.0) - 1200.0
				var a := 0.5 + 0.5 * sin(t * 3.0 + i * 1.7)
				FD.rect(self, Rect2(gx, 500.0 + (i % 5) * 26.0, 18, 3), Color(1, 0.85, 0.6, 0.4 * a))
		"lights":
			_g("cone", Vector2(aw * 0.3, 380), Vector3(aw * 0.3 - 500, aw * 0.3 + 500, y1 + 60), Color(1, 0.6, 0.35, 0.08))


# ------------------------------------------------------------------ Altstadt an Karneval

func _karneval() -> void:
	var cols := [Color(0.85, 0.2, 0.25), Color(0.95, 0.75, 0.2), Color(0.2, 0.6, 0.95), Color(0.3, 0.8, 0.4), Color(0.9, 0.4, 0.8)]
	match layer:
		"far":
			_grad(Rect2(-1600, -900, aw + 3200, 1000), Color(0.05, 0.06, 0.2), Color(0.25, 0.15, 0.4))
			_grad(Rect2(-1600, 100, aw + 3200, 1200), Color(0.25, 0.15, 0.4), Color(0.08, 0.05, 0.15))
			# Altstadthäuser mit Giebeln
			var x := -1600.0
			while x < aw + 1600.0:
				var w := rng.randf_range(120, 190)
				var h := rng.randf_range(220, 340)
				var c: Color = [Color(0.55, 0.35, 0.3), Color(0.45, 0.4, 0.35), Color(0.6, 0.5, 0.4), Color(0.4, 0.3, 0.32)][rng.randi() % 4].darkened(0.45)
				FD.rect(self, Rect2(x, 460 - h, w, h + 600), c)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 4, 460 - h), Vector2(x + w * 0.5, 460 - h - 70), Vector2(x + w + 4, 460 - h)]), c.darkened(0.2))
				for wy in range(int(460 - h + 30), 440, 60):
					for wx in range(int(x + 18), int(x + w - 30), 42):
						var lit := rng.randf() < 0.55
						FD.rect(self, Rect2(wx, wy, 22, 30), Color(1, 0.78, 0.45, 0.85) if lit else Color(0.1, 0.08, 0.15))
						if lit and rng.randf() < 0.25:
							_g("glow", Vector2(wx + 11, wy + 15), 26.0, Color(1, 0.7, 0.35, 0.4))
				x += w + rng.randf_range(0, 12)
			# Wimpelketten
			for k in 4:
				var y := 120.0 + k * 70.0
				var px := -1600.0
				while px < aw + 1600.0:
					var c2: Color = cols[int(px / 40.0 + k + 4000) % cols.size()]
					draw_colored_polygon(PackedVector2Array([Vector2(px, y + sin(px * 0.004) * 20), Vector2(px + 28, y + sin((px + 28) * 0.004) * 20), Vector2(px + 14, y + 26 + sin(px * 0.004) * 20)]), c2.darkened(0.2))
					px += 40.0
		"mid":
			# Zuschauer mit Pappnasen und Hüten am Straßenrand
			var x := -1200.0
			while x < aw + 1200.0:
				var c: Color = cols[rng.randi() % cols.size()].darkened(0.35)
				var h := rng.randf_range(0, 20)
				FD.rect(self, Rect2(x - 16, 400 - h, 32, 80), c)
				FD.circle(self, Vector2(x, 388 - h), 15, Color(0.85, 0.65, 0.55).darkened(0.3))
				FD.circle(self, Vector2(x, 390 - h), 4, Color(0.9, 0.15, 0.15))
				if rng.randf() < 0.5:
					draw_colored_polygon(PackedVector2Array([Vector2(x - 14, 378 - h), Vector2(x + 14, 378 - h), Vector2(x, 340 - h)]), cols[rng.randi() % cols.size()].darkened(0.2))
				x += rng.randf_range(30, 46)
			FD.rect(self, Rect2(-1200, 470, aw + 2400, 14), Color(0.3, 0.25, 0.3))
		"anim":
			# Konfetti und Kamelle
			for i in 70:
				var cx := fmod(i * 97.0 + sin(t * 0.7 + i) * 40.0, aw + 2400.0) - 1200.0
				var cy := fmod(i * 61.0 + t * (60.0 + (i % 5) * 18.0), 900.0) - 300.0
				var c: Color = cols[i % cols.size()]
				FD.xf3(self, Vector2(cx, cy), t * (2.0 + i % 3))
				FD.rect(self, Rect2(-5, -3, 10, 6), c)
				FD.xf3(self, Vector2.ZERO)
			# Scheinwerfer der Wagen
			for i in 3:
				var lx := aw * 0.5 + (i - 1) * 700.0
				_g("glow", Vector2(lx, 200), 90.0, Color(cols[i], 0.4))
		"lights":
			for i in 4:
				var x := aw * 0.5 + (i - 1.5) * 420.0
				var sway := sin(t * 0.9 + i * 1.3) * 200.0
				var c: Color = cols[(i + int(t * 0.5)) % cols.size()]
				_g("cone", Vector2(x, -300), Vector3(x + sway - 170, x + sway + 170, y1 + 40), Color(c, 0.22))


# ------------------------------------------------------------------ Serverraum

func _server() -> void:
	match layer:
		"far":
			_grad(Rect2(-1600, -900, aw + 3200, 2200), Color(0.02, 0.04, 0.08), Color(0.03, 0.08, 0.12))
			# Rack-Reihen hinten
			var x := -1600.0
			while x < aw + 1600.0:
				FD.rect(self, Rect2(x, 40, 120, 440), Color(0.06, 0.08, 0.11))
				FD.rect(self, Rect2(x + 4, 44, 112, 432), Color(0.09, 0.11, 0.15))
				for k in 18:
					var yy := 56.0 + k * 23.0
					FD.rect(self, Rect2(x + 10, yy, 100, 16), Color(0.05, 0.06, 0.08))
					if rng.randf() < 0.6:
						var lc := Color(0.2, 1, 0.5) if rng.randf() < 0.7 else Color(0.3, 0.6, 1)
						FD.rect(self, Rect2(x + 16, yy + 6, 4, 4), lc)
				x += 150.0
			FD.fade(self, Rect2(-1600, 300, aw + 3200, 200), Color(0.1, 0.4, 0.6, 0.0))
			_g("ell", Vector2(aw * 0.5, 300), Vector2(2200, 300), Color(0.1, 0.5, 0.8, 0.25))
		"mid":
			# vordere Racks mit Kabeln, Kaltgang-Boden
			var x := -1200.0
			while x < aw + 1200.0:
				FD.rect(self, Rect2(x, 180, 150, 300), Color(0.04, 0.05, 0.07))
				FD.rect(self, Rect2(x + 5, 185, 140, 290), Color(0.12, 0.14, 0.18))
				for k in 11:
					FD.rect(self, Rect2(x + 12, 196 + k * 25, 126, 18), Color(0.07, 0.08, 0.1))
				FD.line(self, Vector2(x + 150, 200), Vector2(x + 190, 480), Color(0.9, 0.3, 0.2, 0.8), 4.0)
				FD.line(self, Vector2(x + 152, 220), Vector2(x + 200, 480), Color(0.2, 0.6, 1.0, 0.8), 4.0)
				x += 230.0
			FD.rect(self, Rect2(-1200, 475, aw + 2400, 10), Color(0.25, 0.3, 0.35))
		"anim":
			# blinkende LEDs und Datenpakete auf den Kabeltrassen
			for i in 90:
				var lx := -1200.0 + (i % 18) * 230.0 + 20.0 + (i / 18) * 22.0
				var ly := 200.0 + (i * 37 % 11) * 25.0
				var on := fmod(t * (1.5 + (i % 7) * 0.4) + i * 0.37, 1.0) < 0.5
				if on:
					var c := Color(0.2, 1, 0.5) if i % 4 != 0 else Color(1, 0.6, 0.15)
					FD.rect(self, Rect2(lx, ly + 7, 5, 5), c)
					if i % 3 == 0:
						_g("glow", Vector2(lx + 2, ly + 9), 14.0, Color(c, 0.6))
			for i in 8:
				var px := fmod(i * 410.0 + t * 380.0, aw + 2400.0) - 1200.0
				FD.rect(self, Rect2(px, 20, 30, 6), Color(0.3, 0.8, 1, 0.9))
				_g("glow", Vector2(px + 15, 23), 30.0, Color(0.3, 0.8, 1, 0.5))
			FD.rect(self, Rect2(-1600, 16, aw + 3200, 3), Color(0.2, 0.3, 0.4))
		"lights":
			for i in 5:
				var x := aw * 0.5 + (i - 2) * 380.0
				_g("cone", Vector2(x, -260), Vector3(x - 130, x + 130, y1 + 20), Color(0.5, 0.85, 1.0, 0.1 + 0.02 * sin(t * 2.0 + i)))
