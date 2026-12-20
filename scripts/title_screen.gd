extends Node2D
## Titelbildschirm.

var t := 0.0
var leaving := false


func setup(_args: Dictionary) -> void:
	pass


func _ready() -> void:
	Game.play_music("menu")


func _process(delta: float) -> void:
	t += delta
	var m = Game.menu_ctrl
	if not leaving and t > 0.5 and (m.accept or m.any):
		_start()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if t > 0.5 and not leaving and ((event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)):
		_start()


func _start() -> void:
	leaving = true
	Game.play_sfx("confirm")
	Game.announce("crew_brawl")
	Game.goto("menu")


func _draw() -> void:
	UI.bg(self, t, Vector2(0.5, 0.44))
	var n := Game.busts.size()
	var W := Game.W
	# Zwei Reihen Kämpferkarten ziehen vorbei
	for row in 2:
		var y := 120.0 if row == 0 else 560.0
		var sp := 50.0 if row == 0 else -40.0
		var cw := 128.0
		var ch := 160.0
		var span := (n / 2 + 1) * (cw + 18.0)
		for i in n:
			var k := i * 2 + row
			if k >= n:
				break
			var x := fmod(i * (cw + 18.0) + t * sp + span * 20.0, span) - cw
			var r := Rect2(x, y - ch * 0.5, cw, ch)
			UI.panel(self, r.grow(4), Color(0.95, 0.96, 1.0, 0.9), 10)
			draw_rect(r, Color.from_hsv(fmod(k * 0.13, 1.0), 0.55, 0.55))
			FD.fade(self, Rect2(r.position, Vector2(cw, ch * 0.6)), Color(1, 1, 1, 0.25))
			Game.draw_fit(self, Game.busts[k], r.grow(-4), false)
			draw_rect(r, Color(0.05, 0.05, 0.2, 0.28))
	# Einflug des Logos mit Überschwingen + Blitz
	var k := clampf(t / 0.55, 0.0, 1.0)
	var sc := 1.0 + (1.0 - k) * (1.0 - k) * 1.6 - sin(k * PI) * 0.08
	if k >= 1.0:
		sc = 1.0 + sin(t * 2.2) * 0.012
	var c := Vector2(W * 0.5, 335)
	# Emblem hinter dem Logo
	FD.glow(self, c, 420.0, Color(1, 0.6, 0.2, 0.45))
	FD.glow(self, c, 210.0, Color(1, 1, 1, 0.3))
	var er := 170.0 * sc
	FD.circle(self, c, er + 14.0, UI.INK)
	FD.circle(self, c, er + 8.0, Color(1, 0.85, 0.35))
	FD.sdisc(self, c, er, Color(0.85, 0.15, 0.2))
	var star := PackedVector2Array()
	for j in 8:
		var a := -PI * 0.5 + TAU * j / 8.0 + t * 0.2
		star.append(c + Vector2(cos(a), sin(a)) * (er * (0.92 if j % 2 == 0 else 0.34)))
	draw_colored_polygon(star, Color(1, 1, 1, 0.9))
	FD.circle(self, c, er * 0.2, Color(0.85, 0.15, 0.2))
	# Band mit Untertitel
	var by := 420.0
	draw_colored_polygon(PackedVector2Array([Vector2(W * 0.5 - 470, by + 6), Vector2(W * 0.5 + 490, by - 8), Vector2(W * 0.5 + 470, by + 44), Vector2(W * 0.5 - 490, by + 58)]), UI.INK)
	draw_polygon(PackedVector2Array([Vector2(W * 0.5 - 460, by + 10), Vector2(W * 0.5 + 480, by - 3), Vector2(W * 0.5 + 462, by + 40), Vector2(W * 0.5 - 478, by + 53)]),
		PackedColorArray([Color(0.15, 0.2, 0.75), Color(0.35, 0.15, 0.75), Color(0.2, 0.08, 0.45), Color(0.08, 0.1, 0.4)]))
	Game.text(self, Vector2(0, by + 40), "TEKKEN TRIFFT SMASH · BIS ZU 8 SPIELER · %d KÄMPFER" % n, 32, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, W, 8)
	draw_set_transform(c, 0.0, Vector2(sc, sc))
	UI.logo(self, Vector2(-W * 0.5, 60), "CREW BRAWL", 178, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, W)
	draw_set_transform(Vector2.ZERO)
	if t < 0.7:
		draw_rect(Rect2(0, 0, W, Game.H), Color(1, 1, 1, clampf(0.7 - t, 0.0, 0.7) * (1.0 if t > 0.45 else 0.0) * 1.6))
	var pulse := 0.6 + 0.4 * sin(t * 4.0)
	var msg := "TIPPEN ZUM STARTEN" if DisplayServer.is_touchscreen_available() else "DRÜCKE ENTER / A"
	FD.glow_e(self, Vector2(W * 0.5, 655), Vector2(300, 40), Color(1, 0.7, 0.3, 0.35 * pulse))
	Game.text(self, Vector2(0, 670), msg, 44, Color(1, 1, 1, 0.55 + 0.45 * pulse), HORIZONTAL_ALIGNMENT_CENTER, W, 10)
	Game.text(self, Vector2(0, Game.H - 8), "Godot 4.8 · HTML5", 16, Color(1, 1, 1, 0.45), HORIZONTAL_ALIGNMENT_CENTER, W, 4)
