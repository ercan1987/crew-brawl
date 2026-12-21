extends Node2D
## Effekte im Stil von Smash Ultimate: Leuchtende Treffer (additiv), Schockwellen, Funkenregen, weiche Wolken.
## Comic-Effekte in Weltkoordinaten: Trefferfunken mit Lautwörtern, Staub, Ringe, Blitze, Trümmer, Texte.

const WORDS := ["BAM!", "ZACK!", "POW!", "KRACH!", "WUMMS!", "BOING!", "PENG!"]

var items: Array = []
var hook := Callable()   # Online: Host schickt Effekte an die Clients
var add_layer: Node2D    # additive Ebene für Licht (Glühen, Strahlen)


func _ready() -> void:
	add_layer = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add_layer.material = m
	add_child(add_layer)
	add_layer.draw.connect(_draw_add)


## Glühende Funken, die aus dem Treffer spritzen (nur lokal, nicht übers Netz)
func _embers(pos: Vector2, col: Color, n: int, spd: float) -> void:
	n = [0, n / 2, n][Game.gfx_level]
	for i in n:
		var a := randf() * TAU
		var v := Vector2(cos(a), sin(a)) * spd * randf_range(0.35, 1.0)
		items.append({"k": "ember", "p": pos, "v": v, "t": 0.0, "life": randf_range(0.22, 0.42), "c": col.lerp(Color(1, 1, 0.85), 0.35)})


func spark(pos: Vector2, heavy: bool, col := Color(1, 0.95, 0.4), word := true) -> void:
	if hook.is_valid():
		hook.call("spark", [pos, heavy, col, word])
	items.append({"k": "spark", "p": pos, "t": 0.0, "life": 0.26 if heavy else 0.18, "heavy": heavy, "r": randf() * TAU, "c": col})
	_embers(pos, col, 7 if heavy else 4, 520.0 if heavy else 360.0)
	if heavy and word and randf() < 0.55:
		items.append({"k": "word", "p": pos + Vector2(randf_range(-30, 30), -40), "t": 0.0, "life": 0.55, "s": WORDS[randi() % WORDS.size()],
			"rot": randf_range(-0.3, 0.3), "c": Color.from_hsv(randf_range(0.0, 0.15), 0.85, 1.0)})


func block_spark(pos: Vector2) -> void:
	if hook.is_valid():
		hook.call("block_spark", [pos])
	items.append({"k": "block", "p": pos, "t": 0.0, "life": 0.18})


func dust(pos: Vector2, n := 6) -> void:
	if hook.is_valid():
		hook.call("dust", [pos, n])
	for i in n:
		items.append({"k": "dust", "p": pos + Vector2(randf_range(-30, 30), 0), "v": Vector2(randf_range(-90, 90), randf_range(-60, -15)), "t": 0.0, "life": 0.45})


## Rauchwolke hinter weggeschleuderten Kämpfern (wie in Smash); hot = rote Funken bei K.O.-Wucht
func smoke(pos: Vector2, r := 18.0, hot := false, net := false) -> void:
	if net and hook.is_valid():
		hook.call("smoke", [pos, r, hot])
	items.append({"k": "smoke", "p": pos, "v": Vector2(randf_range(-20, 20), randf_range(-30, 0)), "t": 0.0, "life": 0.7, "r": r, "hot": hot})


func debris(pos: Vector2, col: Color) -> void:
	if hook.is_valid():
		hook.call("debris", [pos, col])
	for i in 8:
		items.append({"k": "bit", "p": pos, "v": Vector2(randf_range(-260, 260), randf_range(-420, -160)), "t": 0.0, "life": 0.8, "c": col})


func ring(pos: Vector2, col: Color, radius := 120.0) -> void:
	if hook.is_valid():
		hook.call("ring", [pos, col, radius])
	items.append({"k": "ring", "p": pos, "t": 0.0, "life": 0.4, "c": col, "r": radius})


func flash(pos: Vector2, strength := 1.0) -> void:
	if hook.is_valid():
		hook.call("flash", [pos, strength])
	items.append({"k": "flash", "p": pos, "t": 0.0, "life": 0.35, "s": strength})


func explosion(pos: Vector2) -> void:
	if hook.is_valid():
		hook.call("explosion", [pos])
	items.append({"k": "boom", "p": pos, "t": 0.0, "life": 0.7})
	_embers(pos + Vector2(0, -40), Color(1, 0.6, 0.15), 14, 700.0)
	var h := hook
	hook = Callable()
	dust(pos, 10)
	debris(pos + Vector2(0, -30), Color(0.3, 0.3, 0.32))
	hook = h


## Impact-Frame wie in Tekken/Smash: kurzer Strahlenkranz am Trefferpunkt
func impact(pos: Vector2, col := Color(1, 0.9, 0.3), big := false) -> void:
	if hook.is_valid():
		hook.call("impact", [pos, col, big])
	items.append({"k": "impact", "p": pos, "t": 0.0, "life": 0.26 if big else 0.18, "c": col, "r": randf() * TAU, "big": big})
	_embers(pos, col, 12 if big else 6, 760.0 if big else 480.0)


## Smash-K.O. am Bildrand: Strahlensäule in der Signaturfarbe
func blast(pos: Vector2, side: int, col: Color) -> void:
	if hook.is_valid():
		hook.call("blast", [pos, side, col])
	items.append({"k": "blast", "p": pos, "t": 0.0, "life": 0.85, "c": col, "side": side})
	_embers(pos, col, 18, 900.0)


func star_ko(pos: Vector2, col: Color) -> void:
	if hook.is_valid():
		hook.call("star_ko", [pos, col])
	items.append({"k": "star", "p": pos, "t": 0.0, "life": 0.9, "c": col})


func speed_ring(pos: Vector2, col: Color) -> void:
	if hook.is_valid():
		hook.call("speed_ring", [pos, col])
	items.append({"k": "sring", "p": pos, "t": 0.0, "life": 0.3, "c": col})


func popup(pos: Vector2, s: String, col: Color, size := 34) -> void:
	if hook.is_valid():
		hook.call("popup", [pos, s, col, size])
	items.append({"k": "text", "p": pos, "t": 0.0, "life": 0.95, "s": s, "c": col, "size": size})


func _process(delta: float) -> void:
	for it in items:
		it.t += delta
		if it.has("v"):
			it.p += it.v * delta
			if it.k == "bit":
				it.v.y += 1300.0 * delta
			elif it.k == "ember":
				it.v *= exp(-6.0 * delta)
				it.v.y += 500.0 * delta
			elif it.k == "dust" or it.k == "smoke":
				it.v *= exp(-2.5 * delta)
	items = items.filter(func(it): return it.t < it.life)
	queue_redraw()
	add_layer.queue_redraw()


static func _out(f: float) -> float:
	return 1.0 - pow(1.0 - f, 3.0)


func _star(c: Vector2, rot: float, n: int, r1: float, r0: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in n * 2:
		var a: float = rot + TAU * i / (n * 2)
		var rr := r1 if i % 2 == 0 else r0
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)


## Normale Ebene: Formen mit Kontur (Comic), Wolken, Trümmer, Text
func _draw() -> void:
	var INK := Color(0.07, 0.05, 0.1)
	for it in items:
		var f: float = it.t / it.life
		match it.k:
			"spark":
				var r1 := (52.0 if it.heavy else 32.0) * (0.55 + _out(f) * 0.6)
				var c: Color = it.c
				var a := 1.0 - f * f
				if f < 0.55:
					_star(it.p, it.r, 5 if it.heavy else 4, r1 * 1.12, r1 * 0.34, Color(INK, a * 0.9))
					_star(it.p, it.r, 5 if it.heavy else 4, r1, r1 * 0.28, Color(c.r, c.g, c.b, a))
					_star(it.p, it.r, 5 if it.heavy else 4, r1 * 0.62, r1 * 0.16, Color(1, 1, 1, a))
			"word":
				var s := 1.0 + (1.0 - minf(f * 6.0, 1.0)) * 0.6
				FD.xf3(self, it.p, it.rot, Vector2(s, s))
				var col: Color = it.c
				col.a = 1.0 - maxf(0.0, f - 0.6) * 2.5
				Game.text(self, Vector2(-120, 0), it.s, 48, col, HORIZONTAL_ALIGNMENT_CENTER, 240.0, 10, Color(0.05, 0.03, 0.08, col.a))
				FD.xf3(self, Vector2.ZERO)
			"block":
				var r := 30.0 + _out(f) * 26.0
				FD.arc(self, it.p, r, -1.2, 1.2, 14, Color(0.75, 0.92, 1, 1.0 - f), 7.0 * (1.0 - f) + 2.0)
				FD.arc(self, it.p, r, PI - 1.2, PI + 1.2, 14, Color(0.75, 0.92, 1, 1.0 - f), 7.0 * (1.0 - f) + 2.0)
			"dust", "smoke":
				var big: float = it.r if it.k == "smoke" else 12.0
				var rr: float = big * (0.55 + _out(f) * 1.25)
				var a := (0.85 if it.k == "smoke" else 0.7) * (1.0 - f * f)
				FD.circle(self, it.p + Vector2(1.5, 2.5), rr + 3.5, Color(0.2, 0.16, 0.28, a * 0.55))
				FD.sdisc(self, it.p, rr, Color(0.97, 0.95, 1.0, a))
				FD.circle(self, it.p - Vector2(rr * 0.3, rr * 0.32), rr * 0.32, Color(1, 1, 1, a * 0.7))
			"bit":
				FD.xf3(self, it.p, it.t * 14.0)
				FD.rect(self, Rect2(-8, -8, 16, 16), INK)
				FD.rect(self, Rect2(-6, -6, 12, 12), it.c)
				FD.rect(self, Rect2(-6, -6, 12, 4), Color(it.c.lightened(0.35), 1.0))
				FD.xf3(self, Vector2.ZERO)
			"ring":
				var c: Color = it.c
				var r: float = it.r * (0.3 + _out(f))
				FD.xf3(self, it.p, 0.0, Vector2(1.0, 0.3))
				FD.arc(self, Vector2.ZERO, r * 1.2, 0, TAU, 40, Color(c.r, c.g, c.b, 0.7 * (1.0 - f)), 7.0 * (1.0 - f) + 1.5)
				FD.xf3(self, Vector2.ZERO)
			"boom":
				var c: Vector2 = it.p + Vector2(0, -40)
				for k in 7:
					var a := TAU * k / 7.0 + 0.4
					var d := Vector2(cos(a), sin(a) * 0.8) * (20.0 + _out(f) * 95.0)
					var rr := (46.0 - k * 2.0) * (1.0 - f * 0.7)
					var col := Color(1.0, 0.85 - f * 0.3, 0.45 - f * 0.2).lerp(Color(0.62, 0.58, 0.66), clampf(f * 1.8 - 0.35, 0, 1))
					var al := (1.0 - f) * (1.0 - f)
					FD.circle(self, c + d, rr + 4.0, Color(INK, 0.7 * al))
					FD.sdisc(self, c + d, rr, Color(col, al))
			"star":
				var c: Color = it.c
				var s := 34.0 * sin(f * PI)
				_star(it.p, f * 3.0, 4, s * 1.25 + 4.0, s * 0.3 + 2.0, Color(INK, 1.0 - f))
				_star(it.p, f * 3.0, 4, s * 1.25, s * 0.3, Color(1, 1, 1, 1.0 - f))
				FD.circle(self, it.p, s * 0.32, Color(c.r, c.g, c.b, 1.0 - f))
			"sring":
				var c: Color = it.c
				FD.xf3(self, it.p, 0.0, Vector2(1.0, 0.32))
				FD.arc(self, Vector2.ZERO, 30.0 + _out(f) * 120.0, 0, TAU, 30, Color(c.r, c.g, c.b, 0.75 * (1.0 - f)), 7.0 * (1.0 - f) + 1.0)
				FD.xf3(self, Vector2.ZERO)
			"text":
				var p: Vector2 = it.p + Vector2(0, -60.0 * _out(f))
				var c: Color = it.c
				c.a = 1.0 - f * f
				var s := 1.0 + maxf(0.0, 0.12 - f) * 3.0
				FD.xf3(self, p, 0.0, Vector2(s, s))
				Game.text(self, Vector2(-220, 0), it.s, int(it.size), c, HORIZONTAL_ALIGNMENT_CENTER, 440.0, 8, Color(0.05, 0.04, 0.12, c.a))
				FD.xf3(self, Vector2.ZERO)


## Additive Ebene: alles, was leuchtet
func _draw_add() -> void:
	var L := add_layer
	if Game.gfx_level == 0:
		return
	for it in items:
		var f: float = it.t / it.life
		match it.k:
			"spark":
				var c: Color = it.c
				var r := (90.0 if it.heavy else 60.0) * (0.7 + f * 0.5)
				FD.glow(L, it.p, r, Color(c.r, c.g, c.b, 0.9 * (1.0 - f)))
				FD.glow(L, it.p, r * 0.4, Color(1, 1, 1, 0.9 * (1.0 - f)))
				if it.heavy:
					FD.ring(L, it.p, 30.0 + _out(f) * 80.0, Color(c.r, c.g, c.b, 0.9 * (1.0 - f)))
			"ember":
				var c: Color = it.c
				var a := 1.0 - f
				var tail: Vector2 = it.v * 0.03
				FD.line(L, it.p - tail, it.p, Color(c.r, c.g, c.b, a * 0.9), 4.0 * a + 1.0)
				FD.glow(L, it.p, 10.0, Color(c.r, c.g, c.b, a))
			"block":
				FD.glow(L, it.p, 70.0, Color(0.3, 0.6, 1.0, 0.6 * (1.0 - f)))
				FD.ring(L, it.p, 34.0 + _out(f) * 36.0, Color(0.5, 0.85, 1.0, 0.9 * (1.0 - f)))
			"ring":
				var c: Color = it.c
				var r: float = it.r * (0.3 + _out(f))
				FD.ring(L, it.p, r * 1.15, Color(c.r, c.g, c.b, 0.85 * (1.0 - f)))
				FD.glow_e(L, it.p, Vector2(r * 1.3, r * 0.4), Color(c.r, c.g, c.b, 0.35 * (1.0 - f)))
			"flash":
				var r: float = 80.0 + _out(f) * 260.0 * it.s
				FD.glow(L, it.p, r, Color(1, 0.95, 0.85, 0.8 * (1.0 - f)))
				FD.ring(L, it.p, r * 0.8, Color(1, 1, 1, 0.6 * (1.0 - f)))
			"boom":
				var c: Vector2 = it.p + Vector2(0, -40)
				FD.glow(L, c, 120.0 + f * 160.0, Color(1, 0.55, 0.15, 0.9 * (1.0 - f)))
				FD.glow(L, c, 70.0 + f * 40.0, Color(1, 0.95, 0.6, 1.0 - f))
				FD.ring(L, c, 40.0 + _out(f) * 230.0, Color(1, 0.7, 0.3, 0.9 * (1.0 - f)))
			"impact":
				var big: bool = it.big
				var c: Color = it.c
				var n := 14 if big else 10
				var a := 1.0 - f
				var r1 := (170.0 if big else 110.0) * (0.55 + _out(f) * 0.6)
				FD.glow(L, it.p, r1 * 1.1, Color(c.r, c.g, c.b, 0.8 * a))
				FD.glow(L, it.p, (60.0 if big else 40.0), Color(1, 1, 1, a))
				FD.ring(L, it.p, 26.0 + _out(f) * (190.0 if big else 120.0), Color(1, 1, 1, 0.9 * a))
				for i in n:
					var ang: float = it.r + TAU * i / n + (0.12 if i % 2 == 0 else 0.0)
					var dir := Vector2(cos(ang), sin(ang))
					var l := r1 * (1.0 if i % 2 == 0 else 0.6)
					var r0 := 20.0 + _out(f) * 40.0
					FD.line(L, it.p + dir * r0, it.p + dir * l, Color(c.r, c.g, c.b, 0.9 * a), (12.0 if big else 8.0) * a + 1.0)
					FD.line(L, it.p + dir * r0, it.p + dir * l * 0.85, Color(1, 1, 1, 0.9 * a), (5.0 if big else 3.0) * a + 0.5)
			"blast":
				var c: Color = it.c
				var dir := Vector2(-it.side, 0.0)
				var a := 1.0 - f
				var grow := 0.35 + _out(f) * 1.3
				for i in 11:
					var ang := (i - 5) * 0.13
					var d := dir.rotated(ang)
					var l := (520.0 + (5 - absi(i - 5)) * 110.0) * grow
					var w := (60.0 - absi(i - 5) * 9.0) * a
					FD.line(L, it.p, it.p + d * l, Color(c.r, c.g, c.b, 0.75 * a), w + 16.0)
					FD.line(L, it.p, it.p + d * l * 0.92, Color(1, 1, 1, 0.8 * a), w * 0.45 + 2.0)
				FD.glow(L, it.p, 260.0 * (1.0 - f * 0.4), Color(c.r, c.g, c.b, a))
				FD.glow(L, it.p, 120.0 * (1.0 - f * 0.5), Color(1, 1, 1, a))
				FD.ring(L, it.p, 60.0 + _out(f) * 420.0, Color(1, 1, 1, 0.9 * a))
				FD.ring(L, it.p, 40.0 + _out(f) * 300.0, Color(c.r, c.g, c.b, 0.9 * a))
			"star":
				var c: Color = it.c
				FD.glow(L, it.p, 70.0 * sin(f * PI), Color(c.r, c.g, c.b, 1.0 - f))
			"sring":
				var c: Color = it.c
				FD.glow_e(L, it.p, Vector2(30.0 + f * 120.0, 12.0 + f * 38.0), Color(c.r, c.g, c.b, 0.4 * (1.0 - f)))
			"smoke":
				if it.hot and f < 0.45:
					FD.glow(L, it.p, it.r * 1.6, Color(1, 0.4, 0.12, 0.85 * (1.0 - f / 0.45)))
