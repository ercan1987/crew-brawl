extends Node2D
## Charakterauswahl im Stil des Screenshots: 2x6 Porträts links, Name + Spitzname, Kämpfer auf Podest.

const TILE := 92.0
const GAP := 116.0
const GRID_X := 34.0
const GRID_Y := 20.0
const OKAY_RECT := Rect2(300, 520, 210, 104)
const PLATFORM := Vector2(930, 600)

var t := 0.0
var cursor := 4
var preview: Fighter
var leaving := false
var name_pop := 0.0


func setup(_args: Dictionary) -> void:
	pass


func _ready() -> void:
	cursor = Game.selected
	Game.play_music("menu")
	_make_preview()


func _make_preview() -> void:
	if preview:
		preview.queue_free()
	preview = load("res://scripts/fighter.gd").new()
	preview.setup(cursor, {"preview": true, "scale": 1.8})
	preview.position = PLATFORM + Vector2(0, -6)
	preview.facing = -1
	add_child(preview)
	preview.show_off()
	name_pop = 0.25


func _tile_rect(i: int) -> Rect2:
	var col := i % 2
	var row := i / 2
	return Rect2(GRID_X + col * (TILE + 30.0), GRID_Y + row * GAP, TILE, TILE)


func _move(d: int) -> void:
	var n := Game.characters.size()
	cursor = (cursor + d + n) % n
	Game.play_sfx("select", -4.0)
	_make_preview()


func _process(delta: float) -> void:
	t += delta
	name_pop = maxf(0.0, name_pop - delta)
	if leaving:
		queue_redraw()
		return
	if Input.is_action_just_pressed("move_right") or Input.is_action_just_pressed("ui_right"):
		_move(1)
	elif Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("ui_left"):
		_move(-1)
	elif Input.is_action_just_pressed("move_down") or Input.is_action_just_pressed("ui_down"):
		_move(2)
	elif Input.is_action_just_pressed("move_up") or Input.is_action_just_pressed("ui_up"):
		_move(-2)
	elif Input.is_action_just_pressed("confirm"):
		_confirm()
	elif Input.is_action_just_pressed("back"):
		Game.goto("title")
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if leaving:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = event.position
		if OKAY_RECT.has_point(p):
			_confirm()
			return
		for i in Game.characters.size():
			if _tile_rect(i).grow(8).has_point(p):
				if i == cursor:
					_confirm()
				else:
					cursor = i
					Game.play_sfx("select", -4.0)
					_make_preview()
				return


func _confirm() -> void:
	leaving = true
	Game.selected = cursor
	Game.play_sfx("confirm")
	preview.victory()
	var tw := create_tween()
	tw.tween_interval(0.9)
	tw.tween_callback(func(): Game.goto("stage"))


func _draw() -> void:
	var TitleScreen = load("res://scripts/title_screen.gd")
	TitleScreen.draw_blue_bg(self, t)
	# großer Ring und Podest
	draw_arc(Vector2(PLATFORM.x, 360), 330, 0, TAU, 96, Color(0.7, 0.85, 1, 0.35), 6)
	draw_arc(Vector2(PLATFORM.x, 360), 330, 0, TAU, 96, Color(0.7, 0.85, 1, 0.12), 18)
	_ellipse(PLATFORM + Vector2(0, 26), Vector2(250, 52), Color(0.2, 0.35, 0.95, 0.9))
	_ellipse(PLATFORM + Vector2(0, 18), Vector2(250, 52), Color(0.45, 0.7, 1, 0.9))
	_ellipse(PLATFORM + Vector2(0, 6), Vector2(235, 46), Color(0.16, 0.25, 0.75))
	_ellipse(PLATFORM + Vector2(0, 2), Vector2(225, 42), Color(0.22, 0.35, 0.85))

	# Porträt-Raster
	for i in Game.characters.size():
		var r := _tile_rect(i)
		var sel := i == cursor
		var frame := Color(1, 0.62, 0.2) if sel else Color(0.45, 0.5, 0.95)
		var top := Color(1, 0.82, 0.25) if sel else Color(0.7, 0.8, 0.95)
		var fr := r.grow(7.0)
		draw_rect(fr, frame)
		draw_rect(Rect2(fr.position, Vector2(fr.size.x, fr.size.y * 0.55)), top)
		draw_texture_rect(Game.portraits[i], r, false)
		if sel:
			Game.text(self, r.position + Vector2(-6, 24), "PLAYER 01", 26, Color(1, 0.75, 0.2), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)

	# Name + Spitzname
	var c: Dictionary = Game.characters[cursor]
	var s := 1.0 + name_pop * 0.6
	Game.text(self, Vector2(268, 110), str(c.name).to_upper(), int(80 * s), Color(1, 0.72, 0.15), HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	Game.text(self, Vector2(280, 190), "\"" + str(c.nickname).to_upper() + "\"", 58, Color(1, 0.72, 0.15), HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
	# Werte
	_stat(Vector2(285, 270), "KRAFT", float(c.power))
	_stat(Vector2(285, 320), "TEMPO", float(c.speed))
	Game.text(self, Vector2(285, 400), "SPEZIAL: " + str(c.special).to_upper(), 30, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 6)

	# OKAY-Knopf
	var pulse := 1.0 + sin(t * 5.0) * 0.03
	var br := Rect2(OKAY_RECT.get_center() - OKAY_RECT.size * pulse * 0.5, OKAY_RECT.size * pulse)
	draw_rect(br.grow(5), Color(1, 0.5, 0.15))
	draw_rect(br, Color(0.95, 0.58, 0.28))
	Game.text(self, Vector2(br.position.x, br.get_center().y + 26), "OKAY", 76, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, br.size.x, 6, Color(0.6, 0.25, 0.05))
	var hint := "Tippe auf ein Gesicht, dann OKAY" if DisplayServer.is_touchscreen_available() else "Pfeiltasten wählen · ENTER bestätigen"
	Game.text(self, Vector2(268, 680), hint, 24, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)


func _stat(pos: Vector2, label: String, v: float) -> void:
	Game.text(self, pos + Vector2(0, 26), label, 30, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
	var bars := int(round(clampf((v - 0.7) / 0.6, 0.0, 1.0) * 9.0)) + 1
	for i in 10:
		var r := Rect2(pos + Vector2(120 + i * 26, 2), Vector2(20, 26))
		draw_rect(r.grow(2), Color(0.05, 0.04, 0.12))
		draw_rect(r, Color(1, 0.72, 0.15) if i < bars else Color(0.2, 0.25, 0.5))


func _ellipse(c: Vector2, r: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 48:
		var a := TAU * i / 48.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(pts, col)
