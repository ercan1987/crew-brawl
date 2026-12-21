class_name UI
extends RefCounted
## Oberflächen-Baukasten im Stil großer Konsolen-Prügler: Lichtstrahlen-Hintergrund, schräge Leisten,
## Paneele mit Schatten und Glanz, Logo-Schrift mit Doppelkontur.

const INK := Color(0.03, 0.02, 0.08)
const ACCENT := Color(1.0, 0.5, 0.12)      # Auswahl (orange)
const ACCENT2 := Color(0.95, 0.16, 0.22)   # Auswahl Verlauf (rot)
const GOLD := Color(1.0, 0.78, 0.2)


## Hintergrund: tiefer Verlauf, drehender Strahlenkranz, Lichtschein, schräge Bänder, Funkeln
static func bg(ci: CanvasItem, t: float, focus := Vector2(0.72, 0.42), hue := 0.62) -> void:
	var W := Game.W
	var H := Game.H
	var top := Color.from_hsv(hue, 0.9, 0.16)
	var mid := Color.from_hsv(hue, 0.85, 0.55)
	var bot := Color.from_hsv(hue + 0.04, 0.95, 0.1)
	ci.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, H), Vector2(0, H)]),
		PackedColorArray([top, mid, bot, bot.darkened(0.3)]))
	var f := Vector2(W * focus.x, H * focus.y)
	# Strahlenkranz
	var n := 18
	var rot := t * 0.05
	for i in n:
		var a0 := rot + TAU * i / n
		var a1 := a0 + TAU / n * 0.5
		var R := 1700.0
		ci.draw_polygon(PackedVector2Array([f, f + Vector2(cos(a0), sin(a0)) * R, f + Vector2(cos(a1), sin(a1)) * R]),
			PackedColorArray([Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.0)]))
	# Lichtschein im Fokus + Gegenlicht unten links
	FD.glow(ci, f, 520.0, Color.from_hsv(hue - 0.05, 0.5, 1.0, 0.45))
	FD.glow(ci, f, 200.0, Color(1, 1, 1, 0.18))
	FD.glow(ci, Vector2(W * 0.05, H * 1.05), 520.0, Color.from_hsv(hue + 0.35, 0.8, 1.0, 0.22))
	# Wandernde Ringe (Schockwellen)
	for i in 4:
		var k := fmod(t * 0.18 + i * 0.25, 1.0)
		FD.ring(ci, f, 120.0 + k * 900.0, Color(1, 1, 1, 0.12 * (1.0 - k)))
	# Schräge Bänder
	for i in 3:
		var y := fmod(i * 310.0 + t * 26.0, H + 600.0) - 300.0
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-100, y + 260), Vector2(W + 100, y - 160), Vector2(W + 100, y - 100), Vector2(-100, y + 320)]),
			Color(1, 1, 1, 0.035))
	if Game.gfx_level == 0:
		return
	# Funkeln
	for i in 26:
		var px := fmod(i * 311.0 + t * (18.0 + i % 5 * 6.0), W + 80.0) - 40.0
		var py := fmod(i * 173.0 - t * (10.0 + i % 3 * 8.0) + 4000.0, H + 80.0) - 40.0
		var tw := 0.5 + 0.5 * sin(t * 3.0 + i * 1.7)
		FD.glow(ci, Vector2(px, py), 10.0 + tw * 8.0, Color(1, 1, 1, 0.25 * tw))
	# Halbton-Punkte unten (Comic)
	for row in 6:
		for col in 40:
			var r := (6 - row) * 0.9
			FD.circle(ci, Vector2(col * 34.0 + (row % 2) * 17.0, H - 10.0 - row * 22.0), r, Color(0, 0, 0, 0.18))


## Paneel: weicher Schatten, Körper, Glanz oben, helle Kante
static func panel(ci: CanvasItem, r: Rect2, col: Color, radius := 14.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	sb.shadow_color = Color(0, 0, 0.05, 0.4 * col.a)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 5)
	sb.border_color = col.lightened(0.35)
	sb.border_color.a = minf(1.0, col.a + 0.1)
	sb.set_border_width_all(2)
	ci.draw_style_box(sb, r)
	if r.size.y > 12.0:
		var g := StyleBoxFlat.new()
		g.bg_color = Color(1, 1, 1, 0.09 * col.a)
		g.corner_radius_top_left = int(radius)
		g.corner_radius_top_right = int(radius)
		g.anti_aliasing = true
		ci.draw_style_box(g, Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, r.size.y * 0.45)))


## Schräge Leiste (Parallelogramm) mit Verlauf; on = ausgewählt (leuchtet, Glanz läuft durch)
static func bar(ci: CanvasItem, r: Rect2, on: bool, t: float, skew := 16.0, base := Color(0.05, 0.06, 0.22, 0.9)) -> void:
	var p := [r.position + Vector2(skew, 0), Vector2(r.end.x + skew, r.position.y), Vector2(r.end.x - skew, r.end.y), Vector2(r.position.x - skew, r.end.y)]
	var o := 3.0
	var po := [p[0] + Vector2(-o * 0.4, -o), p[1] + Vector2(o * 1.4, -o), p[2] + Vector2(o * 0.4, o), p[3] + Vector2(-o * 1.4, o)]
	if on:
		FD.glow_e(ci, r.get_center(), r.size * Vector2(0.75, 1.3), Color(1, 0.45, 0.1, 0.35))
	ci.draw_colored_polygon(PackedVector2Array([po[0] + Vector2(6, 6), po[1] + Vector2(6, 6), po[2] + Vector2(6, 6), po[3] + Vector2(6, 6)]), Color(0, 0, 0, 0.35))
	ci.draw_colored_polygon(PackedVector2Array(po), Color.WHITE if on else Color(0.55, 0.65, 1.0, 0.45))
	if on:
		ci.draw_polygon(PackedVector2Array(p), PackedColorArray([Color(1, 0.72, 0.2), Color(1, 0.4, 0.1), ACCENT2, Color(1, 0.4, 0.12)]))
		# Glanz, der durchläuft
		var gx := r.position.x - 80.0 + fmod(t * 520.0, r.size.x + 400.0)
		var sh := [Vector2(gx, r.position.y), Vector2(gx + 40, r.position.y), Vector2(gx + 10, r.end.y), Vector2(gx - 30, r.end.y)]
		if gx > r.position.x and gx + 40 < r.end.x:
			ci.draw_colored_polygon(PackedVector2Array(sh), Color(1, 1, 1, 0.3))
	else:
		ci.draw_polygon(PackedVector2Array(p), PackedColorArray([base.lightened(0.12), base, base.darkened(0.3), base.darkened(0.1)]))
	# Glanzkante oben
	ci.draw_colored_polygon(PackedVector2Array([p[0], p[1], p[1] + Vector2(-skew * 0.25, r.size.y * 0.42), p[0] + Vector2(-skew * 0.25, r.size.y * 0.42)]),
		Color(1, 1, 1, 0.22 if on else 0.06))


## Logo-Schrift: dunkle Außenkontur, weiße Mittelkontur, farbige Füllung mit Glanz
static func logo(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_CENTER, width := -1.0) -> void:
	var f: Font = Game.font
	var o := int(size * 0.2)
	ci.draw_string_outline(f, pos + Vector2(o * 0.35, o * 0.45), s, align, width, size, o + 6, Color(0, 0, 0.05, 0.55))
	ci.draw_string_outline(f, pos, s, align, width, size, o + 6, INK)
	ci.draw_string_outline(f, pos, s, align, width, size, int(o * 0.55), Color(1, 1, 1))
	ci.draw_string(f, pos, s, align, width, size, col.darkened(0.25))
	# obere Hälfte heller (Glanzkante): versetzt nach oben gezeichnet und unten abgeschnitten geht nicht ohne Shader,
	# deshalb ein zweiter, leicht nach oben verschobener Durchgang in heller Farbe mit Transparenz
	ci.draw_string(f, pos + Vector2(0, -size * 0.04), s, align, width, size, Color(col.lightened(0.35), 0.55))


## Kopfzeile eines Bildschirms (schräges Band mit Titel)
static func header(ci: CanvasItem, title: String, t: float, sub := "") -> void:
	var W := Game.W
	ci.draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, 56), Vector2(0, 92)]), Color(0, 0, 0.05, 0.55))
	ci.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, 50), Vector2(0, 86)]),
		PackedColorArray([Color(0.08, 0.08, 0.3, 0.92), Color(0.05, 0.05, 0.2, 0.92), Color(0.02, 0.02, 0.1, 0.92), Color(0.06, 0.06, 0.25, 0.92)]))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(0, 82), Vector2(W, 46), Vector2(W, 52), Vector2(0, 90)]), ACCENT)
	if title != "":
		Game.text(ci, Vector2(40, 58), title, 46, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
	if sub != "":
		Game.text(ci, Vector2(0, 40), sub, 22, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_RIGHT, W - 30, 5)


## Fußzeile mit Tastenhinweisen
static func footer(ci: CanvasItem, s: String) -> void:
	var W := Game.W
	var H := Game.H
	ci.draw_colored_polygon(PackedVector2Array([Vector2(0, H - 40), Vector2(W, H - 52), Vector2(W, H), Vector2(0, H)]), Color(0, 0, 0.05, 0.6))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(0, H - 42), Vector2(W, H - 54), Vector2(W, H - 51), Vector2(0, H - 39)]), Color(1, 1, 1, 0.25))
	Game.text(ci, Vector2(0, H - 13), s, 22, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, W, 5)


## Tastenkappe / Gamepad-Knopf zeichnen. tok: "J", "SHIFT", "UP"/"DOWN"/"LEFT"/"RIGHT", "pad:A", "pad:RB", "stick", "stick:UP"
## p = linke Mitte. Gibt die Breite zurück.
static func keycap(ci: CanvasItem, p: Vector2, tok: String, h := 34.0, draw := true) -> float:
	var f: Font = Game.font
	var fs := int(h * 0.62)
	if tok.begins_with("pad:"):
		var b := tok.substr(4)
		if b in ["A", "B", "X", "Y"]:
			if draw:
				var col: Color = {"A": Color(0.3, 0.8, 0.3), "B": Color(0.9, 0.25, 0.25), "X": Color(0.25, 0.5, 1.0), "Y": Color(1.0, 0.8, 0.15)}[b]
				FD.circle(ci, p + Vector2(h * 0.5, 2), h * 0.5, Color(0, 0, 0, 0.4))
				FD.circle(ci, p + Vector2(h * 0.5, 0), h * 0.5, INK)
				FD.sdisc(ci, p + Vector2(h * 0.5, 0), h * 0.5 - 3.0, col)
				ci.draw_string(f, p + Vector2(0, h * 0.24), b, HORIZONTAL_ALIGNMENT_CENTER, h, fs, Color.WHITE)
			return h
		var w := f.get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + h * 0.6
		if draw:
			_cap(ci, Rect2(p.x, p.y - h * 0.42, w, h * 0.84), Color(0.3, 0.32, 0.4))
			ci.draw_string(f, Vector2(p.x, p.y + h * 0.22), b, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color.WHITE)
		return w
	if tok.begins_with("stick"):
		if draw:
			FD.circle(ci, p + Vector2(h * 0.5, 0), h * 0.5, INK)
			FD.sdisc(ci, p + Vector2(h * 0.5, 0), h * 0.5 - 3.0, Color(0.35, 0.37, 0.45))
			FD.circle(ci, p + Vector2(h * 0.5, 0), h * 0.22, Color(0.15, 0.15, 0.2))
			if tok.length() > 6:
				_arrow(ci, p + Vector2(h * 0.5, 0), tok.substr(6), h * 0.3, Color.WHITE)
		return h
	if tok in ["UP", "DOWN", "LEFT", "RIGHT"]:
		if draw:
			_cap(ci, Rect2(p.x, p.y - h * 0.5, h, h), Color(0.94, 0.94, 0.97))
			_arrow(ci, p + Vector2(h * 0.5, -2), tok, h * 0.26, INK)
		return h
	var w2 := maxf(h, f.get_string_size(tok, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + h * 0.55)
	if draw:
		_cap(ci, Rect2(p.x, p.y - h * 0.5, w2, h), Color(0.94, 0.94, 0.97))
		ci.draw_string(f, Vector2(p.x, p.y + h * 0.2), tok, HORIZONTAL_ALIGNMENT_CENTER, w2, fs, INK)
	return w2


static func _cap(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(r.size.y * 0.22))
	sb.border_color = INK
	sb.set_border_width_all(3)
	sb.border_width_bottom = 6
	sb.anti_aliasing = true
	ci.draw_style_box(sb, r)


static func _arrow(ci: CanvasItem, c: Vector2, dir: String, s: float, col: Color) -> void:
	var d: Vector2 = {"UP": Vector2(0, -1), "DOWN": Vector2(0, 1), "LEFT": Vector2(-1, 0), "RIGHT": Vector2(1, 0)}.get(dir, Vector2.UP)
	var n := Vector2(-d.y, d.x)
	ci.draw_colored_polygon(PackedVector2Array([c + d * s, c - d * s * 0.7 + n * s * 0.9, c - d * s * 0.7 - n * s * 0.9]), col)


## Text mit Tasten: "Drücke {J} zum Angreifen" – {..} wird als Taste gezeichnet. Zentriert um cx.
static func prompt(ci: CanvasItem, cx: float, y: float, text: String, size := 30, col := Color.WHITE, align_left := false) -> float:
	var parts := []
	var rest := text
	while rest != "":
		var a := rest.find("{")
		if a < 0:
			parts.append(["t", rest])
			break
		if a > 0:
			parts.append(["t", rest.substr(0, a)])
		var b := rest.find("}", a)
		parts.append(["k", rest.substr(a + 1, b - a - 1)])
		rest = rest.substr(b + 1)
	var f: Font = Game.font
	var kh := size * 1.15
	var w := 0.0
	for pt in parts:
		w += (f.get_string_size(pt[1], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x if pt[0] == "t" else keycap(ci, Vector2.ZERO, pt[1], kh, false) + 6.0)
	var x := cx if align_left else cx - w * 0.5
	for pt in parts:
		if pt[0] == "t":
			ci.draw_string_outline(f, Vector2(x, y + size * 0.36), pt[1], HORIZONTAL_ALIGNMENT_LEFT, -1, size, 7, INK)
			ci.draw_string(f, Vector2(x, y + size * 0.36), pt[1], HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
			x += f.get_string_size(pt[1], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		else:
			x += 3.0
			x += keycap(ci, Vector2(x, y), pt[1], kh) + 3.0
	return w
