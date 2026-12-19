extends Node2D
## Smash-Arena: Hauptplattform mit Kanten, durchlässige Plattformen (eine kann sich bewegen), Blast-Zones.
## Koordinaten: x wie in der Welt, Höhe z über der Hauptbühne (z = 0 = Bühnenboden).
## Gezeichnet wird in Bildschirm-Koordinaten (y = FLOOR - z).

const FLOOR := 600.0

var stage := "studio"
var cx := 1000.0          # Mitte der Bühne
var half := 750.0         # halbe Breite der Hauptbühne
var thick := 230.0        # Dicke der Hauptbühne (Körper unter der Kante)
var plats: Array = []     # {x0, x1, h, move_amp, move_spd, base_x0, base_x1, dx}
var blast := {"l": 0.0, "r": 0.0, "top": 1700.0, "bottom": -1200.0}
var t := 0.0
var plat_node: Node2D        # Plattformen eigener Knoten (die Bühne selbst wird nur einmal gezeichnet)

var stage_l: float:
	get: return cx - half
var stage_r: float:
	get: return cx + half


func setup(name: String, center: float) -> void:
	stage = name
	cx = center
	match name:
		"studio":
			# wie Schlachtfeld: zwei seitliche und eine obere Plattform
			half = 760.0
			plats = [_p(-500, -150, 270), _p(150, 500, 270), _p(-170, 170, 540)]
		"strasse":
			# breiter, zwei Markisen an den Seiten
			half = 860.0
			plats = [_p(-640, -280, 300), _p(280, 640, 300)]
		"dach":
			# Dachterrasse mit fahrender Fensterputzer-Plattform
			half = 700.0
			var m := _p(-200, 200, 290)
			m.move_amp = 380.0
			m.move_spd = 0.33
			plats = [m]
		_:
			half = 760.0
	blast.l = stage_l - 1550.0
	blast.r = stage_r + 1550.0
	if plat_node == null:
		plat_node = Node2D.new()
		plat_node.draw.connect(_draw_plats)
		add_child(plat_node)
	queue_redraw()
	plat_node.queue_redraw()


func _p(a: float, b: float, h: float) -> Dictionary:
	return {"x0": cx + a, "x1": cx + b, "h": h, "move_amp": 0.0, "move_spd": 0.0, "base_x0": cx + a, "base_x1": cx + b, "dx": 0.0}


func _process(delta: float) -> void:
	var ar = get_parent()
	if ar and ar.get("hitstop") != null and ar.hitstop > 0.0:
		for p in plats:
			p.dx = 0.0
		return
	t += delta
	var moved := false
	for p in plats:
		if p.move_amp > 0.0:
			var off: float = sin(t * TAU * p.move_spd) * p.move_amp
			var nx0: float = p.base_x0 + off
			p.dx = nx0 - p.x0
			p.x1 += p.dx
			p.x0 = nx0
			moved = true
	if moved:
		plat_node.queue_redraw()


## Oberfläche, auf der man bei x landen kann, wenn man von z_old auf z_new fällt.
## Rückgabe: [Plattform-Index (-1 = Hauptbühne), Höhe] oder [] wenn keine.
func landing(x: float, z_old: float, z_new: float, through: bool) -> Array:
	var best := []
	if x >= stage_l and x <= stage_r and z_old >= -2.0 and z_new <= 0.0:
		best = [-1, 0.0]
	if not through:
		for i in plats.size():
			var p: Dictionary = plats[i]
			if x >= p.x0 and x <= p.x1 and z_old >= p.h - 2.0 and z_new <= p.h:
				if best.is_empty() or p.h > best[1]:
					best = [i, p.h]
	return best


## Steht man noch auf der Fläche? (für Laufen über die Kante)
func supports(plat: int, x: float) -> bool:
	if plat == -1:
		return x >= stage_l and x <= stage_r
	if plat >= 0 and plat < plats.size():
		var p: Dictionary = plats[plat]
		return x >= p.x0 - 4.0 and x <= p.x1 + 4.0
	return false


func surface_h(plat: int) -> float:
	if plat >= 0 and plat < plats.size():
		return plats[plat].h
	return 0.0


func plat_dx(plat: int) -> float:
	if plat >= 0 and plat < plats.size():
		return plats[plat].dx
	return 0.0


## Höchste Fläche unter einem Punkt (für Schatten)
func surface_under(x: float, z: float) -> float:
	var h := -99999.0
	if x >= stage_l and x <= stage_r and z >= -1.0:
		h = 0.0
	for p in plats:
		if x >= p.x0 and x <= p.x1 and z >= p.h - 1.0 and p.h > h:
			h = p.h
	return h


## Fester Bühnenkörper: Rechteck unter der Oberkante
func solid_rect() -> Rect2:
	return Rect2(stage_l, -thick, half * 2.0, thick)


func is_offstage(x: float, z: float) -> bool:
	return x < stage_l - 10.0 or x > stage_r + 10.0 or z < -20.0


# ------------------------------------------------------------------ Zeichnen

func _y(z: float) -> float:
	return FLOOR - z


func _draw() -> void:
	match stage:
		"studio":
			_draw_studio()
		"strasse":
			_draw_strasse()
		"dach":
			_draw_dach()
		_:
			_draw_studio()


func _poly(pts: Array, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array(pts), col)


func _body(top_col: Color, side_col: Color, under_col: Color, edge_col: Color, rim: Color) -> void:
	var l := stage_l
	var r := stage_r
	var y := _y(0.0)
	# schwebende Insel: nach unten zulaufend
	var pts := [Vector2(l - 18, y + 26), Vector2(r + 18, y + 26), Vector2(r - 60, y + thick * 0.62), Vector2(r - 210, y + thick), Vector2(l + 210, y + thick), Vector2(l + 60, y + thick * 0.62)]
	_poly(pts, Color(0.02, 0.02, 0.05))
	var inner := [Vector2(l - 8, y + 26), Vector2(r + 8, y + 26), Vector2(r - 66, y + thick * 0.6 - 4), Vector2(r - 214, y + thick - 8), Vector2(l + 214, y + thick - 8), Vector2(l + 66, y + thick * 0.6 - 4)]
	draw_polygon(PackedVector2Array(inner), PackedColorArray([side_col, side_col, under_col, under_col, under_col, under_col]))
	# Oberfläche (leichte Perspektive)
	_poly([Vector2(l - 20, y - 2), Vector2(r + 20, y - 2), Vector2(r + 26, y + 28), Vector2(l - 26, y + 28)], Color(0.02, 0.02, 0.05))
	_poly([Vector2(l - 12, y + 2), Vector2(r + 12, y + 2), Vector2(r + 16, y + 24), Vector2(l - 16, y + 24)], top_col)
	FD.rect(self, Rect2(l - 12, y, r - l + 24, 5), rim)
	# Kanten zum Festhalten
	for ex in [l, r]:
		var s := -1.0 if ex == l else 1.0
		FD.circle(self, Vector2(ex + s * 10.0, y + 12), 13.0, Color(0.02, 0.02, 0.05))
		FD.circle(self, Vector2(ex + s * 10.0, y + 12), 9.0, edge_col)


func _plat(p: Dictionary, col: Color, rim: Color, deco := "") -> void:
	var ci: Node2D = plat_node
	var y := _y(p.h)
	var x0: float = p.x0
	var x1: float = p.x1
	# weicher Schein darunter, damit die Plattform vor jedem Hintergrund lesbar ist
	FD.rect(ci, Rect2(x0 - 14, y - 10, x1 - x0 + 28, 44), Color(0, 0, 0, 0.35))
	FD.rect(ci, Rect2(x0 - 7, y - 5, x1 - x0 + 14, 31), Color(0.02, 0.02, 0.05))
	FD.rect(ci, Rect2(x0, y, x1 - x0, 22), col)
	FD.rect(ci, Rect2(x0, y + 15, x1 - x0, 7), col.darkened(0.35))
	FD.rect(ci, Rect2(x0, y, x1 - x0, 6), rim)
	FD.rect(ci, Rect2(x0 + 6, y + 1, x1 - x0 - 12, 2), rim.lightened(0.5))
	match deco:
		"truss":
			var x := x0 + 16.0
			while x < x1 - 10.0:
				FD.line(ci, Vector2(x, y + 18), Vector2(x + 14, y + 40), Color(0.25, 0.25, 0.32), 4.0)
				FD.line(ci, Vector2(x + 28, y + 18), Vector2(x + 14, y + 40), Color(0.25, 0.25, 0.32), 4.0)
				x += 28.0
			FD.rect(ci, Rect2(x0, y + 38, x1 - x0, 5), Color(0.25, 0.25, 0.32))
		"awning":
			var n := int((x1 - x0) / 40.0)
			for i in n:
				var c := Color(0.85, 0.2, 0.25) if i % 2 == 0 else Color(0.95, 0.93, 0.88)
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x0 + i * 40.0, y + 18), Vector2(x0 + (i + 1) * 40.0, y + 18), Vector2(x0 + (i + 1) * 40.0 - 6, y + 46), Vector2(x0 + i * 40.0 + 6, y + 46)]), c)
		"gondola":
			FD.line(ci, Vector2(x0 + 20, y), Vector2(x0 + 20, y - 900), Color(0.1, 0.1, 0.12), 3.0)
			FD.line(ci, Vector2(x1 - 20, y), Vector2(x1 - 20, y - 900), Color(0.1, 0.1, 0.12), 3.0)
			FD.rect(ci, Rect2(x0, y + 18, x1 - x0, 34), Color(0.75, 0.75, 0.8))
			FD.rect(ci, Rect2(x0 + 8, y + 24, x1 - x0 - 16, 10), Color(1, 0.75, 0.15))
			Game.text(ci, Vector2(x0, y + 52), "FENSTERPUTZ GMBH", 18, Color(0.1, 0.1, 0.15), HORIZONTAL_ALIGNMENT_CENTER, x1 - x0, 0)


func _draw_studio() -> void:
	_body(Color(0.28, 0.24, 0.45), Color(0.16, 0.14, 0.3), Color(0.06, 0.05, 0.14), Color(1, 0.75, 0.2), Color(1, 0.7, 0.2, 0.9))
	var y := _y(0.0)
	# LED-Streifen an der Front
	for i in 24:
		var x := stage_l + 40.0 + i * (half * 2.0 - 80.0) / 23.0
		FD.circle(self, Vector2(x, y + 44), 5.0, Color.from_hsv(fmod(i / 24.0 + t * 0.15, 1.0), 0.6, 1.0, 0.85))
	Game.text(self, Vector2(stage_l, y + 120), "CREW BRAWL", 64, Color(1, 0.78, 0.2, 0.55), HORIZONTAL_ALIGNMENT_CENTER, half * 2.0, 8)


func _draw_strasse() -> void:
	_body(Color(0.42, 0.4, 0.45), Color(0.2, 0.18, 0.26), Color(0.08, 0.07, 0.12), Color(0.95, 0.95, 0.95), Color(0.65, 0.63, 0.68))
	var y := _y(0.0)
	var x := stage_l + 60.0
	while x < stage_r - 60.0:
		FD.rect(self, Rect2(x, y + 12, 60, 6), Color(0.9, 0.85, 0.5, 0.7))
		x += 130.0
	# Gully-Deckel
	FD.ellipse(self, Vector2(cx, y + 70), Vector2(60, 14), Color(0.12, 0.12, 0.15))


func _draw_dach() -> void:
	_body(Color(0.45, 0.4, 0.42), Color(0.22, 0.14, 0.22), Color(0.1, 0.06, 0.12), Color(1, 0.8, 0.1), Color(0.6, 0.55, 0.58))
	var y := _y(0.0)
	# Warnstreifen an den Kanten
	for ex in [stage_l, stage_r - 120.0]:
		for k in 6:
			_poly([Vector2(ex + k * 20.0, y + 30), Vector2(ex + k * 20.0 + 12, y + 30), Vector2(ex + k * 20.0 + 2, y + 58), Vector2(ex + k * 20.0 - 10, y + 58)], Color(1, 0.8, 0.1) if k % 2 == 0 else Color(0.08, 0.06, 0.1))
	# Fenster der Fassade
	for row in 2:
		for i in 10:
			var wx := stage_l + 120.0 + i * (half * 2.0 - 240.0) / 9.0
			FD.rect(self, Rect2(wx - 22, y + 80 + row * 56, 44, 34), Color(1, 0.8, 0.45, 0.55) if (i + row) % 3 != 0 else Color(0.12, 0.1, 0.18))


func _draw_plats() -> void:
	for p in plats:
		match stage:
			"strasse":
				_plat(p, Color(0.25, 0.22, 0.28), Color(0.5, 0.48, 0.55), "awning")
			"dach":
				_plat(p, Color(0.55, 0.55, 0.6), Color(0.85, 0.85, 0.9), "gondola")
			_:
				_plat(p, Color(0.3, 0.3, 0.4), Color(1, 0.7, 0.2), "truss")
