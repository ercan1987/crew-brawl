extends Node2D
## Arena-Hintergründe im 2.5D-Comic-Look. layer: far / mid / floor / lights. stage: studio / strasse / dach

var stage := "studio"
var layer := "far"
var aw := 2000.0
var y0 := 430.0     # Bodenkante hinten
var y1 := 690.0     # Bodenkante vorne
var t := 0.0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	queue_redraw()


func _process(delta: float) -> void:
	if layer == "lights":
		t += delta
		queue_redraw()


func _grad(r: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))


func _draw() -> void:
	rng.seed = hash(stage + layer)
	match stage:
		"studio":
			_studio()
		"strasse":
			_strasse()
		"dach":
			_dach()


# ------------------------------------------------------------------ Studio

func _studio() -> void:
	var L := -1600.0
	var R := aw + 1600.0
	match layer:
		"far":
			_grad(Rect2(L, -900, R - L, 1500), Color(0.02, 0.02, 0.06), Color(0.08, 0.06, 0.16))
			# Publikumsränge im Dunkeln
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
			# Seitliche Monitore
			for side in [-1, 1]:
				var cx: float = aw * 0.5 + side * 860.0
				FD.rect(self, Rect2(cx - 120, -40, 240, 150).grow(10), Color(0.03, 0.03, 0.05))
				_grad(Rect2(cx - 120, -40, 240, 150), Color(0.9, 0.3, 0.4), Color(0.3, 0.2, 0.7))
				Game.text(self, Vector2(cx - 120, 50), "REC", 40, Color(1, 0.25, 0.25), HORIZONTAL_ALIGNMENT_CENTER, 240, 6)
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
			_grad(Rect2(-1600, y0 - 10, aw + 3200, 900), Color(0.1, 0.09, 0.16), Color(0.04, 0.04, 0.08))
			var vp := Vector2(aw * 0.5, -600.0)
			var x := -1600.0
			while x <= aw + 1600.0:
				var top := Vector2(x, y0)
				var dirv := (top - vp).normalized()
				FD.line(self, top, top + dirv * ((y1 + 200 - y0) / dirv.y), Color(0.4, 0.5, 1.0, 0.12), 2.0)
				x += 110.0
			for i in 7:
				var yy := y0 + pow(i / 6.0, 1.4) * (y1 + 120 - y0)
				FD.line(self, Vector2(-1600, yy), Vector2(aw + 1600, yy), Color(0.4, 0.5, 1.0, 0.1), 2.0)
			# Spiegelung der LED-Wand
			_grad(Rect2(aw * 0.5 - 620, y0, 1240, 160), Color(0.35, 0.25, 0.8, 0.18), Color(0.35, 0.25, 0.8, 0.0))
			# LED-Kante vorne + Wände
			FD.rect(self, Rect2(-1600, y1 + 26, aw + 3200, 8), Color(1, 0.7, 0.2, 0.8))
			_walls(Color(0.18, 0.16, 0.26), Color(1, 0.7, 0.2))
		"lights":
			for i in 6:
				var x := aw * 0.5 + (i - 2.5) * 330.0
				var sway := sin(t * 0.8 + i) * 160.0
				var c := Color.from_hsv(fmod(i * 0.17 + t * 0.03, 1.0), 0.5, 1.0, 0.07)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 14, -320), Vector2(x + 14, -320), Vector2(x + sway + 150, y1), Vector2(x + sway - 150, y1)]), c)
				FD.circle(self, Vector2(x, -316), 16.0, Color(1, 0.95, 0.8))


func _camera_rig(p: Vector2) -> void:
	var o := Color(0.03, 0.03, 0.05)
	FD.line(self, p, p + Vector2(-40, 0), o, 6)
	FD.line(self, p + Vector2(0, -150), p + Vector2(-45, 0), o, 6)
	FD.line(self, p + Vector2(0, -150), p + Vector2(45, 0), o, 6)
	FD.line(self, p + Vector2(0, -150), p + Vector2(0, 0), o, 6)
	FD.rect(self, Rect2(p.x - 60, p.y - 210, 110, 64), o)
	FD.rect(self, Rect2(p.x + 50, p.y - 196, 30, 36), o)
	FD.circle(self, Vector2(p.x - 40, p.y - 176), 8, Color(1, 0.2, 0.2))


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
			FD.circle(self, Vector2(aw * 0.3, -200), 70, Color(1, 0.96, 0.82, 0.15))
			FD.circle(self, Vector2(aw * 0.3, -200), 52, Color(1, 0.96, 0.82))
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
				var nc: Color = neon[i % neon.size()]
				var sr := Rect2(x + 26, 276, w - 52, 36)
				FD.rect(self, sr.grow(5), Color(nc, 0.25))
				FD.rect(self, sr, Color(0.06, 0.05, 0.1))
				draw_string(Game.font, Vector2(sr.position.x, sr.position.y + 30), signs[i % signs.size()], HORIZONTAL_ALIGNMENT_CENTER, sr.size.x, 32, nc)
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
		"lights":
			for i in 4:
				var x := 200.0 + i * 540.0
				FD.rect(self, Rect2(x - 4, 200, 8, 230), Color(0.12, 0.12, 0.16))
				FD.circle(self, Vector2(x + 30, 212), 11, Color(1, 0.9, 0.6))
				draw_colored_polygon(PackedVector2Array([Vector2(x + 24, 220), Vector2(x + 36, 220), Vector2(x + 130, 700), Vector2(x - 70, 700)]), Color(1, 0.9, 0.6, 0.06 + sin(t * 3.0 + i) * 0.01))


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
			FD.circle(self, Vector2(aw * 0.55, 120), 160, Color(1, 0.8, 0.4, 0.35))
			FD.circle(self, Vector2(aw * 0.55, 120), 115, Color(1, 0.88, 0.55))
			var x := -1600.0
			while x < aw + 1600.0:
				var w := rng.randf_range(80, 170)
				var h := rng.randf_range(150, 380)
				FD.rect(self, Rect2(x, 430 - h, w, h + 700), Color(0.22, 0.12, 0.28))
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
		"lights":
			for i in 3:
				var x := aw * 0.55 + (i - 1) * 300.0 + sin(t * 0.3 + i) * 40.0
				draw_colored_polygon(PackedVector2Array([Vector2(aw * 0.55, 120), Vector2(x - 200, y1), Vector2(x + 200, y1)]), Color(1, 0.8, 0.5, 0.035))
