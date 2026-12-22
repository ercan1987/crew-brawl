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
	stage = name
	L = logic.stage_l
	R = logic.stage_r
	CX = logic.cx
	_new_kits()
	light = {"dir": Vector3(-0.45, 0.8, 0.55), "key": Color(1, 0.95, 0.88), "top": Color(0.62, 0.64, 0.82), "bot": Color(0.36, 0.3, 0.42), "rim": Color(1, 0.75, 0.45)}
	match name:
		"strasse":
			_strasse(logic)
		"dach":
			_dach(logic)
		"rhein":
			_rhein(logic)
		"karneval":
			_karneval(logic)
		"server":
			_server(logic)
		_:
			_studio(logic)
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
		n.position = Vector3(dx * S, 0, 0)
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
	# Publikum auf Tribünen
	var r := RandomNumberGenerator.new()
	r.seed = 4
	for row in 3:
		var z := -760.0 - row * 170.0
		var y := FY - 520.0 + row * 110.0
		kn.box(Vector3(CX, y - 40, z), Vector3(3600, 60, 150), Color(0.14, 0.13, 0.18))
		for i in 34:
			var x := CX - 1650.0 + i * 100.0 + r.randf() * 30.0
			person(kn, Vector3(x, y - 10, z), 1.3, Color.from_hsv(r.randf(), 0.45, 0.3 + r.randf() * 0.2), Color(0.6, 0.45, 0.38), Color(0, 0, 0, 0))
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
