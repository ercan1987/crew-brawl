class_name Stage3D
extends Node3D
## 3D-Arenen. Die Spiellogik bleibt in smash_stage.gd (2D); hier entsteht die sichtbare Bühne.
## Gebaut wird in Pixeln wie das 2D-Spiel, aber y nach oben: Bühnenboden (2D y = 600) liegt bei Y = -600.
## Z = Tiefe (positiv zur Kamera). Knoten werden mit S auf Welt-Einheiten skaliert.

const S := CharModel.S
const ToonShader := preload("res://shaders/toon.gdshader")
const OutlineShader := preload("res://shaders/outline.gdshader")
const UnlitShader := preload("res://shaders/unlit.gdshader")
const GlowShader := preload("res://shaders/glow.gdshader")
const LedShader := preload("res://shaders/leds.gdshader")
const FY := -600.0

var stage := "studio"
var sky := Color(0.05, 0.05, 0.1)
var light := {}
var mats: Array = []
var plat_nodes: Array = []      # [Node3D, plat-Dictionary]
var anim: Array = []            # Callables(t)
var t := 0.0
var L := 0.0                    # linke Bühnenkante
var R := 0.0                    # rechte Bühnenkante
var CX := 1000.0
var logic_ref = null
var hype := 0.0               # Publikum tobt nach harten Treffern / K.O.s
var density := 1.0            # Anteil der Statisten/Teilchen (Handy/schwache Grafik weniger)
var swarm_skip := 1             # bei schwacher Grafik Statisten seltener bewegen
var rng := RandomNumberGenerator.new()

# Sammel-Netze je Material
var kt: MeshKit                 # Cel-Shading mit Umriss
var kn: MeshKit                 # Cel-Shading ohne Umriss (Hintergrund)
var ku: MeshKit                 # ungeschattet
var kg: MeshKit                 # additives Licht
var kl: MeshKit                 # LEDs


func _new_kits() -> void:
	kt = MeshKit.new()
	kn = MeshKit.new()
	ku = MeshKit.new()
	kg = MeshKit.new()
	kl = MeshKit.new()
	kl.use_uv = true


func mat(kind: String, prio := 0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.render_priority = prio
	match kind:
		"toon", "toon_flat":
			m.shader = ToonShader
			m.set_shader_parameter("key_dir", light.dir)
			m.set_shader_parameter("key_col", light.key)
			m.set_shader_parameter("amb_top", light.top)
			m.set_shader_parameter("amb_bot", light.bot)
			m.set_shader_parameter("rim_col", light.rim)
			m.set_shader_parameter("rim_amt", 0.22)
			m.set_shader_parameter("key_amt", light.get("key_amt", 0.62))
			if kind == "toon":
				var o := ShaderMaterial.new()
				o.shader = OutlineShader
				o.set_shader_parameter("width", 3.0)
				m.next_pass = o
				mats.append(o)
		"unlit":
			m.shader = UnlitShader
		"glow":
			m.shader = GlowShader
		"leds":
			m.shader = LedShader
	mats.append(m)
	return m


func add_kit(k: MeshKit, kind := "toon", parent: Node3D = null) -> MeshInstance3D:
	if k.vert_count() == 0:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(false)
	mi.material_override = mat(kind)
	mi.scale = Vector3(S, S, S)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(mi)
	return mi


## Knoten in Pixel-Koordinaten (Y nach oben) für bewegte Teile
func holder(pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos * S
	add_child(n)
	return n


func build(name: String, logic) -> void:
	_build(name, logic)


func _build(name: String, logic) -> void:
	density = [0.4, 0.7, 1.0][clampi(Game.gfx_level, 0, 2)]
	if OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile"):
		density = minf(density, 0.55)
	if Game.main and "--lowdens" in Game.main._args:
		density = 0.3
	stage = name
	L = logic.stage_l
	R = logic.stage_r
	CX = logic.cx
	_new_kits()
	light = {"dir": Vector3(-0.45, 0.8, 0.55), "key": Color(1, 0.95, 0.88), "top": Color(0.62, 0.64, 0.82), "bot": Color(0.36, 0.3, 0.42), "rim": Color(1, 0.75, 0.45)}
	logic_ref = logic
	rng.seed = hash(name)
	if has_method("_" + name):
		call("_" + name, logic)
	else:
		_studio(logic)
	if has_method("_life_" + name):
		call("_life_" + name, logic)
	add_kit(kt, "toon")
	add_kit(kn, "toon_flat")
	add_kit(ku, "unlit")
	add_kit(kl, "leds")
	var g := add_kit(kg, "glow")
	if g:
		g.sorting_offset = 10.0


func update(_logic) -> void:
	t += get_process_delta_time()
	for e in plat_nodes:
		var n: Node3D = e[0]
		var p: Dictionary = e[1]
		var dx := float(p.x0) - float(p.base_x0)
		var dh := float(p.h) - float(p.base_h)
		n.position = Vector3(dx * S, dh * S, 0)
		if mode(p) == "blink":
			n.visible = bool(p.active) and not (bool(p.warn) and fmod(t, 0.22) < 0.09)
	for a in anim:
		(a as Callable).call(t)


func set_dim(d: float) -> void:
	for m in mats:
		(m as ShaderMaterial).set_shader_parameter("dim", d)


# ------------------------------------------------------------------ Bausteine

## Himmel als Verlauf weit hinten
func sky_grad(cols: Array, z := -9000.0, w := 60000.0, y0 := -6000.0, y1 := 9000.0) -> void:
	var n := cols.size() - 1
	for i in n:
		var ya := lerpf(y0, y1, i / float(n))
		var yb := lerpf(y0, y1, (i + 1) / float(n))
		var ca: Color = cols[i]
		var cb: Color = cols[i + 1]
		ku.quad(Vector3(CX - w, ya, z), Vector3(CX + w, ya, z), Vector3(CX + w, yb, z), Vector3(CX - w, yb, z), ca, ca, cb, cb, Vector3.BACK)


## Hauptbühne: Deckschicht + Körper (Profil), vorne Kantenlicht
func main_body(top_col: Color, side_col: Color, depth: float, top_h := 26.0, under := 250.0, taper := 120.0) -> void:
	var w := R - L
	kt.box(Vector3(CX, FY - top_h * 0.5, 0), Vector3(w, top_h, depth), top_col)
	var y0 := FY - top_h
	var prof := PackedVector2Array([Vector2(L + 6, y0), Vector2(R - 6, y0), Vector2(R - taper * 0.4, y0 - under * 0.45), Vector2(R - taper, y0 - under), Vector2(L + taper, y0 - under), Vector2(L + taper * 0.4, y0 - under * 0.45)])
	kt.xf = Transform3D.IDENTITY
	kt.extrude(prof, depth - 30.0, side_col, side_col.darkened(0.3))


func edge_light(col: Color, depth: float, y := FY - 26.0, h := 6.0) -> void:
	ku.box(Vector3(CX, y, depth * 0.5 - 12.0), Vector3(R - L - 20.0, h, 4.0), col)
	kg.quad(Vector3(L, y - 30, depth * 0.5 - 8), Vector3(R, y - 30, depth * 0.5 - 8), Vector3(R, y + 20, depth * 0.5 - 8), Vector3(L, y + 20, depth * 0.5 - 8), Color(col, 0.0), Color(col, 0.0), Color(col, 0.35), Color(col, 0.35))


## Plattform-Knoten mit eigenem Netz (bewegt sich mit der Logik)
func plat_holder(p: Dictionary) -> Array:
	var n := Node3D.new()
	add_child(n)
	plat_nodes.append([n, p])
	var k := MeshKit.new()
	var ku2 := MeshKit.new()
	var kg2 := MeshKit.new()
	return [n, k, ku2, kg2]


func plat_commit(h: Array) -> void:
	add_kit(h[1], "toon", h[0])
	add_kit(h[2], "unlit", h[0])
	var g := add_kit(h[3], "glow", h[0])
	if g:
		g.sorting_offset = 10.0


## Rote Warnleuchten auf einer Plattform: blinken, solange p.warn (z. B. Zug fährt gleich ab)
func warn_lamps(p: Dictionary, node: Node3D, pts: Array) -> void:
	var k := MeshKit.new()
	for q: Vector3 in pts:
		k.ball(q, Vector3(12, 12, 12), Color(1, 0.15, 0.1), 8, 5)
		halo(k, q + Vector3(0, 0, 14), 90.0, Color(1, 0.2, 0.1), 0.9)
	var mi := add_kit(k, "glow", node)
	mi.visible = false
	anim.append(func(tt: float) -> void:
		mi.visible = bool(p.warn) and fmod(tt, 0.3) < 0.18)


func mvd(p: Dictionary) -> Dictionary:
	var m: Dictionary = p.mv
	return m if not m.is_empty() else p.get("fmv", {})


func mode(p: Dictionary) -> String:
	return str(mvd(p).get("mode", ""))


## Linienbus: Dach = Plattform (Oberkante y), Karosserie darunter
func bus(k: MeshKit, u: MeshKit, g: MeshKit, x: float, w: float, y: float, col := Color(0.92, 0.82, 0.18), label := "LINIE 708") -> void:
	k.box(Vector3(x, y - 10, -100), Vector3(w + 20, 20, 230), col.lightened(0.5))
	k.box(Vector3(x, y - 115, -100), Vector3(w + 20, 190, 220), col)
	u.box(Vector3(x, y - 78, 11), Vector3(w - 40, 70, 2), Color(0.55, 0.75, 0.95))
	for i in 7:
		k.box(Vector3(x - w * 0.5 + 20 + i * (w - 40) / 6.0, y - 78, 12), Vector3(8, 74, 3), col.darkened(0.2))
	for s: float in [-1.0, 1.0]:
		k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x + s * w * 0.32, y - 205, 12))
		k.sell(Vector3(36, 14, 36), 0.3, 1.0, Color(0.06, 0.06, 0.07), 14, 4)
		k.xf = Transform3D.IDENTITY
		u.box(Vector3(x + s * (w * 0.5 + 11), y - 175, -40), Vector3(4, 26, 60), Color(1.0, 0.95, 0.7))
		halo(g, Vector3(x + s * (w * 0.5 + 30), y - 175, 20), 130.0, Color(1.0, 0.9, 0.6), 0.4)
	u.xf = Transform3D(Basis(), Vector3(x, y - 150, 13))
	u.text(label, 4.5, 2.0, Color(0.12, 0.12, 0.2))
	u.xf = Transform3D.IDENTITY


func px(p: Dictionary) -> Array:
	return [float(p.base_x0), float(p.base_x1), FY + float(p.h)]


## Fenster als ungeschattete Rechtecke auf einer Fassade (Z = Vorderseite)
func windows(x0: float, x1: float, y0: float, y1: float, z: float, cw: float, ch: float, gx: float, gy: float, lit: Color, dark: Color, seed: int, p_lit := 0.55) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var y := y0
	while y + ch <= y1:
		var x := x0
		while x + cw <= x1:
			var on := r.randf() < p_lit
			var c := lit.lerp(lit.lightened(0.3), r.randf() * 0.5) if on else dark
			ku.quad(Vector3(x, y, z), Vector3(x + cw, y, z), Vector3(x + cw, y + ch, z), Vector3(x, y + ch, z), c, c, c.darkened(0.15), c.darkened(0.15), Vector3.BACK)
			if on and r.randf() < 0.18:
				kg.quad(Vector3(x - cw * 0.6, y - ch * 0.4, z + 2), Vector3(x + cw * 1.6, y - ch * 0.4, z + 2), Vector3(x + cw * 1.6, y + ch * 1.4, z + 2), Vector3(x - cw * 0.6, y + ch * 1.4, z + 2), Color(lit, 0.0), Color(lit, 0.0), Color(lit, 0.12), Color(lit, 0.12))
			x += gx
		y += gy


## Lichtkegel (additiv) von a nach unten, Breite w
func cone(k: MeshKit, top: Vector3, bottom_y: float, w0: float, w1: float, c: Color, a := 0.22) -> void:
	var b := Vector3(top.x, bottom_y, top.z)
	k.quad(top + Vector3(-w0, 0, 0), top + Vector3(w0, 0, 0), b + Vector3(w1, 0, 0), b + Vector3(-w1, 0, 0), Color(c, a), Color(c, a), Color(c, 0.0), Color(c, 0.0))


func halo(k: MeshKit, c: Vector3, r: float, col: Color, a := 0.5) -> void:
	var seg := 16
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		k.quad(c, c, c + Vector3(cos(a1), sin(a1), 0) * r, c + Vector3(cos(a0), sin(a0), 0) * r, Color(col, a), Color(col, a), Color(col, 0.0), Color(col, 0.0))


## Haus mit Fenstern und Dach (Hintergrund, ohne Umriss)
func building(x: float, z: float, w: float, h: float, d: float, col: Color, win: Color, seed: int, roof := "flat", base_y := FY - 400.0, p_lit := 0.5) -> void:
	kn.box(Vector3(x, base_y + h * 0.5, z), Vector3(w, h, d), col)
	match roof:
		"gable":
			kn.xf = Transform3D(Basis(), Vector3(x, base_y + h, z))
			kn.extrude(PackedVector2Array([Vector2(-w * 0.55, 0), Vector2(w * 0.55, 0), Vector2(0, w * 0.45)]), d + 10.0, col.darkened(0.3))
			kn.xf = Transform3D.IDENTITY
		"step":
			kn.box(Vector3(x, base_y + h + 30, z), Vector3(w * 0.6, 60, d * 0.8), col.darkened(0.1))
	windows(x - w * 0.5 + w * 0.12, x + w * 0.5 - w * 0.12, base_y + 60.0, base_y + h - 40.0, z + d * 0.5 + 1.0, w * 0.12, h * 0.07 if h > 600 else 46.0, w * 0.2, h * 0.11 if h > 600 else 90.0, win, col.darkened(0.45), seed, p_lit)


func person(k: MeshKit, p: Vector3, s: float, body: Color, skin: Color, hat := Color(0, 0, 0, 0)) -> void:
	k.ball(p + Vector3(0, 30 * s, 0), Vector3(16, 30, 12) * s, body, 8, 5)
	k.ball(p + Vector3(0, 72 * s, 0), Vector3(12, 13, 12) * s, skin, 8, 5)
	if hat.a > 0.0:
		k.ball(p + Vector3(0, 84 * s, 0), Vector3(13, 6, 13) * s, hat, 8, 4, 0.6)


# ------------------------------------------------------------------ Leben: bewegte Statisten, Teilchen, Fahrzeuge

## Schwarm (MultiMesh): n Kopien eines Netzes, fn(i, t) -> Transform3D in Pixeln
func swarm(k: MeshKit, kind: String, n: int, fn: Callable, every := 1) -> MultiMeshInstance3D:
	if k.vert_count() == 0 or n <= 0:
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = k.commit(false)
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat(kind)
	mi.scale = Vector3(S, S, S)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind == "glow":
		mi.sorting_offset = 10.0
	add_child(mi)
	var frame := [0]
	var buf := PackedFloat32Array()
	buf.resize(n * 12)
	var fill := func(tt: float) -> void:
		for i in n:
			var tr: Transform3D = fn.call(i, tt)
			var j := i * 12
			var b := tr.basis
			buf[j] = b.x.x; buf[j + 1] = b.y.x; buf[j + 2] = b.z.x; buf[j + 3] = tr.origin.x
			buf[j + 4] = b.x.y; buf[j + 5] = b.y.y; buf[j + 6] = b.z.y; buf[j + 7] = tr.origin.y
			buf[j + 8] = b.x.z; buf[j + 9] = b.y.z; buf[j + 10] = b.z.z; buf[j + 11] = tr.origin.z
		mm.buffer = buf
	var cb := func(tt: float) -> void:
		frame[0] += 1
		var ev: int = every * swarm_skip
		if ev > 1 and frame[0] % ev != 0:
			return
		if not mi.visible:
			return
		fill.call(tt)
	fill.call(0.0)
	mm.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	anim.append(cb)
	return mi


## Chibi-Statist; Ursprung = Füße, Blick nach +Z
func person_kit(body: Color, legs: Color, skin: Color, hair: Color, hat := Color(0, 0, 0, 0), prop := "") -> MeshKit:
	var k := MeshKit.new()
	k.ball(Vector3(0, 54, 0), Vector3(17, 25, 13), body, 7, 4)
	for s: float in [-1.0, 1.0]:
		k.ball(Vector3(s * 7.0, 18, 0), Vector3(6.5, 18, 6.5), legs, 5, 3)
		k.ball(Vector3(s * 7.0, 4, 3), Vector3(6, 4.5, 9), Color(0.12, 0.12, 0.14), 4, 3)
		k.ball(Vector3(s * 19.0, 58, 0), Vector3(5.5, 16, 5.5), body.darkened(0.1), 5, 3)
	k.ball(Vector3(0, 94, 0), Vector3(16, 17, 16), skin, 7, 4)
	k.ball(Vector3(0, 101, -3), Vector3(16.5, 11, 16.5), hair, 7, 3)
	if hat.a > 0.0:
		k.ball(Vector3(0, 110, 0), Vector3(18, 7, 18), hat, 7, 3, 0.5)
	match prop:
		"flag":
			k.pipe(PackedVector3Array([Vector3(19, 60, 6), Vector3(19, 170, 6)]), 1.6, Color(0.3, 0.25, 0.2), 5, false)
			k.box(Vector3(38, 152, 6), Vector3(38, 26, 1.5), hat if hat.a > 0.0 else Color(0.9, 0.15, 0.2))
		"umbrella":
			k.pipe(PackedVector3Array([Vector3(14, 60, 10), Vector3(14, 150, 10)]), 1.5, Color(0.15, 0.15, 0.17), 5, false)
			k.xf = Transform3D(Basis(), Vector3(14, 150, 10))
			k.sell(Vector3(55, 18, 55), 0.6, 1.0, hat if hat.a > 0.0 else Color(0.85, 0.2, 0.25), 12, 5)
			k.xf = Transform3D.IDENTITY
		"glass":
			k.ball(Vector3(19, 74, 10), Vector3(5, 9, 5), Color(0.95, 0.75, 0.25), 6, 4)
	return k


const CROWD_COLS := [Color(0.85, 0.2, 0.25), Color(0.2, 0.45, 0.85), Color(0.95, 0.75, 0.2), Color(0.25, 0.65, 0.35), Color(0.6, 0.3, 0.7), Color(0.9, 0.5, 0.2)]
const SKINS := [Color(0.93, 0.76, 0.63), Color(0.8, 0.6, 0.46), Color(0.56, 0.39, 0.29)]
const HAIRS := [Color(0.2, 0.14, 0.1), Color(0.55, 0.4, 0.2), Color(0.85, 0.7, 0.4), Color(0.1, 0.08, 0.08)]


## Zufallswerte je Instanz vorab (spart RNG pro Bild)
func rnd_table(n: int, k: int, seed: int) -> PackedFloat32Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var a := PackedFloat32Array()
	a.resize(n * k)
	for i in n * k:
		a[i] = r.randf()
	return a


## Publikum, das hüpft und jubelt (wave = La-Ola-Welle); Reihen steigen nach hinten an
func crowd(x0: float, x1: float, y: float, z: float, rows: int, sc: float, bounce: float, wave := false, cols: Array = [], hat := Color(0, 0, 0, 0), prop := "", row_dy := 110.0, row_dz := 170.0) -> void:
	if cols.is_empty():
		cols = CROWD_COLS
	var per_row := int((x1 - x0) / (62.0 * sc))
	var variants := 3
	for v in variants:
		var k := person_kit(cols[(v * 2 + 1) % cols.size()], Color(0.2, 0.22, 0.3), SKINS[v % 3], HAIRS[v], hat, prop if v != 1 else "")
		var n := int(per_row * rows / float(variants) * density)
		var R6 := rnd_table(n, 5, v * 1000 + int(z))
		var fn := func(i: int, tt: float) -> Transform3D:
			var row := i % rows
			var x := x0 + R6[i * 5] * (x1 - x0)
			var hy := 1.0 + hype * 2.6
			var b := absf(sin(tt * (4.0 + R6[i * 5 + 1] * 2.5) * (1.0 + hype * 0.6) + R6[i * 5 + 2] * TAU)) * bounce * hy * (0.4 + R6[i * 5 + 3] * 0.6)
			if wave:
				var span := (x1 - x0) * 1.6
				var wv := x0 - (x1 - x0) * 0.3 + fmod(tt * 420.0, span)
				var dd := (x - wv) / 170.0
				if absf(dd) < 3.0:
					b = maxf(b * 0.5, exp(-dd * dd) * bounce * 3.0)
			var s2 := sc * (0.88 + R6[i * 5 + 4] * 0.24)
			return Transform3D(Basis(Vector3.UP, (R6[i * 5 + 4] - 0.5) * 0.7).scaled(Vector3(s2, s2, s2)), Vector3(x, y + row * row_dy + b, z - row * row_dz))
		swarm(k, "toon_flat", n, fn, 2)


## Gehende Passanten auf einer Linie (z), wickeln um
func walkers(n: int, x0: float, x1: float, y: float, z: float, zr: float, sc: float, cols: Array = [], prop := "", hat := Color(0, 0, 0, 0)) -> void:
	if cols.is_empty():
		cols = CROWD_COLS
	for v in 2:
		var k := person_kit(cols[(v * 3 + 2) % cols.size()], Color(0.22, 0.22, 0.28), SKINS[v], HAIRS[v + 1], hat, prop)
		var m := maxi(1, int(n / 2.0 * density))
		var R3 := rnd_table(m, 3, v * 333 + int(z))
		var fn := func(i: int, tt: float) -> Transform3D:
			var dir := 1.0 if (i + v) % 2 == 0 else -1.0
			var spd := 50.0 + R3[i * 3] * 60.0
			var span := x1 - x0
			var x := x0 + fposmod(R3[i * 3 + 1] * span + tt * spd * dir, span)
			var b := absf(sin(tt * spd * 0.09 + i)) * 4.0
			return Transform3D(Basis(Vector3.UP, PI * 0.5 * dir).scaled(Vector3(sc, sc, sc)), Vector3(x, y + b, z + (R3[i * 3 + 2] - 0.5) * zr))
		swarm(k, "toon_flat", m, fn)


## Fallende Teilchen (Schnee, Konfetti, Regen, Blätter; fall < 0 = steigt auf)
func particles(n: int, box: AABB, size: Vector2, cols: Array, fall: float, drift: float, spin_spd: float, kind := "unlit", streak := false) -> void:
	for gi in cols.size():
		var c: Color = cols[gi]
		var k := MeshKit.new()
		if streak:
			k.quad(Vector3(-size.x * 0.5, 0, 0), Vector3(size.x * 0.5, 0, 0), Vector3(size.x * 0.5, size.y, 0), Vector3(-size.x * 0.5, size.y, 0), Color(c, 0.55), Color(c, 0.55), Color(c, 0.0), Color(c, 0.0), Vector3.BACK)
		else:
			k.quad(Vector3(-size.x * 0.5, -size.y * 0.5, 0), Vector3(size.x * 0.5, -size.y * 0.5, 0), Vector3(size.x * 0.5, size.y * 0.5, 0), Vector3(-size.x * 0.5, size.y * 0.5, 0), c, c, c, c, Vector3.BACK)
		var m := maxi(1, int(n / float(cols.size()) * density))
		var R7 := rnd_table(m, 7, gi * 777 + n)
		var fn := func(i: int, tt: float) -> Transform3D:
			var j := i * 7
			var x := box.position.x + R7[j] * box.size.x + sin(tt * 0.8 + i) * drift
			var y := box.position.y + fposmod(R7[j + 1] * box.size.y - tt * fall * (0.7 + R7[j + 2] * 0.6), box.size.y)
			var z := box.position.z + R7[j + 3] * box.size.z
			var b := Basis()
			if spin_spd > 0.0:
				b = Basis(Vector3(R7[j + 4] - 0.5, R7[j + 5] - 0.5, R7[j + 6] - 0.5 + 0.01).normalized(), tt * spin_spd * (0.5 + R7[j + 2]) + R7[j + 4] * TAU)
			return Transform3D(b, Vector3(x, y, z))
		swarm(k, kind, m, fn)


## Vogelschwarm
func birds(n: int, center: Vector3, rad: Vector3, col: Color, spd := 0.05) -> void:
	var k := MeshKit.new()
	k.quad(Vector3(-22, 6, 0), Vector3(0, 0, -3), Vector3(0, 0, 3), Vector3(-22, 6, 0), col, col, col, col, Vector3.UP)
	k.quad(Vector3(0, 0, -3), Vector3(22, 6, 0), Vector3(22, 6, 0), Vector3(0, 0, 3), col, col, col, col, Vector3.UP)
	k.ball(Vector3.ZERO, Vector3(8, 4, 4), col, 6, 3)
	var fn := func(i: int, tt: float) -> Transform3D:
		var a := tt * TAU * spd + i * 0.37
		var p := center + Vector3(cos(a) * rad.x + sin(i * 2.3) * 90.0, sin(a * 2.0 + i) * rad.y + cos(i * 1.7) * 60.0, sin(a) * rad.z)
		var flap := 0.4 + absf(sin(tt * 12.0 + i))
		return Transform3D(Basis(Vector3.UP, -a).scaled(Vector3(1, flap, 1)), p)
	swarm(k, "toon_flat", n, fn)


## Fahrzeug/Objekt fährt regelmäßig vorbei; Netz um den Ursprung, Blick nach +X
func passer(k: MeshKit, kind: String, y: float, z: float, x_from: float, x_to: float, period: float, off := 0.0, bob := 0.0) -> MeshInstance3D:
	var mi := add_kit(k, kind)
	if mi == null:
		return null
	if x_to < x_from:
		mi.rotation.y = PI
	var cb := func(tt: float) -> void:
		var u := fmod(tt + off, period) / period
		mi.position = Vector3(lerpf(x_from, x_to, u), y + sin(tt * 2.0 + off) * bob, z) * S
	cb.call(0.0)
	anim.append(cb)
	return mi


## Teilnetz um den Ursprung an Position (Pixel)
func part(k: MeshKit, kind: String, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := add_kit(k, kind, parent)
	if mi:
		mi.position = pos * S
	return mi


func spin(n: Node3D, axis: Vector3, speed: float) -> void:
	if n == null:
		return
	var b0 := n.basis
	anim.append(func(tt: float) -> void:
		n.basis = b0 * Basis(axis, tt * speed))


## Feuerwerk: Strahlen-Sterne wachsen und verblassen an zufälligen Orten
func fireworks(n: int, area: AABB, cols: Array, period := 2.6) -> void:
	for i in n:
		var k := MeshKit.new()
		var c: Color = cols[i % cols.size()]
		for j in 16:
			var a := TAU * j / 16.0
			k.quad(Vector3(cos(a) * 20, sin(a) * 20, 0), Vector3(cos(a + 0.06) * 20, sin(a + 0.06) * 20, 0), Vector3(cos(a + 0.06), sin(a + 0.06), 0) * 170.0, Vector3(cos(a), sin(a), 0) * 170.0, Color(c, 0.9), Color(c, 0.9), Color(c, 0.0), Color(c, 0.0))
		halo(k, Vector3.ZERO, 80.0, Color(1, 1, 0.9), 0.7)
		var mi := add_kit(k, "glow")
		var seed := i
		var cb := func(tt: float) -> void:
			var tt2 := tt + seed * period / n
			var u := fmod(tt2, period) / period
			var r := RandomNumberGenerator.new()
			r.seed = seed * 97 + int(tt2 / period)
			var p := area.position + Vector3(r.randf() * area.size.x, r.randf() * area.size.y, r.randf() * area.size.z)
			var sc := (0.2 + sqrt(u) * 1.6) * (1.0 if u < 0.75 else (1.0 - u) * 4.0)
			mi.position = p * S
			mi.scale = Vector3(sc, sc, sc) * S
		anim.append(cb)


## Blinkende Lichterkette entlang Punkten (LED-Shader blinkt selbst über UV)
func light_string(pts: PackedVector3Array, n: int, cols: Array, r := 7.0) -> void:
	var ps := MeshKit.curve(pts, 6)
	kn.pipe(ps, 1.5, Color(0.15, 0.15, 0.15), 4, false)
	for i in n:
		var u := i / float(maxi(1, n - 1))
		var f := u * (ps.size() - 1)
		var a := ps[int(f)]
		var b := ps[mini(int(f) + 1, ps.size() - 1)]
		var p := a.lerp(b, f - int(f)) + Vector3(0, -r, 0)
		var c: Color = cols[i % cols.size()]
		ku.ball(p, Vector3(r, r, r), c, 6, 4)
		halo(kg, p + Vector3(0, 0, 3), r * 4.0, c, 0.35)


## Pulsierender Glow (z. B. Lampen, Bildschirme)
func pulse(mi: MeshInstance3D, spd: float, lo := 0.6, ph := 0.0) -> void:
	if mi == null:
		return
	var m: ShaderMaterial = mi.material_override
	anim.append(func(tt: float) -> void:
		var k := lerpf(lo, 1.0, 0.5 + 0.5 * sin(tt * spd + ph))
		if m.shader == GlowShader:
			m.set_shader_parameter("amt", k)
		else:
			m.set_shader_parameter("tint", Color(k, k, k)))


# ------------------------------------------------------------------ H+R Studio

func _studio(logic) -> void:
	sky = Color(0.03, 0.03, 0.07)
	light = {"dir": Vector3(-0.35, 0.85, 0.6), "key": Color(1.0, 0.92, 0.82), "top": Color(0.58, 0.6, 0.8), "bot": Color(0.3, 0.24, 0.36), "rim": Color(1.0, 0.6, 0.2), "key_amt": 0.7}
	var D := 560.0
	main_body(Color(0.36, 0.36, 0.44), Color(0.16, 0.15, 0.22), D, 28.0, 260.0, 140.0)
	# Bühnenboden: Raster, vorne LED-Leiste und Logo
	for i in range(1, 12):
		var x := lerpf(L, R, i / 12.0)
		ku.box(Vector3(x, FY + 0.6, 0), Vector3(3, 1, D - 20), Color(0.5, 0.5, 0.6))
	for zz: float in [-140.0, 0.0, 140.0]:
		ku.box(Vector3(CX, FY + 0.6, zz), Vector3(R - L - 20, 1, 3), Color(0.5, 0.5, 0.6))
	# warmer Lichtschein auf dem Boden
	kg.quad(Vector3(L + 100, FY + 1.5, D * 0.45), Vector3(R - 100, FY + 1.5, D * 0.45), Vector3(R - 100, FY + 1.5, -D * 0.45), Vector3(L + 100, FY + 1.5, -D * 0.45), Color(1.0, 0.6, 0.25, 0.0), Color(1.0, 0.6, 0.25, 0.0), Color(1.0, 0.6, 0.25, 0.22), Color(1.0, 0.6, 0.25, 0.22))
	edge_light(Color(1.0, 0.55, 0.15), D)
	ku.xf = Transform3D(Basis(), Vector3(CX, FY - 140, D * 0.5 - 14))
	ku.text("H+R STUDIO", 9.0, 4.0, Color(1.0, 0.6, 0.2))
	ku.xf = Transform3D.IDENTITY
	kg.xf = Transform3D.IDENTITY
	halo(kg, Vector3(CX, FY - 140, D * 0.5 - 10), 320.0, Color(1.0, 0.5, 0.1), 0.18)
	# Plattformen: Traversen mit Laufsteg
	for p in logic.plats:
		var h := plat_holder(p)
		var a := px(p)
		var k: MeshKit = h[1]
		var cxp := (float(a[0]) + float(a[1])) * 0.5
		var w := float(a[1]) - float(a[0])
		var y := float(a[2])
		k.box(Vector3(cxp, y - 5, 0), Vector3(w, 10, 150), Color(0.42, 0.44, 0.5))
		for zz: float in [-60.0, 60.0]:
			k.box(Vector3(cxp, y - 34, zz), Vector3(w - 10, 8, 8), Color(0.7, 0.72, 0.78))
			k.box(Vector3(cxp, y - 14, zz), Vector3(w - 10, 8, 8), Color(0.7, 0.72, 0.78))
			var n := int(w / 40.0)
			for i in n:
				var x0 := float(a[0]) + 10 + i * (w - 20) / n
				var x1 := float(a[0]) + 10 + (i + 1) * (w - 20) / n
				k.pipe(PackedVector3Array([Vector3(x0, y - 34, zz), Vector3(x1, y - 14, zz)]), 2.5, Color(0.65, 0.67, 0.72), 5, false)
		(h[2] as MeshKit).box(Vector3(cxp, y - 46, 76), Vector3(w - 40, 4, 3), Color(1.0, 0.6, 0.2))
		plat_commit(h)
	# Rückwand mit LED-Videowand
	var wz := -1500.0
	kn.box(Vector3(CX, 200, wz - 40), Vector3(6000, 2600, 60), Color(0.08, 0.08, 0.11))
	var vw := 1500.0
	var vh := 760.0
	var vy := 120.0
	var vid := Node3D.new()
	add_child(vid)
	var kv := MeshKit.new()
	vw = 2200.0
	vh = 1100.0
	vy = 60.0
	kv.quad(Vector3(CX - vw * 0.5, vy - vh * 0.5, wz), Vector3(CX + vw * 0.5, vy - vh * 0.5, wz), Vector3(CX + vw * 0.5, vy + vh * 0.5, wz), Vector3(CX - vw * 0.5, vy + vh * 0.5, wz), Color(0.25, 0.08, 0.4), Color(0.85, 0.25, 0.3), Color(1.0, 0.6, 0.2), Color(0.4, 0.15, 0.55), Vector3.BACK)
	for i in 40:
		var gx := CX - vw * 0.5 + i * vw / 40.0
		kv.box(Vector3(gx, vy, wz + 1), Vector3(2, vh, 1), Color(0.05, 0.02, 0.08))
	for i in 20:
		var gy := vy - vh * 0.5 + i * vh / 20.0
		kv.box(Vector3(CX, gy, wz + 1), Vector3(vw, 2, 1), Color(0.05, 0.02, 0.08))
	kv.xf = Transform3D(Basis(), Vector3(CX, vy + 120, wz + 4))
	kv.text("H+R", 70.0, 8.0, Color(1, 1, 1))
	kv.xf = Transform3D(Basis(), Vector3(CX, vy - 290, wz + 4))
	kv.text("CREW BRAWL", 22.0, 6.0, Color(1.0, 0.9, 0.5))
	kv.xf = Transform3D.IDENTITY
	var vmi := add_kit(kv, "unlit", vid)
	kn.box(Vector3(CX, vy, wz - 10), Vector3(vw + 60, vh + 60, 30), Color(0.04, 0.04, 0.05))
	var vm: ShaderMaterial = vmi.material_override
	anim.append(func(tt: float) -> void:
		var k := 0.85 + 0.15 * sin(tt * 1.7)
		vm.set_shader_parameter("tint", Color(k, 0.9 + 0.1 * sin(tt * 1.1 + 1.0), 1.0)))
	# Seitenwände mit Lichtleisten
	for s: float in [-1.0, 1.0]:
		var x := CX + s * 2400.0
		for i in 6:
			ku.box(Vector3(x - s * i * 40.0, -200 + i * 140.0, wz + 200 + i * 60.0), Vector3(30, 80, 30), Color(1.0, 0.55, 0.15))
	# Kameras auf Stativen
	for s: float in [-1.0, 1.0]:
		var cp := Vector3(CX + s * 1150.0, FY - 380.0, -520.0)
		for leg in 3:
			var a := TAU * leg / 3.0
			kn.pipe(PackedVector3Array([cp + Vector3(0, 300, 0), cp + Vector3(cos(a) * 90, 0, sin(a) * 90)]), 5.0, Color(0.15, 0.15, 0.17), 5, true)
		kn.box(cp + Vector3(0, 340, 0), Vector3(140, 80, 70), Color(0.18, 0.18, 0.2))
		kn.xf = Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), cp + Vector3(-s * 110, 340, 0))
		kn.sell(Vector3(32, 50, 32), 0.3, 1.0, Color(0.1, 0.1, 0.12), 12, 4)
		kn.xf = Transform3D.IDENTITY
		ku.box(cp + Vector3(30 * s, 390, 0), Vector3(16, 10, 10), Color(1.0, 0.2, 0.2))
	# Publikum auf Tribünen (lebt: hüpft, jubelt, La-Ola)
	for row in 3:
		kn.box(Vector3(CX, FY - 560.0 + row * 110.0, -760.0 - row * 170.0), Vector3(3600, 60, 150), Color(0.14, 0.13, 0.18))
	crowd(CX - 1700.0, CX + 1700.0, FY - 530.0, -760.0, 3, 1.3, 22.0, true)
	# Traverse oben mit Scheinwerfern
	var ty := 600.0
	for zz: float in [-300.0, -100.0]:
		kn.box(Vector3(CX, ty, zz), Vector3(3600, 20, 20), Color(0.5, 0.52, 0.58))
	var spots := Node3D.new()
	add_child(spots)
	var cols := [Color(1.0, 0.6, 0.2), Color(0.5, 0.7, 1.0), Color(1.0, 0.4, 0.7), Color(1.0, 0.95, 0.8)]
	for i in 6:
		var x := CX - 1250.0 + i * 500.0
		kn.ball(Vector3(x, ty - 40, -200), Vector3(30, 40, 30), Color(0.12, 0.12, 0.14), 10, 6)
		var sp := Node3D.new()
		sp.position = Vector3(x, ty - 70, -200) * S
		spots.add_child(sp)
		var kc := MeshKit.new()
		cone(kc, Vector3(0, 0, 0), -1700.0, 30.0, 420.0, cols[i % 4], 0.3)
		halo(kc, Vector3(0, 0, 4), 90.0, cols[i % 4], 0.6)
		var cm := add_kit(kc, "glow", sp)
		cm.sorting_offset = 12.0
		var ph := i * 0.9
		anim.append(func(tt: float) -> void:
			sp.rotation.z = sin(tt * 0.6 + ph) * 0.35)
	# Boden tief unten
	kn.box(Vector3(CX, FY - 980.0, -400.0), Vector3(8000, 20, 3000), Color(0.06, 0.06, 0.09))
	sky_grad([Color(0.03, 0.03, 0.06), Color(0.06, 0.05, 0.12), Color(0.03, 0.03, 0.06)])


# ------------------------------------------------------------------ Straße (Düsseldorf bei Nacht)

func _strasse(logic) -> void:
	sky = Color(0.05, 0.05, 0.16)
	light = {"dir": Vector3(0.4, 0.8, 0.5), "key": Color(0.75, 0.82, 1.0), "top": Color(0.42, 0.46, 0.72), "bot": Color(0.3, 0.22, 0.28), "rim": Color(1.0, 0.7, 0.35), "key_amt": 0.55}
	var D := 620.0
	# Straße mit Bordstein hinten, vorne Schnitt durch Asphalt, Kies und Kanalrohr
	main_body(Color(0.22, 0.22, 0.26), Color(0.32, 0.29, 0.27), D, 30.0, 300.0, 120.0)
	kt.box(Vector3(CX, FY + 8, -D * 0.5 + 90), Vector3(R - L, 16, 180), Color(0.55, 0.54, 0.56))
	for i in 9:
		var x := lerpf(L + 120, R - 120, i / 8.0)
		ku.box(Vector3(x, FY + 0.8, 60), Vector3(70, 1, 10), Color(0.92, 0.9, 0.82))
	ku.box(Vector3(CX, FY - 32, D * 0.5 - 14), Vector3(R - L - 20, 4, 3), Color(0.95, 0.8, 0.2))
	kt.xf = Transform3D(Basis(), Vector3(CX + 200, FY - 190, D * 0.5 - 14))
	kt.extrude(MeshKit.circle(70, 24), 8.0, Color(0.15, 0.15, 0.17))
	kt.xf = Transform3D(Basis(), Vector3(CX + 200, FY - 190, D * 0.5 - 8))
	kt.extrude(MeshKit.circle(52, 24), 4.0, Color(0.05, 0.05, 0.06))
	kt.xf = Transform3D(Basis(), Vector3(CX - 380, FY - 120, D * 0.5 - 14))
	kt.extrude(MeshKit.rrect(150, 36, 10), 6.0, Color(0.4, 0.38, 0.36))
	kt.xf = Transform3D.IDENTITY
	# Markisen als Plattformen
	var aw_cols := [[Color(0.85, 0.15, 0.2), Color.WHITE], [Color(0.1, 0.45, 0.35), Color(0.95, 0.9, 0.7)]]
	var pi := 0
	for p in logic.plats:
		var h := plat_holder(p)
		var a := px(p)
		var k: MeshKit = h[1]
		var w := float(a[1]) - float(a[0])
		var y := float(a[2])
		if mode(p) == "shuttle":
			bus(k, h[2], h[3], (float(a[0]) + float(a[1])) * 0.5, w, y)
			plat_commit(h)
			var bx := (float(a[0]) + float(a[1])) * 0.5
			warn_lamps(p, h[0], [Vector3(bx - w * 0.4, y + 12, 0), Vector3(bx + w * 0.4, y + 12, 0)])
			continue
		var cs: Array = aw_cols[pi % 2]
		var n := int(w / 30.0)
		for i in n:
			var x0 := float(a[0]) + i * w / n
			k.box(Vector3(x0 + w / n * 0.5, y - 8, -10), Vector3(w / n + 0.5, 16, 200), cs[i % 2])
		for i in n:
			var x0 := float(a[0]) + i * w / n
			k.xf = Transform3D(Basis(), Vector3(x0 + w / n * 0.5, y - 16, 92))
			k.extrude(PackedVector2Array([Vector2(-w / n * 0.5, 0), Vector2(w / n * 0.5, 0), Vector2(0, -22)]), 4.0, cs[i % 2])
		k.xf = Transform3D.IDENTITY
		for s: float in [0.15, 0.85]:
			k.pipe(PackedVector3Array([Vector3(lerpf(float(a[0]), float(a[1]), s), y - 12, -100), Vector3(lerpf(float(a[0]), float(a[1]), s), y - 160, -260)]), 4.0, Color(0.2, 0.2, 0.22), 5, true)
		pi += 1
		plat_commit(h)
	# Häuserzeile
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var x := CX - 3400.0
	var fac := [Color(0.42, 0.33, 0.36), Color(0.35, 0.34, 0.42), Color(0.5, 0.4, 0.32), Color(0.32, 0.36, 0.4), Color(0.45, 0.42, 0.38)]
	var shops := ["KIOSK", "DÖNER", "BAR", "CAFE", "FRISEUR", "PIZZA", "BÄCKER", "SPÄTI"]
	var si := 0
	while x < CX + 3400.0:
		var w := r.randf_range(380, 620)
		var hh := r.randf_range(900, 1500)
		var c: Color = fac[r.randi() % fac.size()]
		building(x + w * 0.5, -900.0, w - 20, hh, 300, c, Color(1.0, 0.82, 0.5), r.randi(), "gable" if r.randf() < 0.4 else "flat", FY - 300.0, 0.5)
		# Laden mit Schild im Erdgeschoss
		var sc := Color.from_hsv(r.randf(), 0.7, 1.0)
		ku.box(Vector3(x + w * 0.5, FY - 230, -745), Vector3(w * 0.7, 120, 4), Color(1.0, 0.85, 0.55))
		kn.box(Vector3(x + w * 0.5, FY - 130, -742), Vector3(w * 0.8, 60, 10), Color(0.1, 0.1, 0.12))
		ku.xf = Transform3D(Basis(), Vector3(x + w * 0.5, FY - 130, -735))
		ku.text(shops[si % shops.size()], 9.0, 4.0, sc)
		ku.xf = Transform3D.IDENTITY
		halo(kg, Vector3(x + w * 0.5, FY - 130, -730), 180.0, sc, 0.2)
		si += 1
		x += w
	# Bürgersteig hinten, Laternen
	kn.box(Vector3(CX, FY - 310, -600), Vector3(8000, 20, 420), Color(0.3, 0.3, 0.34))
	for i in 7:
		var lx := CX - 2400.0 + i * 800.0
		var lp := Vector3(lx, FY - 300, -480)
		kn.loft([{"y": lp.y, "x": lp.x, "z": lp.z, "rx": 10.0, "rz": 10.0}, {"y": lp.y + 700, "x": lp.x, "z": lp.z, "rx": 7.0, "rz": 7.0}], Color(0.15, 0.17, 0.2), 8)
		kn.pipe(PackedVector3Array([lp + Vector3(0, 700, 0), lp + Vector3(60, 740, 0), lp + Vector3(110, 720, 0)]), 6.0, Color(0.15, 0.17, 0.2), 6, false)
		ku.ball(lp + Vector3(110, 705, 0), Vector3(26, 14, 26), Color(1.0, 0.85, 0.5), 10, 5)
		halo(kg, lp + Vector3(110, 700, 20), 220.0, Color(1.0, 0.75, 0.4), 0.45)
		cone(kg, lp + Vector3(110, 700, 20), FY - 320.0, 20.0, 220.0, Color(1.0, 0.8, 0.5), 0.12)
	# geparktes Auto
	var cp := Vector3(CX - 1500.0, FY - 290.0, -380.0)
	kn.ball(cp + Vector3(0, 70, 0), Vector3(240, 55, 100), Color(0.15, 0.35, 0.65), 16, 6, 0.4, 0.5)
	kn.ball(cp + Vector3(-20, 140, 0), Vector3(140, 45, 90), Color(0.15, 0.35, 0.65), 14, 6, 0.6, 0.5)
	ku.box(cp + Vector3(-20, 140, 92), Vector3(200, 40, 2), Color(0.45, 0.6, 0.85))
	for s: float in [-1.0, 1.0]:
		kn.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), cp + Vector3(s * 150, 22, 92))
		kn.sell(Vector3(42, 12, 42), 0.3, 1.0, Color(0.06, 0.06, 0.07), 14, 4)
	kn.xf = Transform3D.IDENTITY
	ku.box(cp + Vector3(238, 70, 40), Vector3(6, 20, 30), Color(1.0, 0.95, 0.7))
	# Skyline weit hinten + Mond
	for i in 26:
		var bx := CX - 9000.0 + i * 720.0 + r.randf() * 200.0
		var bh := r.randf_range(1200, 3600)
		var bc := Color(0.12, 0.12, 0.24)
		ku.box(Vector3(bx, FY - 600 + bh * 0.5, -6000), Vector3(r.randf_range(400, 700), bh, 40), bc)
		windows(bx - 220, bx + 220, FY - 400, FY - 600 + bh - 100, -5975, 40, 50, 110, 140, Color(0.9, 0.8, 0.55), bc, r.randi(), 0.3)
	ku.ball(Vector3(CX + 3200, 3800, -8000), Vector3(380, 380, 10), Color(0.96, 0.95, 0.85), 20, 10)
	halo(kg, Vector3(CX + 3200, 3800, -7980), 1400.0, Color(0.7, 0.75, 1.0), 0.25)
	sky_grad([Color(0.03, 0.03, 0.1), Color(0.08, 0.07, 0.2), Color(0.16, 0.1, 0.3), Color(0.05, 0.04, 0.14)])


# ------------------------------------------------------------------ Dach (Sonnenuntergang)

func _dach(logic) -> void:
	sky = Color(0.95, 0.5, 0.35)
	light = {"dir": Vector3(-0.7, 0.45, 0.55), "key": Color(1.0, 0.78, 0.55), "top": Color(0.62, 0.5, 0.72), "bot": Color(0.42, 0.3, 0.38), "rim": Color(1.0, 0.55, 0.3), "key_amt": 0.7}
	var D := 600.0
	main_body(Color(0.62, 0.6, 0.6), Color(0.55, 0.42, 0.4), D, 26.0, 380.0, 60.0)
	# Brüstung, Kies, Dachaufbauten hinten
	kt.box(Vector3(CX, FY + 18, -D * 0.5 + 15), Vector3(R - L, 36, 30), Color(0.72, 0.68, 0.66))
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for i in 160:
		ku.box(Vector3(r.randf_range(L + 20, R - 20), FY + 0.6, r.randf_range(-D * 0.45, D * 0.45)), Vector3(6, 1, 6), Color(0.5, 0.48, 0.48))
	for i in 3:
		var ax := lerpf(L + 200, R - 200, i / 2.0)
		kt.box(Vector3(ax, FY + 60, -D * 0.5 - 70), Vector3(170, 120, 110), Color(0.78, 0.8, 0.84))
		kt.xf = Transform3D(Basis(), Vector3(ax, FY + 60, -D * 0.5 - 14))
		kt.extrude(MeshKit.circle(40, 18), 4, Color(0.3, 0.32, 0.36))
		kt.xf = Transform3D.IDENTITY
	kt.box(Vector3(R - 140, FY + 170, -D * 0.5 - 30), Vector3(80, 340, 80), Color(0.6, 0.32, 0.25))
	kt.loft([{"y": FY + 30, "x": L + 200, "z": -D * 0.5 - 60, "rx": 6.0, "rz": 6.0}, {"y": FY + 520, "x": L + 200, "z": -D * 0.5 - 60, "rx": 4.0, "rz": 4.0}], Color(0.3, 0.3, 0.34), 8)
	kt.xf = Transform3D(Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, -0.4), Vector3(L + 380, FY + 120, -D * 0.5 - 80))
	kt.sell(Vector3(70, 14, 70), 0.5, 1.0, Color(0.9, 0.9, 0.92), 16, 5)
	kt.xf = Transform3D.IDENTITY
	# Fassade nach unten mit Fenstern
	windows(L + 160, R - 160, FY - 400, FY - 60, D * 0.5 - 14, 70, 60, 150, 120, Color(1.0, 0.8, 0.5), Color(0.25, 0.2, 0.28), 21, 0.35)
	# Fensterputzer-Gondel (bewegt)
	for p in logic.plats:
		var h := plat_holder(p)
		var a := px(p)
		var k: MeshKit = h[1]
		var w := float(a[1]) - float(a[0])
		var y := float(a[2])
		var cxp := (float(a[0]) + float(a[1])) * 0.5
		k.box(Vector3(cxp, y - 7, 0), Vector3(w, 14, 140), Color(0.55, 0.57, 0.62))
		for zz: float in [-62.0, 62.0]:
			k.box(Vector3(cxp, y + 40, zz), Vector3(w, 6, 6), Color(0.85, 0.2, 0.15))
			for i in 6:
				k.box(Vector3(float(a[0]) + 8 + i * (w - 16) / 5.0, y + 20, zz), Vector3(5, 40, 5), Color(0.85, 0.2, 0.15))
		k.box(Vector3(cxp, y - 32, 0), Vector3(w * 0.4, 36, 90), Color(0.3, 0.32, 0.36))
		for s: float in [0.15, 0.85]:
			k.pipe(PackedVector3Array([Vector3(lerpf(float(a[0]), float(a[1]), s), y + 40, 0), Vector3(lerpf(float(a[0]), float(a[1]), s), y + 1600, 0)]), 2.0, Color(0.15, 0.15, 0.17), 4, false)
		(h[2] as MeshKit).box(Vector3(float(a[0]) + 30, y - 32, 72), Vector3(20, 10, 2), Color(1.0, 0.85, 0.2))
		plat_commit(h)
	# Skyline mit Rheinturm, Sonne, Wolken
	var sx := CX - 600.0
	ku.ball(Vector3(sx, 1600, -9000), Vector3(900, 900, 10), Color(1.0, 0.82, 0.5), 24, 12)
	halo(kg, Vector3(sx, 1600, -8980), 4200.0, Color(1.0, 0.55, 0.25), 0.4)
	for i in 30:
		var bx := CX - 8000.0 + i * 560.0 + r.randf() * 200.0
		var bh := r.randf_range(800, 3200)
		var bc := Color(0.36, 0.2, 0.34).lerp(Color(0.25, 0.14, 0.28), r.randf())
		ku.box(Vector3(bx, FY - 1200 + bh * 0.5, -4500 - r.randf() * 800), Vector3(r.randf_range(300, 520), bh, 40), bc)
		windows(bx - 160, bx + 160, FY - 1100, FY - 1200 + bh - 100, -4470, 30, 40, 80, 110, Color(1.0, 0.78, 0.45), bc, r.randi(), 0.25)
	var tx := CX + 1800.0
	var tz := -3800.0
	ku.loft([{"y": FY - 1300, "x": tx, "z": tz, "rx": 110.0, "rz": 110.0}, {"y": 3000, "x": tx, "z": tz, "rx": 60.0, "rz": 60.0}], Color(0.3, 0.16, 0.3), 12)
	ku.ball(Vector3(tx, 3100, tz), Vector3(220, 120, 220), Color(0.3, 0.16, 0.3), 16, 8)
	ku.loft([{"y": 3200, "x": tx, "z": tz, "rx": 26.0, "rz": 26.0}, {"y": 4300, "x": tx, "z": tz, "rx": 10.0, "rz": 10.0}], Color(0.3, 0.16, 0.3), 8)
	for i in 8:
		halo(kg, Vector3(tx, 600 + i * 300, tz + 120), 60.0, Color(1.0, 0.8, 0.4), 0.8)
	for i in 9:
		var cx2 := CX - 6000.0 + i * 1500.0 + r.randf() * 400.0
		var cy := 2400.0 + r.randf() * 1400.0
		for j in 4:
			ku.ball(Vector3(cx2 + j * 180.0, cy + sin(j * 1.7) * 60.0, -7000), Vector3(260, 110, 20), Color(1.0, 0.72, 0.62).lerp(Color(0.9, 0.55, 0.7), r.randf()), 12, 6)
	sky_grad([Color(0.98, 0.62, 0.3), Color(0.95, 0.45, 0.4), Color(0.6, 0.3, 0.55), Color(0.2, 0.14, 0.4)], -9500.0)


# ------------------------------------------------------------------ Rheinufer

func _rhein(logic) -> void:
	sky = Color(0.9, 0.5, 0.4)
	light = {"dir": Vector3(-0.6, 0.55, 0.6), "key": Color(1.0, 0.82, 0.62), "top": Color(0.6, 0.55, 0.78), "bot": Color(0.38, 0.32, 0.45), "rim": Color(1.0, 0.6, 0.35), "key_amt": 0.66}
	var D := 600.0
	# Kaimauer: Promenade oben, Quader vorne
	kt.box(Vector3(CX, FY - 15, 0), Vector3(R - L, 30, D), Color(0.72, 0.66, 0.6))
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var by := FY - 30.0
	for row in 5:
		var off := 0.0 if row % 2 == 0 else 60.0
		var x := L + off
		while x < R - 10:
			var w := minf(120.0, R - x)
			var c := Color(0.55, 0.47, 0.42).lerp(Color(0.64, 0.56, 0.5), r.randf())
			kt.box(Vector3(x + w * 0.5, by - row * 62 - 31, D * 0.5 - 30 - row * 12), Vector3(w - 4, 58, 60), c)
			x += w
		kt.box(Vector3(CX, by - row * 62 - 31, -D * 0.1), Vector3(R - L - 20 - row * 24, 58, D * 0.7), Color(0.45, 0.4, 0.38))
	# Geländer hinten, Bäume, Bänke
	for i in 14:
		var gx := lerpf(L + 40, R - 40, i / 13.0)
		kt.box(Vector3(gx, FY + 45, -D * 0.5 + 25), Vector3(8, 90, 8), Color(0.2, 0.22, 0.26))
	kt.box(Vector3(CX, FY + 90, -D * 0.5 + 25), Vector3(R - L - 60, 8, 10), Color(0.2, 0.22, 0.26))
	for i in 5:
		var tx := lerpf(L - 300, R + 300, i / 4.0)
		kn.loft([{"y": FY, "x": tx, "z": -520.0, "rx": 16.0, "rz": 16.0}, {"y": FY + 260, "x": tx, "z": -520.0, "rx": 12.0, "rz": 12.0}], Color(0.35, 0.24, 0.18), 8)
		kn.ball(Vector3(tx, FY + 380, -520), Vector3(170, 150, 150), Color(0.28, 0.42, 0.25), 12, 8)
		kn.ball(Vector3(tx - 80, FY + 320, -480), Vector3(110, 100, 100), Color(0.34, 0.5, 0.28), 10, 6)
	# Wasser
	var wy := FY - 330.0
	ku.quad(Vector3(CX - 20000, wy, 2500), Vector3(CX + 20000, wy, 2500), Vector3(CX + 20000, wy, -9000), Vector3(CX - 20000, wy, -9000), Color(0.18, 0.2, 0.42), Color(0.18, 0.2, 0.42), Color(0.75, 0.45, 0.5), Color(0.75, 0.45, 0.5), Vector3.UP)
	var sp := Node3D.new()
	add_child(sp)
	var ks := MeshKit.new()
	for i in 70:
		var px2 := CX + r.randf_range(-5000, 5000)
		var pz := r.randf_range(-6000, 1500)
		var w := r.randf_range(40, 160)
		ks.quad(Vector3(px2 - w, wy + 2, pz), Vector3(px2 + w, wy + 2, pz), Vector3(px2 + w, wy + 2, pz - 10), Vector3(px2 - w, wy + 2, pz - 10), Color(1.0, 0.85, 0.6, 0.5), Color(1.0, 0.85, 0.6, 0.5), Color(1.0, 0.85, 0.6, 0.0), Color(1.0, 0.85, 0.6, 0.0))
	var smi := add_kit(ks, "glow", sp)
	smi.sorting_offset = 8.0
	var sm: ShaderMaterial = smi.material_override
	anim.append(func(tt: float) -> void:
		sm.set_shader_parameter("amt", 0.6 + 0.4 * sin(tt * 2.3)))
	# Schiff (bewegt) und Steg
	for p in logic.plats:
		var h := plat_holder(p)
		var a := px(p)
		var k: MeshKit = h[1]
		var w := float(a[1]) - float(a[0])
		var y := float(a[2])
		var cxp := (float(a[0]) + float(a[1])) * 0.5
		if float(p.move_amp) > 0.0:
			k.box(Vector3(cxp, y - 8, 0), Vector3(w, 16, 180), Color(0.78, 0.6, 0.42))
			var hull := PackedVector2Array([Vector2(-w * 0.5 - 40, 0), Vector2(w * 0.5 + 70, 0), Vector2(w * 0.5 + 20, -90), Vector2(-w * 0.5, -90)])
			k.xf = Transform3D(Basis(), Vector3(cxp, y - 14, 0))
			k.extrude(hull, 200.0, Color(0.96, 0.96, 0.98))
			k.xf = Transform3D(Basis(), Vector3(cxp, y - 74, 102))
			k.extrude(PackedVector2Array([Vector2(-w * 0.5 - 15, 0), Vector2(w * 0.5 + 45, 0), Vector2(w * 0.5 + 38, -14), Vector2(-w * 0.5 - 8, -14)]), 4.0, Color(0.15, 0.3, 0.65))
			k.xf = Transform3D.IDENTITY
			for i in int(w / 45.0):
				k.box(Vector3(float(a[0]) + 30 + i * 45.0, y - 44, 101), Vector3(16, 16, 2), Color(0.25, 0.4, 0.65))
			(h[2] as MeshKit).xf = Transform3D(Basis(), Vector3(cxp - 10, y - 58, 104))
			(h[2] as MeshKit).text("MS RHEINPERLE", 3.6, 2.0, Color(0.12, 0.22, 0.45))
			(h[2] as MeshKit).xf = Transform3D.IDENTITY
			k.box(Vector3(cxp - w * 0.2, y + 60, -50), Vector3(w * 0.4, 110, 90), Color(0.95, 0.95, 0.97))
			k.box(Vector3(cxp - w * 0.2, y + 118, -50), Vector3(w * 0.44, 8, 100), Color(0.15, 0.3, 0.65))
			(h[2] as MeshKit).box(Vector3(cxp - w * 0.2, y + 70, -4), Vector3(w * 0.34, 30, 2), Color(0.45, 0.65, 0.85))
			k.loft([{"y": y + 120, "x": cxp - w * 0.35, "z": -50.0, "rx": 3.0, "rz": 3.0}, {"y": y + 230, "x": cxp - w * 0.35, "z": -50.0, "rx": 2.0, "rz": 2.0}], Color(0.2, 0.2, 0.22), 6)
			k.box(Vector3(cxp - w * 0.35 + 28, y + 212, -50), Vector3(52, 34, 2), Color(0.9, 0.15, 0.2))
			# Bugwelle
			var kw: MeshKit = h[3]
			halo(kw, Vector3(cxp + w * 0.5 + 50, y - 100, 104), 90.0, Color(0.9, 0.95, 1.0), 0.4)
		else:
			k.box(Vector3(cxp, y - 8, 0), Vector3(w, 16, 220), Color(0.62, 0.45, 0.3))
			for i in int(w / 18.0):
				(h[2] as MeshKit).box(Vector3(float(a[0]) + 9 + i * 18.0, y + 0.6, 0), Vector3(2, 1, 220), Color(0.4, 0.28, 0.18))
			for s: float in [0.1, 0.9]:
				for zz: float in [-90.0, 90.0]:
					k.loft([{"y": y - 10, "x": lerpf(float(a[0]), float(a[1]), s), "z": zz, "rx": 10.0, "rz": 10.0}, {"y": wy - 40, "x": lerpf(float(a[0]), float(a[1]), s), "z": zz, "rx": 10.0, "rz": 10.0}], Color(0.45, 0.32, 0.22), 8)
		plat_commit(h)
	# Rheinturm, Rheinkniebrücke, Medienhafen, Sonne
	var sx := CX - 900.0
	ku.ball(Vector3(sx, 900, -9400), Vector3(800, 800, 10), Color(1.0, 0.8, 0.5), 24, 12)
	halo(kg, Vector3(sx, 900, -9380), 4000.0, Color(1.0, 0.55, 0.3), 0.45)
	var tx := CX + 1500.0
	var tz := -4200.0
	ku.loft([{"y": wy, "x": tx, "z": tz, "rx": 120.0, "rz": 120.0}, {"y": 3200, "x": tx, "z": tz, "rx": 62.0, "rz": 62.0}], Color(0.35, 0.22, 0.36), 12)
	ku.ball(Vector3(tx, 3300, tz), Vector3(240, 130, 240), Color(0.35, 0.22, 0.36), 16, 8)
	ku.loft([{"y": 3420, "x": tx, "z": tz, "rx": 28.0, "rz": 28.0}, {"y": 4600, "x": tx, "z": tz, "rx": 10.0, "rz": 10.0}], Color(0.35, 0.22, 0.36), 8)
	for i in 10:
		halo(kg, Vector3(tx, 400 + i * 280, tz + 130), 55.0, Color(1.0, 0.85, 0.5), 0.9)
	var bx := CX - 3500.0
	var bz := -5200.0
	ku.box(Vector3(bx + 1800, wy + 420, bz), Vector3(7000, 40, 120), Color(0.3, 0.2, 0.32))
	ku.loft([{"y": wy, "x": bx, "z": bz, "rx": 50.0, "rz": 50.0}, {"y": wy + 2200, "x": bx, "z": bz, "rx": 30.0, "rz": 30.0}], Color(0.3, 0.2, 0.32), 8)
	for i in 8:
		ku.pipe(PackedVector3Array([Vector3(bx, wy + 2100 - i * 120, bz), Vector3(bx - 400 - i * 360, wy + 440, bz)]), 6.0, Color(0.85, 0.7, 0.75), 4, false)
		ku.pipe(PackedVector3Array([Vector3(bx, wy + 2100 - i * 120, bz), Vector3(bx + 400 + i * 360, wy + 440, bz)]), 6.0, Color(0.85, 0.7, 0.75), 4, false)
	for i in 6:
		var hx := CX + 2600.0 + i * 650.0
		var hh := r.randf_range(800, 1600)
		var hc: Color = [Color(0.95, 0.92, 0.88), Color(0.7, 0.4, 0.35), Color(0.75, 0.75, 0.8)][i % 3]
		for j in 4:
			ku.ball(Vector3(hx + sin(j * 1.3) * 40, wy + hh * (j + 0.5) / 4.0, -3600), Vector3(220, hh / 7.5, 40), hc.darkened(0.25), 10, 5, 0.5, 0.6)
	sky_grad([Color(0.95, 0.6, 0.35), Color(0.95, 0.45, 0.42), Color(0.55, 0.32, 0.58), Color(0.16, 0.14, 0.38)], -9800.0)


# ------------------------------------------------------------------ Altstadt an Karneval

func _karneval(logic) -> void:
	sky = Color(0.06, 0.06, 0.2)
	light = {"dir": Vector3(-0.3, 0.8, 0.6), "key": Color(1.0, 0.9, 0.8), "top": Color(0.5, 0.48, 0.75), "bot": Color(0.35, 0.22, 0.35), "rim": Color(1.0, 0.45, 0.7)}
	var D := 600.0
	main_body(Color(0.5, 0.46, 0.48), Color(0.4, 0.32, 0.36), D, 28.0, 300.0, 120.0)
	var r := RandomNumberGenerator.new()
	r.seed = 17
	for i in 200:
		var px2 := r.randf_range(L + 15, R - 15)
		var pz := r.randf_range(-D * 0.46, D * 0.46)
		kt.box(Vector3(px2, FY + 1, pz), Vector3(22, 3, 18), Color(0.55, 0.5, 0.52).lerp(Color(0.42, 0.38, 0.42), r.randf()))
	var gcols := [Color(0.9, 0.15, 0.2), Color(1.0, 0.82, 0.15), Color(0.15, 0.5, 0.95), Color(0.2, 0.75, 0.35), Color(0.95, 0.4, 0.8)]
	# Wimpelkette vorne an der Bühne
	var gx := L + 30.0
	var gi := 0
	while gx < R - 30:
		ku.xf = Transform3D(Basis(), Vector3(gx, FY - 50, D * 0.5 - 12))
		ku.extrude(PackedVector2Array([Vector2(-18, 0), Vector2(18, 0), Vector2(0, -40)]), 3.0, gcols[gi % gcols.size()])
		gx += 46.0
		gi += 1
	ku.xf = Transform3D(Basis(), Vector3(CX, FY - 180, D * 0.5 - 14))
	ku.text("HELAU!", 18.0, 4.0, Color(1.0, 0.85, 0.3))
	ku.xf = Transform3D.IDENTITY
	# Karnevalswagen (bewegt) und Tribünen
	for p in logic.plats:
		var h := plat_holder(p)
		var a := px(p)
		var k: MeshKit = h[1]
		var w := float(a[1]) - float(a[0])
		var y := float(a[2])
		var cxp := (float(a[0]) + float(a[1])) * 0.5
		if float(p.move_amp) > 0.0:
			k.box(Vector3(cxp, y - 8, 0), Vector3(w, 16, 200), Color(0.95, 0.85, 0.2))
			for i in 8:
				var x0 := float(a[0]) + i * w / 8.0
				k.xf = Transform3D(Basis(), Vector3(x0 + w / 16.0, y - 16, 102))
				k.extrude(PackedVector2Array([Vector2(-w / 16.0, 0), Vector2(w / 16.0, 0), Vector2(w / 16.0 - 6, -120), Vector2(-w / 16.0 + 6, -120)]), 4.0, gcols[i % gcols.size()])
			k.xf = Transform3D.IDENTITY
			k.box(Vector3(cxp, y - 80, 0), Vector3(w - 20, 130, 190), Color(0.85, 0.15, 0.2))
			for s: float in [-1.0, 1.0]:
				for zz: float in [-80.0, 80.0]:
					k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(cxp + s * (w * 0.5 - 40), y - 150, zz))
					k.sell(Vector3(36, 14, 36), 0.3, 1.0, Color(0.12, 0.12, 0.14), 14, 4)
			k.xf = Transform3D.IDENTITY
			# große Narren-Figur hinten auf dem Wagen
			var fx := cxp - w * 0.25
			k.ball(Vector3(fx, y + 110, -60), Vector3(60, 110, 50), Color(0.2, 0.45, 0.9), 12, 8)
			k.ball(Vector3(fx, y + 260, -60), Vector3(62, 62, 58), Color(1.0, 0.85, 0.7), 14, 8)
			k.ball(Vector3(fx, y + 252, -2), Vector3(14, 14, 14), Color(0.9, 0.1, 0.1), 8, 6)
			k.ball(Vector3(fx - 22, y + 278, -10), Vector3(8, 10, 6), Color(0.1, 0.1, 0.12), 6, 4)
			k.ball(Vector3(fx + 22, y + 278, -10), Vector3(8, 10, 6), Color(0.1, 0.1, 0.12), 6, 4)
			for i in 3:
				var an := -0.8 + i * 0.8
				k.pipe(MeshKit.curve(PackedVector3Array([Vector3(fx + sin(an) * 30, y + 310, -60), Vector3(fx + sin(an) * 90, y + 380, -60), Vector3(fx + sin(an) * 120, y + 330, -60)]), 3), 14.0, gcols[i], 8, true)
				k.ball(Vector3(fx + sin(an) * 122, y + 318, -60), Vector3(12, 12, 12), Color(1.0, 0.85, 0.3), 8, 5)
			(h[2] as MeshKit).xf = Transform3D(Basis(), Vector3(cxp + 20, y - 80, 97))
			(h[2] as MeshKit).text("ALAAF? HELAU!", 4.0, 2.0, Color.WHITE)
			(h[2] as MeshKit).xf = Transform3D.IDENTITY
		else:
			k.box(Vector3(cxp, y - 8, 0), Vector3(w, 16, 200), Color(0.55, 0.42, 0.3))
			for i in 4:
				k.box(Vector3(cxp, y - 50 - i * 50, -40 - i * 30), Vector3(w - 20, 12, 60), Color(0.5, 0.38, 0.28))
			for s: float in [0.05, 0.95]:
				k.loft([{"y": y, "x": lerpf(float(a[0]), float(a[1]), s), "z": 80.0, "rx": 8.0, "rz": 8.0}, {"y": FY - 200, "x": lerpf(float(a[0]), float(a[1]), s), "z": 80.0, "rx": 8.0, "rz": 8.0}], Color(0.35, 0.28, 0.22), 6)
			k.box(Vector3(cxp, y + 40, 96), Vector3(w, 6, 6), Color(0.9, 0.15, 0.2))
			for i in 5:
				k.box(Vector3(float(a[0]) + 10 + i * (w - 20) / 4.0, y + 20, 96), Vector3(5, 40, 5), Color(0.9, 0.85, 0.75))
		plat_commit(h)
	# Altstadt-Häuser mit Giebeln
	var x := CX - 3600.0
	var fac := [Color(0.9, 0.55, 0.45), Color(0.95, 0.85, 0.6), Color(0.6, 0.75, 0.85), Color(0.85, 0.7, 0.75), Color(0.7, 0.85, 0.65), Color(0.95, 0.95, 0.9)]
	while x < CX + 3600.0:
		var w := r.randf_range(300, 460)
		var hh := r.randf_range(800, 1150)
		var c: Color = fac[r.randi() % fac.size()]
		building(x + w * 0.5, -950.0, w - 10, hh, 260, c.darkened(0.35), Color(1.0, 0.8, 0.45), r.randi(), "gable", FY - 320.0, 0.6)
		x += w
	# Zuschauer am Straßenrand
	for i in 46:
		var px2 := CX - 2600.0 + i * 115.0 + r.randf() * 30.0
		var hc := Color(0, 0, 0, 0)
		if r.randf() < 0.45:
			hc = gcols[r.randi() % gcols.size()]
		person(kn, Vector3(px2, FY - 330, -650 - r.randf() * 80.0), 1.5, gcols[r.randi() % gcols.size()].darkened(0.3), Color(0.85, 0.65, 0.55), hc)
	kn.box(Vector3(CX, FY - 330, -700), Vector3(8000, 20, 400), Color(0.3, 0.28, 0.32))
	# Wimpelketten über der Gasse
	for row in 3:
		var zz := -300.0 - row * 250.0
		var yy := 500.0 + row * 120.0
		var pts := PackedVector3Array()
		for i in 41:
			var xx := CX - 2400.0 + i * 120.0
			pts.append(Vector3(xx, yy - sin(i / 40.0 * PI * 3.0) * 60.0 - 40, zz))
		kn.pipe(pts, 2.0, Color(0.2, 0.2, 0.22), 4, false)
		for i in 40:
			var p0: Vector3 = pts[i]
			ku.xf = Transform3D(Basis(), p0 + Vector3(60, 0, 0))
			ku.extrude(PackedVector2Array([Vector2(-24, 0), Vector2(24, 0), Vector2(0, -50)]), 2.0, gcols[(i + row) % gcols.size()])
		ku.xf = Transform3D.IDENTITY
	# Konfetti (bewegt)
	var conf := Node3D.new()
	add_child(conf)
	var kc := MeshKit.new()
	for i in 160:
		var p0 := Vector3(CX + r.randf_range(-1800, 1800), r.randf_range(-600, 1400), r.randf_range(-500, 300))
		var c: Color = gcols[i % gcols.size()]
		kc.xf = Transform3D(Basis(Vector3(r.randf(), r.randf(), r.randf()).normalized(), r.randf() * TAU), p0)
		kc.quad(Vector3(-8, -5, 0), Vector3(8, -5, 0), Vector3(8, 5, 0), Vector3(-8, 5, 0), c, c, c, c, Vector3.BACK)
	kc.xf = Transform3D.IDENTITY
	add_kit(kc, "unlit", conf)
	anim.append(func(tt: float) -> void:
		conf.position = Vector3(sin(tt * 0.3) * 0.3, -fmod(tt * 1.2, 20.0) + 6.0, 0))
	sky_grad([Color(0.04, 0.04, 0.15), Color(0.1, 0.08, 0.3), Color(0.25, 0.12, 0.35), Color(0.05, 0.04, 0.16)])
	for i in 5:
		var lx := CX - 2000.0 + i * 1000.0
		cone(kg, Vector3(lx, 2400, -600), FY - 100.0, 40.0, 420.0, gcols[i % gcols.size()], 0.14)
	var beams := Node3D.new()
	add_child(beams)


# ------------------------------------------------------------------ Serverraum

func _server(logic) -> void:
	sky = Color(0.02, 0.04, 0.07)
	light = {"dir": Vector3(-0.2, 0.9, 0.45), "key": Color(0.78, 0.9, 1.0), "top": Color(0.42, 0.52, 0.66), "bot": Color(0.16, 0.2, 0.28), "rim": Color(0.3, 0.8, 1.0)}
	var D := 600.0
	main_body(Color(0.62, 0.65, 0.7), Color(0.16, 0.18, 0.22), D, 24.0, 260.0, 40.0)
	# Doppelboden-Platten, Lochplatten, Kabel unter dem Boden
	for i in range(1, 13):
		ku.box(Vector3(lerpf(L, R, i / 13.0), FY + 0.6, 0), Vector3(3, 1, D - 10), Color(0.45, 0.48, 0.52))
	for zz: float in [-150.0, 0.0, 150.0]:
		ku.box(Vector3(CX, FY + 0.6, zz), Vector3(R - L - 10, 1, 3), Color(0.45, 0.48, 0.52))
	for i in 4:
		var vx := lerpf(L + 200, R - 200, i / 3.0)
		ku.box(Vector3(vx, FY + 0.8, 60), Vector3(110, 1, 110), Color(0.3, 0.33, 0.38))
	var ccols := [Color(0.95, 0.5, 0.1), Color(0.2, 0.6, 1.0), Color(0.95, 0.85, 0.2), Color(0.3, 0.85, 0.4), Color(0.9, 0.25, 0.35)]
	for i in 10:
		var yy := FY - 60.0 - i * 16.0
		var pts := PackedVector3Array()
		for j in 13:
			pts.append(Vector3(lerpf(L + 60, R - 60, j / 12.0), yy + sin(j * 0.9 + i) * 8.0, D * 0.5 - 10))
		kt.pipe(pts, 5.0, ccols[i % ccols.size()], 6, false)
	for i in 8:
		kt.box(Vector3(lerpf(L + 80, R - 80, i / 7.0), FY - 150, D * 0.3), Vector3(14, 260, 14), Color(0.55, 0.58, 0.62))
	ku.box(Vector3(CX, FY - 28, D * 0.5 - 4), Vector3(R - L, 6, 2), Color(0.3, 0.85, 1.0))
	# Gitterplattformen mit Warnkante
	for p in logic.plats:
		var h := plat_holder(p)
		var a := px(p)
		var k: MeshKit = h[1]
		var w := float(a[1]) - float(a[0])
		var y := float(a[2])
		var cxp := (float(a[0]) + float(a[1])) * 0.5
		k.box(Vector3(cxp, y - 6, 0), Vector3(w, 12, 160), Color(0.3, 0.33, 0.38))
		var kk: MeshKit = h[2]
		var gx := float(a[0]) + 10.0
		while gx < float(a[1]) - 5.0:
			kk.box(Vector3(gx, y + 0.6, 0), Vector3(2, 1, 150), Color(0.5, 0.55, 0.6))
			gx += 14.0
		var n := int(w / 24.0)
		for i in n:
			kk.box(Vector3(float(a[0]) + 12 + i * 24.0, y - 6, 81), Vector3(12, 12, 1), Color(1.0, 0.8, 0.1) if i % 2 == 0 else Color(0.1, 0.1, 0.12))
		k.box(Vector3(cxp, y - 26, 0), Vector3(w * 0.3, 30, 60), Color(0.2, 0.22, 0.26))
		plat_commit(h)
	# Rack-Reihen
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for row in 2:
		var z := -700.0 - row * 700.0
		var x := CX - 3000.0
		while x < CX + 3000.0:
			var rw := 160.0
			var rh := 900.0
			kn.box(Vector3(x, FY - 330 + rh * 0.5, z), Vector3(rw - 8, rh, 220), Color(0.08, 0.09, 0.11))
			kn.box(Vector3(x, FY - 330 + rh * 0.5, z + 111), Vector3(rw - 20, rh - 30, 2), Color(0.14, 0.15, 0.18))
			for u in 18:
				var uy := FY - 300 + u * 46.0
				ku.box(Vector3(x, uy, z + 113), Vector3(rw - 34, 34, 1), Color(0.05, 0.05, 0.06))
				for l in 4:
					kl.cur_uv = Vector2(r.randf(), r.randf())
					var lc: Color = ccols[1] if r.randf() < 0.5 else Color(0.3, 1.0, 0.45)
					if r.randf() < 0.1:
						lc = ccols[0]
					kl.box(Vector3(x - rw * 0.35 + l * 9.0, uy + 6, z + 114), Vector3(5, 5, 1), lc)
			x += rw
		kn.box(Vector3(CX, FY - 330 + 950, z), Vector3(6400, 30, 260), Color(0.2, 0.22, 0.25))
		for i in 6:
			var pts := PackedVector3Array()
			for j in 30:
				pts.append(Vector3(CX - 3000 + j * 210.0, FY - 330 + 980 + i * 8.0, z - 60 + i * 24.0))
			kn.pipe(pts, 6.0, ccols[i % ccols.size()].darkened(0.2), 5, false)
	kn.box(Vector3(CX, FY - 340, -1100), Vector3(8000, 20, 2400), Color(0.18, 0.2, 0.24))
	for i in 9:
		var lx := CX - 2400.0 + i * 600.0
		ku.box(Vector3(lx, 1100, -900), Vector3(300, 10, 60), Color(0.85, 0.95, 1.0))
		cone(kg, Vector3(lx, 1095, -900), FY - 300.0, 150.0, 400.0, Color(0.6, 0.85, 1.0), 0.08)
	kn.box(Vector3(CX, 400, -2400), Vector3(8000, 3200, 40), Color(0.06, 0.07, 0.09))
	ku.xf = Transform3D(Basis(), Vector3(CX + 1200, 700, -2370))
	ku.text("SERVER 01", 14.0, 4.0, Color(0.3, 0.85, 1.0))
	ku.xf = Transform3D.IDENTITY
	sky_grad([Color(0.02, 0.03, 0.05), Color(0.03, 0.06, 0.09), Color(0.02, 0.03, 0.05)])
