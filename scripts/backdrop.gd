extends Node2D
## Hintergrund-Ebenen (Parallax): "far" = Himmel + Skyline, "mid" = Häuserzeile, "ground" = Straße.

var layer := "far"
var length := 6400.0
var rng := RandomNumberGenerator.new()
var gl: Array = []
var glo: Node2D


func _ready() -> void:
	glo = FD.add_layer(self, func(n): FD.glows(n, gl))
	queue_redraw()


func _g(k: String, p: Vector2, r, col: Color) -> void:
	gl.append([k, p, r, col])


func _draw() -> void:
	rng.seed = hash(layer) + 7
	gl.clear()
	if glo:
		glo.visible = Game.gfx_level >= 1
		glo.queue_redraw()
	match layer:
		"far":
			_draw_far()
		"mid":
			_draw_mid()
		"ground":
			_draw_ground()


func _grad_rect(r: Rect2, top: Color, bottom: Color) -> void:
	var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	draw_polygon(pts, PackedColorArray([top, top, bottom, bottom]))


func _draw_far() -> void:
	var x0 := -900.0
	var x1 := 2600.0
	_grad_rect(Rect2(x0, 0, x1 - x0, 460), Color(0.04, 0.05, 0.18), Color(0.32, 0.2, 0.45))
	# Sterne
	for i in 140:
		var p := Vector2(rng.randf_range(x0, x1), rng.randf_range(0, 260))
		FD.circle(self, p, rng.randf_range(0.8, 2.0), Color(1, 1, 1, rng.randf_range(0.3, 0.9)))
	# Mond
	_g("glow", Vector2(520, 110), 260.0, Color(0.5, 0.55, 0.9, 0.45))
	FD.circle(self, Vector2(520, 110), 34, Color(1, 0.96, 0.82))
	FD.circle(self, Vector2(530, 102), 8, Color(0.86, 0.82, 0.72))
	_g("ell", Vector2(800, 430), Vector2(2400, 180), Color(1, 0.45, 0.35, 0.28))
	# ferne Skyline
	var x := x0
	while x < x1:
		var w := rng.randf_range(50, 130)
		var h := rng.randf_range(90, 240)
		var c := Color(0.1, 0.09, 0.25)
		FD.rect(self, Rect2(x, 420 - h, w, h + 40), c)
		if rng.randf() < 0.3:
			FD.rect(self, Rect2(x + w * 0.45, 420 - h - 30, 4, 30), c)
		for wy in range(int(420 - h + 12), 410, 18):
			for wx in range(int(x + 8), int(x + w - 8), 14):
				if rng.randf() < 0.18:
					FD.rect(self, Rect2(wx, wy, 5, 7), Color(1, 0.85, 0.45, 0.55))
		x += w + rng.randf_range(-10, 20)
	FD.fade(self, Rect2(x0, 300, x1 - x0, 160), Color(0.32, 0.2, 0.45, 0.0))


func _draw_mid() -> void:
	var x := -900.0
	var signs := ["DÖNER", "SPÄTI", "KIOSK", "MERCH", "PIZZA", "BAR", "GYM", "IMBISS", "WASCHSALON", "TATTOO"]
	var palette := [Color(0.25, 0.16, 0.3), Color(0.18, 0.2, 0.32), Color(0.3, 0.2, 0.22), Color(0.2, 0.24, 0.26), Color(0.28, 0.24, 0.18)]
	var neon := [Color(1, 0.3, 0.6), Color(0.3, 0.9, 1), Color(1, 0.8, 0.2), Color(0.5, 1, 0.4)]
	var i := 0
	while x < 4400.0:
		var w := rng.randf_range(220, 360)
		var h := rng.randf_range(200, 320)
		var top := 420.0 - h
		var c: Color = palette[i % palette.size()]
		FD.rect(self, Rect2(x, top, w, h + 20), c)
		FD.rect(self, Rect2(x, top, w, 10), c.lightened(0.15))
		FD.fade(self, Rect2(x, top + 10, w, 110), Color(1, 1, 1, 0.07))
		FD.rect(self, Rect2(x + w - 14, top + 10, 14, h + 10), Color(0, 0, 0, 0.18))
		# Fenster
		for wy in range(int(top + 30), 300, 48):
			for wx in range(int(x + 22), int(x + w - 40), 56):
				var lit := rng.randf() < 0.45
				FD.rect(self, Rect2(wx - 3, wy - 3, 34, 34), c.darkened(0.4))
				FD.rect(self, Rect2(wx, wy, 28, 28), Color(1, 0.82, 0.45) if lit else Color(0.12, 0.12, 0.2))
		# Ladenfront
		var shop := Rect2(x + 20, 330, w - 40, 90)
		FD.rect(self, shop, Color(0.08, 0.08, 0.14))
		FD.rect(self, Rect2(shop.position.x + 10, 345, shop.size.x * 0.55, 75), Color(0.95, 0.85, 0.55, 0.35))
		_g("ell", Vector2(shop.position.x + 10 + shop.size.x * 0.275, 385), Vector2(shop.size.x * 0.4, 55), Color(1, 0.75, 0.4, 0.3))
		FD.rect(self, Rect2(shop.end.x - 60, 345, 44, 75), Color(0.18, 0.12, 0.1))
		# Leuchtschild
		var nc: Color = neon[i % neon.size()]
		var label: String = signs[i % signs.size()]
		var sr := Rect2(x + 26, 290, w - 52, 34)
		FD.rect(self, sr.grow(4), nc * Color(1, 1, 1, 0.25))
		FD.rect(self, sr, Color(0.06, 0.05, 0.1))
		draw_string(Game.font, Vector2(sr.position.x, sr.position.y + 28), label, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x, 30, nc)
		_g("ell", sr.get_center(), Vector2(sr.size.x * 0.72, 55), Color(nc, 0.5))
		x += w + 8
		i += 1


func _draw_ground() -> void:
	var x0 := -900.0
	var x1 := length + 900.0
	# Gehweg
	FD.rect(self, Rect2(x0, 418, x1 - x0, 50), Color(0.42, 0.4, 0.45))
	var x := x0
	while x < x1:
		FD.line(self, Vector2(x, 418), Vector2(x - 20, 468), Color(0.34, 0.32, 0.38), 2)
		x += 60
	FD.rect(self, Rect2(x0, 466, x1 - x0, 10), Color(0.6, 0.58, 0.62))
	FD.fade(self, Rect2(x0, 418, x1 - x0, 40), Color(0, 0, 0.05, 0.3))
	# Straße
	_grad_rect(Rect2(x0, 476, x1 - x0, 260), Color(0.17, 0.16, 0.22), Color(0.1, 0.09, 0.14))
	FD.fade(self, Rect2(x0, 476, x1 - x0, 40), Color(0, 0, 0.05, 0.35))
	x = x0
	while x < x1:
		FD.rect(self, Rect2(x, 600, 90, 8), Color(0.85, 0.8, 0.5, 0.7))
		x += 180
	# Gullis und Pfützen
	for k in 30:
		var p := Vector2(rng.randf_range(0, length), rng.randf_range(500, 700))
		if rng.randf() < 0.25:
			var mh := PackedVector2Array()
			for a in 20:
				var ang := TAU * a / 20.0
				mh.append(p + Vector2(cos(ang) * 26.0, sin(ang) * 9.0))
			draw_colored_polygon(mh, Color(0.12, 0.12, 0.16))
		else:
			var pts := PackedVector2Array()
			for a in 16:
				var ang := TAU * a / 16.0
				pts.append(p + Vector2(cos(ang) * 46.0, sin(ang) * 10.0))
			draw_colored_polygon(pts, Color(0.35, 0.5, 0.8, 0.18))
	# Laternen
	x = 200.0
	while x < length:
		FD.rect(self, Rect2(x - 4, 250, 8, 190), Color(0.12, 0.12, 0.16))
		FD.rect(self, Rect2(x - 4, 250, 40, 6), Color(0.12, 0.12, 0.16))
		FD.circle(self, Vector2(x + 36, 262), 10, Color(1, 0.9, 0.6))
		_g("cone", Vector2(x + 36, 266), Vector3(x - 70, x + 150, 520), Color(1, 0.85, 0.5, 0.32))
		_g("glow", Vector2(x + 36, 262), 70.0, Color(1, 0.85, 0.5, 0.85))
		_g("ell", Vector2(x + 40, 500), Vector2(160, 34), Color(1, 0.85, 0.5, 0.2))
		x += 640.0
	# Lagerhallentor am Ende
	var gx := length - 260.0
	FD.rect(self, Rect2(gx, 150, 520, 320), Color(0.22, 0.22, 0.26))
	FD.rect(self, Rect2(gx + 40, 230, 260, 240), Color(0.35, 0.33, 0.3))
	for k in 10:
		FD.line(self, Vector2(gx + 40, 240 + k * 23), Vector2(gx + 300, 240 + k * 23), Color(0.25, 0.24, 0.22), 3)
	draw_string(Game.font, Vector2(gx + 20, 205), "LAGERHALLE 7", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(1, 0.75, 0.2))
