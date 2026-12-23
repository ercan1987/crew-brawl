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
var quiet := false           # Vorschau: keine Geräusche
var calm := false            # ruhige Variante: bewegliche Ebenen stehen still
var plat_node: Node2D        # Plattformen eigener Knoten (die Bühne selbst wird nur einmal gezeichnet)
var glow_node: Node2D        # additive Leuchtakzente

var stage_l: float:
	get: return cx - half
var stage_r: float:
	get: return cx + half


func setup(name: String, center: float) -> void:
	stage = name
	cx = center
	plats = []
	match name:
		"studio":
			# Schlachtfeld-Prinzip + Kamerakran, der im Kreis über die Bühne schwenkt
			half = 760.0
			plats = [_p(-500, -150, 260), _p(150, 500, 260), _p(-170, 170, 500),
				_p(-110, 110, 0, {"mode": "circle", "cx": 0.0, "ch": 560.0, "r": 330.0, "spd": 0.06, "ph": 0.0, "arc": [0.2, 0.8]})]
		"strasse":
			# zwei Markisen, Balkon oben, alle 18 s fährt ein Bus mit begehbarem Dach durch
			half = 860.0
			plats = [_p(-640, -300, 290), _p(300, 640, 290), _p(-130, 130, 520),
				_p(-260, 260, 210, {"mode": "shuttle", "period": 18.0, "stay": 6.0, "travel": 2.6, "far": 2600.0})]
		"dach":
			# Dachterrasse: Gondel fährt hoch und runter, Lastenhaken pendelt quer
			half = 700.0
			plats = [_p(-560, -330, 250), _p(330, 560, 250),
				_p(-150, 150, 330, {"mode": "v", "amp": 190.0, "spd": 0.12}),
				_p(-90, 90, 620, {"mode": "h", "amp": 520.0, "spd": 0.09})]
		"rhein":
			# Kaimauer, Anleger, Schiff fährt hin und her, Boje schaukelt
			half = 780.0
			plats = [_p(-600, -300, 240), _p(120, 500, 280, {"mode": "h", "amp": 280.0, "spd": 0.08}),
				_p(-80, 80, 470, {"mode": "v", "amp": 40.0, "spd": 0.35})]
		"karneval":
			# Wagen fährt, zwei Tribünen, Balkon, Konfettikanone
			half = 820.0
			plats = [_p(-760, -500, 220), _p(500, 760, 220), _p(-120, 120, 500),
				_p(-200, 200, 300, {"mode": "h", "amp": 440.0, "spd": 0.07})]
		"server":
			# Gitterböden, ein Lastenaufzug fährt rauf und runter
			half = 760.0
			plats = [_p(-540, -230, 250), _p(230, 540, 250), _p(-140, 140, 460),
				_p(-640, -480, 120, {"mode": "v", "amp": 260.0, "spd": 0.1, "ph": 0.25}),
				_p(480, 640, 120, {"mode": "v", "amp": 260.0, "spd": 0.1, "ph": 0.75})]
		"buero":
			# Großraumbüro: Schreibtische, Regal, zwei Fahrstühle im Gegentakt
			half = 840.0
			plats = [_p(-600, -380, 170), _p(380, 600, 170), _p(-260, 260, 330), _p(-560, -360, 520), _p(360, 560, 520),
				_p(-820, -660, 250, {"mode": "v", "amp": 230.0, "spd": 0.11}),
				_p(660, 820, 250, {"mode": "v", "amp": 230.0, "spd": 0.11, "ph": 0.5})]
		"rheinturm":
			# Turmspitze: kleine Bühne, drei Plattformen kreisen um die Mitte
			half = 560.0
			plats = [_p(-100, 100, 0, {"mode": "circle", "cx": 0.0, "ch": 330.0, "r": 260.0, "spd": 0.07, "ph": 0.0}),
				_p(-100, 100, 0, {"mode": "circle", "cx": 0.0, "ch": 330.0, "r": 260.0, "spd": 0.07, "ph": 1.0 / 3.0}),
				_p(-100, 100, 0, {"mode": "circle", "cx": 0.0, "ch": 330.0, "r": 260.0, "spd": 0.07, "ph": 2.0 / 3.0})]
		"kirmes":
			# Riesenrad: sechs Gondeln als Plattformen, dazu zwei Buden
			half = 800.0
			for i in 6:
				plats.append(_p(-75, 75, 0, {"mode": "circle", "cx": 0.0, "ch": 470.0, "r": 330.0, "spd": 0.045, "ph": i / 6.0, "hang": true}))
			plats.append(_p(-760, -560, 200))
			plats.append(_p(560, 760, 200))
		"ubahn":
			# U-Bahnsteig: alle 16 s hält ein Zug, dessen Dach man betreten kann
			half = 900.0
			plats = [_p(-700, -460, 300), _p(460, 700, 300),
				_p(-620, 620, 230, {"mode": "shuttle", "period": 16.0, "stay": 7.0, "travel": 2.4, "far": 3400.0, "dir": -1})]
		"stadion":
			# Stadion: Torlatte, Werbebanden, schwebende Anzeigetafel
			half = 900.0
			plats = [_p(-760, -560, 240), _p(560, 760, 240), _p(-200, 200, 380, {"mode": "v", "amp": 120.0, "spd": 0.08}),
				_p(-480, -330, 520), _p(330, 480, 520)]
		"medienhafen":
			# Medienhafen: Kran hebt einen Container auf festen Wegen umher
			half = 760.0
			plats = [_p(-560, -260, 240), _p(260, 560, 240),
				_p(-150, 150, 300, {"mode": "path", "speed": 220.0, "pts": [[-480.0, 470.0, 1.5], [480.0, 470.0, 0.5], [480.0, 260.0, 1.5], [0.0, 120.0, 1.0], [-480.0, 260.0, 0.5]]})]
		"weihnachtsmarkt":
			# Buden mit Schneedächern auf vielen Höhen, Karussell-Dach dreht im Kreis
			half = 880.0
			plats = [_p(-820, -620, 180), _p(-520, -320, 300), _p(320, 520, 300), _p(620, 820, 180),
				_p(-120, 120, 520), _p(-90, 90, 0, {"mode": "circle", "cx": 0.0, "ch": 300.0, "r": 150.0, "spd": 0.12, "ph": 0.0, "flat": 0.25})]
		"brauerei":
			# Brauhaus: Fässer gestapelt, Sudkessel-Laufsteg, Lastenseil mit Fass
			half = 780.0
			plats = [_p(-700, -520, 140), _p(-640, -460, 280), _p(460, 700, 160), _p(-200, 200, 430),
				_p(-80, 80, 260, {"mode": "path", "speed": 180.0, "pts": [[-380.0, 260.0, 1.0], [380.0, 260.0, 1.0]]})]
		"flughafen":
			# Vorfeld: Gepäckband-Plattformen laufen, Treppenwagen, Flugzeugflügel
			half = 900.0
			plats = [_p(-180, 180, 330, {"mode": "h", "amp": 320.0, "spd": 0.1}),
				_p(-820, -560, 220), _p(560, 820, 220),
				_p(-420, 420, 560, {"mode": "blink", "on": 9.0, "off": 5.0})]
		"japantag":
			# Japan-Tag am Rhein: Tor-Balken, schwebende Laternen steigen und sinken
			half = 760.0
			plats = [_p(-300, 300, 470),
				_p(-640, -480, 200, {"mode": "v", "amp": 120.0, "spd": 0.14}),
				_p(480, 640, 200, {"mode": "v", "amp": 120.0, "spd": 0.14, "ph": 0.5}),
				_p(-420, -280, 300, {"mode": "v", "amp": 90.0, "spd": 0.18, "ph": 0.25}),
				_p(280, 420, 300, {"mode": "v", "amp": 90.0, "spd": 0.18, "ph": 0.75})]
		"baustelle":
			# Baustelle: Gerüst mit drei Etagen links, Kranhaken pendelt, Bagger-Schaufel
			half = 860.0
			plats = [_p(-820, -560, 170), _p(-820, -560, 340), _p(-820, -560, 510),
				_p(320, 600, 260),
				_p(-110, 110, 0, {"mode": "swing", "cx": 150.0, "ch": 900.0, "r": 520.0, "amp": 0.62, "spd": 0.1})]
		"eishalle":
			# Eishalle: Videowürfel hängt über der Mitte, Banden, Spielerbänke
			half = 920.0
			plats = [_p(-780, -560, 180), _p(560, 780, 180),
				_p(-170, 170, 420, {"mode": "v", "amp": 60.0, "spd": 0.2}),
				_p(-460, -300, 280, {"mode": "blink", "on": 7.0, "off": 3.0, "ph": 0.0}),
				_p(300, 460, 280, {"mode": "blink", "on": 7.0, "off": 3.0, "ph": 5.0})]
		"retro":
			# Pixel-Welt: Blöcke, die im Takt erscheinen, und ein fahrender Block
			half = 680.0
			plats = [_p(-560, -400, 220, {"mode": "blink", "on": 4.0, "off": 2.0, "ph": 0.0}),
				_p(400, 560, 220, {"mode": "blink", "on": 4.0, "off": 2.0, "ph": 3.0}),
				_p(-260, -100, 380, {"mode": "blink", "on": 4.0, "off": 2.0, "ph": 1.5}),
				_p(100, 260, 380, {"mode": "blink", "on": 4.0, "off": 2.0, "ph": 4.5}),
				_p(-80, 80, 560, {"mode": "h", "amp": 420.0, "spd": 0.12})]
		"wald":
			# Grafenberger Wald: Baumstümpfe, Äste in vielen Höhen, ein Floß-Ast schwankt
			half = 820.0
			plats = [_p(-760, -560, 160), _p(-520, -300, 330), _p(300, 520, 330), _p(560, 760, 160),
				_p(-150, 150, 520, {"mode": "v", "amp": 30.0, "spd": 0.25}), _p(-60, 60, 690)]
		_:
			half = 760.0
	blast.l = stage_l - 1550.0
	blast.r = stage_r + 1550.0
	if glow_node == null:
		glow_node = Node2D.new()
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		glow_node.material = m
		glow_node.draw.connect(_draw_glow)
		add_child(glow_node)
	if plat_node == null:
		plat_node = Node2D.new()
		plat_node.draw.connect(_draw_plats)
		add_child(plat_node)
	queue_redraw()
	plat_node.queue_redraw()
	glow_node.queue_redraw()


func _p(a: float, b: float, h: float, mv := {}) -> Dictionary:
	var p := {"x0": cx + a, "x1": cx + b, "h": h, "move_amp": 0.0, "move_spd": 0.0, "base_x0": cx + a, "base_x1": cx + b, "base_h": h,
		"dx": 0.0, "dh": 0.0, "active": true, "warn": false, "mv": mv}
	if str(mv.get("mode", "")) == "h":
		p.move_amp = float(mv.get("amp", 200.0))
		p.move_spd = float(mv.get("spd", 0.1))
	_move(p, 0.0)
	p.dx = 0.0
	p.dh = 0.0
	return p


## Bewegung einer Plattform zur Zeit tt (alle Arten: quer, hoch/runter, Kreis, Pendel, Pfad, Zug, Blinken)
func _move(p: Dictionary, tt: float) -> void:
	var mv: Dictionary = p.mv
	var w: float = p.base_x1 - p.base_x0
	var mid: float = (p.base_x0 + p.base_x1) * 0.5
	var nx := mid
	var nh: float = p.base_h
	var act := true
	var warn := false
	match str(mv.get("mode", "")):
		"h":
			nx = mid + sin(tt * TAU * float(mv.spd) + TAU * float(mv.get("ph", 0.0))) * float(mv.amp)
		"v":
			nh = p.base_h + sin(tt * TAU * float(mv.spd) + TAU * float(mv.get("ph", 0.0))) * float(mv.amp)
		"circle":
			var a := TAU * (float(mv.get("ph", 0.0)) + tt * float(mv.spd))
			var fl := float(mv.get("flat", 1.0))
			nx = cx + float(mv.get("cx", 0.0)) + cos(a) * float(mv.r)
			nh = float(mv.get("ch", 300.0)) + sin(a) * float(mv.r) * fl
		"swing":
			var a2 := sin(tt * TAU * float(mv.spd)) * float(mv.amp)
			nx = cx + float(mv.get("cx", 0.0)) + sin(a2) * float(mv.r)
			nh = float(mv.get("ch", 800.0)) - cos(a2) * float(mv.r)
		"path":
			var pts: Array = mv.pts
			var spd := float(mv.get("speed", 200.0))
			var segs := []
			var total := 0.0
			for i in pts.size():
				var a3: Array = pts[i]
				var b3: Array = pts[(i + 1) % pts.size()]
				var d := Vector2(float(b3[0]) - float(a3[0]), float(b3[1]) - float(a3[1])).length()
				var dur := d / spd
				segs.append([a3, b3, float(a3[2]) if a3.size() > 2 else 0.0, dur])
				total += (float(a3[2]) if a3.size() > 2 else 0.0) + dur
			var u := fmod(tt, total)
			for sgm in segs:
				var wait: float = sgm[2]
				var dur2: float = sgm[3]
				var a4: Array = sgm[0]
				var b4: Array = sgm[1]
				if u < wait:
					nx = cx + float(a4[0])
					nh = float(a4[1])
					break
				u -= wait
				if u < dur2:
					var k := smoothstep(0.0, 1.0, u / dur2)
					nx = cx + lerpf(float(a4[0]), float(b4[0]), k)
					nh = lerpf(float(a4[1]), float(b4[1]), k)
					break
				u -= dur2
		"shuttle":
			# Zug/Bus: kommt herein, hält, fährt weiter; außerhalb nicht begehbar
			var per := float(mv.get("period", 16.0))
			var stay := float(mv.get("stay", 6.0))
			var trv := float(mv.get("travel", 2.5))
			var far := float(mv.get("far", 3000.0))
			var dir := float(mv.get("dir", 1))
			var u2 := fmod(tt + float(mv.get("ph", 0.0)), per)
			if u2 < trv:
				var k2 := 1.0 - u2 / trv
				nx = mid - dir * far * k2 * k2
			elif u2 < trv + stay:
				nx = mid
			elif u2 < trv * 2.0 + stay:
				var k3 := (u2 - trv - stay) / trv
				nx = mid + dir * far * k3 * k3
			else:
				nx = mid + dir * far * 3.0
			# begehbar nur beim Einfahren (kurz vorm Halt) und während des Halts;
			# vor der Abfahrt hupt der Zug und warnt, bei der Abfahrt fällt man vom Dach
			act = u2 >= trv * 0.8 and u2 < trv + stay
			warn = u2 >= trv + stay - 1.6 and u2 < trv + stay
			if warn and not bool(p.get("honk", false)):
				p.honk = true
				if not calm and not quiet:
					Game.play_sfx("horn", -4.0)
			elif not warn:
				p.honk = false
		"blink":
			var on := float(mv.get("on", 5.0))
			var off := float(mv.get("off", 3.0))
			var u5 := fmod(tt + float(mv.get("ph", 0.0)), on + off)
			act = u5 < on
			warn = act and u5 > on - 1.2
	p.x0 = nx - w * 0.5
	p.x1 = nx + w * 0.5
	p.h = nh
	p.active = act
	p.warn = warn


## Aktuelle Mitte einer Plattform
func plat_mid(p: Dictionary) -> Vector2:
	return Vector2((float(p.x0) + float(p.x1)) * 0.5, float(p.h))


## Ruhige Variante: jede bewegliche Ebene an einer guten Stelle einfrieren
func freeze() -> void:
	calm = true
	for p in plats:
		var mv: Dictionary = p.mv
		if mv.is_empty():
			continue
		var best := 0.0
		var score := INF
		var mid := plat_mid(p)
		var tt := 0.0
		while tt < 30.0:
			_move(p, tt)
			var m := plat_mid(p)
			var sc := 0.0 if p.active else 1e6
			if str(mv.get("mode", "")) == "shuttle":
				sc += absf(m.x - cx)
			elif str(mv.get("mode", "")) in ["circle", "swing"]:
				sc += absf(m.y - 380.0) * 0.5 + absf(m.x - cx) * 0.05
			if sc < score:
				score = sc
				best = tt
			tt += 0.25
		_move(p, best)
		p.active = true
		p.warn = false
		p.dx = 0.0
		p.dh = 0.0
		p.fmv = mv
		p.mv = {}
	if plat_node:
		plat_node.queue_redraw()


func _process(delta: float) -> void:
	var ar = get_parent()
	if ar and ar.get("hitstop") != null and ar.hitstop > 0.0:
		for p in plats:
			p.dx = 0.0
		return
	t += delta
	var moved := false
	for p in plats:
		if not (p.mv as Dictionary).is_empty():
			var ox: float = p.x0
			var oh: float = p.h
			_move(p, t)
			p.dx = p.x0 - ox
			p.dh = p.h - oh
			moved = true
	if moved:
		plat_node.queue_redraw()
	if stage in ["studio", "server", "karneval"]:
		glow_node.queue_redraw()


## Oberfläche, auf der man bei x landen kann, wenn man von z_old auf z_new fällt.
## Rückgabe: [Plattform-Index (-1 = Hauptbühne), Höhe] oder [] wenn keine.
func landing(x: float, z_old: float, z_new: float, through: bool) -> Array:
	var best := []
	if x >= stage_l and x <= stage_r and z_old >= -2.0 and z_new <= 0.0:
		best = [-1, 0.0]
	if not through:
		for i in plats.size():
			var p: Dictionary = plats[i]
			if not p.active:
				continue
			var top: float = p.h
			var prev: float = p.h - float(p.get("dh", 0.0))
			if x >= p.x0 and x <= p.x1 and z_old >= minf(top, prev) - 4.0 and z_new <= top:
				if best.is_empty() or p.h > best[1]:
					best = [i, p.h]
	return best


## Steht man noch auf der Fläche? (für Laufen über die Kante)
func supports(plat: int, x: float) -> bool:
	if plat == -1:
		return x >= stage_l and x <= stage_r
	if plat >= 0 and plat < plats.size():
		var p: Dictionary = plats[plat]
		return p.active and x >= p.x0 - 4.0 and x <= p.x1 + 4.0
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
		if p.active and x >= p.x0 and x <= p.x1 and z >= p.h - 1.0 and p.h > h:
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
		"rhein":
			_draw_rhein()
		"karneval":
			_draw_karneval()
		"server":
			_draw_server()
		_:
			_draw_generic()


func _poly(pts: Array, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array(pts), col)


func _gpoly(ci: CanvasItem, pts: Array, cols: Array) -> void:
	ci.draw_polygon(PackedVector2Array(pts), PackedColorArray(cols))


const INK := Color(0.03, 0.02, 0.06)


## Hauptbühne als schwebende Insel mit Volumen: beleuchtete Oberseite, Fase vorne, schattierte Flanken
func _body(top_col: Color, side_col: Color, under_col: Color, edge_col: Color, rim: Color) -> void:
	var l := stage_l
	var r := stage_r
	var y := _y(0.0)
	var th := thick
	# Bodenschatten / Umgebungsverdeckung unter der Insel
	FD.glow_e(self, Vector2(cx, y + th * 0.85), Vector2(half * 0.95, th * 0.55), Color(0, 0, 0, 0.55))
	# Silhouette (Kontur)
	var out := [Vector2(l - 30, y + 20), Vector2(r + 30, y + 20), Vector2(r + 6, y + th * 0.42), Vector2(r - 70, y + th * 0.72),
		Vector2(r - 230, y + th + 6), Vector2(l + 230, y + th + 6), Vector2(l + 70, y + th * 0.72), Vector2(l - 6, y + th * 0.42)]
	_poly(out, INK)
	# Körper: drei Flächen (linke Flanke, Front, rechte Flanke) für Plastizität
	var hi := side_col.lightened(0.12)
	var lo := under_col
	var fl := [Vector2(l - 20, y + 26), Vector2(l + 90, y + 26), Vector2(l + 250, y + th - 4), Vector2(l + 232, y + th - 2), Vector2(l + 76, y + th * 0.71), Vector2(l + 2, y + th * 0.42)]
	_gpoly(self, fl, [side_col.darkened(0.25), side_col.darkened(0.2), lo.darkened(0.2), lo.darkened(0.3), lo.darkened(0.25), side_col.darkened(0.35)])
	var fr := [Vector2(r - 90, y + 26), Vector2(r + 20, y + 26), Vector2(r - 2, y + th * 0.42), Vector2(r - 76, y + th * 0.71), Vector2(r - 232, y + th - 2), Vector2(r - 250, y + th - 4)]
	_gpoly(self, fr, [side_col.darkened(0.3), side_col.darkened(0.42), side_col.darkened(0.5), lo.darkened(0.45), lo.darkened(0.5), lo.darkened(0.4)])
	var fm := [Vector2(l + 90, y + 26), Vector2(r - 90, y + 26), Vector2(r - 250, y + th - 4), Vector2(l + 250, y + th - 4)]
	_gpoly(self, fm, [hi, hi.darkened(0.08), lo, lo.lightened(0.04)])
	# Kanten zwischen den Flächen
	FD.line(self, Vector2(l + 90, y + 28), Vector2(l + 250, y + th - 6), Color(1, 1, 1, 0.08), 3.0)
	FD.line(self, Vector2(r - 90, y + 28), Vector2(r - 250, y + th - 6), Color(0, 0, 0, 0.25), 3.0)
	# Oberseite mit Perspektive (hinten dunkler, vorne heller) + Fase
	_poly([Vector2(l - 26, y - 6), Vector2(r + 26, y - 6), Vector2(r + 34, y + 30), Vector2(l - 34, y + 30)], INK)
	_gpoly(self, [Vector2(l - 18, y - 1), Vector2(r + 18, y - 1), Vector2(r + 22, y + 12), Vector2(l - 22, y + 12)],
		[top_col.darkened(0.12), top_col.darkened(0.12), top_col.lightened(0.1), top_col.lightened(0.1)])
	_gpoly(self, [Vector2(l - 22, y + 12), Vector2(r + 22, y + 12), Vector2(r + 26, y + 26), Vector2(l - 26, y + 26)],
		[side_col.lightened(0.05), side_col.darkened(0.15), side_col.darkened(0.35), side_col.darkened(0.15)])
	# Glanzkante + Lichtreflexe
	FD.rect(self, Rect2(l - 20, y - 2, r - l + 40, 4), rim)
	FD.rect(self, Rect2(l - 20, y + 11, r - l + 40, 2), Color(1, 1, 1, 0.22))
	FD.fade(self, Rect2(l - 18, y + 2, r - l + 36, 10), Color(1, 1, 1, 0.08))
	# Kanten zum Festhalten
	for ex in [l, r]:
		var sgn := -1.0 if ex == l else 1.0
		var c := Vector2(ex + sgn * 14.0, y + 12)
		FD.circle(self, c, 15.0, INK)
		FD.sdisc(self, c, 11.0, edge_col)
		FD.circle(self, c + Vector2(-3, -4), 3.5, Color(1, 1, 1, 0.7))


func _plat(p: Dictionary, col: Color, rim: Color, deco := "") -> void:
	var ci: Node2D = plat_node
	var y := _y(p.h)
	var x0: float = p.x0
	var x1: float = p.x1
	var w := x1 - x0
	# weicher Schatten darunter, damit die Plattform vor jedem Hintergrund lesbar ist
	FD.glow_e(ci, Vector2((x0 + x1) * 0.5, y + 30), Vector2(w * 0.62, 46), Color(0, 0, 0, 0.5))
	match deco:
		"gondola":
			FD.line(ci, Vector2(x0 + 20, y), Vector2(x0 + 20, y - 900), INK, 5.0)
			FD.line(ci, Vector2(x1 - 20, y), Vector2(x1 - 20, y - 900), INK, 5.0)
			FD.line(ci, Vector2(x0 + 20, y), Vector2(x0 + 20, y - 900), Color(0.45, 0.45, 0.5), 2.0)
			FD.line(ci, Vector2(x1 - 20, y), Vector2(x1 - 20, y - 900), Color(0.45, 0.45, 0.5), 2.0)
	FD.rect(ci, Rect2(x0 - 7, y - 6, w + 14, 32), INK)
	_gpoly(ci, [Vector2(x0, y), Vector2(x1, y), Vector2(x1, y + 9), Vector2(x0, y + 9)], [col.darkened(0.08), col.darkened(0.08), col.lightened(0.14), col.lightened(0.14)])
	_gpoly(ci, [Vector2(x0, y + 9), Vector2(x1, y + 9), Vector2(x1, y + 22), Vector2(x0, y + 22)], [col.darkened(0.1), col.darkened(0.25), col.darkened(0.5), col.darkened(0.35)])
	FD.rect(ci, Rect2(x0 - 3, y - 2, w + 6, 4), rim)
	FD.rect(ci, Rect2(x0 + 6, y + 9, w - 12, 2), Color(1, 1, 1, 0.25))
	match deco:
		"truss":
			var tc := Color(0.32, 0.32, 0.4)
			FD.rect(ci, Rect2(x0 + 4, y + 20, w - 8, 26), INK)
			var x := x0 + 16.0
			while x < x1 - 10.0:
				FD.line(ci, Vector2(x, y + 24), Vector2(x + 14, y + 42), tc, 4.0)
				FD.line(ci, Vector2(x + 28, y + 24), Vector2(x + 14, y + 42), tc, 4.0)
				x += 28.0
			FD.sline(ci, Vector2(x0 + 6, y + 44), Vector2(x1 - 6, y + 44), tc.lightened(0.2), 6.0)
			FD.sline(ci, Vector2(x0 + 6, y + 23), Vector2(x1 - 6, y + 23), tc.lightened(0.2), 5.0)
		"awning":
			var n := int(w / 40.0)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x0 - 4, y + 18), Vector2(x0 + n * 40.0 + 4, y + 18), Vector2(x0 + n * 40.0 - 2, y + 52), Vector2(x0 + 2, y + 52)]), INK)
			for i in n:
				var c := Color(0.85, 0.2, 0.25) if i % 2 == 0 else Color(0.95, 0.93, 0.88)
				_gpoly(ci, [Vector2(x0 + i * 40.0, y + 20), Vector2(x0 + (i + 1) * 40.0, y + 20), Vector2(x0 + (i + 1) * 40.0 - 6, y + 48), Vector2(x0 + i * 40.0 + 6, y + 48)],
					[c.lightened(0.1), c.lightened(0.1), c.darkened(0.3), c.darkened(0.3)])
				FD.circle(ci, Vector2(x0 + i * 40.0 + 20, y + 49), 14.0, Color(c.darkened(0.3), 1.0))
		"boat":
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x0 - 30, y + 18), Vector2(x1 + 50, y + 18), Vector2(x1 + 10, y + 70), Vector2(x0 + 10, y + 70)]), INK)
			_gpoly(ci, [Vector2(x0 - 24, y + 22), Vector2(x1 + 42, y + 22), Vector2(x1 + 6, y + 66), Vector2(x0 + 14, y + 66)], [Color(0.95, 0.95, 1), Color(0.95, 0.95, 1), Color(0.6, 0.62, 0.7), Color(0.6, 0.62, 0.7)])
			FD.rect(ci, Rect2(x0 - 10, y + 48, w + 40, 8), Color(0.15, 0.3, 0.65))
			for k in int(w / 46.0):
				FD.circle(ci, Vector2(x0 + 24 + k * 46.0, y + 36), 7.0, Color(0.3, 0.45, 0.7))
			Game.text(ci, Vector2(x0, y + 46), "MS RHEINPERLE", 14, Color(0.15, 0.2, 0.4), HORIZONTAL_ALIGNMENT_CENTER, w, 0)
		"pier":
			for k in int(w / 70.0) + 1:
				var px: float = minf(x0 + 20 + k * 70.0, x1 - 20)
				FD.rect(ci, Rect2(px - 8, y + 20, 16, 180), INK)
				FD.rect(ci, Rect2(px - 5, y + 20, 10, 180), Color(0.4, 0.28, 0.18))
		"float":
			# Karnevalswagen
			ci.draw_colored_polygon(PackedVector2Array([Vector2(x0 - 10, y + 18), Vector2(x1 + 10, y + 18), Vector2(x1 - 10, y + 90), Vector2(x0 + 10, y + 90)]), INK)
			for k in 6:
				var c: Color = [Color(0.9, 0.2, 0.25), Color(1, 0.8, 0.2), Color(0.2, 0.6, 0.95)][k % 3]
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x0 - 4 + k * (w + 8) / 6.0, y + 22), Vector2(x0 - 4 + (k + 1) * (w + 8) / 6.0, y + 22), Vector2(x0 + 4 + (k + 1) * (w - 8) / 6.0, y + 86), Vector2(x0 + 4 + k * (w - 8) / 6.0, y + 86)]), c)
			for side: float in [x0 + 30, x1 - 30]:
				FD.circle(ci, Vector2(side, y + 96), 20.0, INK)
				FD.sdisc(ci, Vector2(side, y + 96), 15.0, Color(0.3, 0.3, 0.35))
			Game.text(ci, Vector2(x0, y + 62), "HELAU!", 26, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, w, 6, INK)
		"stand":
			FD.rect(ci, Rect2(x0 + 10, y + 20, 10, 190), INK)
			FD.rect(ci, Rect2(x1 - 20, y + 20, 10, 190), INK)
			for k in 4:
				FD.line(ci, Vector2(x0 + 15, y + 30 + k * 45), Vector2(x1 - 15, y + 52 + k * 45), Color(0.4, 0.35, 0.5), 4.0)
		"grate":
			FD.rect(ci, Rect2(x0 + 6, y + 20, w - 12, 14), INK)
			var gx := x0 + 10.0
			while gx < x1 - 10.0:
				FD.line(ci, Vector2(gx, y + 22), Vector2(gx, y + 32), Color(0.45, 0.5, 0.58), 2.0)
				gx += 12.0
			FD.rect(ci, Rect2(x0 + 30, y + 34, 10, 120), INK)
			FD.rect(ci, Rect2(x1 - 40, y + 34, 10, 120), INK)
		"gondola":
			FD.rect(ci, Rect2(x0 - 3, y + 16, w + 6, 40), INK)
			_gpoly(ci, [Vector2(x0, y + 19), Vector2(x1, y + 19), Vector2(x1, y + 53), Vector2(x0, y + 53)], [Color(0.85, 0.86, 0.9), Color(0.85, 0.86, 0.9), Color(0.5, 0.5, 0.58), Color(0.5, 0.5, 0.58)])
			FD.rect(ci, Rect2(x0 + 8, y + 25, w - 16, 10), Color(1, 0.75, 0.15))
			Game.text(ci, Vector2(x0, y + 53), "FENSTERPUTZ GMBH", 18, Color(0.1, 0.1, 0.15), HORIZONTAL_ALIGNMENT_CENTER, w, 0)


func _draw_studio() -> void:
	_body(Color(0.34, 0.3, 0.55), Color(0.2, 0.17, 0.36), Color(0.05, 0.04, 0.12), Color(1, 0.75, 0.2), Color(1, 0.78, 0.3))
	var y := _y(0.0)
	# Metallplatten mit Nieten auf der Front
	for i in 6:
		var px := stage_l + 250.0 + i * (half * 2.0 - 500.0) / 5.0
		FD.circle(self, Vector2(px, y + 60), 4.0, Color(1, 1, 1, 0.18))
		FD.circle(self, Vector2(px, y + 150), 4.0, Color(1, 1, 1, 0.12))
	FD.rect(self, Rect2(stage_l + 100, y + 38, half * 2.0 - 200, 14), INK)
	Game.text(self, Vector2(stage_l, y + 130), "CREW BRAWL", 64, Color(1, 0.82, 0.3, 0.7), HORIZONTAL_ALIGNMENT_CENTER, half * 2.0, 10, INK)


func _draw_strasse() -> void:
	_body(Color(0.46, 0.44, 0.5), Color(0.42, 0.24, 0.22), Color(0.12, 0.06, 0.08), Color(0.95, 0.95, 0.95), Color(0.75, 0.73, 0.8))
	var y := _y(0.0)
	var x := stage_l + 60.0
	while x < stage_r - 60.0:
		FD.rect(self, Rect2(x, y + 3, 60, 6), Color(0.95, 0.88, 0.5, 0.8))
		x += 130.0
	# Ziegel in der Front
	for row in 5:
		var yy := y + 44.0 + row * 30.0
		var off := 0.0 if row % 2 == 0 else 35.0
		var bx := stage_l + 150.0 + row * 28.0 + off
		while bx < stage_r - 150.0 - row * 28.0:
			FD.line(self, Vector2(bx, yy), Vector2(bx, yy + 26), Color(0, 0, 0, 0.18), 2.0)
			bx += 70.0
		FD.line(self, Vector2(stage_l + 120.0 + row * 28.0, yy + 27), Vector2(stage_r - 120.0 - row * 28.0, yy + 27), Color(0, 0, 0, 0.2), 2.0)
	# Gully-Deckel
	FD.ellipse(self, Vector2(cx, y + 5), Vector2(64, 7), INK)
	FD.ellipse(self, Vector2(cx, y + 5), Vector2(58, 5), Color(0.25, 0.25, 0.3))


func _draw_dach() -> void:
	_body(Color(0.5, 0.45, 0.48), Color(0.36, 0.22, 0.3), Color(0.1, 0.05, 0.12), Color(1, 0.8, 0.1), Color(0.8, 0.74, 0.78))
	var y := _y(0.0)
	# Warnstreifen an den Kanten
	for ex in [stage_l, stage_r - 120.0]:
		for k in 6:
			_poly([Vector2(ex + k * 20.0, y + 14), Vector2(ex + k * 20.0 + 12, y + 14), Vector2(ex + k * 20.0 + 9, y + 25), Vector2(ex + k * 20.0 - 3, y + 25)], Color(1, 0.8, 0.1) if k % 2 == 0 else INK)
	# Fenster der Fassade
	for row in 2:
		for i in 8:
			var wx := stage_l + 290.0 + i * (half * 2.0 - 580.0) / 7.0
			var lit := (i + row) % 3 != 0
			FD.rect(self, Rect2(wx - 25, y + 62 + row * 58, 50, 40), INK)
			if lit:
				FD.vgrad(self, Rect2(wx - 21, y + 66 + row * 58, 42, 32), Color(1, 0.92, 0.6), Color(1, 0.62, 0.3))
			else:
				FD.vgrad(self, Rect2(wx - 21, y + 66 + row * 58, 42, 32), Color(0.3, 0.3, 0.45), Color(0.12, 0.1, 0.18))
				FD.line(self, Vector2(wx - 14, y + 92 + row * 58), Vector2(wx + 2, y + 70 + row * 58), Color(1, 1, 1, 0.25), 3.0)


func _draw_rhein() -> void:
	_body(Color(0.72, 0.68, 0.62), Color(0.5, 0.42, 0.38), Color(0.18, 0.14, 0.2), Color(0.85, 0.85, 0.9), Color(0.9, 0.86, 0.8))
	var y := _y(0.0)
	# Quader der Kaimauer
	for row in 5:
		var yy := y + 44.0 + row * 34.0
		var off := 0.0 if row % 2 == 0 else 45.0
		var bx := stage_l + 140.0 + row * 28.0 + off
		while bx < stage_r - 140.0 - row * 28.0:
			FD.line(self, Vector2(bx, yy), Vector2(bx, yy + 30), Color(0, 0, 0, 0.2), 2.0)
			bx += 90.0
		FD.line(self, Vector2(stage_l + 120.0 + row * 28.0, yy + 31), Vector2(stage_r - 120.0 - row * 28.0, yy + 31), Color(0, 0, 0, 0.22), 2.0)
	# Poller und Rettungsring
	for px: float in [stage_l + 60.0, stage_r - 60.0]:
		FD.rect(self, Rect2(px - 14, y - 26, 28, 26), INK)
		FD.rect(self, Rect2(px - 10, y - 22, 20, 22), Color(0.25, 0.25, 0.3))
	FD.circle(self, Vector2(cx + 300, y + 110), 30.0, INK)
	FD.circle(self, Vector2(cx + 300, y + 110), 25.0, Color(1, 0.45, 0.2))
	FD.circle(self, Vector2(cx + 300, y + 110), 12.0, Color(0.45, 0.38, 0.35))


func _draw_karneval() -> void:
	_body(Color(0.52, 0.48, 0.5), Color(0.45, 0.2, 0.28), Color(0.14, 0.06, 0.12), Color(1, 0.85, 0.2), Color(0.85, 0.8, 0.85))
	var y := _y(0.0)
	# Kopfsteinpflaster
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for k in 90:
		var px := stage_l + 20.0 + r.randf() * (half * 2.0 - 40.0)
		FD.ellipse(self, Vector2(px, y + 4 + r.randf() * 6.0), Vector2(14, 3), Color(0, 0, 0, 0.18))
	# bunte Girlande an der Front
	var cols := [Color(0.9, 0.2, 0.25), Color(1, 0.8, 0.2), Color(0.2, 0.6, 0.95), Color(0.3, 0.8, 0.4)]
	var gx := stage_l + 110.0
	var i := 0
	while gx < stage_r - 110.0:
		draw_colored_polygon(PackedVector2Array([Vector2(gx, y + 40), Vector2(gx + 34, y + 40), Vector2(gx + 17, y + 76)]), cols[i % cols.size()])
		gx += 40.0
		i += 1
	Game.text(self, Vector2(stage_l, y + 150), "ALAAF? HELAU!", 52, Color(1, 0.85, 0.3, 0.75), HORIZONTAL_ALIGNMENT_CENTER, half * 2.0, 10, INK)


## Neue Arenen im 2D-Notmodus: Farben aus der Arena-Auswahl, Name auf der Front
func _draw_generic() -> void:
	var tc: Array = load("res://scripts/stage_select.gd").TINT.get(stage, [Color(0.4, 0.4, 0.5), Color(0.2, 0.2, 0.3)])
	var a: Color = tc[0]
	var b: Color = tc[1]
	_body(a.lerp(Color(0.5, 0.5, 0.55), 0.35), b.lerp(Color(0.3, 0.3, 0.35), 0.3), b.darkened(0.6), a.lightened(0.2), a.lightened(0.35))
	Game.text(self, Vector2(stage_l, _y(0.0) + 130), str(Game.STAGE_NAMES.get(stage, stage)).to_upper(), 52, Color(a.lightened(0.3), 0.75), HORIZONTAL_ALIGNMENT_CENTER, half * 2.0, 10, INK)


func _draw_server() -> void:
	_body(Color(0.36, 0.4, 0.46), Color(0.16, 0.2, 0.26), Color(0.03, 0.05, 0.08), Color(0.4, 0.85, 1.0), Color(0.6, 0.9, 1.0))
	var y := _y(0.0)
	# Bodenplatten mit Lüftungsgittern
	var x := stage_l + 20.0
	while x < stage_r - 60.0:
		FD.line(self, Vector2(x, y + 1), Vector2(x, y + 11), Color(0, 0, 0, 0.3), 2.0)
		x += 120.0
	for k in 4:
		var vx := stage_l + 250.0 + k * (half * 2.0 - 500.0) / 3.0
		FD.rect(self, Rect2(vx - 40, y + 2, 80, 8), Color(0.1, 0.12, 0.16))
	# Rack-Front im Bühnenkörper
	for k in 5:
		var rx := stage_l + 230.0 + k * (half * 2.0 - 460.0) / 5.0
		FD.rect(self, Rect2(rx, y + 40, 150, 120), INK)
		FD.rect(self, Rect2(rx + 4, y + 44, 142, 112), Color(0.1, 0.12, 0.16))
		for row in 5:
			FD.rect(self, Rect2(rx + 10, y + 52 + row * 21, 130, 14), Color(0.05, 0.06, 0.08))


## Leuchtende Akzente (additiv): Kantenlicht, LED-Leiste, Fensterschein
func _draw_glow() -> void:
	var g := glow_node
	if Game.gfx_level == 0:
		return
	var y := _y(0.0)
	var rimc: Color = {"studio": Color(1, 0.6, 0.15), "strasse": Color(0.5, 0.6, 1.0), "dach": Color(1, 0.55, 0.25),
		"rhein": Color(1, 0.65, 0.4), "karneval": Color(1, 0.5, 0.7), "server": Color(0.3, 0.8, 1.0)}.get(stage, Color(1, 0.6, 0.2))
	FD.glow_e(g, Vector2(cx, y), Vector2(half + 60.0, 26.0), Color(rimc, 0.28))
	match stage:
		"studio":
			FD.rect(g, Rect2(stage_l + 104, y + 41, half * 2.0 - 208, 8), Color(0.2, 0.1, 0.3))
			for i in 24:
				var x := stage_l + 120.0 + i * (half * 2.0 - 240.0) / 23.0
				var c := Color.from_hsv(fmod(i / 24.0 + t * 0.15, 1.0), 0.65, 1.0)
				FD.glow(g, Vector2(x, y + 45), 26.0, Color(c, 0.55))
				FD.circle(g, Vector2(x, y + 45), 4.5, c)
			for ex in [stage_l, stage_r]:
				FD.glow(g, Vector2(ex + (-14.0 if ex == stage_l else 14.0), y + 12), 40.0 + sin(t * 4.0) * 6.0, Color(1, 0.7, 0.2, 0.55))
		"dach":
			for row in 2:
				for i in 8:
					if (i + row) % 3 != 0:
						var wx := stage_l + 290.0 + i * (half * 2.0 - 580.0) / 7.0
						FD.glow(g, Vector2(wx, y + 82 + row * 58), 50.0, Color(1, 0.6, 0.25, 0.35))
		"strasse":
			FD.glow_e(g, Vector2(cx, y + 2), Vector2(half * 0.7, 10.0), Color(0.6, 0.7, 1.0, 0.18))
		"server":
			for k in 5:
				var rx := stage_l + 230.0 + k * (half * 2.0 - 460.0) / 5.0
				for row in 5:
					var on := fmod(t * (1.2 + k * 0.3) + row * 0.7 + k, 1.0) < 0.6
					if on:
						FD.rect(g, Rect2(rx + 120, y + 56 + row * 21, 6, 6), Color(0.3, 1, 0.5))
						FD.glow(g, Vector2(rx + 123, y + 59 + row * 21), 12.0, Color(0.3, 1, 0.5, 0.5))
			FD.rect(g, Rect2(stage_l - 18, y + 12, half * 2.0 + 36, 3), Color(0.3, 0.8, 1.0, 0.9))
		"karneval":
			var cols := [Color(0.9, 0.2, 0.25), Color(1, 0.8, 0.2), Color(0.2, 0.6, 0.95), Color(0.3, 0.8, 0.4)]
			for k in 14:
				var lx := stage_l + 60.0 + k * (half * 2.0 - 120.0) / 13.0
				var c: Color = cols[(k + int(t * 3.0)) % cols.size()]
				FD.glow(g, Vector2(lx, y + 30), 22.0, Color(c, 0.6))
				FD.circle(g, Vector2(lx, y + 30), 5.0, c)
		"rhein":
			FD.glow_e(g, Vector2(cx, y + thick + 40), Vector2(half, 40.0), Color(1, 0.6, 0.35, 0.18))


func _draw_plats() -> void:
	for p in plats:
		if not p.active:
			continue
		match stage:
			"strasse":
				_plat(p, Color(0.25, 0.22, 0.28), Color(0.5, 0.48, 0.55), "awning")
			"dach":
				_plat(p, Color(0.55, 0.55, 0.6), Color(0.85, 0.85, 0.9), "gondola")
			"rhein":
				if p.move_amp > 0.0:
					_plat(p, Color(0.92, 0.92, 0.96), Color(1, 1, 1), "boat")
				else:
					_plat(p, Color(0.55, 0.38, 0.25), Color(0.8, 0.6, 0.4), "pier")
			"karneval":
				if p.move_amp > 0.0:
					_plat(p, Color(0.9, 0.2, 0.3), Color(1, 0.85, 0.3), "float")
				else:
					_plat(p, Color(0.35, 0.3, 0.5), Color(0.9, 0.9, 1.0), "stand")
			"server":
				_plat(p, Color(0.3, 0.34, 0.4), Color(0.4, 0.85, 1.0), "grate")
			"studio":
				_plat(p, Color(0.3, 0.3, 0.4), Color(1, 0.7, 0.2), "truss")
			_:
				var tc: Array = load("res://scripts/stage_select.gd").TINT.get(stage, [Color(1, 0.7, 0.2), Color(0.3, 0.3, 0.4)])
				_plat(p, (tc[1] as Color).lerp(Color(0.4, 0.4, 0.45), 0.4), tc[0], "")
				if p.warn and fmod(t, 0.3) < 0.15:
					FD.rect(plat_node, Rect2(p.x0, _y(p.h) - 8, p.x1 - p.x0, 8), Color(1, 0.2, 0.1))
