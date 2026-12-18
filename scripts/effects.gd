extends Node2D
## Trefferfunken, Staub, Trümmer und schwebende Texte (Weltkoordinaten).

var items: Array = []


func spark(pos: Vector2, heavy: bool) -> void:
	items.append({"k": "spark", "p": pos, "t": 0.0, "life": 0.22 if heavy else 0.15, "heavy": heavy, "r": randf() * TAU})


func dust(pos: Vector2) -> void:
	for i in 6:
		items.append({"k": "dust", "p": pos + Vector2(randf_range(-30, 30), 0), "v": Vector2(randf_range(-80, 80), randf_range(-60, -20)), "t": 0.0, "life": 0.45})


func debris(pos: Vector2, col: Color) -> void:
	for i in 8:
		items.append({"k": "bit", "p": pos, "v": Vector2(randf_range(-260, 260), randf_range(-420, -160)), "t": 0.0, "life": 0.8, "c": col})


func popup(pos: Vector2, s: String, col: Color) -> void:
	items.append({"k": "text", "p": pos, "t": 0.0, "life": 0.9, "s": s, "c": col})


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
				var r1 := (40.0 if it.heavy else 26.0) * (0.6 + f)
				var pts := PackedVector2Array()
				for i in n * 2:
					var a: float = it.r + TAU * i / (n * 2)
					var rr := r1 if i % 2 == 0 else r1 * 0.45
					pts.append(it.p + Vector2(cos(a), sin(a)) * rr)
				draw_colored_polygon(pts, Color(1, 0.95, 0.4, 1.0 - f))
				draw_circle(it.p, r1 * 0.35, Color(1, 1, 1, 1.0 - f))
			"dust":
				draw_circle(it.p, 10.0 + f * 16.0, Color(0.8, 0.78, 0.75, 0.5 * (1.0 - f)))
			"bit":
				draw_rect(Rect2(it.p - Vector2(6, 6), Vector2(12, 12)), it.c)
			"text":
				var p: Vector2 = it.p + Vector2(0, -60.0 * f)
				var c: Color = it.c
				c.a = 1.0 - f * f
				Game.text(self, p - Vector2(200, 0), it.s, 34, c, HORIZONTAL_ALIGNMENT_CENTER, 400.0, 6, Color(0.05, 0.04, 0.12, c.a))
