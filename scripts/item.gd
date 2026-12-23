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
	# Arena-Gegenstände
	"gluehwein": {"label": "GLÜHWEIN +18", "type": "food", "heal": 18.0},
	"altbier":   {"label": "ALTBIER +15", "type": "food", "heal": 15.0},
	"zuckerwatte": {"label": "ZUCKERWATTE +20", "type": "food", "heal": 20.0},
	"sushi":     {"label": "SUSHI +15", "type": "food", "heal": 15.0},
	"pilz":      {"label": "PILZ +30", "type": "food", "heal": 30.0},
	"puck":      {"label": "Eishockey-Puck", "type": "throw", "throw_only": true, "dmg": 11.0},
	"kamelle":   {"label": "Kamelle", "type": "throw", "throw_only": true, "dmg": 7.0},
	"koffer":    {"label": "Koffer", "type": "throw", "throw_only": true, "dmg": 18.0},
	"zapfen":    {"label": "Tannenzapfen", "type": "throw", "throw_only": true, "dmg": 9.0},
	"fussball":  {"label": "Fußball", "type": "throw", "throw_only": true, "dmg": 10.0},
	"hammer":    {"label": "Vorschlaghammer", "type": "weapon", "dmg": 17.0, "reach": 140.0, "uses": 6, "dur": 0.38},
	"ordner":    {"label": "Aktenordner", "type": "weapon", "dmg": 12.0, "reach": 130.0, "uses": 10, "dur": 0.26},
}
## Arena-typische Gegenstände (erscheinen dort zusätzlich)
const STAGE_ITEMS := {"weihnachtsmarkt": ["gluehwein"], "brauerei": ["altbier"], "kirmes": ["zuckerwatte"], "japantag": ["sushi"],
	"retro": ["pilz"], "eishalle": ["puck"], "karneval": ["kamelle"], "flughafen": ["koffer"], "wald": ["zapfen"],
	"stadion": ["fussball"], "baustelle": ["hammer"], "buero": ["ordner"], "medienhafen": ["koffer"], "rheinturm": ["sushi"],
	"ubahn": ["koffer"], "strasse": ["doener"], "rhein": ["altbier"], "studio": ["mic"], "dach": ["cola"], "server": ["energy"]}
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
	world.explosion(position, thrower, 24.0, z)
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
			FD.arc(self, Vector2(0, -30 - bob), 30.0 + sin(t * 6.0) * 3.0, 0, TAU, 24, Color(1, 1, 0.6, 0.35), 4.0)
	FD.xf3(self, Vector2(0, -z - 22.0 - bob), spin if mode == "flying" else 0.0)
	_draw_shape(self, o)
	FD.xf3(self, Vector2.ZERO)


func draw_held(ci) -> void:
	## wird im Zeichen-Kontext des Kämpfers aufgerufen (Hand = Ursprung, x = Richtung Arm)
	var o := Color(0.07, 0.05, 0.1)
	match kind:
		"bat":
			FD.line(ci, Vector2(0, 0), Vector2(0, -78), o, 16.0)
			FD.line(ci, Vector2(0, 4), Vector2(0, -74), Color(0.78, 0.55, 0.3), 11.0)
			FD.line(ci, Vector2(0, -40), Vector2(0, -74), Color(0.85, 0.62, 0.35), 14.0)
		"tripod":
			FD.line(ci, Vector2(0, 10), Vector2(0, -110), o, 11.0)
			FD.line(ci, Vector2(0, 10), Vector2(0, -110), Color(0.25, 0.25, 0.28), 7.0)
			FD.rect(ci, Rect2(-14, -128, 28, 22), o)
			FD.rect(ci, Rect2(-11, -125, 22, 16), Color(0.15, 0.15, 0.18))
			FD.circle(ci, Vector2(0, -117), 5.0, Color(0.4, 0.7, 1.0))
		"clapper":
			FD.rect(ci, Rect2(-22, -48, 44, 34), o)
			FD.rect(ci, Rect2(-19, -45, 38, 28), Color(0.12, 0.12, 0.14))
			for i in 4:
				FD.line(ci, Vector2(-19 + i * 12, -45), Vector2(-13 + i * 12, -38), Color.WHITE, 4.0)
		"hammer":
			FD.line(ci, Vector2(0, 10), Vector2(0, -90), o, 12.0)
			FD.line(ci, Vector2(0, 8), Vector2(0, -88), Color(0.72, 0.52, 0.3), 7.0)
			FD.rect(ci, Rect2(-24, -112, 48, 30), o)
			FD.rect(ci, Rect2(-21, -109, 42, 24), Color(0.45, 0.47, 0.52))
		"ordner":
			FD.rect(ci, Rect2(-20, -70, 40, 62), o)
			FD.rect(ci, Rect2(-17, -67, 34, 56), Color(0.2, 0.35, 0.75))
			FD.rect(ci, Rect2(-10, -60, 20, 12), Color(0.95, 0.95, 0.95))
			FD.circle(ci, Vector2(0, -24), 6.0, o)


func _draw_shape(ci, o: Color) -> void:
	match kind:
		"bat":
			FD.line(ci, Vector2(-34, 6), Vector2(34, -6), o, 16.0)
			FD.line(ci, Vector2(-32, 6), Vector2(32, -6), Color(0.8, 0.56, 0.3), 10.0)
		"tripod":
			FD.line(ci, Vector2(-20, 14), Vector2(0, -26), o, 8.0)
			FD.line(ci, Vector2(20, 14), Vector2(0, -26), o, 8.0)
			FD.line(ci, Vector2(0, 14), Vector2(0, -26), o, 8.0)
			FD.rect(ci, Rect2(-14, -40, 28, 18), Color(0.15, 0.15, 0.18))
		"clapper":
			FD.rect(ci, Rect2(-22, -16, 44, 32), o)
			FD.rect(ci, Rect2(-19, -13, 38, 26), Color(0.12, 0.12, 0.14))
			for i in 4:
				FD.line(ci, Vector2(-19 + i * 12, -13), Vector2(-13 + i * 12, -6), Color.WHITE, 4.0)
		"bomb":
			FD.rect(ci, Rect2(-16, -20, 32, 40), o)
			FD.rect(ci, Rect2(-13, -17, 26, 34), Color(0.2, 0.75, 0.3))
			FD.rect(ci, Rect2(-6, -26, 12, 8), o)
			FD.rect(ci, Rect2(-9, 4, 18, 8), Color(1, 0.9, 0.2))
			if int(t * 10.0) % 2 == 0:
				FD.circle(ci, Vector2(0, -30), 5.0, Color(1, 0.3, 0.2))
		"coffee":
			FD.rect(ci, Rect2(-13, -16, 26, 32), o)
			FD.rect(ci, Rect2(-10, -13, 20, 26), Color(0.95, 0.95, 0.92))
			FD.rect(ci, Rect2(-10, -4, 20, 9), Color(0.55, 0.35, 0.2))
		"mic":
			FD.line(ci, Vector2(0, 18), Vector2(0, -8), o, 12.0)
			FD.line(ci, Vector2(0, 16), Vector2(0, -6), Color(0.2, 0.2, 0.22), 8.0)
			FD.circle(ci, Vector2(0, -16), 13.0, o)
			FD.circle(ci, Vector2(0, -16), 10.0, Color(0.7, 0.72, 0.78))
		"doener":
			var b := PackedVector2Array([Vector2(-26, 8), Vector2(26, 8), Vector2(20, -14), Vector2(-20, -14)])
			ci.draw_colored_polygon(b, o)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-22, 5), Vector2(22, 5), Vector2(17, -11), Vector2(-17, -11)]), Color(0.86, 0.66, 0.36))
			FD.circle(ci, Vector2(-8, -14), 7, Color(0.3, 0.7, 0.25))
			FD.circle(ci, Vector2(4, -15), 6, Color(0.85, 0.2, 0.15))
			FD.circle(ci, Vector2(12, -13), 6, Color(0.6, 0.38, 0.2))
		"pizza":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-22, -14), Vector2(22, -14), Vector2(0, 14)]), o)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-18, -11), Vector2(18, -11), Vector2(0, 10)]), Color(0.98, 0.78, 0.3))
			FD.rect(ci, Rect2(-22, -16, 44, 6), Color(0.8, 0.5, 0.2))
			FD.circle(ci, Vector2(-6, -4), 4, Color(0.8, 0.15, 0.1))
			FD.circle(ci, Vector2(6, -6), 4, Color(0.8, 0.15, 0.1))
		"cola":
			FD.rect(ci, Rect2(-12, -20, 24, 34), o)
			FD.rect(ci, Rect2(-9, -17, 18, 28), Color(0.8, 0.1, 0.12))
			FD.rect(ci, Rect2(-9, -6, 18, 7), Color(0.95, 0.95, 0.95))
		"energy":
			FD.rect(ci, Rect2(-12, -22, 24, 38), o)
			FD.rect(ci, Rect2(-9, -19, 18, 32), Color(0.1, 0.1, 0.12))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(2, -16), Vector2(-6, 0), Vector2(1, 0), Vector2(-3, 10), Vector2(7, -4), Vector2(0, -4)]), Color(1, 0.85, 0.1))
		"star":
			var s := PackedVector2Array()
			for i in 10:
				var a := -PI / 2 + TAU * i / 10.0
				var r := 22.0 if i % 2 == 0 else 10.0
				s.append(Vector2(cos(a) * r, sin(a) * r))
			ci.draw_colored_polygon(s, Color.from_hsv(fmod(t, 1.0), 0.7, 1.0))
		"gluehwein":
			FD.rect(ci, Rect2(-14, -18, 28, 32), o)
			FD.rect(ci, Rect2(-11, -15, 22, 26), Color(0.95, 0.92, 0.88))
			FD.rect(ci, Rect2(-11, -15, 22, 8), Color(0.6, 0.1, 0.15))
			FD.arc(ci, Vector2(14, -2), 8.0, -PI / 2, PI / 2, 8, o, 5.0)
			FD.line(ci, Vector2(-4, -22), Vector2(-2, -34), Color(1, 1, 1, 0.5), 3.0)
		"altbier":
			FD.rect(ci, Rect2(-10, -26, 20, 42), o)
			FD.rect(ci, Rect2(-7, -23, 14, 36), Color(0.45, 0.22, 0.08))
			FD.rect(ci, Rect2(-7, -23, 14, 7), Color(0.98, 0.96, 0.9))
		"zuckerwatte":
			FD.line(ci, Vector2(0, 18), Vector2(0, -6), o, 5.0)
			FD.circle(ci, Vector2(0, -16), 20.0, o)
			FD.circle(ci, Vector2(0, -16), 17.0, Color(1, 0.6, 0.8))
			FD.circle(ci, Vector2(-6, -22), 7.0, Color(1, 0.78, 0.9))
		"sushi":
			FD.circle(ci, Vector2(0, 0), 18.0, o)
			FD.circle(ci, Vector2(0, 0), 15.0, Color(0.1, 0.15, 0.1))
			FD.circle(ci, Vector2(0, 0), 11.0, Color(0.97, 0.97, 0.95))
			FD.circle(ci, Vector2(0, 0), 5.0, Color(1, 0.45, 0.3))
		"pilz":
			FD.rect(ci, Rect2(-9, -4, 18, 20), o)
			FD.rect(ci, Rect2(-6, -2, 12, 16), Color(0.97, 0.92, 0.82))
			FD.circle(ci, Vector2(0, -10), 22.0, o)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-19, -4), Vector2(19, -4), Vector2(14, -22), Vector2(0, -29), Vector2(-14, -22)]), Color(0.9, 0.15, 0.15))
			FD.circle(ci, Vector2(-7, -16), 5.0, Color.WHITE)
			FD.circle(ci, Vector2(8, -14), 4.0, Color.WHITE)
		"puck":
			FD.rect(ci, Rect2(-18, -6, 36, 14), o)
			FD.rect(ci, Rect2(-15, -4, 30, 9), Color(0.12, 0.12, 0.14))
		"kamelle":
			for k in 3:
				var c: Color = [Color(1, 0.3, 0.3), Color(1, 0.85, 0.2), Color(0.3, 0.7, 1.0)][k]
				FD.circle(ci, Vector2(-12 + k * 12, -4 + (k % 2) * 6), 9.0, o)
				FD.circle(ci, Vector2(-12 + k * 12, -4 + (k % 2) * 6), 6.5, c)
		"koffer":
			FD.rect(ci, Rect2(-26, -20, 52, 36), o)
			FD.rect(ci, Rect2(-23, -17, 46, 30), Color(0.15, 0.35, 0.6))
			FD.rect(ci, Rect2(-8, -26, 16, 8), o)
			FD.rect(ci, Rect2(-23, -4, 46, 3), Color(0.9, 0.75, 0.3))
		"zapfen":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(0, -24), Vector2(14, -4), Vector2(10, 14), Vector2(-10, 14), Vector2(-14, -4)]), o)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(0, -20), Vector2(11, -4), Vector2(8, 11), Vector2(-8, 11), Vector2(-11, -4)]), Color(0.55, 0.35, 0.18))
			for k in 3:
				FD.line(ci, Vector2(-8, -6 + k * 7), Vector2(8, -6 + k * 7), Color(0.4, 0.25, 0.12), 2.0)
		"fussball":
			FD.circle(ci, Vector2.ZERO, 20.0, o)
			FD.circle(ci, Vector2.ZERO, 17.0, Color(0.97, 0.97, 0.97))
			FD.circle(ci, Vector2.ZERO, 6.0, o)
			for k in 5:
				var a := TAU * k / 5.0 + t
				FD.circle(ci, Vector2(cos(a), sin(a)) * 12.0, 3.5, o)
		"hammer":
			FD.line(ci, Vector2(-30, 8), Vector2(24, -4), o, 10.0)
			FD.line(ci, Vector2(-28, 8), Vector2(22, -4), Color(0.72, 0.52, 0.3), 6.0)
			FD.rect(ci, Rect2(18, -22, 22, 34), o)
			FD.rect(ci, Rect2(21, -19, 16, 28), Color(0.45, 0.47, 0.52))
		"ordner":
			FD.rect(ci, Rect2(-20, -26, 40, 52), o)
			FD.rect(ci, Rect2(-17, -23, 34, 46), Color(0.2, 0.35, 0.75))
			FD.rect(ci, Rect2(-10, -16, 20, 12), Color(0.95, 0.95, 0.95))
		"oneup":
			FD.circle(ci, Vector2.ZERO, 24.0, o)
			FD.circle(ci, Vector2.ZERO, 20.0, Color(0.35, 0.9, 0.4))
			ci.draw_string(Game.font, Vector2(-20, 9), "1UP", HORIZONTAL_ALIGNMENT_CENTER, 40, 22, Color.WHITE)
