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
	if not leaving and t > 0.4 and Input.is_action_just_pressed("confirm"):
		_start()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if t > 0.4 and not leaving and ((event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)):
		_start()


func _start() -> void:
	leaving = true
	Game.play_sfx("confirm")
	Game.goto("select")


static func draw_blue_bg(ci: CanvasItem, time: float) -> void:
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(Game.W, 0), Vector2(Game.W, Game.H), Vector2(0, Game.H)])
	ci.draw_polygon(pts, PackedColorArray([Color(0.05, 0.08, 0.35), Color(0.2, 0.4, 0.9), Color(0.12, 0.25, 0.75), Color(0.02, 0.04, 0.2)]))
	for i in 7:
		var r := 120.0 + i * 110.0 + fmod(time * 40.0, 110.0)
		ci.draw_arc(Vector2(Game.W * 0.72, Game.H * 0.5), r, 0, TAU, 64, Color(0.6, 0.8, 1, 0.08), 3.0)


func _draw() -> void:
	draw_blue_bg(self, t)
	var n := Game.portraits.size()
	for i in n:
		var a := TAU * i / n + t * 0.35
		var p := Vector2(Game.W * 0.5, 380) + Vector2(cos(a) * 520.0, sin(a) * 250.0)
		var s := 96.0 + sin(a) * 18.0
		draw_rect(Rect2(p - Vector2(s, s) * 0.5 - Vector2(5, 5), Vector2(s, s) + Vector2(10, 10)), Color(0.45, 0.5, 0.95))
		draw_texture_rect(Game.portraits[i], Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), false)
	var bounce := sin(t * 3.0) * 6.0
	Game.text(self, Vector2(0, 300 + bounce), "CREW BRAWL", 150, Color(1, 0.72, 0.15), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 18)
	Game.text(self, Vector2(0, 360), "DAS BEAT 'EM UP DER CREW", 40, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, Game.W, 8)
	if int(t * 2.0) % 2 == 0:
		var msg := "TIPPEN ZUM STARTEN" if DisplayServer.is_touchscreen_available() else "DRÜCKE ENTER"
		Game.text(self, Vector2(0, 480), msg, 48, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 10)
	Game.text(self, Vector2(0, Game.H - 20), "Godot 4.8 · HTML5", 20, Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 4)
