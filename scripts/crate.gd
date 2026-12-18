extends Node2D
## Zerstörbare Mülltonne – lässt beim Zerbrechen ein Item fallen.

var world = null
var z := 0.0
var hp := 2
var shake := 0.0
var drop := "doener"
var broken := false
var reflecting := false


func get_size_scale() -> float:
	return 1.0


func can_be_hit() -> bool:
	return not broken


func is_down() -> bool:
	return broken


func alive() -> bool:
	return not broken


func take_hit(_info: Dictionary, dir: int, _attacker) -> String:
	hp -= 1
	shake = 0.25
	Game.play_sfx("hit", -6.0, 0.7)
	if hp <= 0 and not broken:
		broken = true
		world.spawn_item(drop, position + Vector2(dir * 30.0, 4.0), false)
		world.fx.debris(position + Vector2(0, -50), Color(0.35, 0.45, 0.42))
		queue_free()
	return "hit"


func _process(delta: float) -> void:
	shake = maxf(0.0, shake - delta)
	if shake > 0.0:
		queue_redraw()


func _ready() -> void:
	queue_redraw()


func _draw() -> void:
	var off := Vector2(sin(shake * 80.0) * 6.0 * shake * 4.0, 0.0)
	FD.xf3(self, off)
	var o := Color(0.07, 0.05, 0.1)
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(Vector2(cos(a) * 38.0, sin(a) * 10.0))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.35))
	var body := Rect2(-28, -86, 56, 84)
	FD.rect(self, body.grow(3), o)
	FD.rect(self, body, Color(0.32, 0.42, 0.4))
	FD.rect(self, Rect2(-28, -86, 18, 84), Color(0.26, 0.35, 0.33))
	for i in 4:
		FD.line(self, Vector2(-18 + i * 12, -80), Vector2(-18 + i * 12, -6), Color(0.25, 0.33, 0.31), 3)
	FD.rect(self, Rect2(-33, -96, 66, 14).grow(3), o)
	FD.rect(self, Rect2(-33, -96, 66, 14), Color(0.4, 0.52, 0.5))
	FD.rect(self, Rect2(-8, -104, 16, 8), o)
