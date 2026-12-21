extends Node2D
## Geschosse aller Art: Wurfgeschoss, Bumerang, Bogenwurf, Kabel (zieht heran), Bodenwelle, Regen von oben, Falle.

var world = null
var shooter = null
var kind := "shot"        # shot, pull, wave, rain, trap
var dir := 1
var z := 95.0
var vz := 0.0
var speed := 760.0
var dmg := 10.0
var life := 1.2
var col := Color(1, 0.85, 0.3)
var shape := "orb"
var arc := false
var boomerang := false
var returning := false
var hits: Array = []
var max_hits := 1
var t := 0.0
var puppet := false   # Online-Client: nur anzeigen
var vy := 0.0
var reflected := false
var armed := 0.4


func setup_from(f, a: Dictionary, off_y := 0.0) -> void:
	world = f.world
	shooter = f
	dir = f.facing
	dmg = float(a.get("dmg", 10.0)) * f.eff_power()
	speed = float(a.get("speed", 760.0))
	col = Color.html(str(a.get("col", "#ffd23f")))
	shape = str(a.get("shape", "orb"))
	arc = a.get("arc", false)
	boomerang = a.get("boomerang", false)
	position = f.position + Vector2(f.facing * 60.0 * f.size_scale, 1.0 + off_y)
	z = 100.0 * f.size_scale + f.z
	if arc:
		vz = 520.0
		speed *= 0.85
	if boomerang:
		life = 1.6
		max_hits = 3


func _process(delta: float) -> void:
	if puppet:
		t += delta
		queue_redraw()
		return
	if world and world.hitstop > 0.0:
		return
	t += delta
	life -= delta
	match kind:
		"shot", "pull":
			var sp := speed
			if boomerang:
				sp = speed * cos(clampf(t / 0.8, 0.0, 1.0) * PI)
				if t > 0.8 and shooter and is_instance_valid(shooter):
					var to: Vector2 = shooter.position - position
					vy = clampf(to.y * 3.0, -300.0, 300.0)
					if to.length() < 50.0:
						queue_free()
						return
			position.x += dir * sp * delta
			position.y += vy * delta
			if arc:
				vz -= 1400.0 * delta
				z += vz * delta
				if z <= 0.0:
					_burst()
					return
		"wave":
			position.x += dir * speed * delta
			z = 0.0
		"rain":
			vz -= 2400.0 * delta
			z += vz * delta
			if z <= 0.0:
				_area_hit(90.0)
				world.fx.dust(position, 6)
				world.fx.spark(position + Vector2(0, -30), true)
				Game.play_sfx("hit_heavy", -6.0, 0.8)
				queue_free()
				return
		"trap":
			armed -= delta
			if armed <= 0.0:
				for e in world.get_hittables(shooter):
					if is_instance_valid(e) and e is Fighter and e.can_be_hit() and e.position.distance_to(position) < 60.0 and e.z < 40.0:
						world.explosion(position, shooter, dmg, z)
						queue_free()
						return
	if kind != "rain" and kind != "trap":
		_check_hits()
	if life <= 0.0:
		queue_free()
	queue_redraw()


func _check_hits() -> void:
	if shooter == null or not is_instance_valid(shooter):
		return
	for e in world.get_hittables(shooter):
		if e in hits or not is_instance_valid(e) or not e.can_be_hit():
			continue
		var zr := 160.0 if kind == "wave" else 120.0
		if absf(e.position.x - position.x) < 52.0 and absf(e.position.y - position.y) < 42.0 and absf(e.z + 90.0 - maxf(z, 60.0)) < zr:
			# Reflektor schickt das Geschoss zurück
			if e is Fighter and e.reflecting and not reflected:
				reflected = true
				dir = -dir
				shooter = e
				hits.clear()
				life = 1.0
				Game.play_sfx("parry", -4.0)
				world.fx.popup(position + Vector2(0, -150), "REFLEKTIERT!", Color(0.5, 0.9, 1))
				return
			hits.append(e)
			var info := {"dmg": dmg, "knock": 240.0, "stun": 0.35}
			if kind == "pull":
				info = {"dmg": dmg, "stun": 0.55, "pull": Vector2(-dir * 700.0, 0.0)}
			elif kind == "wave" or dmg >= 11.0:
				info = {"dmg": dmg, "knock": 300.0, "launch": 460.0, "heavy": true}
			var res: String = e.take_hit(info, dir, shooter)
			world.on_hit(shooter, e, info, res)
			if hits.size() >= max_hits:
				queue_free()
				return


func _area_hit(r: float) -> void:
	if shooter == null or not is_instance_valid(shooter):
		return
	for e in world.get_hittables(shooter):
		if is_instance_valid(e) and e.can_be_hit() and Vector2(e.position.x - position.x, (e.position.y - position.y) * 1.6).length() < r:
			var d := 1 if e.position.x >= position.x else -1
			var info := {"dmg": dmg, "knock": 260.0, "launch": 480.0, "heavy": true}
			var res: String = e.take_hit(info, d, shooter)
			world.on_hit(shooter, e, info, res)


func _burst() -> void:
	_area_hit(70.0)
	world.fx.debris(position + Vector2(0, -10), col)
	queue_free()


func _draw() -> void:
	var fade := clampf(life * 5.0, 0.0, 1.0)
	var o := Color(0.07, 0.05, 0.1, fade)
	# Schatten
	if kind != "trap":
		var pts := PackedVector2Array()
		for i in 12:
			var a := TAU * i / 12.0
			pts.append(Vector2(cos(a) * 24.0, sin(a) * 7.0))
		draw_colored_polygon(pts, Color(0, 0, 0, 0.25 * fade))
	match kind:
		"wave":
			for i in 4:
				var h := 70.0 - i * 14.0 + sin(t * 30.0 + i) * 6.0
				var x := -dir * i * 18.0
				draw_colored_polygon(PackedVector2Array([Vector2(x - 16, 0), Vector2(x + dir * 10, -h), Vector2(x + 16 * dir + dir * 6, 0)]), Color(col, (0.8 - i * 0.18) * fade))
			return
		"trap":
			var blink := int(t * (6.0 if armed <= 0.0 else 2.0)) % 2 == 0
			FD.rect(self, Rect2(-18, -14, 36, 14), o)
			FD.rect(self, Rect2(-15, -11, 30, 9), Color(0.3, 0.3, 0.35))
			FD.circle(self, Vector2(0, -16), 5.0, Color(1, 0.2, 0.2) if blink else Color(0.4, 0.1, 0.1))
			return
		"pull":
			if shooter and is_instance_valid(shooter):
				var from: Vector2 = shooter.position + Vector2(shooter.facing * 40.0, -110.0 * shooter.size_scale) - position
				FD.line(self, from, Vector2(0, -z), Color(0.1, 0.1, 0.1, fade), 5.0)
	var c := Vector2(0, -z)
	for i in 4:
		var tail := c - Vector2(dir * (16.0 + i * 14.0), 0)
		FD.circle(self, tail, 16.0 - i * 3.0, Color(col.r, col.g, col.b, (0.3 - i * 0.06) * fade))
	FD.xf3(self, c, t * 14.0 if shape in ["paper", "book", "mic", "clapper", "cup", "doener", "candy", "sponge"] or boomerang else 0.0)
	match shape:
		"paper", "book":
			FD.rect(self, Rect2(-16, -12, 32, 24), o)
			FD.rect(self, Rect2(-13, -9, 26, 18), Color(col, fade))
			for k in 3:
				FD.line(self, Vector2(-9, -4 + k * 5), Vector2(9, -4 + k * 5), Color(0.5, 0.5, 0.6, fade), 2.0)
		"staple":
			FD.rect(self, Rect2(-10, -3, 20, 6), o)
			FD.rect(self, Rect2(-8, -2, 16, 4), Color(col, fade))
		"bug":
			FD.circle(self, Vector2.ZERO, 11.0, o)
			FD.circle(self, Vector2.ZERO, 8.0, Color(col, fade))
			for k in 3:
				FD.line(self, Vector2(-12, -6 + k * 6), Vector2(12, -6 + k * 6), o, 2.0)
		"mic":
			FD.line(self, Vector2(0, 16), Vector2(0, -4), o, 10.0)
			FD.circle(self, Vector2(0, -12), 11.0, o)
			FD.circle(self, Vector2(0, -12), 8.0, Color(col, fade))
		"clapper":
			FD.rect(self, Rect2(-20, -14, 40, 28), o)
			FD.rect(self, Rect2(-17, -11, 34, 22), Color(0.12, 0.12, 0.14, fade))
			for k in 4:
				FD.line(self, Vector2(-17 + k * 10, -11), Vector2(-12 + k * 10, -5), Color(1, 1, 1, fade), 3.0)
		"cup":
			FD.rect(self, Rect2(-11, -14, 22, 28), o)
			FD.rect(self, Rect2(-8, -11, 16, 22), Color(0.95, 0.95, 0.92, fade))
			FD.rect(self, Rect2(-8, -3, 16, 7), Color(col, fade))
		"doener":
			FD.circle(self, Vector2(0, 0), 17.0, o)
			FD.circle(self, Vector2(0, 0), 14.0, Color(0.93, 0.8, 0.55, fade))
			FD.circle(self, Vector2(3, -3), 9.0, Color(0.6, 0.35, 0.2, fade))
			FD.circle(self, Vector2(-4, 2), 4.0, Color(0.35, 0.75, 0.3, fade))
			FD.circle(self, Vector2(5, 4), 3.0, Color(0.9, 0.25, 0.2, fade))
		"candy":
			FD.line(self, Vector2(-20, 0), Vector2(20, 0), o, 12.0)
			FD.circle(self, Vector2.ZERO, 11.0, o)
			FD.circle(self, Vector2.ZERO, 8.0, Color(col, fade))
			FD.line(self, Vector2(-18, 0), Vector2(-9, 0), Color(col.lightened(0.3), fade), 6.0)
			FD.line(self, Vector2(9, 0), Vector2(18, 0), Color(col.lightened(0.3), fade), 6.0)
			FD.circle(self, Vector2(-3, -3), 3.0, Color(1, 1, 1, 0.8 * fade))
		"sponge":
			FD.rect(self, Rect2(-15, -10, 30, 20), o)
			FD.rect(self, Rect2(-12, -7, 24, 14), Color(1, 0.85, 0.2, fade))
			FD.rect(self, Rect2(-12, -7, 24, 5), Color(0.2, 0.7, 0.35, fade))
			FD.circle(self, Vector2(16, -12), 5.0, Color(0.85, 0.95, 1, 0.8 * fade))
		"hook":
			FD.circle(self, Vector2.ZERO, 9.0, o)
			FD.circle(self, Vector2.ZERO, 6.0, Color(0.9, 0.9, 0.2, fade))
		_:
			FD.circle(self, Vector2.ZERO, 24.0 + sin(t * 40.0) * 3.0, Color(col.r, col.g, col.b, 0.45 * fade))
			FD.circle(self, Vector2.ZERO, 16.0, Color(1, 1, 0.85, fade))
			FD.circle(self, Vector2.ZERO, 8.0, Color(1, 1, 1, fade))
	FD.xf3(self, Vector2.ZERO)
