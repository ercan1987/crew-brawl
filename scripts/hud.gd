extends CanvasLayer
## Anzeige: Lebensbalken, Punkte, Gegner-/Boss-Balken, Meldungen, Pause, Game Over.

var stage = null
var canvas: Node2D
var message := ""
var message_sub := ""
var message_time := 0.0
var show_go := false
var enemy_ref = null
var enemy_time := 0.0
var t := 0.0


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	canvas = Node2D.new()
	add_child(canvas)
	canvas.draw.connect(_on_draw)


func flash_message(m: String, sub := "", dur := 1.6) -> void:
	message = m
	message_sub = sub
	message_time = dur


func show_enemy(e) -> void:
	enemy_ref = e
	enemy_time = 2.5


func _process(delta: float) -> void:
	t += delta
	message_time -= delta
	enemy_time -= delta
	canvas.queue_redraw()


func _bar(pos: Vector2, size: Vector2, frac: float, col: Color) -> void:
	canvas.draw_rect(Rect2(pos - Vector2(4, 4), size + Vector2(8, 8)), Color(0.05, 0.04, 0.12))
	canvas.draw_rect(Rect2(pos, size), Color(0.3, 0.05, 0.08))
	canvas.draw_rect(Rect2(pos, Vector2(size.x * clampf(frac, 0.0, 1.0), size.y)), col)
	canvas.draw_rect(Rect2(pos, Vector2(size.x * clampf(frac, 0.0, 1.0), size.y * 0.35)), Color(1, 1, 1, 0.25))


func _on_draw() -> void:
	if stage == null or stage.player == null:
		return
	var p: Fighter = stage.player
	var idx: int = Game.selected
	# Spieler
	var por: Texture2D = Game.portraits[idx]
	canvas.draw_rect(Rect2(18, 14, 84, 84), Color(1, 0.6, 0.15))
	canvas.draw_texture_rect(por, Rect2(22, 18, 76, 76), false)
	Game.text(canvas, Vector2(116, 44), str(p.data.name).to_upper(), 30, Color(1, 0.75, 0.2))
	var hpcol := Color(0.3, 0.9, 0.35) if p.hp > 35 else Color(1, 0.35, 0.25)
	_bar(Vector2(116, 56), Vector2(330, 20), p.hp / p.max_hp, hpcol)
	Game.text(canvas, Vector2(116, 106), "LEBEN x%d" % stage.lives, 24, Color.WHITE)
	Game.text(canvas, Vector2(260, 106), "SPEZIAL: -%d HP" % int(Fighter.SPECIAL_COST), 20, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
	# Punkte
	Game.text(canvas, Vector2(Game.W - 420, 48), "PUNKTE %07d" % stage.score, 34, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 400)
	Game.text(canvas, Vector2(Game.W - 420, 82), "REKORD %07d" % max(Game.high_score, stage.score), 22, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_RIGHT, 400, 5)
	# Gegner-Balken
	if stage.boss and is_instance_valid(stage.boss):
		var b: Fighter = stage.boss
		Game.text(canvas, Vector2(340, Game.H - 52), "BOSS: " + str(b.data.name).to_upper() + "  \"" + str(b.data.nickname).to_upper() + "\"", 30, Color(1, 0.4, 0.3))
		_bar(Vector2(340, Game.H - 40), Vector2(600, 22), b.hp / b.max_hp, Color(1, 0.3, 0.25))
	elif enemy_time > 0.0 and enemy_ref and is_instance_valid(enemy_ref):
		var e: Fighter = enemy_ref
		canvas.draw_texture_rect(Game.portraits[e.char_index], Rect2(116, 120, 40, 40), false)
		Game.text(canvas, Vector2(164, 140), str(e.data.nickname).to_upper(), 22, Color(1, 0.8, 0.6), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
		_bar(Vector2(164, 148), Vector2(200, 10), e.hp / e.max_hp, Color(1, 0.55, 0.2))
	# GO-Pfeil
	if show_go and int(t * 3.0) % 2 == 0:
		Game.text(canvas, Vector2(Game.W - 250, 330), "GO!", 72, Color(1, 0.8, 0.2))
		var ax := Game.W - 120.0
		var pts := PackedVector2Array([Vector2(ax - 40, 280), Vector2(ax + 30, 310), Vector2(ax - 40, 340)])
		canvas.draw_colored_polygon(pts, Color(1, 0.8, 0.2))
	# Meldungen
	if message_time > 0.0:
		var s := 1.0 + maxf(0.0, (message_time - 1.3)) * 2.0
		Game.text(canvas, Vector2(0, 330), message, int(84 * s), Color(1, 0.78, 0.2), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 12)
		if message_sub != "":
			Game.text(canvas, Vector2(0, 390), message_sub, 34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, Game.W, 7)
	# Overlays
	match stage.mode:
		"paused":
			canvas.draw_rect(Rect2(0, 0, Game.W, Game.H), Color(0, 0, 0.1, 0.6))
			Game.text(canvas, Vector2(0, 300), "PAUSE", 96, Color(1, 0.78, 0.2), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 12)
			Game.text(canvas, Vector2(0, 380), "ENTER / II: weiter   ·   Q / Tippen: zur Charakterwahl", 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, Game.W, 6)
			_controls_help(450)
		"over":
			canvas.draw_rect(Rect2(0, 0, Game.W, Game.H), Color(0.15, 0, 0, 0.55))
			Game.text(canvas, Vector2(0, 300), "GAME OVER", 110, Color(1, 0.3, 0.25), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 14)
			Game.text(canvas, Vector2(0, 370), "Punkte: %d" % stage.score, 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, Game.W, 7)
			if stage.mode_time > 1.0:
				Game.text(canvas, Vector2(0, 440), "ENTER / Tippen: nochmal   ·   ESC: Charakterwahl", 30, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 6)
		"clear":
			canvas.draw_rect(Rect2(0, 0, Game.W, Game.H), Color(0, 0, 0.15, 0.45))
			Game.text(canvas, Vector2(0, 290), "STAGE CLEAR!", 110, Color(1, 0.8, 0.2), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 14)
			Game.text(canvas, Vector2(0, 360), "Punkte: %d   ·   Zeit: %d s" % [stage.score, int(stage.stage_time)], 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, Game.W, 7)
			if stage.mode_time > 1.5:
				Game.text(canvas, Vector2(0, 440), "ENTER / Tippen: weiter zur Charakterwahl", 30, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 6)
	if stage.stage_time < 6.0 and stage.mode == "play" and not DisplayServer.is_touchscreen_available():
		_controls_help(Game.H - 90)


func _controls_help(y: float) -> void:
	Game.text(canvas, Vector2(0, y), "Laufen: Pfeiltasten/WASD   Schlag: J   Tritt: K   Sprung: L/Leertaste   Spezial: U   Pause: Esc/P", 24, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 5)
	Game.text(canvas, Vector2(0, y + 30), "Gamepad: X Schlag · B Tritt · A Sprung · Y Spezial · 3x Schlag = Combo", 22, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 5)
