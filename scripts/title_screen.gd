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
	Game.blue_bg(self, t)
	var n := Game.busts.size()
	# Zwei Reihen Köpfe ziehen vorbei
	for row in 2:
		var y := 150.0 if row == 0 else 470.0
		var sp := 60.0 if row == 0 else -45.0
		for i in n:
			var k := i * 2 + row
			if k >= n:
				break
			var x := fmod(i * 150.0 + t * sp + 3000.0 * 10.0, n * 75.0 + 300.0) - 150.0
			var b: Texture2D = Game.portraits[k]
			var h := 210.0
			var w := h * b.get_width() / b.get_height()
			draw_texture_rect(b, Rect2(x, y - h * 0.5, w, h), false, Color(1, 1, 1, 0.55))
	draw_rect(Rect2(0, 250, Game.W, 210), Color(0.02, 0.02, 0.1, 0.55))
	var bounce := sin(t * 3.0) * 5.0
	Game.text(self, Vector2(0, 375 + bounce), "CREW BRAWL", 170, Color(1, 0.72, 0.15), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 20)
	Game.text(self, Vector2(0, 432), "TEKKEN TRIFFT SMASH · BIS ZU 8 SPIELER · %d KÄMPFER" % n, 34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, Game.W, 8)
	if int(t * 2.0) % 2 == 0:
		var msg := "TIPPEN ZUM STARTEN" if DisplayServer.is_touchscreen_available() else "DRÜCKE ENTER / A"
		Game.text(self, Vector2(0, 640), msg, 46, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, Game.W, 10)
	Game.text(self, Vector2(0, Game.H - 14), "Godot 4.8 · HTML5", 18, Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 4)
