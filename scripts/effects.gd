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
			"text":
				var p: Vector2 = it.p + Vector2(0, -60.0 * f)
				var c: Color = it.c
				c.a = 1.0 - f * f
				Game.text(self, p - Vector2(220, 0), it.s, int(it.size), c, HORIZONTAL_ALIGNMENT_CENTER, 440.0, 7, Color(0.05, 0.04, 0.12, c.a))
