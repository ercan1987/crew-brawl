class_name MeshKit
extends RefCounted
## Baukasten für Dreiecksnetze mit Vertexfarben und bis zu zwei Knochen je Punkt.
## Gebaut wird in Modell-Einheiten (Pixel wie im 2D-Spiel); xf platziert und dreht Teile.
## Farben werden in Linear umgerechnet, weil der Renderer am Ende nach sRGB wandelt.

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var bo := PackedInt32Array()
var we := PackedFloat32Array()
var ix := PackedInt32Array()
var uv := PackedVector2Array()
var cur_uv := Vector2.ZERO
var use_uv := false
var xf := Transform3D.IDENTITY
var bind := [0, 0, 1.0]
var wfn := Callable()
var linear := false


func rigid(bone: int) -> MeshKit:
	bind = [bone, bone, 1.0]
	wfn = Callable()
	return self


func vert_count() -> int:
	return v.size()


static func sc(x: float, e: float) -> float:
	return signf(x) * pow(absf(x), e)


func _col(col) -> Color:
	var k: Color = col
	return k.srgb_to_linear() if linear else k


func _wt(p: Vector3) -> Array:
	if wfn.is_valid():
		return wfn.call(p)
	return bind


func _push(p: Vector3, nn: Vector3, col: Color, wt: Array) -> int:
	v.append(p)
	n.append(nn)
	c.append(col)
	uv.append(cur_uv)
	bo.append(int(wt[0]))
	bo.append(int(wt[1]))
	bo.append(0)
	bo.append(0)
	var wa: float = wt[2]
	if int(wt[0]) == int(wt[1]):
		wa = 1.0
	we.append(wa)
	we.append(1.0 - wa)
	we.append(0.0)
	we.append(0.0)
	return v.size() - 1


## Dreieck mit Windung passend zur Normalen (Godot: Vorderseite im Uhrzeigersinn)
func _tri(a: int, b: int, d: int) -> void:
	var nrm: Vector3 = n[a] + n[b] + n[d]
	if (v[b] - v[a]).cross(v[d] - v[a]).dot(nrm) > 0.0:
		ix.append(a)
		ix.append(d)
		ix.append(b)
	else:
		ix.append(a)
		ix.append(b)
		ix.append(d)


## Fläche aus Punktzeilen. ref: "global" (Mitte aller Punkte), "row" (Mitte je Zeile) oder "none".
## col: Color oder Callable(u, v) -> Color (u = Umfang 0..1 ab vorne, v = Zeile 0..1).
func grid(P: Array, col, wrap_u := true, ref := "global", cap0 := false, cap1 := false, flip := false) -> void:
	var rows := P.size()
	if rows < 2:
		return
	var cols: int = (P[0] as PackedVector3Array).size()
	var W: Array = []
	var gc := Vector3.ZERO
	var cnt := 0
	for r in P:
		var row := PackedVector3Array()
		for p in (r as PackedVector3Array):
			var q: Vector3 = xf * p
			row.append(q)
			gc += q
			cnt += 1
		W.append(row)
	gc /= maxf(cnt, 1)
	var N: Array = []
	var cens: Array = []
	for j in rows:
		var row: PackedVector3Array = W[j]
		var cen := Vector3.ZERO
		for p in row:
			cen += p
		cen /= cols
		cens.append(cen)
	for j in rows:
		var row: PackedVector3Array = W[j]
		var nr := PackedVector3Array()
		var j0 := maxi(j - 1, 0)
		var j1 := mini(j + 1, rows - 1)
		for i in cols:
			var i0 := (i - 1 + cols) % cols if wrap_u else maxi(i - 1, 0)
			var i1 := (i + 1) % cols if wrap_u else mini(i + 1, cols - 1)
			var du: Vector3 = row[i1] - row[i0]
			var dv: Vector3 = (W[j1] as PackedVector3Array)[i] - (W[j0] as PackedVector3Array)[i]
			var nn := du.cross(dv)
			var refp: Vector3 = gc if ref == "global" else cens[j]
			if nn.length_squared() < 1e-10:
				nn = row[i] - refp
			nn = nn.normalized()
			if ref != "none" and nn.dot(row[i] - refp) < 0.0:
				nn = -nn
			if flip:
				nn = -nn
			nr.append(nn)
		N.append(nr)
	var fn: bool = col is Callable
	var ucount := cols if wrap_u else cols - 1
	for j in rows - 1:
		var ra: PackedVector3Array = W[j]
		var rb: PackedVector3Array = W[j + 1]
		var na: PackedVector3Array = N[j]
		var nb: PackedVector3Array = N[j + 1]
		for i in ucount:
			var i2 := (i + 1) % cols
			var cc: Color = _col((col as Callable).call((i + 0.5) / float(ucount), (j + 0.5) / float(rows - 1)) if fn else col)
			var a := _push(ra[i], na[i], cc, _wt(ra[i]))
			var b := _push(ra[i2], na[i2], cc, _wt(ra[i2]))
			var d := _push(rb[i2], nb[i2], cc, _wt(rb[i2]))
			var e := _push(rb[i], nb[i], cc, _wt(rb[i]))
			_tri(a, b, d)
			_tri(a, d, e)
	for k in 2:
		if (k == 0 and not cap0) or (k == 1 and not cap1):
			continue
		var j := 0 if k == 0 else rows - 1
		var row: PackedVector3Array = W[j]
		var cen: Vector3 = cens[j]
		var cn: Vector3 = (cen - gc).normalized() if ref != "row" or rows < 2 else (cen - cens[1 if k == 0 else rows - 2]).normalized()
		if cn.length_squared() < 0.5:
			cn = Vector3.UP
		var cc: Color = _col((col as Callable).call(0.0, 0.0 if k == 0 else 1.0) if fn else col)
		var ci := _push(cen, cn, cc, _wt(cen))
		for i in ucount:
			var i2 := (i + 1) % cols
			var a := _push(row[i], cn, cc, _wt(row[i]))
			var b := _push(row[i2], cn, cc, _wt(row[i2]))
			_tri(ci, a, b)


## Superellipsoid: e1 steuert das Profil oben/unten (klein = flach wie ein Zylinder),
## e2 den Querschnitt (1 = rund, klein = eckig). Mittelpunkt = xf.origin.
func sell(r: Vector3, e1: float, e2: float, col, nu := 16, nv := 10) -> void:
	var P: Array = []
	for j in nv + 1:
		var eta := lerpf(-PI * 0.5 + 0.06, PI * 0.5 - 0.06, j / float(nv))
		var row := PackedVector3Array()
		var ce := sc(cos(eta), e1)
		var se := sc(sin(eta), e1)
		for i in nu:
			var om := TAU * i / nu
			row.append(Vector3(r.x * ce * sc(cos(om), e2), r.y * se, r.z * ce * sc(sin(om), e2)))
		P.append(row)
	grid(P, col, true, "global", true, true)


func ball(center: Vector3, r: Vector3, col, nu := 14, nv := 9, e1 := 1.0, e2 := 1.0) -> void:
	var old := xf
	xf = xf * Transform3D(Basis(), center)
	sell(r, e1, e2, col, nu, nv)
	xf = old


## Senkrechter Schlauch aus Ringen {y, x, z, rx, rz, e}; Umfang beginnt vorne (+X), dann +Z.
func loft(rings: Array, col, nu := 20, cap0 := true, cap1 := true) -> void:
	var P: Array = []
	for r in rings:
		var d: Dictionary = r
		var row := PackedVector3Array()
		var e: float = d.get("e", 1.0)
		for i in nu:
			var om := TAU * i / nu
			row.append(Vector3(float(d.get("x", 0.0)) + float(d.rx) * sc(cos(om), e), float(d.y), float(d.get("z", 0.0)) + float(d.rz) * sc(sin(om), e)))
		P.append(row)
	grid(P, col, true, "row", cap0, cap1)


## Rohr entlang einer Punktfolge (Kabel, Gurte, Ketten). rad: float oder Vector2 (flaches Band).
func pipe(pts: PackedVector3Array, rad, col, nu := 8, cap := true, up_hint := Vector3.UP) -> void:
	var cnt := pts.size()
	if cnt < 2:
		return
	var P: Array = []
	var prev := Vector3.ZERO
	for k in cnt:
		var t: Vector3 = (pts[mini(k + 1, cnt - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var nm: Vector3
		if k == 0:
			var h := up_hint if absf(t.dot(up_hint)) < 0.95 else Vector3.RIGHT
			nm = t.cross(h).normalized()
		else:
			nm = (prev - t * prev.dot(t)).normalized()
		prev = nm
		var bn := t.cross(nm)
		var rr: Vector2 = rad if rad is Vector2 else Vector2(rad, rad)
		var row := PackedVector3Array()
		for i in nu:
			var a := TAU * i / nu
			row.append(pts[k] + nm * cos(a) * rr.x + bn * sin(a) * rr.y)
		P.append(row)
	grid(P, col, true, "row", cap, cap)


## Glatte Kurve durch Stützpunkte (Catmull-Rom)
static func curve(ctrl: PackedVector3Array, per := 4) -> PackedVector3Array:
	var out := PackedVector3Array()
	var m := ctrl.size()
	for k in m - 1:
		var p0 := ctrl[maxi(k - 1, 0)]
		var p1 := ctrl[k]
		var p2 := ctrl[k + 1]
		var p3 := ctrl[mini(k + 2, m - 1)]
		for s in per:
			var t := s / float(per)
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(ctrl[m - 1])
	return out


## Flache Form (2D-Umriss in XY) mit Dicke entlang Z, harte Kanten.
func extrude(poly: PackedVector2Array, depth: float, col, back_col = null) -> void:
	var tris := Geometry2D.triangulate_polygon(poly)
	if tris.is_empty():
		return
	var cc := _col(col)
	var cb := _col(back_col if back_col != null else col)
	var area := 0.0
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		area += a.x * b.y - b.x * a.y
	var nz := (xf.basis * Vector3(0, 0, 1)).normalized()
	for side in 2:
		var z := depth * 0.5 if side == 0 else -depth * 0.5
		var nn := nz if side == 0 else -nz
		var base := v.size()
		for p in poly:
			var q: Vector3 = xf * Vector3(p.x, p.y, z)
			_push(q, nn, cc if side == 0 else cb, _wt(q))
		for t in range(0, tris.size(), 3):
			_tri(base + tris[t], base + tris[t + 1], base + tris[t + 2])
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var e := (b - a).normalized()
		var on := Vector2(e.y, -e.x) if area > 0.0 else Vector2(-e.y, e.x)
		var nn := (xf.basis * Vector3(on.x, on.y, 0.0)).normalized()
		var q0: Vector3 = xf * Vector3(a.x, a.y, depth * 0.5)
		var q1: Vector3 = xf * Vector3(b.x, b.y, depth * 0.5)
		var q2: Vector3 = xf * Vector3(b.x, b.y, -depth * 0.5)
		var q3: Vector3 = xf * Vector3(a.x, a.y, -depth * 0.5)
		var i0 := _push(q0, nn, cc, _wt(q0))
		var i1 := _push(q1, nn, cc, _wt(q1))
		var i2 := _push(q2, nn, cc, _wt(q2))
		var i3 := _push(q3, nn, cc, _wt(q3))
		_tri(i0, i1, i2)
		_tri(i0, i2, i3)


## Quader mit harten Kanten (Mittelpunkt, Größe), im Raum von xf
func box(center: Vector3, size: Vector3, col) -> void:
	var cc := _col(col)
	var h := size * 0.5
	var faces := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	for f in faces:
		var nl: Vector3 = f[0]
		var a: Vector3 = f[1]
		var b: Vector3 = f[2]
		var fc := center + nl * h.abs().dot(nl.abs())
		var ea := a * h.abs().dot(a.abs())
		var eb := b * h.abs().dot(b.abs())
		var nn := (xf.basis * nl).normalized()
		var base := v.size()
		for q in [fc - ea - eb, fc + ea - eb, fc + ea + eb, fc - ea + eb]:
			var w: Vector3 = xf * q
			_push(w, nn, cc, _wt(w))
		_tri(base, base + 1, base + 2)
		_tri(base, base + 2, base + 3)


## Viereck mit Farben je Ecke (Verläufe für Himmel, Wasser, Licht). Punkte im Uhrzeigersinn von vorne.
func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, ca: Color, cb: Color, cd: Color, ce: Color, nn := Vector3.ZERO) -> void:
	var p0: Vector3 = xf * a
	var p1: Vector3 = xf * b
	var p2: Vector3 = xf * d
	var p3: Vector3 = xf * e
	var nrm := nn if nn != Vector3.ZERO else (p1 - p0).cross(p3 - p0).normalized()
	var i0 := _push(p0, nrm, _col(ca), _wt(p0))
	var i1 := _push(p1, nrm, _col(cb), _wt(p1))
	var i2 := _push(p2, nrm, _col(cd), _wt(p2))
	var i3 := _push(p3, nrm, _col(ce), _wt(p3))
	ix.append(i0)
	ix.append(i1)
	ix.append(i2)
	ix.append(i0)
	ix.append(i2)
	ix.append(i3)


## Kreisförmiges Polygon (für Scheiben, Abzeichen, Linsen)
static func circle(r: float, seg := 16, rx := -1.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in seg:
		var a := TAU * i / seg
		out.append(Vector2(cos(a) * (r if rx < 0.0 else rx), sin(a) * r))
	return out


static func rrect(w: float, h: float, r: float, seg := 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	var cs := [Vector2(w * 0.5 - r, h * 0.5 - r), Vector2(-w * 0.5 + r, h * 0.5 - r), Vector2(-w * 0.5 + r, -h * 0.5 + r), Vector2(w * 0.5 - r, -h * 0.5 + r)]
	for k in 4:
		for s in seg + 1:
			var a := PI * 0.5 * k + PI * 0.5 * s / seg
			out.append((cs[k] as Vector2) + Vector2(cos(a), sin(a)) * r)
	return out


## Pixel-Schrift (3x5) als kleine Blöcke: für Aufdrucke wie POLIZEI oder SECURITY.
const FONT := {
	"A": ["010", "101", "111", "101", "101"], "B": ["110", "101", "110", "101", "110"], "C": ["011", "100", "100", "100", "011"],
	"D": ["110", "101", "101", "101", "110"], "E": ["111", "100", "110", "100", "111"], "F": ["111", "100", "110", "100", "100"],
	"G": ["011", "100", "101", "101", "011"], "H": ["101", "101", "111", "101", "101"], "I": ["111", "010", "010", "010", "111"],
	"J": ["001", "001", "001", "101", "010"], "K": ["101", "101", "110", "101", "101"], "L": ["100", "100", "100", "100", "111"],
	"M": ["101", "111", "111", "101", "101"], "N": ["110", "101", "101", "101", "101"], "O": ["010", "101", "101", "101", "010"],
	"P": ["110", "101", "110", "100", "100"], "Q": ["010", "101", "101", "110", "011"], "R": ["110", "101", "110", "101", "101"],
	"S": ["011", "100", "010", "001", "110"], "T": ["111", "010", "010", "010", "010"], "U": ["101", "101", "101", "101", "111"],
	"V": ["101", "101", "101", "101", "010"], "W": ["101", "101", "111", "111", "101"], "X": ["101", "101", "010", "101", "101"],
	"Y": ["101", "101", "010", "010", "010"], "Z": ["111", "001", "010", "100", "111"], "0": ["111", "101", "101", "101", "111"],
	"1": ["010", "110", "010", "010", "111"], "2": ["110", "001", "010", "100", "111"], "3": ["110", "001", "010", "001", "110"],
	"4": ["101", "101", "111", "001", "001"], "5": ["111", "100", "110", "001", "110"], "9": ["111", "101", "111", "001", "110"],
	"+": ["000", "010", "111", "010", "000"], "!": ["010", "010", "010", "000", "010"], "-": ["000", "000", "111", "000", "000"],
	"<": ["001", "010", "100", "010", "001"], ">": ["100", "010", "001", "010", "100"], "/": ["001", "001", "010", "100", "100"],
	"Ä": ["101", "010", "101", "111", "101"], "Ü": ["101", "000", "101", "101", "111"], "Ö": ["101", "010", "101", "101", "010"],
	".": ["000", "000", "000", "000", "010"], " ": ["000", "000", "000", "000", "000"],
}


## Text in der Ebene XY von xf, zentriert; cell = Kantenlänge eines Pixels
func text(s: String, cell: float, depth: float, col) -> void:
	var chars := s.to_upper()
	var wpx := chars.length() * 4 - 1
	var x0 := -wpx * cell * 0.5
	for ci in chars.length():
		var g: Array = FONT.get(chars[ci], FONT[" "])
		for ry in 5:
			var line: String = g[ry]
			var run := -1
			for rx in 4:
				var on := rx < 3 and line[rx] == "1"
				if on and run < 0:
					run = rx
				elif not on and run >= 0:
					var len := rx - run
					var cx := x0 + (ci * 4 + run + len * 0.5) * cell
					box(Vector3(cx, (2.0 - ry) * cell, 0.0), Vector3(len * cell, cell, depth), col)
					run = -1


func commit(skinned := true, mesh: ArrayMesh = null) -> ArrayMesh:
	if mesh == null:
		mesh = ArrayMesh.new()
	if v.is_empty():
		return mesh
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	if use_uv:
		arr[Mesh.ARRAY_TEX_UV] = uv
	if skinned:
		arr[Mesh.ARRAY_BONES] = bo
		arr[Mesh.ARRAY_WEIGHTS] = we
	arr[Mesh.ARRAY_INDEX] = ix
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh
