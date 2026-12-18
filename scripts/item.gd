extends Node2D
## Items: Waffen, Wurfgegenstände, Essen und Power-ups.

const KINDS := {
	"bat":     {"label": "Baseballschläger", "type": "weapon", "dmg": 15.0, "reach": 150.0, "uses": 8, "dur": 0.32},
	"tripod":  {"label": "Stativ", "type": "weapon", "dmg": 18.0, "reach": 178.0, "uses": 6, "dur": 0.42},
	"clapper": {"label": "Filmklappe", "type": "weapon", "dmg": 10.0, "reach": 120.0, "uses": 12, "dur": 0.22},
	"bomb":    {"label": "Akku-Bombe", "type": "throw", "throw_only": true, "dmg": 24.0},
	"coffee":  {"label": "Heißer Kaffee", "type": "throw", "throw_only": true, "dmg": 10.0},
	"mic":     {"label": "Mikrofon", "type": "throw", "throw_only": true, "dmg": 12.0},
	"doener":  {"label": "DÖNER +35", "type": "food", "heal": 35.0},
	"pizza":   {"label": "PIZZA +20", "type": "food", "heal": 20.0},
	"cola":    {"label": "COLA +12", "type": "food", "heal": 12.0},
	"energy":  {"label": "SUPER VOLL!", "type": "power", "meter": 100.0},
	"star":    {"label": "UNVERWUNDBAR!", "type": "power", "invuln": 6.0},
	"oneup":   {"label": "1UP!", "type": "power", "life": 1},
}
const SPAWN_TABLE := ["bat", "bat", "tripod", "clapper", "bomb", "bomb", "coffee", "mic", "doener", "pizza", "pizza", "cola", "energy", "star"]

var world = null
var kind := "bat"
var z := 0.0
var vz := 0.0
var vel := Vector2.ZERO
var mode := "ground"   # falling, ground, held, flying
var thrower = null
var uses := 8
var t := 0.0
var puppet := false   # Online-Client: nur anzeigen
var life := 16.0
var spin := 0.0
var hit_done: Array = []


func kind_info() -> Dictionary:
	return KINDS[kind]


func setup(k: String) -> void:
	kind = k
	uses = int(KINDS[k].get("uses", 1))


func _process(delta: float) -> void:
	if puppet:
		t += delta
		queue_redraw()
		return
	if world and world.hitstop > 0.0:
		return
	t += delta
	match mode:
		"falling":
			vz -= 1800.0 * delta
			z += vz * delta
			if z <= 0.0:
				z = 0.0
				mode = "ground"
				world.fx.dust(position, 3)
		"ground":
			life -= delta
			visible = life > 3.0 or int(t * 8.0) % 2 == 0
			if life <= 0.0:
				queue_free()
		"flying":
			position += vel * delta
			vz -= 1500.0 * delta
			z += vz * delta
			spin += delta * 18.0
			_check_flying_hits()
			if z <= 0.0:
				z = 0.0
				if kind == "bomb":
					_explode()
					return
				if kind in ["coffee", "mic"]:
					world.fx.debris(position + Vector2(0, -10), Color(0.5, 0.35, 0.2) if kind == "coffee" else Color(0.6, 0.6, 0.65))
					queue_free()
					return
				mode = "ground"
				life = 10.0
				vel = Vector2.ZERO
			position = world.clamp_item(position)
	queue_redraw()


func _check_flying_hits() -> void:
	if thrower == null or not is_instance_valid(thrower):
		return
	for e in world.get_hittables(thrower):
		if e in hit_done or not is_instance_valid(e) or not e.can_be_hit():
			continue
		if absf(e.position.x - position.x) < 55.0 and absf(e.position.y - position.y) < 40.0 and absf(e.z + 90.0 - z) < 120.0:
			hit_done.append(e)
			if kind == "bomb":
				_explode()
				return
			var dir := 1 if vel.x >= 0.0 else -1
			var info := {"dmg": float(KINDS[kind].get("dmg", 12.0)) * thrower.eff_power(), "knock": 300.0, "launch": 420.0, "heavy": true}
			if kind == "coffee":
				info = {"dmg": 10.0, "stun_all": 1.2}
			var res: String = e.take_hit(info, dir, thrower)
			world.on_hit(thrower, e, info, res)
			if kind != "bat" and kind != "tripod" and kind != "clapper":
				queue_free()
				return
			vel *= -0.3


func _explode() -> void:
	world.explosion(position, thrower, 24.0)
	queue_free()


func throw_from(f) -> void:
	thrower = f
	mode = "flying"
	visible = true
	position = f.position + Vector2(f.facing * 40.0, 1.0)
	z = 110.0 * f.size_scale + f.z
	vel = Vector2(f.facing * 900.0, 0.0)
	vz = 260.0
	hit_done.clear()
	Game.play_sfx("throw", -4.0)


func _draw() -> void:
	if mode == "held":
		return
	var o := Color(0.07, 0.05, 0.1)
	# Schatten
	var pts := PackedVector2Array()
	var sr := clampf(1.0 - z / 600.0, 0.3, 1.0)
	for i in 14:
		var a := TAU * i / 14.0
		pts.append(Vector2(cos(a) * 24.0 * sr, sin(a) * 7.0 * sr))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.3))
	var bob := 0.0
	if mode == "ground":
		bob = absf(sin(t * 3.0)) * 6.0
		var info: Dictionary = KINDS[kind]
		if info.type in ["food", "power"]:
			draw_arc(Vector2(0, -30 - bob), 30.0 + sin(t * 6.0) * 3.0, 0, TAU, 24, Color(1, 1, 0.6, 0.35), 4.0)
	draw_set_transform(Vector2(0, -z - 22.0 - bob), spin if mode == "flying" else 0.0)
	_draw_shape(self, o)
	draw_set_transform(Vector2.ZERO)


func draw_held(ci) -> void:
	## wird im Zeichen-Kontext des Kämpfers aufgerufen (Hand = Ursprung, x = Richtung Arm)
	var o := Color(0.07, 0.05, 0.1)
	match kind:
		"bat":
			ci.draw_line(Vector2(0, 0), Vector2(0, -78), o, 16.0)
			ci.draw_line(Vector2(0, 4), Vector2(0, -74), Color(0.78, 0.55, 0.3), 11.0)
			ci.draw_line(Vector2(0, -40), Vector2(0, -74), Color(0.85, 0.62, 0.35), 14.0)
		"tripod":
			ci.draw_line(Vector2(0, 10), Vector2(0, -110), o, 11.0)
			ci.draw_line(Vector2(0, 10), Vector2(0, -110), Color(0.25, 0.25, 0.28), 7.0)
			ci.draw_rect(Rect2(-14, -128, 28, 22), o)
			ci.draw_rect(Rect2(-11, -125, 22, 16), Color(0.15, 0.15, 0.18))
			ci.draw_circle(Vector2(0, -117), 5.0, Color(0.4, 0.7, 1.0))
		"clapper":
			ci.draw_rect(Rect2(-22, -48, 44, 34), o)
			ci.draw_rect(Rect2(-19, -45, 38, 28), Color(0.12, 0.12, 0.14))
			for i in 4:
				ci.draw_line(Vector2(-19 + i * 12, -45), Vector2(-13 + i * 12, -38), Color.WHITE, 4.0)


func _draw_shape(ci, o: Color) -> void:
	match kind:
		"bat":
			ci.draw_line(Vector2(-34, 6), Vector2(34, -6), o, 16.0)
			ci.draw_line(Vector2(-32, 6), Vector2(32, -6), Color(0.8, 0.56, 0.3), 10.0)
		"tripod":
			ci.draw_line(Vector2(-20, 14), Vector2(0, -26), o, 8.0)
			ci.draw_line(Vector2(20, 14), Vector2(0, -26), o, 8.0)
			ci.draw_line(Vector2(0, 14), Vector2(0, -26), o, 8.0)
			ci.draw_rect(Rect2(-14, -40, 28, 18), Color(0.15, 0.15, 0.18))
		"clapper":
			ci.draw_rect(Rect2(-22, -16, 44, 32), o)
			ci.draw_rect(Rect2(-19, -13, 38, 26), Color(0.12, 0.12, 0.14))
			for i in 4:
				ci.draw_line(Vector2(-19 + i * 12, -13), Vector2(-13 + i * 12, -6), Color.WHITE, 4.0)
		"bomb":
			ci.draw_rect(Rect2(-16, -20, 32, 40), o)
			ci.draw_rect(Rect2(-13, -17, 26, 34), Color(0.2, 0.75, 0.3))
			ci.draw_rect(Rect2(-6, -26, 12, 8), o)
			ci.draw_rect(Rect2(-9, 4, 18, 8), Color(1, 0.9, 0.2))
			if int(t * 10.0) % 2 == 0:
				ci.draw_circle(Vector2(0, -30), 5.0, Color(1, 0.3, 0.2))
		"coffee":
			ci.draw_rect(Rect2(-13, -16, 26, 32), o)
			ci.draw_rect(Rect2(-10, -13, 20, 26), Color(0.95, 0.95, 0.92))
			ci.draw_rect(Rect2(-10, -4, 20, 9), Color(0.55, 0.35, 0.2))
		"mic":
			ci.draw_line(Vector2(0, 18), Vector2(0, -8), o, 12.0)
			ci.draw_line(Vector2(0, 16), Vector2(0, -6), Color(0.2, 0.2, 0.22), 8.0)
			ci.draw_circle(Vector2(0, -16), 13.0, o)
			ci.draw_circle(Vector2(0, -16), 10.0, Color(0.7, 0.72, 0.78))
		"doener":
			var b := PackedVector2Array([Vector2(-26, 8), Vector2(26, 8), Vector2(20, -14), Vector2(-20, -14)])
			ci.draw_colored_polygon(b, o)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-22, 5), Vector2(22, 5), Vector2(17, -11), Vector2(-17, -11)]), Color(0.86, 0.66, 0.36))
			ci.draw_circle(Vector2(-8, -14), 7, Color(0.3, 0.7, 0.25))
			ci.draw_circle(Vector2(4, -15), 6, Color(0.85, 0.2, 0.15))
			ci.draw_circle(Vector2(12, -13), 6, Color(0.6, 0.38, 0.2))
		"pizza":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-22, -14), Vector2(22, -14), Vector2(0, 14)]), o)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-18, -11), Vector2(18, -11), Vector2(0, 10)]), Color(0.98, 0.78, 0.3))
			ci.draw_rect(Rect2(-22, -16, 44, 6), Color(0.8, 0.5, 0.2))
			ci.draw_circle(Vector2(-6, -4), 4, Color(0.8, 0.15, 0.1))
			ci.draw_circle(Vector2(6, -6), 4, Color(0.8, 0.15, 0.1))
		"cola":
			ci.draw_rect(Rect2(-12, -20, 24, 34), o)
			ci.draw_rect(Rect2(-9, -17, 18, 28), Color(0.8, 0.1, 0.12))
			ci.draw_rect(Rect2(-9, -6, 18, 7), Color(0.95, 0.95, 0.95))
		"energy":
			ci.draw_rect(Rect2(-12, -22, 24, 38), o)
			ci.draw_rect(Rect2(-9, -19, 18, 32), Color(0.1, 0.1, 0.12))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(2, -16), Vector2(-6, 0), Vector2(1, 0), Vector2(-3, 10), Vector2(7, -4), Vector2(0, -4)]), Color(1, 0.85, 0.1))
		"star":
			var s := PackedVector2Array()
			for i in 10:
				var a := -PI / 2 + TAU * i / 10.0
				var r := 22.0 if i % 2 == 0 else 10.0
				s.append(Vector2(cos(a) * r, sin(a) * r))
			ci.draw_colored_polygon(s, Color.from_hsv(fmod(t, 1.0), 0.7, 1.0))
		"oneup":
			ci.draw_circle(Vector2.ZERO, 24.0, o)
			ci.draw_circle(Vector2.ZERO, 20.0, Color(0.35, 0.9, 0.4))
			ci.draw_string(Game.font, Vector2(-20, 9), "1UP", HORIZONTAL_ALIGNMENT_CENTER, 40, 22, Color.WHITE)
