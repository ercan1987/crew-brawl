extends Node2D
## Comic-Effekte in Weltkoordinaten: Trefferfunken mit Lautwörtern, Staub, Ringe, Blitze, Trümmer, Texte.

const WORDS := ["BAM!", "ZACK!", "POW!", "KRACH!", "WUMMS!", "BOING!", "PENG!"]

var items: Array = []
var hook := Callable()   # Online: Host schickt Effekte an die Clients


func spark(pos: Vector2, heavy: bool, col := Color(1, 0.95, 0.4), word := true) -> void:
	if hook.is_valid():
		hook.call("spark", [pos, heavy, col, word])
	items.append({"k": "spark", "p": pos, "t": 0.0, "life": 0.24 if heavy else 0.16, "heavy": heavy, "r": randf() * TAU, "c": col})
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
	items.append({"k": "boom", "p": pos, "t": 0.0, "life": 0.55})
	var h := hook
	hook = Callable()
	dust(pos, 10)
	debris(pos + Vector2(0, -30), Color(0.3, 0.3, 0.32))
	hook = h


## Impact-Frame wie in Tekken/Smash: kurzer Strahlenkranz am Trefferpunkt
func impact(pos: Vector2, col := Color(1, 0.9, 0.3), big := false) -> void:
	if hook.is_valid():
		hook.call("impact", [pos, col, big])
	items.append({"k": "impact", "p": pos, "t": 0.0, "life": 0.2 if big else 0.14, "c": col, "r": randf() * TAU, "big": big})


## Smash-K.O. am Bildrand: Strahlensäule in der Signaturfarbe
func blast(pos: Vector2, side: int, col: Color) -> void:
	if hook.is_valid():
		hook.call("blast", [pos, side, col])
	items.append({"k": "blast", "p": pos, "t": 0.0, "life": 0.7, "c": col, "side": side})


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
	items = items.filter(func(it): return it.t < it.life)
	queue_redraw()


func _draw() -> void:
	for it in items:
		var f: float = it.t / it.life
		match it.k:
			"spark":
				var n := 10 if it.heavy else 8
				var r1 := (46.0 if it.heavy else 28.0) * (0.6 + f)
				var pts := PackedVector2Array()
				for i in n * 2:
					var a: float = it.r + TAU * i / (n * 2)
					var rr := r1 if i % 2 == 0 else r1 * 0.42
					pts.append(it.p + Vector2(cos(a), sin(a)) * rr)
				var c: Color = it.c
				draw_colored_polygon(pts, Color(c.r, c.g, c.b, 1.0 - f))
				FD.circle(self, it.p, r1 * 0.35, Color(1, 1, 1, 1.0 - f))
				if it.heavy:
					for i in 8:
						var a: float = it.r + TAU * i / 8.0
						FD.line(self, it.p + Vector2(cos(a), sin(a)) * r1 * 0.9, it.p + Vector2(cos(a), sin(a)) * r1 * 1.8, Color(1, 1, 1, 0.8 * (1.0 - f)), 3.0)
			"word":
				var s := 1.0 + (1.0 - minf(f * 6.0, 1.0)) * 0.6
				FD.xf3(self, it.p, it.rot, Vector2(s, s))
				var col: Color = it.c
				col.a = 1.0 - maxf(0.0, f - 0.6) * 2.5
				Game.text(self, Vector2(-120, 0), it.s, 48, col, HORIZONTAL_ALIGNMENT_CENTER, 240.0, 10, Color(0.05, 0.03, 0.08, col.a))
				FD.xf3(self, Vector2.ZERO)
			"block":
				FD.arc(self, it.p, 26.0 + f * 20.0, -1.2, 1.2, 12, Color(0.6, 0.85, 1, 1.0 - f), 6.0)
				FD.arc(self, it.p, 26.0 + f * 20.0, PI - 1.2, PI + 1.2, 12, Color(0.6, 0.85, 1, 1.0 - f), 6.0)
			"dust":
				FD.circle(self, it.p, 10.0 + f * 16.0, Color(0.85, 0.82, 0.78, 0.5 * (1.0 - f)))
			"smoke":
				var rr: float = it.r * (0.6 + f * 1.2)
				FD.circle(self, it.p, rr + 3.0, Color(0.25, 0.22, 0.3, 0.35 * (1.0 - f)))
				FD.circle(self, it.p, rr, Color(0.92, 0.9, 0.95, 0.6 * (1.0 - f)))
				if it.hot and f < 0.4:
					FD.circle(self, it.p, rr * 0.45, Color(1, 0.45, 0.2, 0.8 * (1.0 - f * 2.5)))
			"bit":
				FD.rect(self, Rect2(it.p - Vector2(6, 6), Vector2(12, 12)), it.c)
			"ring":
				var c: Color = it.c
				FD.arc(self, it.p, it.r * (0.3 + f), 0, TAU, 40, Color(c.r, c.g, c.b, 0.8 * (1.0 - f)), 10.0 * (1.0 - f) + 2.0)
				FD.xf3(self, it.p, 0.0, Vector2(1.0, 0.3))
				FD.arc(self, Vector2.ZERO, it.r * (0.3 + f) * 1.2, 0, TAU, 40, Color(c.r, c.g, c.b, 0.6 * (1.0 - f)), 8.0)
				FD.xf3(self, Vector2.ZERO)
			"flash":
				FD.circle(self, it.p, 40.0 + f * 220.0 * it.s, Color(1, 1, 0.95, 0.75 * (1.0 - f)))
			"boom":
				FD.circle(self, it.p + Vector2(0, -40), 30.0 + f * 120.0, Color(1, 0.6, 0.1, 0.8 * (1.0 - f)))
				FD.circle(self, it.p + Vector2(0, -40), 20.0 + f * 80.0, Color(1, 0.95, 0.5, 0.9 * (1.0 - f)))
			"impact":
				var big: bool = it.big
				var n := 16 if big else 12
				var r0 := 18.0 + f * 30.0
				var r1 := (150.0 if big else 95.0) * (0.55 + f * 0.6)
				var c: Color = it.c
				FD.circle(self, it.p, (34.0 if big else 24.0) * (1.0 - f * 0.5), Color(1, 1, 1, 0.95 * (1.0 - f)))
				FD.circle(self, it.p, (22.0 if big else 15.0) * (1.0 - f * 0.5), Color(c.r, c.g, c.b, 1.0 - f))
				for i in n:
					var a: float = it.r + TAU * i / n + (0.12 if i % 2 == 0 else 0.0)
					var dir := Vector2(cos(a), sin(a))
					var l := r1 * (1.0 if i % 2 == 0 else 0.62)
					FD.line(self, it.p + dir * r0, it.p + dir * l, Color(1, 1, 1, 0.9 * (1.0 - f)), (9.0 if big else 6.0) * (1.0 - f))
					FD.line(self, it.p + dir * (r0 + l) * 0.5, it.p + dir * l * 1.08, Color(c.r, c.g, c.b, 0.8 * (1.0 - f)), (4.0 if big else 3.0) * (1.0 - f))
			"blast":
				var c: Color = it.c
				var dir := Vector2(-it.side, 0.0)
				for i in 9:
					var a := (i - 4) * 0.16
					var d := dir.rotated(a)
					var l := (420.0 + (4 - absi(i - 4)) * 90.0) * (0.4 + f * 1.2)
					var w := (40.0 - absi(i - 4) * 7.0) * (1.0 - f)
					FD.line(self, it.p, it.p + d * l, Color(c.r, c.g, c.b, 0.85 * (1.0 - f)), w + 10.0)
					FD.line(self, it.p, it.p + d * l * 0.9, Color(1, 1, 1, 0.9 * (1.0 - f)), w * 0.5)
				FD.circle(self, it.p, 90.0 * (1.0 - f * 0.6), Color(1, 1, 1, 0.9 * (1.0 - f)))
			"star":
				var c: Color = it.c
				var s := 30.0 * sin(f * PI)
				FD.line(self, it.p - Vector2(s * 2.0, 0), it.p + Vector2(s * 2.0, 0), Color(1, 1, 1, 1.0 - f), 5.0)
				FD.line(self, it.p - Vector2(0, s * 2.0), it.p + Vector2(0, s * 2.0), Color(1, 1, 1, 1.0 - f), 5.0)
				FD.circle(self, it.p, s * 0.6, Color(c.r, c.g, c.b, 1.0 - f))
			"sring":
				var c: Color = it.c
				FD.xf3(self, it.p, 0.0, Vector2(1.0, 0.32))
				FD.arc(self, Vector2.ZERO, 30.0 + f * 110.0, 0, TAU, 30, Color(c.r, c.g, c.b, 0.7 * (1.0 - f)), 7.0 * (1.0 - f) + 1.0)
				FD.xf3(self, Vector2.ZERO)
			"text":
				var p: Vector2 = it.p + Vector2(0, -60.0 * f)
				var c: Color = it.c
				c.a = 1.0 - f * f
				Game.text(self, p - Vector2(220, 0), it.s, int(it.size), c, HORIZONTAL_ALIGNMENT_CENTER, 440.0, 7, Color(0.05, 0.04, 0.12, c.a))
