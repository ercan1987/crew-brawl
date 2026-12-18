extends Node2D
## Zerstörbare Mülltonne – lässt beim Zerbrechen Essen fallen.

var stage = null
var z := 0.0
var hp := 2
var shake := 0.0
var drop := "doener"
var broken := false


func get_size_scale() -> float:
	return 1.0


func can_be_hit() -> bool:
	return not broken


func is_down() -> bool:
	return broken


func take_hit(_dmg: float, dir: int, _a: Dictionary, _attacker) -> void:
	hp -= 1
	shake = 0.25
	Game.play_sfx("hit", -6.0, 0.7)
	if hp <= 0 and not broken:
		broken = true
		stage.spawn_pickup(position + Vector2(dir * 30.0, 4.0), drop)
		stage.add_debris(position + Vector2(0, -50), Color(0.35, 0.45, 0.42))
		queue_free()


func _process(delta: float) -> void:
	shake = maxf(0.0, shake - delta)
	queue_redraw()


func _draw() -> void:
	var off := Vector2(sin(shake * 80.0) * 6.0 * shake * 4.0, 0.0)
	draw_set_transform(off)
	var o := Color(0.07, 0.05, 0.1)
	# Schatten
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(Vector2(cos(a) * 38.0, sin(a) * 10.0))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.35))
	var body := Rect2(-28, -86, 56, 84)
	draw_rect(body.grow(3), o)
	draw_rect(body, Color(0.32, 0.42, 0.4))
	for i in 4:
		draw_line(Vector2(-18 + i * 12, -80), Vector2(-18 + i * 12, -6), Color(0.25, 0.33, 0.31), 3)
	draw_rect(Rect2(-33, -96, 66, 14).grow(3), o)
	draw_rect(Rect2(-33, -96, 66, 14), Color(0.4, 0.52, 0.5))
	draw_rect(Rect2(-8, -104, 16, 8), o)
