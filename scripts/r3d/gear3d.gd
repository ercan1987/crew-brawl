class_name Gear3D
extends RefCounted
## Baut Körper, Kleidung, Ausrüstung, Requisiten und Hüte eines 3D-Kämpfers.
## Koordinaten: Modellraum in Pixeln, +X = vorne, +Y = oben, +Z = zur Kamera (vordere Körperseite).


const E := 0.85                     # Rumpf-Querschnitt (etwas kantig)

var m: CharModel
var D: Dictionary
var top: Dictionary
var outer: Dictionary
var legs: Dictionary
var shoes: Dictionary
var accs: Array
var skin: Color
var prof: Array = []
var tucked := false
var kt: Array = []               # Schrift-Netze: [Körper, Körper gespiegelt, vorne, vorne gespiegelt]
var mirror_text := false         # für Requisiten: Schrift spiegeln (Blick nach links)
var GOLD := Color(1.0, 0.8, 0.3)
var SILVER := Color(0.82, 0.84, 0.9)
var INK := Color(0.07, 0.05, 0.1)


func _init(model: CharModel) -> void:
	m = model
	D = model.D
	top = D.get("top", {})
	outer = D.get("outer", {})
	legs = D.get("legs", {})
	shoes = D.get("shoes", {})
	accs = D.get("acc", [])
	skin = m.col_skin
	tucked = bool(top.get("tuck", false))
	_profile()


func has(t: String) -> bool:
	return not acc(t).is_empty()


func acc(t: String) -> Dictionary:
	for a in accs:
		if str((a as Dictionary).get("t", "")) == t:
			return a
	return {}


static func col(d: Dictionary, key: String, fallback: Color) -> Color:
	var val = d.get(key, null)
	if val == null:
		return fallback
	if val is Color:
		return val
	return Color.html(str(val))


## Schrift so anlegen, dass sie in beiden Blickrichtungen lesbar ist
func _text(k: MeshKit, s: String, cell: float, depth: float, c: Color, front := false) -> void:
	if kt.is_empty():
		var old := k.xf
		if mirror_text:
			k.xf = k.xf * Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
		k.text(s, cell, depth, c)
		k.xf = old
		return
	for mi in 2:
		var t: MeshKit = kt[(2 if front else 0) + mi]
		t.wfn = k.wfn
		t.bind = k.bind
		t.xf = k.xf if mi == 0 else k.xf * Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
		t.text(s, cell, depth, c)


# ------------------------------------------------------------------ Rumpf-Profil

func _profile() -> void:
	var hw := m.hw
	var cw := m.cw
	var sw := m.sw
	var bel := m.bel
	var bw := m.bw
	# [f, Breite (Z), Tiefe (X), Versatz nach vorne]
	prof = [
		[-0.26, hw * 0.98, hw * 0.75, 0.0],
		[0.0, hw, hw * 0.76, 0.0],
		[0.3, hw + 1.0 + bel * 0.55, hw * 0.78 + bel * 1.05, bel * 0.62],
		[0.56, cw + bel * 0.3, cw * 0.78 + bel * 0.5, bel * 0.3],
		[0.8, sw * 0.9, cw * 0.74, 0.0],
		[0.92, sw * 0.86, cw * 0.66, -1.0],
		[1.0, sw * 0.6, cw * 0.5, -2.0],
		[1.065, 8.2 * bw, 7.4 * bw, -1.5],
	]


## [Breite, Tiefe, Versatz] bei Rumpfhöhe f (0 = Hüfte, 1 = Halsansatz)
func tp(f: float) -> Array:
	if f <= float(prof[0][0]):
		return [float(prof[0][1]), float(prof[0][2]), float(prof[0][3])]
	for i in prof.size() - 1:
		var a: Array = prof[i]
		var b: Array = prof[i + 1]
		if f <= float(b[0]):
			var t := smoothstep(0.0, 1.0, (f - float(a[0])) / (float(b[0]) - float(a[0])))
			return [lerpf(a[1], b[1], t), lerpf(a[2], b[2], t), lerpf(a[3], b[3], t)]
	var l: Array = prof[prof.size() - 1]
	return [float(l[1]), float(l[2]), float(l[3])]


func ty(f: float) -> float:
	return m.hip0 + f * m.TL


## Punkt auf der Rumpfoberfläche, om = Winkel ab vorne (+X) Richtung Kamera (+Z)
func surf(f: float, om: float, out := 0.0) -> Vector3:
	var p := tp(f)
	var wz: float = p[0]
	var dx: float = p[1]
	var ox: float = p[2]
	return Vector3(ox + (dx + out) * MeshKit.sc(cos(om), E), ty(f), (wz + out) * MeshKit.sc(sin(om), E))


## Transform für flache Teile auf dem Rumpf: lokal X = seitlich (für Betrachter rechts), Y = oben, Z = nach außen
func on_torso(f: float, om := 0.0, out := 0.8, tilt := 0.0) -> Transform3D:
	var p := surf(f, om, out)
	var bas := Basis(Vector3.UP, om) * Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0))
	if tilt != 0.0:
		bas = bas * Basis(Vector3.RIGHT, tilt)
	return Transform3D(bas, p)


func torso_w(k: MeshKit) -> void:
	var hy := m.hip0
	k.wfn = func(p: Vector3) -> Array:
		return [CharModel.B_SPINE, CharModel.B_HIPS, smoothstep(-7.0, 7.0, p.y - hy)]


func outer_type() -> String:
	return str(outer.get("type", ""))


func outer_on() -> bool:
	return not outer.is_empty()


func sleeve_outer() -> bool:
	return outer_on() and not (outer_type() in ["vest", "waistcoat", "hivis", "tactical", "apron", "bib", "sash"])


# ------------------------------------------------------------------ Körper

func build_body(kb: MeshKit, kf: MeshKit) -> void:
	_torso(kb)
	_neck(kb)
	_pelvis(kb)
	_leg(kb, true)
	_leg(kb, false)
	_shoe(kb, true)
	_shoe(kb, false)
	_arm(kb, false)
	_hand(kb, false)
	_arm(kf, true)
	_hand(kf, true)


## Farbe des Rumpfes an Umfang u (0 vorne, 0.25 Kameraseite, 0.5 hinten) und Höhe f
func torso_col(u: float, f: float) -> Color:
	var fr := minf(u, 1.0 - u)
	var c := col(top, "col", Color.GRAY)
	var c2 := col(top, "col2", c.darkened(0.3))
	var tt := str(top.get("type", "tee"))
	match str(top.get("pattern", "")):
		"stripes":
			if fmod(f * 8.0 + 10.0, 1.0) < 0.42:
				c = c2
		"bigstripes":
			if fmod(f * 4.0 + 10.0, 1.0) < 0.5:
				c = c2
		"diamonds":
			var a := u * 7.0 + f * 2.2
			var b := u * 7.0 - f * 2.2
			if (int(floor(a)) + int(floor(b)) + 100) % 2 == 0:
				c = c2
		"check":
			var lx := fmod(u * 16.0, 1.0) < 0.22
			var ly := fmod(f * 9.0 + 10.0, 1.0) < 0.22
			if lx or ly:
				c = c.lerp(c2, 0.6 if (lx and ly) else 0.35)
		"halves":
			if u > 0.5:
				c = c2
		"camo":
			var nn := sin(u * 31.0 + f * 7.0) + sin(u * 13.0 - f * 11.0) * 0.8
			if nn > 0.7:
				c = c2
			elif nn < -0.9:
				c = c.darkened(0.25)
	if tt in ["hoodie", "sweater"] and f < -0.08:
		c = c.darkened(0.14)
	if tt in ["shirt", "polo", "blouse", "uniform"] and fr < 0.013 and f > (0.62 if tt == "polo" else -0.3):
		c = c.lightened(0.12) if c.get_luminance() < 0.7 else c.darkened(0.08)
	if tt == "scrubs" and f > 0.74 and fr < (f - 0.74) * 0.4:
		c = skin
	if tt in ["vneck", "jester"] and f > 0.8 and fr < (f - 0.8) * 0.32:
		c = skin
	if tt == "tank" and f > 0.84 and fr > 0.09 and fr < 0.41:
		c = skin
	if outer_on():
		c = _outer_col(c, u, fr, f)
	return c


func _outer_col(c: Color, u: float, fr: float, f: float) -> Color:
	var ot := outer_type()
	var oc := col(outer, "col", Color.DIM_GRAY)
	var oc2 := col(outer, "col2", oc.darkened(0.25))
	var hem := float(outer.get("hem", -0.22))
	if f < hem:
		return c
	match ot:
		"blazer", "cardigan", "waistcoat", "labcoat":
			var open := 0.025 + maxf(0.0, f - float(outer.get("v_from", 0.35))) * float(outer.get("v_w", 0.17))
			if ot == "waistcoat":
				open = 0.02 + maxf(0.0, f - 0.5) * 0.34
			if ot == "cardigan":
				open = 0.04 + maxf(0.0, f - 0.45) * 0.2
			if fr > open:
				c = oc
				if ot == "cardigan" and (fr < open + 0.014 or f < hem + 0.07):
					c = oc.darkened(0.12)
		"jacket", "bomber", "leather", "security", "police", "softshell":
			c = oc
			if fr < 0.011:
				c = col(outer, "zip", oc.lightened(0.35) if oc.get_luminance() < 0.4 else oc.darkened(0.35))
			if ot == "bomber" and (f < hem + 0.08 or f > 0.99):
				c = oc2
			if ot == "police" and f > 0.4 and f < 0.47:
				c = oc2
			if ot == "softshell" and f > 0.62 and f < 0.7:
				c = oc2
			if ot == "leather" and fr < 0.06 and f > 0.74:
				c = oc.lightened(0.1)
		"vest", "hivis", "tactical":
			c = oc
			if ot == "hivis":
				if (f > 0.1 and f < 0.18) or (f > 0.34 and f < 0.42):
					c = SILVER
				elif fr < 0.012:
					c = oc.darkened(0.2)
			if ot == "tactical" and fr < 0.012:
				c = oc.darkened(0.25)
			if ot == "vest" and f > 0.66 and fr < (f - 0.66) * 0.5:
				c = col(top, "col", Color.GRAY)
		"apron":
			if fr < 0.19 and f < 0.93:
				c = oc
				if fr > 0.172 or f < hem + 0.035:
					c = oc2
		"bib":
			if fr < 0.2 and f > 0.38:
				c = oc
				if fr > 0.18 or f < 0.42:
					c = oc2
		"sash":
			var s := (u - 0.1) - (1.0 - f) * 0.32
			if absf(s) < 0.045:
				c = oc
	return c


func _torso(k: MeshKit) -> void:
	torso_w(k)
	var f0 := -0.26
	var f1 := 1.065
	var rows := 36
	var rings: Array = []
	var flare := 0.0
	if outer_type() in ["blazer", "labcoat", "cardigan", "bomber", "jacket", "leather", "security", "police", "softshell"]:
		flare = 1.8
	var oh := float(outer.get("hem", -0.22))
	for j in rows:
		var f := lerpf(f0, f1, j / float(rows - 1))
		var p := tp(f)
		var ex := 0.0
		if f < 0.0:
			ex = flare * (-f / 0.26)
		if outer_on() and f >= oh and f < 1.0:
			ex += 1.3
		rings.append({"y": ty(f), "x": float(p[2]), "rx": float(p[1]) + ex, "rz": float(p[0]) + ex, "e": E})
	var cf := func(u: float, vv: float) -> Color:
		return torso_col(u, lerpf(f0, f1, vv))
	k.loft(rings, cf, 44, true, true)
	_torso_details(k)


func _torso_details(k: MeshKit) -> void:
	var tt := str(top.get("type", "tee"))
	var tc := col(top, "col", Color.GRAY)
	var ot := outer_type()
	var oc := col(outer, "col", Color.DIM_GRAY)
	var closed_front := ot in ["jacket", "bomber", "leather", "security", "police", "softshell", "vest", "hivis", "tactical", "apron", "bib"]
	if tt in ["shirt", "polo", "blouse", "uniform"] and not closed_front:
		var n := 2 if tt == "polo" else 5
		for i in n:
			var f := 0.92 - i * (0.07 if tt == "polo" else 0.19)
			if f < 0.0:
				continue
			k.ball(surf(f, 0.0, 1.1), Vector3(1.4, 1.6, 1.6), tc.lightened(0.35) if tc.get_luminance() < 0.6 else tc.darkened(0.3), 6, 4)
	if ot in ["blazer", "cardigan", "waistcoat"]:
		var nb := int(outer.get("buttons", 2 if ot == "blazer" else 4))
		for i in nb:
			var f := (0.3 - i * 0.13) if ot == "blazer" else (0.55 - i * 0.14)
			var om := 0.13 if ot == "blazer" else 0.06
			k.ball(surf(f, om, 2.0), Vector3(1.8, 2.0, 2.0), col(outer, "btn", oc.darkened(0.45)), 6, 4)
	if ot == "blazer":
		_lapels(k, oc)
	if tt in ["shirt", "uniform", "scrubs"] and not closed_front and ot != "blazer":
		k.xf = on_torso(0.7, -0.42, 0.9)
		k.extrude(MeshKit.rrect(11, 11, 1.5), 0.8, tc.darkened(0.08))
		k.xf = Transform3D.IDENTITY
	var pr := str(top.get("print", ""))
	if pr != "" and not closed_front and not (ot in ["blazer", "cardigan"]):
		_print_icon(k, pr, col(top, "print_col", m.col_accent), on_torso(0.55, -0.1, 1.0))
	var op := str(outer.get("print", ""))
	if op != "":
		_print_icon(k, op, col(outer, "print_col", m.col_accent), on_torso(0.62, -0.42, 1.8))
	if tt == "hoodie" and not closed_front:
		k.xf = on_torso(0.13, 0.0, 0.8)
		k.extrude(PackedVector2Array([Vector2(-11, -6), Vector2(11, -6), Vector2(8, 7), Vector2(-8, 7)]), 1.4, tc.darkened(0.12))
		k.xf = Transform3D.IDENTITY
	var txt := str(outer.get("text", ""))
	if txt != "":
		var tcl := col(outer, "text_col", Color.WHITE)
		var bw: float = tp(0.62)[0]
		k.xf = Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), surf(0.62, PI, 2.4))
		_text(k, txt, minf(2.2, bw * 1.8 / (txt.length() * 4.0)), 1.2, tcl)
		var ft := str(outer.get("front_text", txt))
		if ft != "":
			k.xf = on_torso(0.7, 0.42, 2.6)
			_text(k, ft, minf(1.2, 24.0 / (ft.length() * 4.0)), 1.0, tcl)
		k.xf = Transform3D.IDENTITY
	if ot == "tactical":
		for side in [-0.55, 0.55]:
			k.xf = on_torso(0.28, side, 2.0)
			k.box(Vector3(0, 0, 2), Vector3(10, 12, 5), oc.darkened(0.15))
			k.box(Vector3(0, 6, 2.6), Vector3(10.6, 3, 5.4), oc.darkened(0.3))
		k.xf = Transform3D.IDENTITY
	if ot == "hivis":
		for side in [-0.32, 0.32]:
			k.xf = on_torso(0.62, side, 1.6)
			k.box(Vector3.ZERO, Vector3(3.4, 22, 0.8), SILVER)
		k.xf = Transform3D.IDENTITY
	if ot == "apron" or ot == "bib":
		var sc := col(outer, "col2", oc.darkened(0.2))
		for s in [-1.0, 1.0]:
			k.pipe(MeshKit.curve(PackedVector3Array([surf(0.93, s * 0.32, 1.3), Vector3(-2, ty(1.04), s * 9.5 * m.bw), Vector3(-9 * m.bw, ty(1.0), s * 6.0 * m.bw)]), 3), Vector2(1.2, 2.6), sc, 6, true)
		if ot == "apron":
			k.pipe(MeshKit.curve(PackedVector3Array([surf(0.2, 0.55, 1.5), surf(0.2, 1.6, 1.5), surf(0.2, PI, 1.5)]), 4), Vector2(1.0, 2.2), sc, 5, true)
			k.xf = on_torso(0.25, 0.0, 2.0)
			k.extrude(MeshKit.rrect(18, 10, 2), 1.0, sc)
			k.xf = Transform3D.IDENTITY
		if str(outer.get("apron_text", "")) != "":
			k.xf = on_torso(0.5, 0.0, 2.2)
			_text(k, str(outer.get("apron_text")), 1.4, 0.8, col(outer, "text_col", Color.WHITE))
			k.xf = Transform3D.IDENTITY
	k.xf = Transform3D.IDENTITY


func _lapels(k: MeshKit, oc: Color) -> void:
	var lc := col(outer, "lapel", oc.darkened(0.18))
	for s in [-1.0, 1.0]:
		k.xf = on_torso(0.78, s * 0.24, 1.9)
		var pts := PackedVector2Array([Vector2(-s * 2, 15), Vector2(-s * 9, 9), Vector2(-s * 5, -2), Vector2(-s * 1, -20)])
		k.extrude(pts, 1.4, lc)
	k.xf = Transform3D.IDENTITY
	if has("pocket_square"):
		var ps := acc("pocket_square")
		k.xf = on_torso(0.62, -0.5, 2.6)
		k.extrude(PackedVector2Array([Vector2(-4, 0), Vector2(4, 0), Vector2(2, 4), Vector2(0, 2), Vector2(-2, 5)]), 1.6, col(ps, "col", Color.WHITE))
		k.xf = Transform3D.IDENTITY


## Aufdruck-Symbole (flach, leicht erhaben)
func _print_icon(k: MeshKit, icon: String, c: Color, at: Transform3D) -> void:
	k.xf = at
	match icon:
		"bolt":
			k.extrude(PackedVector2Array([Vector2(1, 9), Vector2(-5, -1), Vector2(0, -1), Vector2(-2, -9), Vector2(5, 2), Vector2(0, 2)]), 0.8, c)
		"play":
			k.extrude(PackedVector2Array([Vector2(-5, 7), Vector2(7, 0), Vector2(-5, -7)]), 0.8, c)
		"heart":
			k.extrude(PackedVector2Array([Vector2(0, -7), Vector2(8, 1), Vector2(6, 5), Vector2(3, 6), Vector2(0, 3), Vector2(-3, 6), Vector2(-6, 5), Vector2(-8, 1)]), 0.8, c)
		"flame":
			k.extrude(PackedVector2Array([Vector2(0, 10), Vector2(6, 2), Vector2(5, -5), Vector2(0, -8), Vector2(-5, -5), Vector2(-6, 1), Vector2(-2, 4)]), 0.8, c)
		"camera":
			k.extrude(MeshKit.rrect(16, 10, 2), 0.8, c)
			k.xf = at * Transform3D(Basis(), Vector3(0, 0, 0.6))
			k.extrude(MeshKit.circle(3.2, 10), 0.6, c.darkened(0.5))
		"code":
			_text(k, "</>", 1.6, 0.8, c)
		"film":
			k.extrude(MeshKit.rrect(16, 11, 1), 0.8, c)
			k.xf = at * Transform3D(Basis(), Vector3(0, 0, 0.5))
			for i in 4:
				k.box(Vector3(-6 + i * 4, 4, 0), Vector3(2, 1.6, 0.6), c.darkened(0.6))
				k.box(Vector3(-6 + i * 4, -4, 0), Vector3(2, 1.6, 0.6), c.darkened(0.6))
		"star":
			var pts := PackedVector2Array()
			for i in 10:
				var a := PI * 0.5 + i * PI / 5.0
				pts.append(Vector2(cos(a), sin(a)) * (8.0 if i % 2 == 0 else 3.4))
			k.extrude(pts, 0.8, c)
		"cross":
			k.box(Vector3.ZERO, Vector3(4, 12, 0.8), c)
			k.box(Vector3.ZERO, Vector3(12, 4, 0.8), c)
		"wifi":
			for i in 3:
				var r := 3.0 + i * 3.0
				var pts := PackedVector2Array()
				for a in 9:
					var an := PI * 0.25 + PI * 0.5 * a / 8.0
					pts.append(Vector2(cos(an), sin(an)) * (r + 1.2) - Vector2(0, 4))
				for a in 9:
					var an := PI * 0.75 - PI * 0.5 * a / 8.0
					pts.append(Vector2(cos(an), sin(an)) * r - Vector2(0, 4))
				k.extrude(pts, 0.8, c)
			k.box(Vector3(0, -4, 0), Vector3(2.4, 2.4, 0.8), c)
		"pen":
			k.xf = at * Transform3D(Basis(Vector3(0, 0, 1), 0.7), Vector3.ZERO)
			k.box(Vector3.ZERO, Vector3(3, 14, 0.8), c)
			k.extrude(PackedVector2Array([Vector2(-1.5, -7), Vector2(1.5, -7), Vector2(0, -11)]), 0.8, c.darkened(0.4))
		"music":
			k.ball(Vector3(-3, -5, 0), Vector3(3, 2.4, 0.6), c, 8, 4)
			k.box(Vector3(-0.4, 1, 0), Vector3(1.4, 12, 0.6), c)
			k.box(Vector3(2.5, 6.4, 0), Vector3(6, 1.8, 0.6), c)
		_:
			if icon.length() <= 6:
				_text(k, icon, 1.5, 0.8, c)
	k.xf = Transform3D.IDENTITY


func _neck(k: MeshKit) -> void:
	var y0 := ty(0.9)
	var y1 := ty(1.0) + 13.0
	var r := 7.0 * m.bw
	var tt := str(top.get("type", "tee"))
	var tc := col(top, "col", Color.GRAY)
	var hy := ty(1.0)
	k.wfn = func(p: Vector3) -> Array:
		return [CharModel.B_NECK, CharModel.B_SPINE, smoothstep(hy - 2.0, hy + 6.0, p.y)]
	if tt == "turtleneck":
		k.loft([{"y": y0, "x": -1.0, "rx": r * 1.25, "rz": r * 1.3}, {"y": y1, "x": -1.0, "rx": r * 1.2, "rz": r * 1.22}], tc.darkened(0.05), 16)
	else:
		k.loft([{"y": y0, "x": -1.0, "rx": r, "rz": r}, {"y": y1, "x": -0.5, "rx": r * 0.95, "rz": r * 0.95}], skin.darkened(0.04), 14)
	torso_w(k)
	var jacket_collar := outer_type() in ["jacket", "bomber", "security", "police", "softshell", "leather"]
	match tt:
		"shirt", "polo", "blouse", "uniform":
			if not jacket_collar:
				var cc := col(top, "collar", tc)
				var cfn := func(u: float, vv: float) -> Color:
					return skin if minf(u, 1.0 - u) < 0.07 else cc
				k.loft([{"y": hy - 1.0, "x": -1.5, "rx": r * 1.35, "rz": r * 1.45}, {"y": hy + 6.0, "x": -1.5, "rx": r * 1.25, "rz": r * 1.3}], cfn, 18, false, false)
				for s in [-1.0, 1.0]:
					k.xf = on_torso(0.98, s * 0.38, 1.0, -0.5)
					var pts := PackedVector2Array([Vector2(0, 5), Vector2(-s * 7, 4), Vector2(-s * 2, -6)])
					k.extrude(pts, 1.6, cc)
				k.xf = Transform3D.IDENTITY
		"hoodie":
			var hc := tc.darkened(0.08)
			k.ball(Vector3(-m.cw * 0.55, hy + 2.0, 0), Vector3(12 * m.bw * 0.8, 10, 19 * m.bw * 0.8), hc, 14, 8)
			k.ball(Vector3(-2, hy + 2.0, 0), Vector3(r * 1.6, 4, r * 1.75), hc, 14, 5)
			var sc := col(top, "string", m.col_accent)
			if not jacket_collar:
				for s in [-1.0, 1.0]:
					k.pipe(PackedVector3Array([surf(0.98, s * 0.2, 1.4), surf(0.78, s * 0.24, 1.8), surf(0.66, s * 0.22, 2.2)]), 0.9, sc, 5, true)
					k.ball(surf(0.65, s * 0.22, 2.3), Vector3(1.4, 2.0, 1.4), sc.darkened(0.2), 6, 4)
		"jester":
			for i in 14:
				var a := TAU * i / 14.0
				var c2 := col(top, "col2", tc) if i % 2 == 0 else tc
				k.ball(Vector3(cos(a) * r * 1.6 - 1.5, hy + 1.0, sin(a) * r * 1.6), Vector3(5, 3.5, 5), c2, 7, 4)
		"tee", "sweater", "tank", "scrubs", "vneck":
			if not jacket_collar:
				k.loft([{"y": hy - 1.0, "x": -1.5, "rx": r * 1.22, "rz": r * 1.3}, {"y": hy + 2.0, "x": -1.5, "rx": r * 1.18, "rz": r * 1.24}], tc.darkened(0.12), 16, false, false)
	if jacket_collar:
		var oc := col(outer, "col", Color.DIM_GRAY)
		var cc2 := col(outer, "col2", oc.darkened(0.2)) if outer_type() == "bomber" else oc
		var sk := skin.darkened(0.1)
		var jfn := func(u: float, vv: float) -> Color:
			return sk if minf(u, 1.0 - u) < 0.04 else cc2
		k.loft([{"y": hy - 2.0, "x": -1.5, "rx": r * 1.45, "rz": r * 1.5}, {"y": hy + 7.0, "x": -2.0, "rx": r * 1.35, "rz": r * 1.4}], jfn, 18, false, false)
	if outer_type() == "blazer" or outer_type() == "labcoat":
		var oc := col(outer, "col", Color.DIM_GRAY)
		var bfn := func(u: float, vv: float) -> Color:
			return skin if minf(u, 1.0 - u) < 0.14 else oc
		k.loft([{"y": hy - 3.0, "x": -3.0, "rx": r * 1.5, "rz": r * 1.55}, {"y": hy + 4.0, "x": -3.5, "rx": r * 1.4, "rz": r * 1.42}], bfn, 18, false, false)


func _pelvis(k: MeshKit) -> void:
	k.rigid(CharModel.B_HIPS)
	var pc := col(legs, "col", Color.DIM_GRAY)
	var hw := m.hw
	var top_y := 5.0 if tucked else 2.0
	var wt := 1.05 if tucked else 0.94
	var rings := [
		{"y": m.hip0 + top_y, "rx": hw * 0.77 * wt, "rz": hw * wt, "e": E},
		{"y": m.hip0 - 3.0, "rx": hw * 0.8, "rz": hw * 1.02, "e": E},
		{"y": m.hip0 - 10.0, "rx": hw * 0.74, "rz": hw * 0.97, "e": E},
		{"y": m.hip0 - 16.0, "rx": hw * 0.55, "rz": hw * 0.72, "e": 1.0},
		{"y": m.hip0 - 19.0, "rx": hw * 0.25, "rz": hw * 0.3, "e": 1.0},
	]
	k.loft(rings, pc, 22, false, true)
	if legs.has("belt") and tucked:
		var bcol := col(legs, "belt", Color(0.2, 0.13, 0.08))
		var bw := hw * 1.07 + 0.6
		k.loft([{"y": m.hip0 + 1.5, "rx": bw * 0.8, "rz": bw, "e": E}, {"y": m.hip0 + 6.0, "rx": bw * 0.8, "rz": bw, "e": E}], bcol, 22, false, false)
		k.xf = Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(bw * 0.8 + 0.8, m.hip0 + 3.8, 0))
		k.extrude(MeshKit.rrect(7, 6, 1), 1.4, col(legs, "buckle", GOLD))
		k.xf = Transform3D.IDENTITY


# ------------------------------------------------------------------ Beine

func _leg(k: MeshKit, near: bool) -> void:
	var th := CharModel.B_TH_F if near else CharModel.B_TH_B
	var sh := CharModel.B_SH_F if near else CharModel.B_SH_B
	var fo := CharModel.B_FO_F if near else CharModel.B_FO_B
	var J := m.rest(th)
	var tl := CharModel.THIGH * m.bh
	var sl := CharModel.SHIN * m.bh
	var rt := 10.4 * m.bw
	var lt := str(legs.get("type", "jeans"))
	var pc := col(legs, "col", Color.DIM_GRAY)
	if not near:
		pc = pc.darkened(0.08)
	var wide: float = {"cargo": 1.12, "jogger": 1.05, "scrubs": 1.12, "suit": 1.02, "chinos": 0.97, "shorts": 1.06, "tights": 0.9, "jester": 1.0, "overall": 1.08}.get(lt, 1.02)
	var end_d := tl + sl - 1.0
	var pant_end := end_d
	if lt == "shorts":
		pant_end = tl + 3.0
	var ds := [-9.0, -3.0, 3.0, tl * 0.5, tl - 3.0, tl + 4.0, tl + sl * 0.38, tl + sl - 9.0, end_d]
	var rs := [0.72, 0.96, 1.0, 0.95, 0.83, 0.82, 0.86, 0.64, 0.6]
	if lt == "jogger":
		rs[7] = 0.58
		rs[8] = 0.56
	if lt in ["jeans", "suit", "cargo", "scrubs"]:
		rs[7] = 0.74
		rs[8] = 0.74
	var rings: Array = []
	var ys: Array = []
	for i in ds.size():
		var d: float = ds[i]
		var r: float = rt * float(rs[i])
		if d <= pant_end:
			r *= wide
		rings.append({"y": J.y - d, "z": J.z, "rx": r * 0.96, "rz": r})
		ys.append(J.y - d)
		if lt == "shorts" and i == 4:
			rings.append({"y": J.y - pant_end + 0.2, "z": J.z, "rx": r * 1.02, "rz": r * 1.06})
			ys.append(J.y - pant_end + 0.2)
			rings.append({"y": J.y - pant_end - 0.2, "z": J.z, "rx": r * 0.78, "rz": r * 0.82})
			ys.append(J.y - pant_end - 0.2)
	var jy := J.y
	k.wfn = func(p: Vector3) -> Array:
		var d := jy - p.y
		if d < tl * 0.5:
			return [th, CharModel.B_HIPS, smoothstep(-9.0, 1.0, d)]
		if d < tl + sl * 0.5:
			return [sh, th, smoothstep(tl - 6.0, tl + 6.0, d)]
		return [fo, sh, smoothstep(tl + sl - 6.0, tl + sl, d)]
	var stripe := col(legs, "stripe", m.col_accent) if legs.has("stripe") else Color(0, 0, 0, 0)
	var c2 := col(legs, "col2", pc.darkened(0.3))
	var sk := skin
	var lf := func(u: float, vv: float) -> Color:
		var jj := clampi(int(vv * (ys.size() - 1)), 0, ys.size() - 2)
		var d := jy - (float(ys[jj]) + float(ys[jj + 1])) * 0.5
		if d > pant_end:
			if lt == "shorts":
				return Color(0.95, 0.95, 0.95) if d > tl + sl - 12.0 else sk
			return pc
		var c := pc
		var side := absf(u - 0.25) if near else absf(u - 0.75)
		match lt:
			"jeans":
				if side < 0.02:
					c = pc.lightened(0.18)
				if d > end_d - 4.0:
					c = pc.lightened(0.1)
			"suit":
				if minf(u, 1.0 - u) < 0.015:
					c = pc.lightened(0.12)
			"jogger":
				if d > end_d - 5.0:
					c = pc.darkened(0.2)
				if stripe.a > 0.0 and side < 0.035:
					c = stripe
			"chinos":
				if d > end_d - 4.0:
					c = pc.lightened(0.08)
			"jester":
				if (int(d / 12.0) + (1 if near else 0)) % 2 == 0:
					c = c2
			_:
				if stripe.a > 0.0 and side < 0.03:
					c = stripe
		return c
	k.loft(rings, lf, 16, true, true)
	if lt == "cargo":
		var s := 1.0 if near else -1.0
		k.rigid(th)
		var pz := J.z + s * rt * wide * 0.92
		k.box(Vector3(0, J.y - tl * 0.55, pz), Vector3(11, 11, 3.2), pc.darkened(0.12))
		k.box(Vector3(0, J.y - tl * 0.55 + 5.0, pz + s * 0.6), Vector3(11.6, 3.0, 3.6), pc.darkened(0.2))
	k.wfn = Callable()


func _shoe(k: MeshKit, near: bool) -> void:
	var fo := CharModel.B_FO_F if near else CharModel.B_FO_B
	var F := m.rest(fo)
	k.rigid(fo)
	var st := str(shoes.get("type", "sneaker"))
	var sc := col(shoes, "col", Color(0.15, 0.15, 0.17))
	var sole := col(shoes, "sole", Color(0.96, 0.96, 0.96) if st == "sneaker" else sc.darkened(0.4))
	var ac := col(shoes, "acc", m.col_accent)
	if not near:
		sc = sc.darkened(0.1)
	var o := F
	match st:
		"sneaker":
			k.ball(o + Vector3(6, -1.5, 0), Vector3(17.5, 4.0, 11.5), sole, 16, 6, 0.35, 0.85)
			k.ball(o + Vector3(5, 3.5, 0), Vector3(16.5, 8.5, 10.5), sc, 16, 8, 0.75, 0.9)
			k.ball(o + Vector3(14, 3.0, 0), Vector3(8.5, 6.5, 9.0), sc.lightened(0.05), 12, 6)
			for i in 3:
				k.ball(o + Vector3(3.0 + i * 4.0, 10.5 - i * 1.2, 0), Vector3(1.8, 1.2, 5.5), Color(0.95, 0.95, 0.95), 8, 3)
			for s in [-1.0, 1.0]:
				k.xf = Transform3D(Basis(), o + Vector3(4, 3.5, s * 10.6))
				k.extrude(PackedVector2Array([Vector2(-8, -2), Vector2(6, 2), Vector2(8, 0), Vector2(-6, -4)]), 0.8, ac)
			k.xf = Transform3D.IDENTITY
		"boot", "workboot":
			k.ball(o + Vector3(6, -2.0, 0), Vector3(18.0, 4.2, 12.0), sole, 16, 6, 0.3, 0.8)
			k.ball(o + Vector3(6, 3.0, 0), Vector3(16.5, 8.0, 11.0), sc, 16, 8, 0.7, 0.85)
			k.loft([{"y": o.y + 2.0, "x": o.x - 1.0, "z": o.z, "rx": 10.0, "rz": 10.0}, {"y": o.y + 17.0, "x": o.x - 1.0, "z": o.z, "rx": 9.6, "rz": 9.6}], sc, 12, false, true)
			if st == "workboot":
				k.ball(o + Vector3(16, 3.0, 0), Vector3(8, 6.5, 10.0), sc.lightened(0.15), 12, 6)
			for i in 3:
				k.ball(o + Vector3(7.0, 5.0 + i * 4.0, 0), Vector3(2.0, 1.0, 6.0), col(shoes, "lace", sc.lightened(0.3)), 8, 3)
		"dress", "loafer":
			k.ball(o + Vector3(7, -1.5, 0), Vector3(17.5, 2.4, 10.5), sole, 14, 5, 0.3, 0.8)
			k.ball(o + Vector3(6, 2.5, 0), Vector3(17.0, 6.5, 10.0), sc, 16, 8, 0.8, 0.85)
			k.ball(o + Vector3(13, 4.5, 3.5), Vector3(4, 2, 3), sc.lightened(0.45), 8, 4)
			if st == "loafer":
				k.ball(o + Vector3(8, 7.0, 0), Vector3(4.0, 1.2, 7.0), col(shoes, "acc", GOLD), 8, 3)
		"clog":
			k.ball(o + Vector3(6, -1.0, 0), Vector3(17.5, 5.0, 12.0), sole, 14, 6, 0.4, 0.8)
			k.ball(o + Vector3(8, 4.0, 0), Vector3(15.0, 8.5, 11.5), sc, 14, 8, 0.8, 0.9)
			for i in 3:
				k.ball(o + Vector3(6.0 + i * 5.0, 11.5, 0), Vector3(1.6, 1.0, 1.6), sc.darkened(0.4), 6, 3)
		_:
			k.ball(o + Vector3(6, 2.0, 0), Vector3(17.0, 8.0, 11.0), sc, 16, 8, 0.75, 0.9)


# ------------------------------------------------------------------ Arme und Hände

func _arm(k: MeshKit, near: bool) -> void:
	var ua := CharModel.B_UA_F if near else CharModel.B_UA_B
	var fa := CharModel.B_FA_F if near else CharModel.B_FA_B
	var ha := CharModel.B_HA_F if near else CharModel.B_HA_B
	var J := m.rest(ua)
	var ul := CharModel.UPPER * m.bh
	var fl := CharModel.FORE * m.bh
	var r := m.arm_r
	var tt := str(top.get("type", "tee"))
	var sleeve := str(top.get("sleeve", "long" if tt in ["shirt", "hoodie", "sweater", "turtleneck", "blouse", "jester", "uniform"] else "short"))
	var tc := col(top, "col", Color.GRAY)
	var ocol := col(outer, "col", Color.GRAY)
	var so := sleeve_outer()
	var s_end := 0.0
	match sleeve:
		"long":
			s_end = ul + fl - 3.0
		"rolled":
			s_end = ul + fl * 0.45
		"short":
			s_end = ul * 0.5
		"none":
			s_end = -r
	if so:
		s_end = ul + fl - 2.0
		if str(outer.get("sleeve", "long")) == "rolled":
			s_end = ul + fl * 0.5
	var sleeve_c := ocol if so else tc
	if tt == "jester" and not so:
		sleeve_c = tc if near else col(top, "col2", tc)
	var cuff := ""
	if so and outer_type() in ["bomber", "jacket", "security", "police", "softshell"]:
		cuff = "rib"
	elif tt in ["hoodie", "sweater", "jester"] and not so:
		cuff = "rib"
	var ds := [-r * 0.95, -r * 0.7, -r * 0.25, 6.0, ul * 0.62, ul - 2.0, ul + 3.0, ul + fl * 0.4, ul + fl - 3.0, ul + fl + 2.0]
	var rs := [0.35, 0.8, 1.0, 1.0, 0.95, 0.86, 0.86, 0.9, 0.72, 0.66]
	var grow := 1.2 if so else 1.12
	var dl: Array = []
	var rl: Array = []
	for i in ds.size():
		var d: float = ds[i]
		var rr: float = rs[i]
		if d <= s_end:
			rr *= grow
		if i > 0 and float(ds[i - 1]) <= s_end and d > s_end and s_end > 0.0:
			dl.append(s_end - 0.15)
			rl.append(lerpf(float(rs[i - 1]), float(rs[i]), 0.5) * grow * 1.06)
			dl.append(s_end + 0.15)
			rl.append(lerpf(float(rs[i - 1]), float(rs[i]), 0.5) * 0.98)
		dl.append(d)
		rl.append(rr)
	var rings: Array = []
	for i in dl.size():
		rings.append({"y": J.y - float(dl[i]), "z": J.z, "rx": r * float(rl[i]), "rz": r * float(rl[i])})
	var jy := J.y
	k.wfn = func(p: Vector3) -> Array:
		var d := jy - p.y
		if d < ul * 0.5:
			return [ua, CharModel.B_SPINE, smoothstep(-r * 1.0, 2.0, d) * 0.6 + 0.4]
		if d < ul + fl * 0.5:
			return [fa, ua, smoothstep(ul - 5.0, ul + 5.0, d)]
		return [ha, fa, smoothstep(ul + fl - 3.0, ul + fl + 2.0, d)]
	var skin_c := skin if near else skin.darkened(0.06)
	var gl := acc("gloves")
	var glove_c := col(gl, "col", INK) if not gl.is_empty() and bool(gl.get("long", false)) else Color(0, 0, 0, 0)
	var ot := outer_type()
	var patch_c := col(outer, "patch", Color(0.9, 0.9, 0.9)) if so else col(top, "patch", Color(0, 0, 0, 0))
	var af := func(u: float, vv: float) -> Color:
		var jj := clampi(int(vv * (dl.size() - 1)), 0, dl.size() - 2)
		var d := (float(dl[jj]) + float(dl[jj + 1])) * 0.5
		if d <= s_end:
			var c := sleeve_c
			if cuff == "rib" and d > s_end - 5.0:
				c = c.darkened(0.15)
			var onside := absf(u - (0.25 if near else 0.75)) < 0.12
			if ((so and ot == "police") or (not so and top.has("patch"))) and d > ul * 0.15 and d < ul * 0.5 and onside:
				c = patch_c
			if sleeve == "rolled" and not so and d > s_end - 4.0:
				c = sleeve_c.lightened(0.1)
			return c
		if glove_c.a > 0.0 and d > ul + fl * 0.45:
			return glove_c
		return skin_c
	k.loft(rings, af, 16, true, true)
	k.wfn = Callable()
	if so and ot == "blazer" and tt in ["shirt", "uniform", "blouse"]:
		var cy := J.y - (ul + fl - 3.0)
		k.wfn = func(_p: Vector3) -> Array:
			return [ha, fa, 0.3]
		k.loft([{"y": cy + 0.5, "z": J.z, "rx": r * 0.8, "rz": r * 0.8}, {"y": cy - 2.5, "z": J.z, "rx": r * 0.76, "rz": r * 0.76}], tc, 12, false, false)
		k.wfn = Callable()
	var w := acc("watch")
	if not w.is_empty() and (near == (str(w.get("arm", "f")) == "f")):
		var wy := J.y - (ul + fl - 6.0)
		k.wfn = func(_p: Vector3) -> Array:
			return [fa, ha, 0.8]
		var bc := col(w, "band", Color(0.12, 0.12, 0.14))
		k.loft([{"y": wy + 2.4, "z": J.z, "rx": r * 0.82, "rz": r * 0.82}, {"y": wy - 2.4, "z": J.z, "rx": r * 0.8, "rz": r * 0.8}], bc, 12, false, false)
		var sz := r * 0.8 if near else -r * 0.8
		k.ball(Vector3(0, wy, J.z + sz), Vector3(4.2, 4.2, 1.8), col(w, "col", SILVER), 10, 4)
		k.ball(Vector3(0, wy, J.z + sz * 1.15), Vector3(3.0, 3.0, 0.8), Color(0.15, 0.2, 0.3), 10, 3)
		k.wfn = Callable()
	if has("fitness") and near:
		var wy := J.y - (ul + fl - 6.0)
		k.wfn = func(_p: Vector3) -> Array:
			return [fa, ha, 0.8]
		k.loft([{"y": wy + 2.4, "z": J.z, "rx": r * 0.8, "rz": r * 0.8}, {"y": wy - 2.4, "z": J.z, "rx": r * 0.8, "rz": r * 0.8}], col(acc("fitness"), "col", m.col_accent), 12, false, false)
		k.wfn = Callable()
	if has("armband") and near:
		var ab := acc("armband")
		var ay := J.y - ul * 0.45
		k.rigid(ua)
		k.loft([{"y": ay + 4.0, "z": J.z, "rx": r * 1.26, "rz": r * 1.26}, {"y": ay - 4.0, "z": J.z, "rx": r * 1.24, "rz": r * 1.24}], col(ab, "col", Color.YELLOW), 14, false, false)
		if str(ab.get("text", "")) != "":
			k.xf = Transform3D(Basis(), Vector3(0, ay, J.z + r * 1.28))
			_text(k, str(ab.text), 1.1, 0.6, col(ab, "text_col", INK), true)
			k.xf = Transform3D.IDENTITY
		k.wfn = Callable()


func _hand(k: MeshKit, near: bool) -> void:
	var ha := CharModel.B_HA_F if near else CharModel.B_HA_B
	var H := m.rest(ha)
	k.rigid(ha)
	var gl := acc("gloves")
	var c := col(gl, "col", INK) if not gl.is_empty() else (skin if near else skin.darkened(0.06))
	var s := sqrt(m.bw / 1.28)
	var o := H + Vector3(1.5, -7.0 * s, 0)
	k.ball(o, Vector3(10.5, 11.0, 9.5) * s, c, 14, 8, 0.85, 0.8)
	k.ball(o + Vector3(7.5, 3.5, 0) * s, Vector3(3.8, 5.5, 4.0) * s, c.darkened(0.04), 8, 5)
	if not gl.is_empty() and gl.has("cuff"):
		k.loft([{"y": H.y + 1.0, "x": 0.0, "z": H.z, "rx": 9.5 * s, "rz": 9.5 * s}, {"y": H.y - 4.0, "x": 0.5, "z": H.z, "rx": 10.0 * s, "rz": 10.0 * s}], col(gl, "cuff", c.lightened(0.2)), 12, false, false)


# ------------------------------------------------------------------ Ausrüstung

func build_outfit(kb: MeshKit, _kf: MeshKit) -> void:
	for a in accs:
		_acc(kb, a)
	kb.xf = Transform3D.IDENTITY
	kb.wfn = Callable()


func _acc(k: MeshKit, a: Dictionary) -> void:
	var t := str(a.get("t", ""))
	torso_w(k)
	var r := 7.0 * m.bw
	match t:
		"tie":
			var tc := col(a, "col", m.col_accent)
			k.xf = on_torso(0.96, 0.0, 1.6)
			k.extrude(PackedVector2Array([Vector2(-3, 2), Vector2(3, 2), Vector2(2, -3), Vector2(-2, -3)]), 2.0, tc.darkened(0.1))
			k.xf = on_torso(0.6, 0.0, 1.4)
			var L := m.TL * 0.36
			k.extrude(PackedVector2Array([Vector2(-1.8, L), Vector2(1.8, L), Vector2(4.2, -L + 3), Vector2(0, -L - 1), Vector2(-4.2, -L + 3)]), 1.2, tc)
			if str(a.get("pattern", "")) == "stripes":
				for i in 4:
					k.xf = on_torso(0.72 - i * 0.1, 0.0, 2.1) * Transform3D(Basis(Vector3(0, 0, 1), -0.6), Vector3.ZERO)
					k.box(Vector3.ZERO, Vector3(7, 1.2, 0.5), col(a, "col2", Color.WHITE))
			if bool(a.get("clip", false)):
				k.xf = on_torso(0.66, 0.0, 2.3)
				k.box(Vector3.ZERO, Vector3(8, 1.4, 0.8), GOLD)
		"bowtie":
			var bcol := col(a, "col", Color(0.75, 0.1, 0.15))
			k.xf = on_torso(1.0, 0.0, 2.2)
			k.extrude(PackedVector2Array([Vector2(0, 0), Vector2(-8, 4.5), Vector2(-8, -4.5)]), 2.6, bcol)
			k.extrude(PackedVector2Array([Vector2(0, 0), Vector2(8, -4.5), Vector2(8, 4.5)]), 2.6, bcol)
			k.ball(Vector3.ZERO, Vector3(2.5, 2.5, 2.2), bcol.darkened(0.25), 6, 4)
		"scarf":
			var sc := col(a, "col", m.col_accent)
			var pts := PackedVector3Array()
			for i in 13:
				var om := TAU * i / 12.0
				pts.append(Vector3(cos(om) * r * 1.5 - 1.5, ty(0.99) + 1.5 + sin(om * 2.0) * 0.6, sin(om) * r * 1.6))
			k.pipe(pts, Vector2(4.2, 3.0), sc, 8, false)
			k.pipe(PackedVector3Array([surf(0.98, 0.35, 3.5), surf(0.8, 0.42, 4.0), surf(0.58, 0.4, 4.0)]), Vector2(2.0, 4.5), sc.darkened(0.08), 6, true)
			if a.has("stripes"):
				for i in 3:
					k.ball(surf(0.75 - i * 0.07, 0.41, 5.5), Vector3(1.5, 1.2, 4.6), col(a, "stripes", Color.WHITE), 6, 3)
		"chain":
			var cc := col(a, "col", GOLD)
			for i in 15:
				var om := lerpf(-1.05, 1.05, i / 14.0)
				var f := 0.96 - (1.0 - pow(absf(om) / 1.05, 2.0)) * 0.24
				k.ball(surf(f, om, 1.6), Vector3(1.8, 1.8, 1.8), cc, 6, 4)
			if a.has("pendant"):
				k.xf = on_torso(0.7, 0.0, 2.6)
				k.extrude(MeshKit.circle(3.4, 10), 1.2, cc)
		"amtskette":
			for i in 21:
				var om := lerpf(-1.25, 1.25, i / 20.0)
				var f := 0.98 - (1.0 - pow(absf(om) / 1.25, 1.6)) * 0.32
				k.xf = on_torso(f, om, 2.0)
				k.extrude(MeshKit.rrect(5.0, 4.0, 1.0), 1.6, GOLD if i % 2 == 0 else GOLD.darkened(0.15))
			for i in 9:
				var om := lerpf(2.3, 4.0, i / 8.0)
				k.ball(surf(1.0, om, 1.5), Vector3(2.2, 2.2, 2.2), GOLD, 6, 4)
			k.xf = on_torso(0.58, 0.0, 3.2)
			k.extrude(MeshKit.circle(8.0, 18), 2.2, GOLD)
			k.xf = on_torso(0.58, 0.0, 4.6)
			k.extrude(MeshKit.circle(5.6, 14), 1.0, Color(0.85, 0.15, 0.2))
			k.xf = on_torso(0.58, 0.0, 5.3)
			_text(k, "D", 1.4, 0.6, GOLD)
		"lanyard":
			var lc := col(a, "col", m.col_accent)
			for s in [-1.0, 1.0]:
				k.pipe(MeshKit.curve(PackedVector3Array([surf(1.02, s * 0.9, 0.8), surf(0.86, s * 0.35, 1.3), surf(0.56, s * 0.06, 1.8)]), 3), Vector2(0.6, 1.6), lc, 5, false)
			k.xf = on_torso(0.48, 0.0, 2.4)
			k.box(Vector3.ZERO, Vector3(10, 13, 1.0), Color(0.97, 0.97, 0.97))
			k.box(Vector3(0, 4.5, 0.4), Vector3(10.2, 3.5, 1.0), lc)
			k.box(Vector3(-2, -1, 0.5), Vector3(4, 4.5, 0.6), Color(0.55, 0.6, 0.7))
		"badge":
			k.xf = on_torso(0.7, -0.42, 2.0)
			k.extrude(MeshKit.rrect(12, 6, 1), 1.0, col(a, "col", Color.WHITE))
			k.xf = on_torso(0.7, -0.42, 2.7)
			k.box(Vector3(-3.5, 0, 0), Vector3(3, 3, 0.4), m.col_accent)
		"star_badge":
			k.xf = on_torso(0.72, -0.45, 2.2)
			var pts := PackedVector2Array()
			for i in 10:
				var an := PI * 0.5 + i * PI / 5.0
				pts.append(Vector2(cos(an), sin(an)) * (5.5 if i % 2 == 0 else 2.6))
			k.extrude(pts, 1.4, col(a, "col", GOLD))
		"headphones":
			var hc := col(a, "col", Color(0.12, 0.12, 0.14))
			var pts := PackedVector3Array()
			for i in 11:
				var om := lerpf(0.6, TAU - 0.6, i / 10.0)
				pts.append(Vector3(cos(om) * r * 1.65 - 2.0, ty(1.0) + 3.0, sin(om) * r * 1.75))
			k.pipe(pts, 1.6, hc, 6, true)
			for s in [-1.0, 1.0]:
				var cp := Vector3(cos(0.75) * r * 1.6 + 1.0, ty(1.0) + 1.0, s * sin(0.75) * r * 1.7)
				k.xf = Transform3D(Basis(Vector3.UP, s * 0.9) * Basis(Vector3.RIGHT, PI * 0.5), cp)
				k.sell(Vector3(6.5, 3.2, 6.5), 0.5, 1.0, hc, 12, 6)
				k.xf = Transform3D(Basis(Vector3.UP, s * 0.9) * Basis(Vector3.RIGHT, PI * 0.5), cp + Vector3(0, 0, s * 2.6))
				k.sell(Vector3(4.6, 1.2, 4.6), 0.5, 1.0, col(a, "acc", m.col_accent), 10, 4)
		"backpack":
			var bc := col(a, "col", m.col_accent.darkened(0.35))
			var bx: float = -float(tp(0.58)[1]) - 8.0
			k.ball(Vector3(bx, ty(0.55), 0), Vector3(9.0, 22.0 * m.bh, 18.0 * m.bw * 0.82), bc, 14, 8, 0.5, 0.6)
			k.ball(Vector3(bx - 7.0, ty(0.38), 0), Vector3(4.0, 8.0, 12.0 * m.bw * 0.8), bc.lightened(0.08), 10, 6, 0.5, 0.6)
			k.ball(Vector3(bx - 4.0, ty(0.62), 0), Vector3(3.0, 1.5, 15.0), col(a, "zip", Color(0.2, 0.2, 0.22)), 8, 3)
			for s in [-1.0, 1.0]:
				k.pipe(MeshKit.curve(PackedVector3Array([Vector3(bx + 4.0, ty(0.92), s * 10.0 * m.bw), surf(1.0, s * 1.15, 2.0), surf(0.8, s * 0.62, 1.8), surf(0.3, s * 0.95, 1.8), Vector3(bx + 3.0, ty(0.2), s * 11.0 * m.bw)]), 3), Vector2(1.2, 3.0), bc.darkened(0.25), 5, false)
		"camera":
			var cb := col(a, "col", Color(0.16, 0.16, 0.18))
			k.pipe(MeshKit.curve(PackedVector3Array([surf(1.0, -1.2, 1.0), surf(1.0, PI, 1.5), surf(1.02, 1.3, 1.2), surf(0.6, 0.9, 2.0), surf(0.35, 0.3, 3.0)]), 3), Vector2(0.8, 2.0), col(a, "strap", INK), 5, false)
			var cp := surf(0.32, 0.3, 7.0)
			k.xf = Transform3D(Basis(Vector3.UP, 0.3), cp)
			k.sell(Vector3(5.5, 7.5, 11.0), 0.3, 0.3, cb, 10, 6)
			k.xf = Transform3D(Basis(Vector3.UP, 0.3) * Basis(Vector3(0, 0, 1), PI * 0.5), cp + Vector3(7, 0, 2))
			k.sell(Vector3(5.5, 6.0, 5.5), 0.25, 1.0, Color(0.1, 0.1, 0.12), 12, 5)
			k.xf = Transform3D(Basis(Vector3.UP, 0.3) * Basis(Vector3(0, 0, 1), PI * 0.5), cp + Vector3(13, 0, 2.2))
			k.sell(Vector3(4.2, 0.8, 4.2), 0.25, 1.0, Color(0.35, 0.55, 0.9), 12, 3)
			k.xf = Transform3D.IDENTITY
			k.ball(cp + Vector3(1, 8.5, -4), Vector3(2.5, 1.5, 2.5), Color(0.8, 0.2, 0.2), 6, 3)
		"cable":
			var c1 := col(a, "col", Color(1.0, 0.55, 0.1))
			var c2 := col(a, "col2", Color(0.15, 0.15, 0.17))
			var sh := surf(0.96, 1.4, 1.0)
			for i in 3:
				var pts := PackedVector3Array()
				for j in 17:
					var an := TAU * j / 16.0
					pts.append(sh + Vector3(cos(an) * (13.0 + i * 1.5), -sin(an) * (17.0 + i * 1.2) - 10.0, 2.0 + i * 1.2))
				k.pipe(pts, 1.3, c1 if i % 2 == 0 else c2, 5, false)
			k.box(sh + Vector3(10, -26, 4), Vector3(4, 8, 4), Color(0.2, 0.2, 0.22))
		"toolbelt":
			var bc := col(a, "col", Color(0.42, 0.28, 0.14))
			var hw := m.hw
			k.loft([{"y": m.hip0 + 2.0, "rx": hw * 0.82 + 2.0, "rz": hw * 1.0 + 2.0, "e": E}, {"y": m.hip0 - 3.0, "rx": hw * 0.84 + 2.0, "rz": hw * 1.02 + 2.0, "e": E}], bc, 22, false, false)
			for s in [-1.0, 1.0]:
				var pp := Vector3(2.0, m.hip0 - 8.0, s * (hw + 3.0))
				k.ball(pp, Vector3(7, 8, 3.5), bc.darkened(0.1), 10, 6, 0.4, 0.5)
				k.box(pp + Vector3(-2, 7, 0), Vector3(2, 9, 2), Color(0.85, 0.2, 0.15) if s > 0 else Color(0.95, 0.75, 0.1))
				k.box(pp + Vector3(3, 6, 0), Vector3(1.6, 7, 1.6), SILVER)
			if bool(a.get("tape", false)):
				k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-hw * 0.7, m.hip0 - 3.0, -hw * 0.6))
				k.sell(Vector3(6, 2.5, 6), 0.3, 1.0, Color(0.15, 0.15, 0.17), 12, 4)
		"dutybelt":
			var bc := col(a, "col", Color(0.08, 0.08, 0.1))
			var hw := m.hw
			k.loft([{"y": m.hip0 + 3.0, "rx": hw * 0.82 + 2.2, "rz": hw * 1.0 + 2.2, "e": E}, {"y": m.hip0 - 3.0, "rx": hw * 0.84 + 2.2, "rz": hw * 1.02 + 2.2, "e": E}], bc, 22, false, false)
			k.box(Vector3(hw * 0.86 + 2.5, m.hip0, 0), Vector3(2, 5, 6), SILVER)
			var nz := hw + 3.5
			k.box(Vector3(-2, m.hip0 - 4.0, nz), Vector3(7, 10, 3), bc.lightened(0.1))
			k.box(Vector3(6, m.hip0 - 2.0, nz - 1.0), Vector3(5, 6, 3), bc.lightened(0.1))
			k.loft([{"y": m.hip0 - 2.0, "x": -hw * 0.5, "z": nz - 2.0, "rx": 1.6, "rz": 1.6}, {"y": m.hip0 - 26.0, "x": -hw * 0.55, "z": nz - 2.0, "rx": 1.5, "rz": 1.5}], INK, 6)
			for i in 2:
				k.xf = Transform3D(Basis(), Vector3(-hw * 0.6 + i * 6.0, m.hip0 - 6.0, -nz))
				k.extrude(MeshKit.circle(3.6, 12), 1.2, SILVER)
		"radio":
			var rp := surf(0.82, 0.55, 3.0)
			k.box(rp, Vector3(4, 10, 6), Color(0.12, 0.12, 0.14))
			k.loft([{"y": rp.y + 5.0, "x": rp.x, "z": rp.z - 1.5, "rx": 0.9, "rz": 0.9}, {"y": rp.y + 15.0, "x": rp.x, "z": rp.z - 1.5, "rx": 0.7, "rz": 0.7}], INK, 6)
			k.box(rp + Vector3(2.2, 2, 0), Vector3(0.6, 3, 4), Color(0.3, 0.8, 0.4))
		"earpiece":
			var pts := PackedVector3Array()
			var base := surf(1.0, 1.6, 1.0)
			for i in 20:
				var a2 := i * 0.9
				pts.append(base + Vector3(cos(a2) * 1.8 - 1.0, i * 0.9, sin(a2) * 1.8))
			k.pipe(pts, 0.5, col(a, "col", Color(0.85, 0.88, 0.95)), 5, true)
		"orden":
			var cols := [Color(0.9, 0.15, 0.2), Color(1.0, 0.85, 0.2), Color(0.2, 0.5, 0.95), Color(0.2, 0.75, 0.3)]
			for i in int(a.get("n", 4)):
				var om := -0.55 + (i % 3) * 0.2
				var f := 0.74 - int(i / 3) * 0.17
				k.xf = on_torso(f, om, 2.4)
				k.extrude(PackedVector2Array([Vector2(-2.5, 3), Vector2(2.5, 3), Vector2(2.5, -1), Vector2(-2.5, -1)]), 0.8, cols[i % cols.size()])
				k.xf = on_torso(f - 0.06, om, 2.6)
				k.extrude(MeshKit.circle(3.0, 10), 1.0, GOLD)
		"bib":
			var bc := col(a, "col", Color.WHITE)
			k.xf = on_torso(0.62, 0.0, 2.0)
			k.extrude(MeshKit.rrect(30, m.TL * 0.62, 8), 1.0, bc)
			k.xf = on_torso(0.6, 0.0, 2.8)
			var bt := str(a.get("text", ""))
			if bt != "":
				_text(k, bt, 1.2, 0.6, col(a, "text_col", Color(0.85, 0.2, 0.15)))
			else:
				for i in 4:
					k.ball(Vector3(-7 + i * 5, sin(i * 2.0) * 4.0, 0), Vector3(1.8, 1.8, 0.6), Color(0.9, 0.5, 0.2), 6, 3)
			k.xf = Transform3D.IDENTITY
			k.pipe(MeshKit.curve(PackedVector3Array([surf(0.94, -0.6, 1.0), surf(1.04, -1.6, 1.0), surf(1.04, PI, 1.0), surf(1.04, 1.6, 1.0), surf(0.94, 0.6, 1.0)]), 3), 1.0, bc, 5, false)
		"fobwatch":
			k.xf = on_torso(0.72, -0.5, 2.0)
			k.extrude(MeshKit.circle(3.6, 12), 1.4, col(a, "col", SILVER))
			k.xf = on_torso(0.72, -0.5, 2.8)
			k.extrude(MeshKit.circle(2.6, 12), 0.6, Color.WHITE)
		"pens":
			for i in int(a.get("n", 2)):
				var pc: Color = [Color(0.15, 0.3, 0.85), Color(0.85, 0.15, 0.15), INK][i % 3]
				var bp := surf(0.74, -0.38 - i * 0.07, 1.8)
				k.loft([{"y": bp.y - 4.0, "x": bp.x, "z": bp.z, "rx": 0.9, "rz": 0.9}, {"y": bp.y + 5.0, "x": bp.x, "z": bp.z, "rx": 0.9, "rz": 0.9}], pc, 6)
		"keys":
			var kp := Vector3(2.0, m.hip0 - 2.0, m.hw + 2.0)
			k.pipe(MeshKit.curve(PackedVector3Array([kp, kp + Vector3(1, -5, 1), kp + Vector3(-1, -9, 1)]), 3), 0.5, SILVER, 4)
			for i in 3:
				k.box(kp + Vector3(-2 + i * 2.0, -11, 1.5), Vector3(1.2, 5, 0.6), [SILVER, GOLD, Color(0.3, 0.6, 0.9)][i])
		"phone_pocket":
			k.box(Vector3(-m.hw * 0.5, m.hip0 - 8.0, -(m.hw + 1.8)), Vector3(7, 12, 1.8), Color(0.1, 0.1, 0.12))
		"medal":
			k.pipe(MeshKit.curve(PackedVector3Array([surf(1.02, -0.9, 0.8), surf(0.8, -0.2, 1.6), surf(0.62, 0.0, 2.0), surf(0.8, 0.2, 1.6), surf(1.02, 0.9, 0.8)]), 3), Vector2(0.6, 2.0), col(a, "ribbon", Color(0.85, 0.15, 0.2)), 5, false)
			k.xf = on_torso(0.58, 0.0, 2.6)
			k.extrude(MeshKit.circle(4.6, 14), 1.4, col(a, "col", GOLD))
		"belt_pouch":
			k.ball(Vector3(-m.hw * 0.2, m.hip0 - 4.0, m.hw + 3.0), Vector3(6, 6.5, 3.2), col(a, "col", Color(0.2, 0.2, 0.22)), 10, 6, 0.35, 0.5)
		"bag":
			var bc := col(a, "col", Color(0.55, 0.35, 0.2))
			var bp := Vector3(-2.0, m.hip0 - 2.0, -(m.hw + 5.0))
			k.ball(bp, Vector3(13, 10, 4), bc, 12, 6, 0.4, 0.45)
			k.pipe(MeshKit.curve(PackedVector3Array([bp + Vector3(0, 8, 0), surf(0.6, -1.3, 2.0), surf(1.0, PI - 0.3, 1.5), surf(1.0, 1.0, 1.4), surf(0.7, 0.4, 2.0), surf(0.2, 0.0, 3.0)]), 3), Vector2(0.8, 1.8), bc.darkened(0.2), 5, false)
	k.xf = Transform3D.IDENTITY
	k.wfn = Callable()


# ------------------------------------------------------------------ Requisiten (aufrecht, Ursprung = Faust)

func build_prop(k: MeshKit, pr: Dictionary) -> void:
	k.rigid(0)
	var t := str(pr.get("t", ""))
	var c := col(pr, "col", m.col_accent)
	var L := Basis(Vector3.UP, -0.6)
	match t:
		"coffee":
			k.loft([{"y": -6, "rx": 5.5, "rz": 5.5}, {"y": 14, "rx": 7.0, "rz": 7.0}], Color(0.97, 0.96, 0.93), 14)
			k.loft([{"y": 2, "rx": 6.4, "rz": 6.4}, {"y": 8, "rx": 6.8, "rz": 6.8}], c, 14, false, false)
			k.loft([{"y": 14, "rx": 7.6, "rz": 7.6}, {"y": 17, "rx": 7.2, "rz": 7.2}], col(pr, "lid", Color(0.25, 0.22, 0.2)), 14)
		"mug":
			k.loft([{"y": -6, "rx": 7.0, "rz": 7.0}, {"y": 10, "rx": 7.0, "rz": 7.0}], c, 14)
			var pts := PackedVector3Array()
			for i in 9:
				var a := -PI * 0.5 + PI * i / 8.0
				pts.append(Vector3(-7.0 - cos(a) * 4.5, 2.0 + sin(a) * 4.5, 0))
			k.pipe(pts, 1.4, c, 6, true)
			if pr.has("text"):
				k.xf = Transform3D(Basis(), Vector3(0, 2, 7.2))
				_text(k, str(pr.text), 0.9, 0.5, col(pr, "text_col", Color.WHITE))
		"clipboard":
			k.xf = Transform3D(L, Vector3(4, 10, 0))
			k.box(Vector3.ZERO, Vector3(22, 30, 1.6), col(pr, "col", Color(0.6, 0.42, 0.22)))
			k.box(Vector3(0, -1, 1.2), Vector3(18, 24, 0.8), Color(0.97, 0.97, 0.97))
			k.box(Vector3(0, 13, 1.4), Vector3(9, 4, 1.6), SILVER)
			for i in 4:
				k.box(Vector3(-1, 6 - i * 5, 1.7), Vector3(13, 1.0, 0.4), Color(0.4, 0.45, 0.6))
		"folder":
			k.xf = Transform3D(L, Vector3(3, 10, 0))
			k.box(Vector3.ZERO, Vector3(22, 28, 3.0), c)
			k.box(Vector3(0, 0, 1.6), Vector3(16, 7, 0.4), Color.WHITE)
			if pr.has("text"):
				k.xf = k.xf * Transform3D(Basis(), Vector3(0, 0, 2.0))
				_text(k, str(pr.text), 0.75, 0.4, INK)
		"tablet":
			k.xf = Transform3D(L, Vector3(4, 12, 0))
			k.box(Vector3.ZERO, Vector3(24, 32, 1.6), Color(0.12, 0.12, 0.14))
			k.box(Vector3(0, 0, 0.9), Vector3(21, 28, 0.4), col(pr, "screen", c.darkened(0.15)))
			k.box(Vector3(0, 8, 1.2), Vector3(21, 9, 0.3), col(pr, "screen", c).lightened(0.4))
			if bool(pr.get("pen", false)):
				k.xf = Transform3D.IDENTITY
				k.loft([{"y": -12, "x": 8, "z": 6, "rx": 0.9, "rz": 0.9}, {"y": 6, "x": 8, "z": 6, "rx": 0.9, "rz": 0.9}], Color(0.9, 0.9, 0.92), 6)
		"laptop":
			var lb := Basis(Vector3.UP, -0.5)
			k.xf = Transform3D(lb, Vector3(4, 4, 0))
			k.box(Vector3.ZERO, Vector3(30, 1.8, 20), col(pr, "col", Color(0.75, 0.76, 0.8)))
			k.xf = Transform3D(lb * Basis(Vector3.RIGHT, -1.3), Vector3(4, 4, 0) + lb * Vector3(0, 0, -10))
			k.box(Vector3(0, 10, 0), Vector3(30, 20, 1.6), col(pr, "col", Color(0.75, 0.76, 0.8)))
			k.box(Vector3(0, 10, 0.9), Vector3(27, 17, 0.3), Color(0.15, 0.4, 0.6))
			k.xf = k.xf * Transform3D(Basis(), Vector3(0, 12, 1.2))
			_text(k, str(pr.get("text", "</>")), 1.2, 0.3, Color(0.4, 1.0, 0.6))
		"clapper":
			k.xf = Transform3D(L, Vector3(4, 10, 0))
			k.box(Vector3.ZERO, Vector3(26, 18, 1.8), Color(0.12, 0.12, 0.14))
			k.box(Vector3(0, 11, 0), Vector3(26, 4, 1.8), Color(0.95, 0.95, 0.95))
			for i in 4:
				k.box(Vector3(-9 + i * 6.5, 11, 1.0), Vector3(3, 4.1, 0.4), Color(0.12, 0.12, 0.14))
			k.box(Vector3(-4, -1, 1.0), Vector3(14, 1, 0.3), Color(0.95, 0.95, 0.95))
			k.box(Vector3(-4, -5, 1.0), Vector3(14, 1, 0.3), Color(0.95, 0.95, 0.95))
		"mic":
			k.loft([{"y": -10, "rx": 2.6, "rz": 2.6}, {"y": 10, "rx": 3.4, "rz": 3.4}], Color(0.12, 0.12, 0.14), 10)
			k.ball(Vector3(0, 15, 0), Vector3(6, 6.5, 6), Color(0.72, 0.74, 0.78), 12, 8)
			k.loft([{"y": 8, "rx": 4.0, "rz": 4.0}, {"y": 12, "rx": 4.0, "rz": 4.0}], c, 10, false, false)
			if pr.has("text"):
				k.xf = Transform3D(Basis(), Vector3(0, 4, 4.4))
				k.box(Vector3.ZERO, Vector3(10, 6, 1), c)
				k.xf = k.xf * Transform3D(Basis(), Vector3(0, 0, 0.7))
				_text(k, str(pr.text), 0.6, 0.3, Color.WHITE)
		"phone":
			k.xf = Transform3D(L, Vector3(3, 8, 0))
			k.box(Vector3.ZERO, Vector3(9, 17, 1.4), Color(0.1, 0.1, 0.12))
			k.box(Vector3(0, 0, 0.8), Vector3(8, 15, 0.3), col(pr, "screen", Color(0.3, 0.6, 0.95)))
		"briefcase":
			k.xf = Transform3D(Basis(Vector3.UP, 0.2), Vector3(0, -12, 0))
			k.sell(Vector3(17, 12, 5), 0.25, 0.3, col(pr, "col", Color(0.35, 0.2, 0.12)), 12, 6)
			k.box(Vector3(0, 0, 5.2), Vector3(4, 3, 0.8), GOLD)
			k.pipe(MeshKit.curve(PackedVector3Array([Vector3(-5, 11, 0), Vector3(-3, 15, 0), Vector3(3, 15, 0), Vector3(5, 11, 0)]), 3), 1.2, INK, 5)
		"umbrella":
			k.loft([{"y": -14, "rx": 1.0, "rz": 1.0}, {"y": 42, "rx": 1.0, "rz": 1.0}], INK, 6)
			k.loft([{"y": 4, "rx": 1.5, "rz": 1.5}, {"y": 14, "rx": 5.5, "rz": 5.5}, {"y": 30, "rx": 4.0, "rz": 4.0}, {"y": 42, "rx": 1.2, "rz": 1.2}], c, 10)
			var pts := PackedVector3Array()
			for i in 9:
				var a := PI * i / 8.0
				pts.append(Vector3(-cos(a) * 3.5 + 3.5, -14 - sin(a) * 4.0, 0))
			k.pipe(pts, 1.4, Color(0.4, 0.25, 0.12), 6, true)
		"mop":
			k.loft([{"y": -40, "rx": 1.4, "rz": 1.4}, {"y": 34, "rx": 1.4, "rz": 1.4}], col(pr, "col", Color(0.2, 0.55, 0.95)), 6)
			k.box(Vector3(0, -41, 0), Vector3(5, 3, 22), Color(0.3, 0.3, 0.32))
			for i in 9:
				var z := -10.0 + i * 2.5
				k.pipe(PackedVector3Array([Vector3(0, -42, z), Vector3(1.5, -48, z * 1.15), Vector3(0, -54, z * 1.2)]), 1.0, Color(0.95, 0.95, 0.9), 4)
		"spray":
			k.loft([{"y": -8, "rx": 4.5, "rz": 3.0}, {"y": 8, "rx": 4.5, "rz": 3.0}, {"y": 11, "rx": 2.0, "rz": 2.0}], c, 10)
			k.box(Vector3(2, 14, 0), Vector3(8, 4, 3), Color(0.95, 0.95, 0.95))
			k.box(Vector3(-1, 9, 0), Vector3(2, 6, 2), Color(0.95, 0.95, 0.95))
		"doener":
			k.xf = Transform3D(Basis(Vector3(0, 0, 1), 0.5), Vector3(4, 10, 0))
			k.sell(Vector3(8, 15, 7), 0.8, 1.0, Color(0.92, 0.78, 0.5), 12, 8)
			k.ball(Vector3(1.5, 6, 0), Vector3(6, 7, 6.2), Color(0.55, 0.3, 0.15), 10, 6)
			k.ball(Vector3(2.5, 11, 2), Vector3(3, 3, 3), Color(0.35, 0.75, 0.25), 8, 5)
			k.ball(Vector3(2.0, 12, -2.5), Vector3(2.4, 2.4, 2.4), Color(0.85, 0.15, 0.15), 8, 5)
			k.ball(Vector3(3, 9, 0), Vector3(2.5, 3, 4), Color(0.96, 0.96, 0.9), 8, 5)
			k.ball(Vector3(0, -6, 0), Vector3(8.5, 6, 7.5), Color(0.95, 0.95, 0.95), 10, 6)
		"keule":
			k.xf = Transform3D(Basis(Vector3(0, 0, 1), -0.5), Vector3(2, 6, 0))
			k.ball(Vector3(0, 10, 0), Vector3(9, 12, 8.5), Color(0.7, 0.38, 0.15), 12, 8)
			k.loft([{"y": -6, "rx": 2.5, "rz": 2.5}, {"y": 2, "rx": 3.5, "rz": 3.5}], Color(0.95, 0.92, 0.85), 8)
			k.ball(Vector3(0, -7, 0), Vector3(3.8, 3, 3.8), Color(0.95, 0.92, 0.85), 8, 5)
		"kamelle":
			k.ball(Vector3(0, -6, 0), Vector3(12, 13, 11), c, 12, 8)
			k.loft([{"y": 4, "rx": 5, "rz": 5}, {"y": 9, "rx": 7, "rz": 7}], c.darkened(0.1), 10)
			var kc := [Color.RED, Color.YELLOW, Color(0.3, 0.8, 0.3), Color(0.2, 0.5, 1.0), Color.WHITE]
			for i in 5:
				k.ball(Vector3(cos(i * 1.3) * 4, 10 + i % 2, sin(i * 1.3) * 4), Vector3(2.5, 1.8, 2.5), kc[i], 6, 4)
		"baton":
			k.loft([{"y": -6, "rx": 2.4, "rz": 2.4}, {"y": 8, "rx": 2.4, "rz": 2.4}], INK, 8)
			k.loft([{"y": 8, "rx": 1.7, "rz": 1.7}, {"y": 34, "rx": 1.5, "rz": 1.5}], Color(0.2, 0.2, 0.22), 8)
		"flashlight":
			k.xf = Transform3D(Basis(Vector3(0, 0, 1), -PI * 0.5), Vector3(0, 2, 0))
			k.loft([{"y": -10, "rx": 2.6, "rz": 2.6}, {"y": 8, "rx": 2.6, "rz": 2.6}, {"y": 12, "rx": 4.2, "rz": 4.2}, {"y": 15, "rx": 4.2, "rz": 4.2}], Color(0.15, 0.15, 0.17), 10)
			k.ball(Vector3(0, 15.2, 0), Vector3(3.4, 0.5, 3.4), Color(1.0, 0.97, 0.75), 10, 3)
		"wrench":
			k.box(Vector3(0, 8, 0), Vector3(3.5, 28, 1.6), SILVER)
			k.xf = Transform3D(Basis(), Vector3(0, 24, 0))
			k.extrude(PackedVector2Array([Vector2(-6, -3), Vector2(6, -3), Vector2(6, 6), Vector2(2.5, 6), Vector2(2.5, 1), Vector2(-2.5, 1), Vector2(-2.5, 6), Vector2(-6, 6)]), 2.0, SILVER)
		"tape":
			k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 6, 0))
			k.sell(Vector3(9, 4, 9), 0.25, 1.0, col(pr, "col", Color(0.15, 0.15, 0.17)), 14, 4)
			k.sell(Vector3(4.5, 4.4, 4.5), 0.25, 1.0, Color(0.75, 0.6, 0.4), 12, 3)
		"crimp":
			k.xf = Transform3D(Basis(Vector3(0, 0, 1), 0.2), Vector3(0, 4, 0))
			k.box(Vector3(-2, 0, 0), Vector3(3, 22, 2), col(pr, "col", Color(0.85, 0.2, 0.15)))
			k.box(Vector3(3, 0, 0), Vector3(3, 22, 2), col(pr, "col", Color(0.85, 0.2, 0.15)))
			k.box(Vector3(0, 14, 0), Vector3(7, 9, 2.4), SILVER)
		"hdd":
			k.xf = Transform3D(L, Vector3(3, 8, 0))
			k.box(Vector3.ZERO, Vector3(14, 20, 3), SILVER)
			k.box(Vector3(0, -7, 1.6), Vector3(10, 3, 0.4), Color(0.15, 0.4, 0.2))
			k.xf = k.xf * Transform3D(Basis(), Vector3(0, 2, 1.6))
			k.extrude(MeshKit.circle(5, 14), 0.4, SILVER.lightened(0.2))
		"keyboard":
			k.xf = Transform3D(Basis(Vector3(0, 0, 1), 0.6), Vector3(2, 4, 0))
			k.box(Vector3.ZERO, Vector3(8, 34, 2.2), Color(0.15, 0.15, 0.17))
			for i in 6:
				for j in 2:
					k.box(Vector3(-1.8 + j * 3.6, -14 + i * 5.6, 1.4), Vector3(2.6, 4.4, 1.0), c if (i + j) % 5 == 0 else Color(0.85, 0.85, 0.88))
		"sketchbook", "script", "book":
			k.xf = Transform3D(L, Vector3(4, 10, 0))
			var bc := col(pr, "col", Color(0.2, 0.2, 0.22))
			k.box(Vector3.ZERO, Vector3(20, 26, 4.5 if t == "book" else 3.0), bc)
			k.box(Vector3(1, 0, 0), Vector3(18.5, 25, 3.4 if t == "book" else 2.0), Color(0.97, 0.95, 0.9))
			if t == "script":
				k.xf = k.xf * Transform3D(Basis(), Vector3(0, 4, 1.7))
				_text(k, str(pr.get("text", "AKT 3")), 0.8, 0.3, INK)
			if t == "sketchbook":
				k.xf = Transform3D.IDENTITY
				k.loft([{"y": -10, "x": 9, "z": 5, "rx": 1.0, "rz": 1.0}, {"y": 10, "x": 9, "z": 5, "rx": 1.0, "rz": 1.0}], Color(0.95, 0.75, 0.2), 6)
		"camcorder":
			k.xf = Transform3D(Basis(), Vector3(4, 6, 0))
			k.sell(Vector3(14, 8, 6), 0.3, 0.3, Color(0.15, 0.15, 0.17), 12, 6)
			k.xf = Transform3D(Basis(Vector3(0, 0, 1), -PI * 0.5), Vector3(19, 7, 0))
			k.sell(Vector3(5, 6, 5), 0.25, 1.0, Color(0.1, 0.1, 0.12), 12, 4)
			k.xf = Transform3D(Basis(Vector3(0, 0, 1), -PI * 0.5), Vector3(25, 7, 0))
			k.sell(Vector3(3.8, 0.6, 3.8), 0.25, 1.0, Color(0.35, 0.55, 0.9), 10, 3)
			k.xf = Transform3D.IDENTITY
			k.ball(Vector3(-4, 16, 0), Vector3(2, 1.4, 2), Color(0.85, 0.15, 0.15), 6, 3)
			k.box(Vector3(2, 8, -7), Vector3(10, 7, 1), Color(0.2, 0.3, 0.45))
		"gimbal":
			k.loft([{"y": -10, "rx": 2.8, "rz": 2.8}, {"y": 14, "rx": 2.6, "rz": 2.6}], Color(0.15, 0.15, 0.17), 8)
			k.box(Vector3(0, 18, 0), Vector3(3, 8, 3), Color(0.2, 0.2, 0.22))
			k.box(Vector3(0, 23, 0), Vector3(6, 12, 1.2), Color(0.1, 0.1, 0.12))
			k.box(Vector3(0, 23, 0.7), Vector3(5, 10.5, 0.3), Color(0.3, 0.55, 0.95))
		"stapler":
			k.xf = Transform3D(Basis(Vector3(0, 0, 1), 0.2), Vector3(4, 6, 0))
			k.box(Vector3.ZERO, Vector3(22, 3, 6), Color(0.15, 0.15, 0.17))
			k.box(Vector3(0, 4, 0), Vector3(20, 4, 5.4), c)
		"can":
			k.loft([{"y": -6, "rx": 4.4, "rz": 4.4}, {"y": 14, "rx": 4.4, "rz": 4.4}, {"y": 15.5, "rx": 3.6, "rz": 3.6}], c, 12)
			k.loft([{"y": 0, "rx": 4.6, "rz": 4.6}, {"y": 6, "rx": 4.6, "rz": 4.6}], col(pr, "col2", Color.WHITE), 12, false, false)
		"tester":
			k.xf = Transform3D(L, Vector3(3, 8, 0))
			k.box(Vector3.ZERO, Vector3(12, 20, 4), col(pr, "col", Color(0.95, 0.6, 0.1)))
			k.box(Vector3(0, 4, 2.2), Vector3(9, 7, 0.4), Color(0.25, 0.4, 0.3))
			for i in 4:
				k.box(Vector3(-3 + (i % 2) * 6, -4 - int(i / 2) * 4, 2.2), Vector3(3, 2.4, 0.6), Color(0.2, 0.2, 0.22))
		"streamdeck":
			k.xf = Transform3D(L * Basis(Vector3.RIGHT, -0.5), Vector3(4, 8, 0))
			k.box(Vector3.ZERO, Vector3(22, 14, 3), Color(0.1, 0.1, 0.12))
			for i in 15:
				k.box(Vector3(-8 + (i % 5) * 4, 4 - int(i / 5) * 4, 1.8), Vector3(3, 3, 0.6), Color.from_hsv(fmod(i * 0.13, 1.0), 0.6, 1.0))
		"multimeter":
			k.xf = Transform3D(L, Vector3(3, 8, 0))
			k.box(Vector3.ZERO, Vector3(13, 22, 4), Color(0.95, 0.75, 0.1))
			k.box(Vector3(0, 5, 2.2), Vector3(10, 6, 0.4), Color(0.6, 0.7, 0.55))
			k.xf = k.xf * Transform3D(Basis(), Vector3(0, -4, 2.2))
			k.extrude(MeshKit.circle(3.6, 12), 1.2, Color(0.15, 0.15, 0.17))
		"pen":
			k.xf = Transform3D(Basis(Vector3(0, 0, 1), -0.3), Vector3(0, 6, 0))
			k.loft([{"y": -12, "rx": 0.5, "rz": 0.5}, {"y": -9, "rx": 1.8, "rz": 1.8}, {"y": 14, "rx": 2.2, "rz": 2.2}], c, 8)
			k.loft([{"y": 4, "rx": 2.4, "rz": 2.4}, {"y": 5.5, "rx": 2.4, "rz": 2.4}], GOLD, 8, false, false)
		"walkie":
			k.box(Vector3(0, 6, 0), Vector3(6, 16, 4.5), Color(0.12, 0.12, 0.14))
			k.loft([{"y": 14, "x": -1.5, "rx": 0.9, "rz": 0.9}, {"y": 26, "x": -1.5, "rx": 0.7, "rz": 0.7}], INK, 6)
			k.box(Vector3(2.4, 9, 0), Vector3(0.6, 5, 3.4), Color(0.3, 0.8, 0.4))
		"thermo":
			k.xf = Transform3D(Basis(Vector3(0, 0, 1), -0.4), Vector3(2, 6, 0))
			k.box(Vector3.ZERO, Vector3(5, 16, 2), Color(0.95, 0.95, 0.97))
			k.box(Vector3(0, 3, 1.1), Vector3(3.4, 4, 0.3), Color(0.3, 0.5, 0.4))
			k.box(Vector3(0, -11, 0), Vector3(1.4, 8, 1.2), SILVER)
		"popcorn":
			var pf := func(u: float, _vv: float) -> Color:
				return Color(0.9, 0.15, 0.15) if int(u * 8.0) % 2 == 0 else Color.WHITE
			k.loft([{"y": -8, "rx": 6, "rz": 6}, {"y": 10, "rx": 8.5, "rz": 8.5}], pf, 16)
			for i in 9:
				k.ball(Vector3(cos(i * 2.1) * 5, 12 + (i % 3) * 2, sin(i * 2.1) * 5), Vector3(2.8, 2.4, 2.8), Color(1.0, 0.95, 0.7), 6, 4)
	k.xf = Transform3D.IDENTITY


# ------------------------------------------------------------------ Hüte (Kopf-Raum: Ursprung Kinn, Pixel, Z zur Kamera)

func build_hat(k: MeshKit, h: Dictionary) -> void:
	var t := str(h.get("t", ""))
	var top_y := m.head_top
	var hm: Dictionary = m.data.get("head_meta", {})
	var w := float(hm.get("brow_w", 0.7)) * m.head_size.x * 0.5
	var c := col(h, "col", m.col_accent)
	var y := top_y - float(h.get("sink", 14.0))
	match t:
		"police":
			k.ball(Vector3(0, y + 9, 0), Vector3(w * 1.05, 10, w * 0.9), c, 18, 8, 0.6, 1.0)
			k.loft([{"y": y - 2, "rx": w * 0.92, "rz": w * 0.82}, {"y": y + 6, "rx": w * 0.95, "rz": w * 0.85}], c.darkened(0.25), 18)
			k.loft([{"y": y + 0.5, "rx": w * 0.94, "rz": w * 0.84}, {"y": y + 3.5, "rx": w * 0.95, "rz": w * 0.85}], col(h, "band", Color(0.9, 0.9, 0.95)), 18, false, false)
			k.xf = Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, y - 3, w * 0.55))
			k.sell(Vector3(w * 0.75, 1.6, 9), 0.4, 1.0, INK, 14, 4)
			k.xf = Transform3D(Basis(), Vector3(0, y + 9, w * 0.88))
			var pts := PackedVector2Array()
			for i in 10:
				var an := PI * 0.5 + i * PI / 5.0
				pts.append(Vector2(cos(an), sin(an)) * (6.5 if i % 2 == 0 else 3.0))
			k.extrude(pts, 1.4, GOLD)
		"captain":
			var bandc := col(h, "band", INK)
			k.ball(Vector3(0, y + 10, 0), Vector3(w * 1.12, 9, w * 0.95), c, 18, 8, 0.55, 1.0)
			k.loft([{"y": y - 2, "rx": w * 0.92, "rz": w * 0.8}, {"y": y + 7, "rx": w * 0.98, "rz": w * 0.84}], bandc, 18)
			k.xf = Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(0, y - 3, w * 0.55))
			k.sell(Vector3(w * 0.78, 1.6, 10), 0.4, 1.0, INK, 14, 4)
			k.xf = Transform3D(Basis(), Vector3(0, y + 3, w * 0.84))
			k.box(Vector3(0, 0, 0), Vector3(w * 1.1, 1.4, 1.0), GOLD)
			k.xf = Transform3D(Basis(), Vector3(0, y + 11, w * 0.94))
			var anc := PackedVector2Array([Vector2(-1, 6), Vector2(1, 6), Vector2(1, -3), Vector2(5, -1), Vector2(4, -5), Vector2(0, -7), Vector2(-4, -5), Vector2(-5, -1), Vector2(-1, -3)])
			k.extrude(anc, 1.2, GOLD)
			k.box(Vector3(0, 4, 0), Vector3(6, 1.4, 1.2), GOLD)
		"jester":
			var cols := [col(h, "col", Color(0.85, 0.15, 0.2)), col(h, "col2", Color(1.0, 0.85, 0.2)), col(h, "col3", Color(0.2, 0.5, 0.95))]
			var jf := func(u: float, _vv: float) -> Color:
				return cols[int(u * 12.0) % 2]
			k.loft([{"y": y - 4, "rx": w * 1.02, "rz": w * 0.85}, {"y": y + 6, "rx": w * 0.98, "rz": w * 0.82}], jf, 18)
			for i in 3:
				var a := -0.9 + i * 0.9
				var tip := Vector3(sin(a) * w * 1.6, y + 34 - absf(a) * 6.0, 0)
				var pts := MeshKit.curve(PackedVector3Array([Vector3(sin(a) * w * 0.5, y + 4, 0), Vector3(sin(a) * w * 0.9, y + 26, 0), tip + Vector3(0, -2, 0), tip + Vector3(sin(a) * 6, -10, 0)]), 4)
				k.pipe(pts, Vector2(w * 0.32, w * 0.3), cols[i], 10, true)
				k.ball(tip + Vector3(sin(a) * 6, -13, 0), Vector3(4, 4, 4), GOLD, 8, 6)
		"cap":
			k.ball(Vector3(0, y + 6, 0), Vector3(w * 1.02, 13, w * 0.9), c, 18, 8, 0.9, 1.0)
			k.xf = Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, y - 1, w * 0.62))
			k.sell(Vector3(w * 0.7, 1.4, 12), 0.4, 1.0, col(h, "col2", c.darkened(0.2)), 14, 4)
			k.xf = Transform3D.IDENTITY
			if h.has("text"):
				k.xf = Transform3D(Basis(), Vector3(0, y + 8, w * 0.86))
				_text(k, str(h.text), 1.6, 0.8, col(h, "text_col", Color.WHITE))
		"beanie":
			k.ball(Vector3(0, y + 4, 0), Vector3(w * 1.04, 20, w * 0.92), c, 18, 9)
			k.loft([{"y": y - 4, "rx": w * 1.06, "rz": w * 0.94}, {"y": y + 4, "rx": w * 1.07, "rz": w * 0.95}], c.darkened(0.15), 18)
			k.ball(Vector3(0, y + 24, 0), Vector3(6, 6, 6), col(h, "col2", Color.WHITE), 10, 6)
		"beret":
			k.xf = Transform3D(Basis(Vector3(0, 0, 1), -0.2), Vector3(4, y + 6, 0))
			k.sell(Vector3(w * 1.2, 6, w * 1.0), 0.6, 1.0, c, 18, 6)
			k.ball(Vector3(0, 6, 0), Vector3(1.5, 3, 1.5), c.darkened(0.2), 6, 4)
		"headset":
			var hc := col(h, "col", Color(0.12, 0.12, 0.14))
			var pts := PackedVector3Array()
			for i in 13:
				var a := PI * i / 12.0
				pts.append(Vector3(cos(a) * w * 1.08, y - 22 + sin(a) * (top_y - y + 26), 0))
			k.pipe(pts, Vector2(2.2, 3.2), hc, 6, true)
			for s in [-1.0, 1.0]:
				k.xf = Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(s * w * 1.1, y - 30, 0))
				k.sell(Vector3(9, 4, 9), 0.5, 1.0, hc, 12, 5)
			k.xf = Transform3D.IDENTITY
			k.pipe(MeshKit.curve(PackedVector3Array([Vector3(w * 1.12, y - 34, 4), Vector3(w * 0.9, y - 60, 8), Vector3(w * 0.45, y - 70, 10)]), 4), 1.2, hc, 6, true)
			k.ball(Vector3(w * 0.42, y - 71, 10), Vector3(3.5, 3, 3.5), col(h, "mic", Color(0.3, 0.3, 0.32)), 8, 5)
		"hardhat":
			k.ball(Vector3(0, y + 2, 0), Vector3(w * 1.08, 22, w * 0.95), c, 18, 9, 0.8, 1.0)
			k.loft([{"y": y - 4, "rx": w * 1.22, "rz": w * 1.08}, {"y": y - 1, "rx": w * 1.24, "rz": w * 1.1}], c.darkened(0.12), 18)
		"crown":
			k.loft([{"y": y - 2, "rx": w * 0.9, "rz": w * 0.8}, {"y": y + 10, "rx": w * 0.95, "rz": w * 0.84}], GOLD, 18)
			for i in 5:
				var a := -1.0 + i * 0.5
				k.ball(Vector3(sin(a) * w * 0.9, y + 14, cos(a) * w * 0.8), Vector3(3, 5, 3), GOLD, 6, 4)
		"headband":
			k.loft([{"y": y - 18, "rx": w * 1.04, "rz": w * 0.9}, {"y": y - 10, "rx": w * 1.05, "rz": w * 0.92}], c, 18)
	k.xf = Transform3D.IDENTITY
