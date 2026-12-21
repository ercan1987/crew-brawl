extends Node2D
## Hintergründe für den Abenteuer-Modus (seitlich scrollend).
## theme: office / backstage / server / roof · layer: far (0.8) / mid (0.45) / ground (0) / anim (über far, bewegt)

var theme := "office"
var layer := "far"
var length := 6400.0
var rng := RandomNumberGenerator.new()
var t := 0.0
var gl: Array = []
var glo: Node2D


func _ready() -> void:
	glo = FD.add_layer(self, func(n): FD.glows(n, gl))
	queue_redraw()


func _g(k: String, p: Vector2, r, col: Color) -> void:
	gl.append([k, p, r, col])


func _process(delta: float) -> void:
	if layer == "anim":
		t += delta
		queue_redraw()


func _grad(r: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))


func _draw() -> void:
	rng.seed = hash(theme + layer) + 3
	gl.clear()
	call("_" + theme + "_" + layer)
	if layer == "ground":
		# Kontaktschatten an der Wand + Licht nach vorne
		FD.fade(self, Rect2(-900, 426, length + 1800, 70), Color(0, 0, 0.05, 0.28))
	if glo:
		glo.visible = Game.gfx_level >= 1
		glo.queue_redraw()


func _text(p: Vector2, s: String, size: int, col: Color, w := -1.0) -> void:
	Game.text(self, p, s, size, col, HORIZONTAL_ALIGNMENT_CENTER if w > 0 else HORIZONTAL_ALIGNMENT_LEFT, w, 6)


# ------------------------------------------------------------------ Büro (Tag)

func _office_far() -> void:
	_grad(Rect2(-900, -200, 5000, 700), Color(0.45, 0.72, 0.98), Color(0.85, 0.93, 1.0))
	var x := -900.0
	while x < 4100.0:
		var w := rng.randf_range(70, 150)
		var h := rng.randf_range(120, 300)
		var c := Color(0.62, 0.72, 0.86).lerp(Color(0.5, 0.6, 0.78), rng.randf())
		FD.rect(self, Rect2(x, 430 - h, w, h + 40), c)
		for wy in range(int(430 - h + 14), 420, 20):
			for wx in range(int(x + 8), int(x + w - 8), 16):
				FD.rect(self, Rect2(wx, wy, 7, 10), Color(0.85, 0.92, 1.0, 0.7))
		x += w + rng.randf_range(4, 30)
	FD.fade(self, Rect2(-900, 250, 5000, 220), Color(0.9, 0.95, 1.0, 0.0))
	_g("glow", Vector2(700, 60), 420.0, Color(1, 0.9, 0.6, 0.45))
	FD.circle(self, Vector2(700, 60), 46, Color(1, 0.98, 0.85))


func _office_anim() -> void:
	for i in 5:
		var cx := fmod(i * 900.0 + t * 12.0, 5000.0) - 900.0
		for k in 3:
			FD.ellipse(self, Vector2(cx + k * 50.0, 80.0 + i * 25.0 + sin(k) * 8.0), Vector2(60, 22), Color(1, 1, 1, 0.75))


func _office_mid() -> void:
	# Fensterfront mit Rahmen
	var x := -900.0
	while x < 4400.0:
		FD.rect(self, Rect2(x, -200, 18, 640), Color(0.85, 0.86, 0.9))
		x += 220.0
	FD.rect(self, Rect2(-900, 300, 5300, 140), Color(0.92, 0.9, 0.86))
	FD.rect(self, Rect2(-900, 296, 5300, 8), Color(0.7, 0.7, 0.74))
	x = -700.0
	var i := 0
	while x < 4300.0:
		match i % 4:
			0:
				# Schreibtisch mit Monitor
				FD.rect(self, Rect2(x, 360, 170, 14), Color(0.55, 0.4, 0.28))
				FD.rect(self, Rect2(x + 10, 374, 10, 60), Color(0.35, 0.35, 0.4))
				FD.rect(self, Rect2(x + 150, 374, 10, 60), Color(0.35, 0.35, 0.4))
				FD.rect(self, Rect2(x + 50, 300, 80, 56), Color(0.1, 0.1, 0.12))
				FD.rect(self, Rect2(x + 55, 305, 70, 46), Color.from_hsv(rng.randf(), 0.4, 0.95))
				FD.rect(self, Rect2(x + 84, 356, 12, 6), Color(0.1, 0.1, 0.12))
			1:
				# Whiteboard
				FD.rect(self, Rect2(x, 250, 200, 120), Color(0.4, 0.4, 0.45))
				FD.rect(self, Rect2(x + 6, 256, 188, 108), Color(0.98, 0.98, 0.98))
				_text(Vector2(x + 6, 300), ["DEADLINE!", "TO-DO", "KW 51", "FEEDBACK?"][rng.randi() % 4], 28, Color(0.85, 0.15, 0.2), 188)
				FD.line(self, Vector2(x + 30, 330), Vector2(x + 170, 340), Color(0.2, 0.4, 0.9), 3)
			2:
				# Pflanze
				FD.rect(self, Rect2(x + 30, 380, 40, 50), Color(0.75, 0.45, 0.3))
				for k in 6:
					FD.ellipse(self, Vector2(x + 50 + (k - 2.5) * 12.0, 350 - absf(k - 2.5) * -6.0), Vector2(12, 34), Color(0.25, 0.6, 0.3), (k - 2.5) * 0.3)
			3:
				# Poster
				FD.rect(self, Rect2(x + 10, 230, 110, 150), Color(0.15, 0.15, 0.2))
				FD.rect(self, Rect2(x + 16, 236, 98, 138), Color.from_hsv(rng.randf(), 0.6, 0.9))
				_text(Vector2(x + 16, 320), "H+R", 44, Color(1, 1, 1), 98)
		x += rng.randf_range(260, 360)
		i += 1


func _office_ground() -> void:
	_grad(Rect2(-900, 420, length + 1800, 400), Color(0.55, 0.58, 0.68), Color(0.4, 0.42, 0.52))
	var x := -900.0
	while x < length + 900.0:
		FD.line(self, Vector2(x, 430), Vector2(x - 60, 720), Color(0.48, 0.5, 0.6, 0.6), 2.0)
		x += 120.0
	for yy in [470.0, 540.0, 620.0]:
		FD.line(self, Vector2(-900, yy), Vector2(length + 900, yy), Color(0.48, 0.5, 0.6, 0.5), 2.0)
	FD.rect(self, Rect2(-900, 418, length + 1800, 8), Color(0.75, 0.75, 0.78))
	# Bürostühle als Deko am Rand
	for k in 10:
		var cx := 400.0 + k * 620.0 + rng.randf_range(-60, 60)
		FD.ellipse(self, Vector2(cx, 470), Vector2(26, 8), Color(0.15, 0.15, 0.18))
		FD.rect(self, Rect2(cx - 3, 440, 6, 30), Color(0.3, 0.3, 0.33))
		FD.rect(self, Rect2(cx - 22, 430, 44, 12), Color(0.2, 0.25, 0.6))
		FD.rect(self, Rect2(cx - 20, 380, 40, 50), Color(0.2, 0.25, 0.6))
	var gx := length - 260.0
	FD.rect(self, Rect2(gx, 170, 300, 260), Color(0.5, 0.35, 0.22))
	FD.rect(self, Rect2(gx + 20, 190, 260, 240), Color(0.62, 0.45, 0.3))
	FD.circle(self, Vector2(gx + 240, 320), 8, Color(0.9, 0.8, 0.3))
	_text(Vector2(gx, 160), "MEETINGRAUM", 36, Color(0.2, 0.2, 0.3), 300)


# ------------------------------------------------------------------ Backstage

func _backstage_far() -> void:
	_grad(Rect2(-900, -200, 5000, 700), Color(0.04, 0.03, 0.08), Color(0.12, 0.08, 0.18))
	var x := -900.0
	while x < 4100.0:
		FD.rect(self, Rect2(x, 120, 14, 320), Color(0.08, 0.07, 0.12))
		for k in 4:
			FD.circle(self, Vector2(x + 7, 140 + k * 70), 9, Color(0.2, 0.18, 0.28))
		x += 160.0


func _backstage_anim() -> void:
	for i in 5:
		var x := -500.0 + i * 900.0
		var sway := sin(t * 0.7 + i) * 220.0
		var c := Color.from_hsv(fmod(i * 0.2 + t * 0.05, 1.0), 0.55, 1.0, 0.24)
		_g("cone", Vector2(x, -60), Vector3(x + sway - 170, x + sway + 170, 460), c)
		_g("ell", Vector2(x + sway, 430), Vector2(180, 36), Color(c, 0.3))


func _backstage_mid() -> void:
	FD.rect(self, Rect2(-900, 200, 5300, 240), Color(0.14, 0.12, 0.2))
	var x := -800.0
	var i := 0
	while x < 4300.0:
		match i % 3:
			0:
				# Flightcases
				for k in 2:
					var r := Rect2(x + k * 90, 330 - k * 60, 120, 100 if k == 0 else 60)
					FD.rect(self, r, Color(0.08, 0.08, 0.1))
					FD.rect(self, r.grow(-5), Color(0.25, 0.25, 0.3))
					FD.rect(self, Rect2(r.position.x + 5, r.position.y + r.size.y * 0.45, r.size.x - 10, 6), Color(0.6, 0.6, 0.65))
				_text(Vector2(x, 360), "H+R", 24, Color(1, 0.75, 0.2), 120)
			1:
				# Greenscreen
				FD.rect(self, Rect2(x, 180, 260, 250), Color(0.1, 0.75, 0.3))
				FD.rect(self, Rect2(x - 6, 170, 272, 12), Color(0.2, 0.2, 0.22))
			2:
				# Lichtstativ
				FD.line(self, Vector2(x + 60, 430), Vector2(x + 60, 230), Color(0.1, 0.1, 0.12), 6)
				FD.line(self, Vector2(x + 60, 430), Vector2(x + 20, 440), Color(0.1, 0.1, 0.12), 5)
				FD.line(self, Vector2(x + 60, 430), Vector2(x + 100, 440), Color(0.1, 0.1, 0.12), 5)
				FD.rect(self, Rect2(x + 30, 200, 60, 44), Color(0.1, 0.1, 0.12))
				FD.circle(self, Vector2(x + 60, 222), 16, Color(1, 0.95, 0.7))
				_g("glow", Vector2(x + 60, 222), 90.0, Color(1, 0.85, 0.55, 0.8))
		x += rng.randf_range(300, 420)
		i += 1


func _backstage_ground() -> void:
	_grad(Rect2(-900, 420, length + 1800, 400), Color(0.13, 0.12, 0.17), Color(0.06, 0.05, 0.09))
	for k in 40:
		var p := Vector2(rng.randf_range(0, length), rng.randf_range(470, 690))
		FD.line(self, p, p + Vector2(40, 0), Color(1, 0.85, 0.2, 0.7), 5)
		FD.line(self, p + Vector2(20, -12), p + Vector2(20, 12), Color(1, 0.85, 0.2, 0.7), 5)
	for k in 8:
		var y := rng.randf_range(480, 680)
		var pts := PackedVector2Array()
		for i in 12:
			pts.append(Vector2(k * 800.0 + i * 70.0, y + sin(i * 1.3 + k) * 14.0))
		FD.polyline(self, pts, Color(0.03, 0.03, 0.05), 5.0)
	FD.rect(self, Rect2(-900, 418, length + 1800, 6), Color(0.3, 0.28, 0.36))
	var gx := length - 260.0
	FD.rect(self, Rect2(gx, 170, 300, 260), Color(0.1, 0.1, 0.14))
	FD.rect(self, Rect2(gx + 20, 190, 260, 240), Color(0.2, 0.2, 0.26))
	FD.rect(self, Rect2(gx + 90, 120, 120, 40), Color(0.15, 0.03, 0.03))
	_text(Vector2(gx + 90, 152), "ON AIR", 30, Color(1, 0.2, 0.2), 120)
	_text(Vector2(gx, 300), "STUDIO 1", 40, Color(1, 0.75, 0.2), 300)


# ------------------------------------------------------------------ Serverraum

func _server_far() -> void:
	_grad(Rect2(-900, -200, 5000, 700), Color(0.02, 0.04, 0.1), Color(0.04, 0.1, 0.2))
	for k in 60:
		FD.line(self, Vector2(rng.randf_range(-900, 4100), rng.randf_range(0, 440)), Vector2(rng.randf_range(-900, 4100), rng.randf_range(0, 440)), Color(0.1, 0.4, 0.8, 0.08), 2)


func _server_anim() -> void:
	# Datenströme
	for i in 30:
		var x := fmod(i * 173.0, 4800.0) - 800.0
		var y := fmod(t * (120.0 + i * 7.0) + i * 53.0, 480.0) - 40.0
		FD.line(self, Vector2(x, y), Vector2(x, y + 30), Color(0.3, 1.0, 0.6, 0.35), 3)
		_g("ell", Vector2(x, y + 15), Vector2(10, 34), Color(0.3, 1.0, 0.6, 0.5))


func _server_mid() -> void:
	FD.rect(self, Rect2(-900, 150, 5300, 290), Color(0.08, 0.1, 0.16))
	var x := -800.0
	while x < 4300.0:
		FD.rect(self, Rect2(x, 170, 120, 260), Color(0.03, 0.03, 0.05))
		FD.rect(self, Rect2(x + 6, 176, 108, 248), Color(0.13, 0.15, 0.2))
		for k in 10:
			var y := 184.0 + k * 24.0
			FD.rect(self, Rect2(x + 12, y, 96, 16), Color(0.06, 0.07, 0.1))
			for l in 3:
				var lc: Color = [Color(0.3, 1, 0.4), Color(1, 0.7, 0.2), Color(0.3, 0.7, 1)][rng.randi() % 3]
				FD.circle(self, Vector2(x + 20 + l * 10, y + 8), 2.5, lc)
				if rng.randf() < 0.25:
					_g("glow", Vector2(x + 20 + l * 10, y + 8), 12.0, Color(lc, 0.7))
		x += 150.0
	FD.rect(self, Rect2(-900, 140, 5300, 12), Color(0.35, 0.36, 0.42))


func _server_ground() -> void:
	_grad(Rect2(-900, 420, length + 1800, 400), Color(0.62, 0.65, 0.7), Color(0.45, 0.48, 0.55))
	var x := -900.0
	while x < length + 900.0:
		FD.line(self, Vector2(x, 425), Vector2(x - 40, 720), Color(0.4, 0.42, 0.48), 2.5)
		x += 90.0
	for yy in [480.0, 560.0, 650.0]:
		FD.line(self, Vector2(-900, yy), Vector2(length + 900, yy), Color(0.4, 0.42, 0.48), 2.5)
	for k in 20:
		var p := Vector2(rng.randf_range(0, length), [480.0, 560.0][rng.randi() % 2])
		FD.rect(self, Rect2(p.x, p.y + 4, 80, 70), Color(0.35, 0.37, 0.43))
		for i in 6:
			FD.line(self, Vector2(p.x + 6, p.y + 14 + i * 10), Vector2(p.x + 74, p.y + 14 + i * 10), Color(0.2, 0.22, 0.28), 3)
	FD.rect(self, Rect2(-900, 418, length + 1800, 8), Color(0.3, 0.9, 0.6, 0.6))
	var gx := length - 300.0
	FD.rect(self, Rect2(gx, 100, 340, 330), Color(0.02, 0.02, 0.04))
	FD.rect(self, Rect2(gx + 10, 110, 320, 310), Color(0.1, 0.12, 0.2))
	for k in 12:
		FD.rect(self, Rect2(gx + 30, 130 + k * 24, 280, 14), Color(0.05, 0.06, 0.1))
		FD.circle(self, Vector2(gx + 290, 137 + k * 24), 4, Color(1, 0.2, 0.2))
		_g("glow", Vector2(gx + 290, 137 + k * 24), 20.0, Color(1, 0.2, 0.15, 0.7))
	_text(Vector2(gx, 95), "HAUPTSERVER", 36, Color(0.4, 1, 0.6), 340)


# ------------------------------------------------------------------ Dach (Sonnenuntergang, Finale)

func _roof_far() -> void:
	_grad(Rect2(-900, -300, 5000, 500), Color(0.22, 0.1, 0.35), Color(0.98, 0.5, 0.3))
	_grad(Rect2(-900, 200, 5000, 300), Color(0.98, 0.5, 0.3), Color(0.6, 0.25, 0.35))
	_g("glow", Vector2(1300, 260), 620.0, Color(1, 0.55, 0.25, 0.5))
	_g("glow", Vector2(1300, 260), 240.0, Color(1, 0.8, 0.45, 0.6))
	FD.circle(self, Vector2(1300, 260), 86, Color(1, 0.92, 0.65))
	var x := -900.0
	while x < 4100.0:
		var w := rng.randf_range(80, 170)
		var h := rng.randf_range(140, 330)
		FD.rect(self, Rect2(x, 440 - h, w, h + 40), Color(0.24, 0.12, 0.3))
		x += w + rng.randf_range(0, 30)


func _roof_anim() -> void:
	for i in 8:
		var bx := fmod(i * 330.0 + t * 60.0, 5000.0) - 900.0
		var by := 60.0 + sin(t * 0.8 + i) * 30.0 + (i % 3) * 30.0
		var w := sin(t * 9.0 + i) * 7.0
		FD.line(self, Vector2(bx - 10, by - w), Vector2(bx, by), Color(0.15, 0.05, 0.15, 0.8), 2.5)
		FD.line(self, Vector2(bx, by), Vector2(bx + 10, by - w), Color(0.15, 0.05, 0.15, 0.8), 2.5)


func _roof_mid() -> void:
	var x := -800.0
	while x < 4300.0:
		var w := rng.randf_range(180, 300)
		var h := rng.randf_range(60, 200)
		FD.rect(self, Rect2(x, 440 - h, w, h), Color(0.16, 0.08, 0.2))
		if rng.randf() < 0.5:
			FD.rect(self, Rect2(x + 30, 440 - h - 70, 60, 70), Color(0.2, 0.1, 0.24))
			FD.rect(self, Rect2(x + 24, 440 - h - 80, 72, 12), Color(0.24, 0.12, 0.28))
		if rng.randf() < 0.4:
			FD.line(self, Vector2(x + w - 40, 440 - h), Vector2(x + w - 40, 440 - h - 120), Color(0.2, 0.1, 0.24), 4)
			FD.circle(self, Vector2(x + w - 40, 440 - h - 122), 5, Color(1, 0.25, 0.2))
			_g("glow", Vector2(x + w - 40, 440 - h - 122), 26.0, Color(1, 0.2, 0.15, 0.7))
		x += w + rng.randf_range(20, 80)


func _roof_ground() -> void:
	_grad(Rect2(-900, 420, length + 1800, 400), Color(0.5, 0.42, 0.45), Color(0.32, 0.26, 0.32))
	var x := -900.0
	while x < length + 900.0:
		FD.line(self, Vector2(x, 425), Vector2(x, 720), Color(0.4, 0.33, 0.38), 2.0)
		x += 100.0
	FD.rect(self, Rect2(-900, 416, length + 1800, 10), Color(0.62, 0.55, 0.58))
	for k in 6:
		var bx := 500.0 + k * 1000.0
		FD.rect(self, Rect2(bx, 330, 150, 96), Color(0.07, 0.05, 0.1))
		FD.rect(self, Rect2(bx + 4, 334, 142, 88), Color(0.55, 0.55, 0.6))
		FD.circle(self, Vector2(bx + 75, 378), 30, Color(0.3, 0.3, 0.35))
	# Hubschrauberlandeplatz am Ende
	var hx := length - 300.0
	FD.xf3(self, Vector2(hx, 570), 0.0, Vector2(1.0, 0.32))
	FD.circle(self, Vector2.ZERO, 260, Color(0.25, 0.25, 0.3))
	FD.arc(self, Vector2.ZERO, 240, 0, TAU, 48, Color(1, 0.85, 0.2), 14)
	FD.xf3(self, Vector2.ZERO)
	Game.text(self, Vector2(hx - 120, 610), "H", 130, Color(1, 0.85, 0.2), HORIZONTAL_ALIGNMENT_CENTER, 240, 0)
