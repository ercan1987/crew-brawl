extends Node2D
## Energiewelle: fliegt geradeaus, trifft bis zu 3 Gegner.

const SPEED := 860.0
const HIT := {"dmg": 14.0, "knock": 280.0, "launch": true, "heavy": true}

var stage = null
var shooter = null
var dir := 1
var z := 95.0
var life := 1.1
var hits: Array = []
var col := Color(1, 0.85, 0.25)
var t := 0.0


func _process(delta: float) -> void:
	if stage and stage.hitstop > 0.0:
		return
	t += delta
	life -= delta
	position.x += dir * SPEED * delta
	if stage and is_instance_valid(shooter):
		for e in stage.get_targets(shooter):
			if e in hits or not is_instance_valid(e) or not e.can_be_hit():
				continue
			if absf(e.position.x - position.x) < 55.0 and absf(e.position.y - position.y) < 40.0:
				hits.append(e)
				var a := HIT.duplicate()
				a.dmg = HIT.dmg * shooter.power
				e.take_hit(a.dmg, dir, a, shooter)
				stage.on_hit(shooter, e, a)
				if hits.size() >= 3:
					life = 0.0
	if life <= 0.0:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var c := Vector2(0, -z)
	var fade := clampf(life * 4.0, 0.0, 1.0)
	for i in 5:
		var tail := c - Vector2(dir * (18.0 + i * 16.0), 0)
		draw_circle(tail, 22.0 - i * 3.5, Color(col.r, col.g, col.b, (0.35 - i * 0.06) * fade))
	draw_circle(c, 30.0 + sin(t * 40.0) * 3.0, Color(col.r, col.g, col.b, 0.45 * fade))
	draw_circle(c, 20.0, Color(1, 1, 0.85, fade))
	draw_circle(c, 11.0, Color(1, 1, 1, fade))
	# Schatten
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(Vector2(cos(a) * 26.0, sin(a) * 7.0))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.25 * fade))
