extends CanvasLayer
## Bildschirm-Finish: weiche Vignette an den Rändern und leichte Farbstimmung (wie ein Kamera-Grading).

var tint := Color(0.08, 0.04, 0.16, 0.0)   # optionaler Farbschleier
var strength := 0.42
var _n: Node2D


func _ready() -> void:
	layer = 4
	_n = Node2D.new()
	_n.draw.connect(_paint)
	add_child(_n)
	get_viewport().size_changed.connect(_n.queue_redraw)


func _paint() -> void:
	var s := Vector2(Game.W, Game.H)
	var d := Color(0.02, 0.0, 0.06, strength)
	var e := s.y * 0.3
	FD.fade(_n, Rect2(0, 0, s.x, e), d)
	FD.xf3(_n, Vector2(0, s.y), 0.0, Vector2(1, -1))
	FD.fade(_n, Rect2(0, 0, s.x, e * 1.1), d)
	FD.xf3(_n, Vector2(0, 0), -PI * 0.5)
	FD.fade(_n, Rect2(-s.y, 0, s.y, e * 1.2), Color(d, strength * 0.8))
	FD.xf3(_n, Vector2(s.x, 0), PI * 0.5)
	FD.fade(_n, Rect2(0, 0, s.y, e * 1.2), Color(d, strength * 0.8))
	FD.xf3(_n, Vector2.ZERO)
	if tint.a > 0.0:
		FD.rect(_n, Rect2(Vector2.ZERO, s), tint)
