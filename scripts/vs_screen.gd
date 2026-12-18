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


func _draw() -> void:
	Game.blue_bg(self, t * 3.0)
	var n := players.size()
	if n == 2:
		var k := clampf(t * 3.0, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - k, 3.0)
		for side in 2:
			var p: Dictionary = players[side]
			var b: Texture2D = Game.portraits[p.char]
			var h := 520.0
			var w := h * b.get_width() / b.get_height()
			var x := lerpf(-w if side == 0 else Game.W, 80.0 if side == 0 else Game.W - 80.0 - w, e)
			var col := Color(1, 0.3, 0.25) if side == 0 else Color(0.25, 0.6, 1)
			draw_colored_polygon(PackedVector2Array([Vector2(x - 40, Game.H), Vector2(x + w * 0.3, 120), Vector2(x + w + 40, 120), Vector2(x + w * 0.7 + 40, Game.H)]), Color(col, 0.35))
			draw_texture_rect(b, Rect2(x, Game.H - h, w, h), false)
			var c: Dictionary = Game.characters[p.char]
			var tx := 60.0 if side == 0 else Game.W - 560.0
			Game.text(self, Vector2(tx, 640), str(c.name).to_upper(), 54, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT if side == 0 else HORIZONTAL_ALIGNMENT_RIGHT, 500, 9)
			Game.text(self, Vector2(tx, 684), "\"" + str(c.nickname).to_upper() + "\"", 32, col, HORIZONTAL_ALIGNMENT_LEFT if side == 0 else HORIZONTAL_ALIGNMENT_RIGHT, 500, 6)
		var s := 1.0 + maxf(0.0, 0.6 - t) * 2.0
		Game.text(self, Vector2(0, 400), "VS", int(190 * s), Color(1, 0.8, 0.2), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 22)
		if Game.match.mode == "arcade":
			var a: Dictionary = Game.arcade
			var last: bool = a.round == a.ladder.size() - 1
			Game.text(self, Vector2(0, 90), ("ENDBOSS!" if last else "KAMPF %d / %d" % [a.round + 1, a.ladder.size()]), 48, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, Game.W, 8)
	else:
		Game.text(self, Vector2(0, 90), "%d KÄMPFER IM RING" % n, 56, Color(1, 0.8, 0.2), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 10)
		var cols := mini(n, 4)
		var rows := int(ceil(n / 4.0))
		for i in n:
			var p: Dictionary = players[i]
			var k := clampf(t * 4.0 - i * 0.18, 0.0, 1.0)
			var b: Texture2D = Game.portraits[p.char]
			var col := i % 4
			var row := i / 4
			var cw := 260.0
			var x0 := (Game.W - cols * cw) * 0.5
			var x := x0 + col * cw + 20
			var y := 150.0 + row * 270.0 + (1.0 - k) * 60.0
			var h := 230.0
			var w := minf(cw - 40, h * b.get_width() / b.get_height())
			draw_texture_rect(b, Rect2(x, y, w, h), false, Color(1, 1, 1, k))
			Game.text(self, Vector2(x, y + h + 10), str(Game.characters[p.char].short).to_upper(), 30, Color(1, 1, 1, k), HORIZONTAL_ALIGNMENT_CENTER, w, 6)
		if rows == 1:
			Game.text(self, Vector2(0, 640), "MACHT EUCH BEREIT!", 64, Color(1, 0.8, 0.2), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 10)
