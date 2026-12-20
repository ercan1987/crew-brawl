extends Node2D
## VS-Bildschirm vor dem Kampf.

var t := 0.0
var players: Array = []
var leaving := false


func setup(_args: Dictionary) -> void:
	pass


func _ready() -> void:
	if Game.match.mode == "arcade":
		var a: Dictionary = Game.arcade
		var r: int = a.round
		var last: bool = r == a.ladder.size() - 1
		var me_dev: String = a.get("device", "kb_solo")
		Game.match.players = [
			{"device": me_dev, "cpu": me_dev == "cpu", "char": a.char, "team": 0, "level": 5},
			{"device": "cpu", "cpu": true, "char": a.ladder[r], "team": 1, "level": clampi(Game.settings.cpu_level - 1 + r / 2 + (1 if last else 0), 1, 5),
				"scale": 1.25 if last else 1.0, "boss": last},
		]
		Game.match.stage = ["studio", "strasse", "dach"][r % 3] if Game.settings.stage == "random" else Game.settings.stage
	players = Game.match.players
	Game.play_sfx("gong", -2.0)


func _process(delta: float) -> void:
	t += delta
	var m = Game.menu_ctrl
	var can_skip: bool = Game.match.get("net", "offline") == "offline"
	if not leaving and (t > 2.6 or (t > 0.6 and m.accept and can_skip)):
		leaving = true
		Game.goto("arena")
	queue_redraw()


const PCOL := [Color(1, 0.3, 0.25), Color(0.25, 0.6, 1), Color(0.3, 0.9, 0.35), Color(1, 0.85, 0.2),
	Color(0.85, 0.4, 1), Color(1, 0.55, 0.2), Color(0.3, 0.95, 0.95), Color(1, 0.45, 0.75)]


func _pcol(i: int) -> Color:
	var p: Dictionary = players[i]
	if Game.match.mode == "team":
		return PCOL[int(p.get("team", i)) % PCOL.size()]
	if p.get("cpu", false) and players.size() > 2:
		return Color(0.6, 0.62, 0.7)
	return PCOL[i % PCOL.size()]


func _draw() -> void:
	var W := Game.W
	var H := Game.H
	var n := players.size()
	if n == 2:
		_draw_duel(W, H)
	else:
		_draw_group(W, H, n)
	# Blitz zu Beginn
	if t < 0.25:
		draw_rect(Rect2(0, 0, W, H), Color(1, 1, 1, (0.25 - t) * 3.0))


func _draw_duel(W: float, H: float) -> void:
	var k := clampf(t * 3.2, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	var cut := 70.0   # Neigung der Trennlinie
	for side in 2:
		var p: Dictionary = players[side]
		var col := _pcol(side)
		var c: Dictionary = Game.characters[p.char]
		# Halbfläche mit Verlauf
		var off := (1.0 - e) * (-W * 0.6 if side == 0 else W * 0.6)
		var poly: Array
		if side == 0:
			poly = [Vector2(0, 0), Vector2(W * 0.5 + cut, 0), Vector2(W * 0.5 - cut, H), Vector2(0, H)]
		else:
			poly = [Vector2(W * 0.5 + cut, 0), Vector2(W, 0), Vector2(W, H), Vector2(W * 0.5 - cut, H)]
		var pp := PackedVector2Array()
		for v in poly:
			pp.append(v + Vector2(off, 0))
		draw_polygon(pp, PackedColorArray([col.darkened(0.2), col.darkened(0.5), col.darkened(0.85), col.darkened(0.6)] if side == 0 else
			[col.darkened(0.5), col.darkened(0.2), col.darkened(0.6), col.darkened(0.85)]))
		# Tempolinien
		for j in 14:
			var yy := fmod(j * 61.0 + t * (900.0 if side == 0 else -900.0) + 4000.0, H + 100.0) - 50.0
			var x0 := (0.0 if side == 0 else W * 0.5) + off
			draw_line(Vector2(x0, yy), Vector2(x0 + W * 0.5, yy - 30), Color(1, 1, 1, 0.06), 6.0)
		var cx := (W * 0.27 if side == 0 else W * 0.73) + off
		FD.glow(self, Vector2(cx, H * 0.45), 380.0, Color(col.lightened(0.4), 0.45))
		FD.glow(self, Vector2(cx, H * 0.4), 160.0, Color(1, 1, 1, 0.25))
		# Büste groß, leicht schwebend
		var b: Texture2D = Game.busts[p.char]
		var h := 560.0
		var w := h * b.get_width() / b.get_height()
		var bob := sin(t * 2.0 + side * 1.5) * 6.0
		var r := Rect2(cx - w * 0.5, H - h - 20.0 + bob, w, h)
		draw_texture_rect(b, Rect2(r.position + Vector2(16 if side == 0 else -16, 14), r.size), false, Color(0, 0, 0.08, 0.45))
		draw_texture_rect(b, r, false)
		# Namensband
		var by := H - 128.0
		var bx0 := (0.0 if side == 0 else W * 0.5 + 40.0) + off
		var bw := W * 0.5 - 40.0
		draw_colored_polygon(PackedVector2Array([Vector2(bx0, by + 14), Vector2(bx0 + bw, by - 6), Vector2(bx0 + bw, by + 96), Vector2(bx0, by + 116)]), Color(0, 0, 0.05, 0.75))
		draw_colored_polygon(PackedVector2Array([Vector2(bx0, by + 10), Vector2(bx0 + bw, by - 10), Vector2(bx0 + bw, by - 4), Vector2(bx0, by + 16)]), col)
		var al := HORIZONTAL_ALIGNMENT_LEFT if side == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		var tx := bx0 + 36.0
		UI.logo(self, Vector2(tx, by + 66), str(c.name).to_upper(), 50, Color.WHITE, al, bw - 72)
		Game.text(self, Vector2(tx, by + 100), "\"" + str(c.nickname).to_upper() + "\"", 28, col.lightened(0.35), al, bw - 72, 6)
		var tag := "CPU" if p.get("cpu", false) else "P%d" % (side + 1)
		Game.text(self, Vector2((30.0 if side == 0 else W - 130.0) + off, 70), tag, 54, col.lightened(0.2), HORIZONTAL_ALIGNMENT_LEFT, 100, 9)
	# Trennlinie
	var lp := PackedVector2Array([Vector2(W * 0.5 + cut - 10, 0), Vector2(W * 0.5 + cut + 10, 0), Vector2(W * 0.5 - cut + 10, H), Vector2(W * 0.5 - cut - 10, H)])
	if e > 0.95:
		draw_colored_polygon(lp, UI.INK)
		draw_line(Vector2(W * 0.5 + cut, 0), Vector2(W * 0.5 - cut, H), Color.WHITE, 6.0)
	# VS knallt rein
	var vk := clampf((t - 0.3) * 5.0, 0.0, 1.0)
	if vk > 0.0:
		var sc := 1.0 + (1.0 - vk) * 2.5 + sin(t * 3.0) * 0.02
		var c := Vector2(W * 0.5, H * 0.46)
		FD.glow(self, c, 300.0, Color(1, 0.7, 0.2, 0.6 * vk))
		var rk := clampf((t - 0.5) * 2.0, 0.0, 1.0)
		if rk > 0.0 and rk < 1.0:
			FD.ring(self, c, 80.0 + rk * 500.0, Color(1, 1, 1, 0.8 * (1.0 - rk)))
		draw_set_transform(c, -0.08, Vector2(sc, sc))
		UI.logo(self, Vector2(-300, 70), "VS", 210, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 600)
		draw_set_transform(Vector2.ZERO)
	if Game.match.mode == "arcade":
		var a: Dictionary = Game.arcade
		var last: bool = a.round == a.ladder.size() - 1
		UI.logo(self, Vector2(0, 64), ("ENDBOSS!" if last else "KAMPF %d / %d" % [a.round + 1, a.ladder.size()]), 46, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, W)


func _draw_group(W: float, H: float, n: int) -> void:
	UI.bg(self, t * 2.0, Vector2(0.5, 0.45), 0.7)
	UI.header(self, "", t)
	UI.logo(self, Vector2(0, 62), "%d KÄMPFER IM RING" % n, 50, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, W)
	var cols := mini(n, 4)
	var rows := int(ceil(n / 4.0))
	var cw := 250.0
	var chh := 250.0 if rows == 1 else 230.0
	for i in n:
		var p: Dictionary = players[i]
		var k := clampf(t * 4.0 - i * 0.15, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 3.0)
		var col := _pcol(i)
		var ci := i % 4
		var row := i / 4
		var x0 := (W - cols * (cw + 16.0) + 16.0) * 0.5
		var r := Rect2(x0 + ci * (cw + 16.0), 130.0 + row * (chh + 26.0) + (1.0 - e) * 140.0, cw, chh)
		if k <= 0.0:
			continue
		var a := e
		FD.rect(self, Rect2(r.position + Vector2(6, 8), r.size), Color(0, 0, 0.05, 0.45 * a))
		FD.rect(self, r.grow(3), Color(UI.INK, a))
		draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
			PackedColorArray([Color(col.darkened(0.1), a), Color(col.darkened(0.45), a), Color(col.darkened(0.8), a), Color(col.darkened(0.6), a)]))
		FD.glow(self, r.get_center() - Vector2(0, 30), cw * 0.6, Color(1, 1, 1, 0.25 * a))
		Game.draw_fit(self, Game.busts[p.char], Rect2(r.position + Vector2(6, 6), r.size - Vector2(12, 50)), false, Color(1, 1, 1, a))
		draw_colored_polygon(PackedVector2Array([Vector2(r.position.x, r.end.y - 44), Vector2(r.end.x, r.end.y - 54), r.end, Vector2(r.position.x, r.end.y)]), Color(0.02, 0.02, 0.08, 0.9 * a))
		draw_colored_polygon(PackedVector2Array([Vector2(r.position.x, r.end.y - 44), Vector2(r.end.x, r.end.y - 54), Vector2(r.end.x, r.end.y - 50), Vector2(r.position.x, r.end.y - 40)]), Color(col, a))
		Game.text(self, Vector2(r.position.x, r.end.y - 10), str(Game.characters[p.char].short).to_upper(), 32, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, cw, 6)
		var tag := "CPU" if p.get("cpu", false) else "P%d" % (i + 1)
		Game.text(self, r.position + Vector2(10, 34), tag, 28, Color(1, 1, 1, 0.9 * a), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
	if rows == 1:
		var pk := clampf((t - 0.6) * 4.0, 0.0, 1.0)
		if pk > 0.0:
			var sc := 1.0 + (1.0 - pk) * 1.5
			draw_set_transform(Vector2(W * 0.5, 600), 0.0, Vector2(sc, sc))
			UI.logo(self, Vector2(-W * 0.5, 30), "MACHT EUCH BEREIT!", 66, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, W)
			draw_set_transform(Vector2.ZERO)
