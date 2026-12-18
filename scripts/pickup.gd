extends Node2D
## Essen zum Aufsammeln (heilt).

const KINDS := {
	"doener": {"heal": 40.0, "label": "DÖNER +40"},
	"pizza": {"heal": 25.0, "label": "PIZZA +25"},
	"cola": {"heal": 15.0, "label": "COLA +15"},
	"1up": {"heal": 0.0, "label": "1UP! EXTRALEBEN"},
}

var kind := "doener"
var z := 0.0
var t := 0.0


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var o := Color(0.07, 0.05, 0.1)
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(Vector2(cos(a) * 26.0, sin(a) * 7.0))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.3))
	var y := -18.0 - absf(sin(t * 3.0)) * 8.0
	draw_set_transform(Vector2(0, y))
	match kind:
		"doener":
			# Brot-Tasche
			var bread := PackedVector2Array([Vector2(-26, 8), Vector2(26, 8), Vector2(20, -14), Vector2(-20, -14)])
			draw_colored_polygon(bread, o)
			draw_colored_polygon(PackedVector2Array([Vector2(-22, 5), Vector2(22, 5), Vector2(17, -11), Vector2(-17, -11)]), Color(0.86, 0.66, 0.36))
			draw_circle(Vector2(-8, -14), 7, Color(0.3, 0.7, 0.25))
			draw_circle(Vector2(4, -15), 6, Color(0.85, 0.2, 0.15))
			draw_circle(Vector2(12, -13), 6, Color(0.6, 0.38, 0.2))
			draw_circle(Vector2(-14, -12), 5, Color(0.95, 0.95, 0.9))
		"pizza":
			var sl := PackedVector2Array([Vector2(-22, -14), Vector2(22, -14), Vector2(0, 14)])
			draw_colored_polygon(sl, o)
			draw_colored_polygon(PackedVector2Array([Vector2(-18, -11), Vector2(18, -11), Vector2(0, 10)]), Color(0.98, 0.78, 0.3))
			draw_rect(Rect2(-22, -16, 44, 6), Color(0.8, 0.5, 0.2))
			draw_circle(Vector2(-6, -4), 4, Color(0.8, 0.15, 0.1))
			draw_circle(Vector2(6, -6), 4, Color(0.8, 0.15, 0.1))
		"1up":
			var r := 24.0 + sin(t * 6.0) * 2.0
			draw_circle(Vector2(0, -4), r + 4.0, o)
			draw_circle(Vector2(0, -4), r, Color(0.3, 0.85, 0.35))
			draw_circle(Vector2(0, -4), r * 0.75, Color(0.45, 1, 0.5))
			draw_string(Game.font, Vector2(-r, 6), "1UP", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 26, Color.WHITE)
		_:
			draw_rect(Rect2(-12, -22, 24, 32).grow(3), o)
			draw_rect(Rect2(-12, -22, 24, 32), Color(0.8, 0.1, 0.12))
			draw_rect(Rect2(-12, -10, 24, 8), Color(0.95, 0.95, 0.95))
