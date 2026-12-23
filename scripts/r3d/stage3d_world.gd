class_name StageWorld
extends Stage3D
## Die 14 neuen Arenen plus „Leben“ für die sechs alten (Statisten, Wetter, Fahrzeuge, Feuerwerk …).


## Plattform-Bauhilfe: Knoten + Netze + Maße an der Grundposition
func pb(p: Dictionary) -> Dictionary:
	var h := plat_holder(p)
	var a := px(p)
	return {"h": h, "k": h[1], "u": h[2], "g": h[3], "x": (float(a[0]) + float(a[1])) * 0.5, "w": float(a[1]) - float(a[0]), "y": float(a[2])}


func slab(d: Dictionary, col: Color, depth := 170.0, thick := 18.0, under := Color(0, 0, 0, 0)) -> void:
	var k: MeshKit = d.k
	k.box(Vector3(d.x, d.y - thick * 0.5, 0), Vector3(d.w, thick, depth), col)
	if under.a > 0.0:
		k.box(Vector3(d.x, d.y - thick - 10, 0), Vector3(d.w - 24, 20, depth - 30), under)


func ground(col: Color, y := FY - 900.0, z := -2000.0) -> void:
	kn.box(Vector3(CX, y, z), Vector3(16000, 20, 8000), col)


# ================================================================== Leben für die alten Arenen

func _life_studio(logic) -> void:
	# Kamerakran: Arm vom Sockel hinten zur kreisenden Plattform
	for p in logic.plats:
		if mode(p) != "circle":
			continue
		var mv: Dictionary = mvd(p)
		var piv := Vector3(CX + float(mv.get("cx", 0.0)), FY + float(mv.ch), -150.0)
		var ka := MeshKit.new()
		var r := float(mv.r)
		ka.box(Vector3(r * 0.5, 0, 0), Vector3(r, 22, 22), Color(0.9, 0.55, 0.12))
		for i in int(r / 50.0):
			ka.box(Vector3(i * 50.0 + 25.0, 0, 0), Vector3(4, 26, 26), Color(0.2, 0.2, 0.22))
		ka.box(Vector3(-90, 0, 0), Vector3(120, 70, 70), Color(0.18, 0.18, 0.21))
		var arm := part(ka, "toon", piv)
		kn.loft([{"y": FY - 700.0, "x": piv.x, "z": piv.z, "rx": 40.0, "rz": 40.0}, {"y": piv.y - 20.0, "x": piv.x, "z": piv.z, "rx": 26.0, "rz": 26.0}], Color(0.22, 0.22, 0.26), 12)
		kn.ball(piv, Vector3(40, 40, 40), Color(0.3, 0.3, 0.34), 10, 6)
		var pp: Dictionary = p
		anim.append(func(_tt: float) -> void:
			var m: Vector2 = logic_ref.plat_mid(pp)
			arm.rotation.z = atan2(FY + m.y - 30.0 - piv.y, m.x - piv.x))
	particles(60, AABB(Vector3(CX - 1500, FY - 100, -600), Vector3(3000, 1700, 700)), Vector2(14, 9), [Color(1, 0.35, 0.3), Color(1, 0.85, 0.2), Color(0.35, 0.6, 1.0)], 90.0, 50.0, 3.0)


func _life_strasse(_logic) -> void:
	particles(150, AABB(Vector3(CX - 1800, FY - 400, -900), Vector3(3600, 2400, 1300)), Vector2(2.5, 70), [Color(0.75, 0.82, 1.0)], 1500.0, 0.0, 0.0, "glow", true)
	walkers(10, CX - 2600.0, CX + 2600.0, FY - 300.0, -560.0, 140.0, 1.5, [], "umbrella")
	var cc := [Color(0.85, 0.2, 0.2), Color(0.2, 0.4, 0.75), Color(0.9, 0.9, 0.92), Color(0.15, 0.15, 0.17)]
	for c in 4:
		var kc := car_kit(cc[c])
		var dir := 1.0 if c % 2 == 0 else -1.0
		passer(kc, "toon", FY - 310.0, -1120.0 + c * 50.0, CX - 4200.0 * dir, CX + 4200.0 * dir, 8.0 + c * 1.7, c * 2.3)


func car_kit(col: Color) -> MeshKit:
	var kc := MeshKit.new()
	kc.ball(Vector3(0, 55, 0), Vector3(230, 48, 92), col, 16, 6, 0.4, 0.5)
	kc.ball(Vector3(-20, 118, 0), Vector3(130, 40, 82), col, 14, 6, 0.6, 0.5)
	kc.box(Vector3(-20, 120, 83), Vector3(180, 34, 2), Color(0.45, 0.6, 0.85))
	for s: float in [-1.0, 1.0]:
		kc.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s * 140, 22, 86))
		kc.sell(Vector3(40, 12, 40), 0.3, 1.0, Color(0.06, 0.06, 0.07), 12, 4)
	kc.xf = Transform3D.IDENTITY
	kc.ball(Vector3(232, 60, 50), Vector3(6, 12, 18), Color(1, 0.95, 0.7), 6, 3)
	return kc


func _life_dach(_logic) -> void:
	birds(9, Vector3(CX, 900, -1800), Vector3(1600, 120, 600), Color(0.12, 0.1, 0.12), 0.035)
	var kp := plane_kit(Color(0.95, 0.95, 0.97))
	passer(kp, "toon_flat", 2600.0, -7000.0, CX - 9000.0, CX + 9000.0, 26.0, 4.0)
	for i in 5:
		var kcl := MeshKit.new()
		for j in 4:
			kcl.ball(Vector3(j * 140.0 - 200.0, sin(j * 1.7) * 30.0, 0), Vector3(170, 90, 60), Color(1.0, 0.82, 0.7), 10, 6)
		passer(kcl, "unlit", 1600.0 + i * 420.0, -5000.0 - i * 300.0, CX - 7000.0, CX + 7000.0, 70.0 + i * 9.0, i * 15.0)


func plane_kit(col: Color) -> MeshKit:
	var k := MeshKit.new()
	k.xf = Transform3D(Basis(Vector3(0, 0, 1), -PI * 0.5), Vector3.ZERO)
	k.loft([{"y": -260.0, "rx": 4.0, "rz": 4.0}, {"y": -200.0, "rx": 34.0, "rz": 34.0}, {"y": 180.0, "rx": 38.0, "rz": 38.0}, {"y": 280.0, "rx": 14.0, "rz": 18.0}], col, 12)
	k.xf = Transform3D.IDENTITY
	k.box(Vector3(10, -6, 0), Vector3(90, 8, 520), col.darkened(0.05))
	k.box(Vector3(-220, 40, 0), Vector3(60, 90, 8), Color(0.85, 0.15, 0.2))
	k.box(Vector3(-225, 6, 0), Vector3(50, 6, 170), col)
	return k


func _life_rhein(_logic) -> void:
	birds(7, Vector3(CX, 300, -900), Vector3(1300, 140, 300), Color(0.95, 0.95, 0.95), 0.05)
	var kb := MeshKit.new()
	kb.extrude(PackedVector2Array([Vector2(-420, 0), Vector2(460, 0), Vector2(400, -70), Vector2(-380, -70)]), 120.0, Color(0.2, 0.25, 0.35))
	kb.box(Vector3(-40, 50, 0), Vector3(560, 100, 100), Color(0.95, 0.95, 0.96))
	kb.box(Vector3(-40, 120, 0), Vector3(300, 40, 80), Color(0.85, 0.85, 0.88))
	for i in 8:
		kb.box(Vector3(-280 + i * 65.0, 55, 52), Vector3(36, 26, 2), Color(1.0, 0.85, 0.5))
	passer(kb, "toon_flat", FY - 420.0, -1900.0, CX - 5000.0, CX + 5000.0, 60.0, 10.0, 6.0)
	var kb2 := MeshKit.new()
	kb2.extrude(PackedVector2Array([Vector2(-700, 0), Vector2(720, 0), Vector2(660, -60), Vector2(-680, -60)]), 150.0, Color(0.15, 0.15, 0.17))
	for i in 5:
		kb2.box(Vector3(-520 + i * 250.0, 45, 0), Vector3(220, 90, 130), [Color(0.8, 0.25, 0.2), Color(0.2, 0.45, 0.75), Color(0.9, 0.7, 0.15)][i % 3])
	passer(kb2, "toon_flat", FY - 430.0, -3000.0, CX + 6000.0, CX - 6000.0, 80.0, 30.0, 4.0)
	walkers(8, CX - 2400.0, CX + 2400.0, FY - 260.0, -620.0, 80.0, 1.4)


func _life_karneval(_logic) -> void:
	particles(120, AABB(Vector3(CX - 1600, FY - 200, -700), Vector3(3200, 1800, 900)), Vector2(12, 8), [Color(1, 0.3, 0.3), Color(1, 0.85, 0.2), Color(0.3, 0.75, 0.4), Color(0.35, 0.55, 1.0)], 110.0, 60.0, 4.0)
	crowd(CX - 2200.0, CX + 2200.0, FY - 330.0, -760.0, 2, 1.5, 26.0, false, [], Color(0.9, 0.15, 0.2), "flag", 0.0, 110.0)
	fireworks(3, AABB(Vector3(CX - 1600, 900, -3500), Vector3(3200, 700, 200)), [Color(1, 0.5, 0.2), Color(0.4, 0.7, 1.0), Color(1, 0.3, 0.6)], 3.2)


func _life_server(_logic) -> void:
	particles(40, AABB(Vector3(CX - 1400, FY - 200, -700), Vector3(2800, 1400, 800)), Vector2(5, 5), [Color(0.3, 0.8, 1.0), Color(0.3, 1.0, 0.5)], -40.0, 30.0, 0.0, "glow")
	walkers(2, CX - 1300.0, CX + 1300.0, FY - 90.0, -420.0, 20.0, 1.3, [Color(0.2, 0.3, 0.5)])


# ================================================================== Großraumbüro

func _buero(logic) -> void:
	sky = Color(0.55, 0.75, 0.95)
	light = {"dir": Vector3(-0.3, 0.85, 0.5), "key": Color(1, 0.98, 0.92), "top": Color(0.78, 0.82, 0.9), "bot": Color(0.45, 0.42, 0.45), "rim": Color(0.8, 0.9, 1.0), "key_amt": 0.55}
	var D := 520.0
	main_body(Color(0.36, 0.42, 0.5), Color(0.62, 0.62, 0.66), D, 24.0, 240.0, 80.0)
	for i in 14:
		ku.box(Vector3(lerpf(L + 60, R - 60, i / 13.0), FY + 0.6, 0), Vector3(2, 1, D - 30), Color(0.32, 0.38, 0.46))
	edge_light(Color(0.35, 0.75, 1.0), D)
	ku.xf = Transform3D(Basis(), Vector3(CX, FY - 130, D * 0.5 - 14))
	ku.text("HEKTOR + RYDZEWSKI", 6.0, 3.0, Color(0.95, 0.97, 1.0))
	ku.xf = Transform3D.IDENTITY
	for p in logic.plats:
		var d := pb(p)
		var k: MeshKit = d.k
		if mode(p) == "v":
			# Fahrstuhlkabine: Boden = Plattform, Glaskabine darüber
			slab(d, Color(0.7, 0.72, 0.76), 160.0, 16.0, Color(0.3, 0.32, 0.36))
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(d.x + s * (d.w * 0.5 - 5), d.y + 110, -60), Vector3(8, 220, 8), Color(0.75, 0.77, 0.8))
			k.box(Vector3(d.x, d.y + 222, -40), Vector3(d.w, 10, 120), Color(0.7, 0.72, 0.76))
			(d.g as MeshKit).quad(Vector3(d.x - d.w * 0.5, d.y, -70), Vector3(d.x + d.w * 0.5, d.y, -70), Vector3(d.x + d.w * 0.5, d.y + 220, -70), Vector3(d.x - d.w * 0.5, d.y + 220, -70), Color(0.6, 0.85, 1.0, 0.18), Color(0.6, 0.85, 1.0, 0.18), Color(0.6, 0.85, 1.0, 0.05), Color(0.6, 0.85, 1.0, 0.05))
			(d.u as MeshKit).box(Vector3(d.x, d.y - 34, 81), Vector3(40, 14, 2), Color(1.0, 0.6, 0.2))
			# Seil nach oben
			k.pipe(PackedVector3Array([Vector3(d.x, d.y + 225, -40), Vector3(d.x, d.y + 1400, -40)]), 3.0, Color(0.2, 0.2, 0.22), 5, false)
		else:
			# Hängeregal / Schreibtisch-Insel
			slab(d, Color(0.85, 0.75, 0.6), 150.0, 14.0)
			for i in int(d.w / 46.0):
				k.box(Vector3(d.x - d.w * 0.5 + 25 + i * 46.0, d.y + 26, -40), Vector3(14, 40 + (i % 3) * 8, 40), [Color(0.85, 0.25, 0.25), Color(0.25, 0.5, 0.85), Color(0.95, 0.8, 0.3), Color(0.35, 0.65, 0.4)][i % 4])
			k.pipe(PackedVector3Array([Vector3(d.x - d.w * 0.4, d.y, -60), Vector3(d.x - d.w * 0.4, d.y + 900, -60)]), 2.0, Color(0.3, 0.3, 0.32), 4, false)
			k.pipe(PackedVector3Array([Vector3(d.x + d.w * 0.4, d.y, -60), Vector3(d.x + d.w * 0.4, d.y + 900, -60)]), 2.0, Color(0.3, 0.3, 0.32), 4, false)
		plat_commit(d.h)
	# Bürolandschaft hinter der Bühne: Tische, Monitore, Pflanzen
	var fz := -700.0
	kn.box(Vector3(CX, FY - 260, fz - 600), Vector3(7000, 20, 1600), Color(0.3, 0.36, 0.44))
	for row in 3:
		for i in 10:
			var x := CX - 2300.0 + i * 500.0 + row * 120.0
			var z := fz - row * 380.0
			var y := FY - 250.0
			kn.box(Vector3(x, y + 90, z), Vector3(320, 10, 130), Color(0.92, 0.9, 0.86))
			kn.box(Vector3(x - 140, y + 45, z), Vector3(8, 90, 110), Color(0.5, 0.5, 0.55))
			kn.box(Vector3(x + 140, y + 45, z), Vector3(8, 90, 110), Color(0.5, 0.5, 0.55))
			for s: float in [-1.0, 1.0]:
				kn.box(Vector3(x + s * 70, y + 140, z - 30), Vector3(110, 70, 6), Color(0.1, 0.1, 0.12))
				var sc := Color.from_hsv(0.55 + rng.randf() * 0.15, 0.5, 0.95)
				ku.box(Vector3(x + s * 70, y + 140, z - 26), Vector3(98, 60, 1), sc)
			if (i + row) % 4 == 0:
				kn.loft([{"y": y, "x": x + 230, "z": z, "rx": 28.0, "rz": 28.0}, {"y": y + 60, "x": x + 230, "z": z, "rx": 34.0, "rz": 34.0}], Color(0.85, 0.85, 0.82), 10)
				kn.ball(Vector3(x + 230, y + 130, z), Vector3(60, 80, 60), Color(0.25, 0.6, 0.3), 10, 6)
	# Arbeitende Kollegen laufen mit Kaffee/Akten
	walkers(10, CX - 2400.0, CX + 2400.0, FY - 250.0, -880.0, 300.0, 1.5)
	# Fensterfront mit Skyline, Deckenlampen
	var wz := -2200.0
	for i in 12:
		var x := CX - 3300.0 + i * 600.0
		kn.box(Vector3(x, 200, wz), Vector3(24, 2600, 40), Color(0.35, 0.38, 0.42))
	ku.quad(Vector3(CX - 3600, FY - 260, wz - 30), Vector3(CX + 3600, FY - 260, wz - 30), Vector3(CX + 3600, 1500, wz - 30), Vector3(CX - 3600, 1500, wz - 30), Color(0.7, 0.85, 0.98), Color(0.7, 0.85, 0.98), Color(0.45, 0.68, 0.95), Color(0.45, 0.68, 0.95), Vector3.BACK)
	for i in 18:
		var bx := CX - 4000.0 + i * 470.0
		var bh := rng.randf_range(500, 1500)
		ku.box(Vector3(bx, FY - 260 + bh * 0.5, wz - 400), Vector3(rng.randf_range(260, 420), bh, 20), Color(0.55, 0.65, 0.78).lerp(Color(0.75, 0.8, 0.88), rng.randf()))
	for i in 8:
		var lx := CX - 2100.0 + i * 600.0
		kn.box(Vector3(lx, 760, -500), Vector3(380, 16, 80), Color(0.85, 0.86, 0.88))
		ku.box(Vector3(lx, 751, -500), Vector3(360, 3, 70), Color(1, 1, 0.95))
		cone(kg, Vector3(lx, 750, -500), FY - 200.0, 180.0, 380.0, Color(1, 1, 0.9), 0.08)
	kn.box(Vector3(CX, 780, -1200), Vector3(8000, 20, 2400), Color(0.92, 0.92, 0.94))
	# Papierflieger segeln durchs Büro
	var kf := MeshKit.new()
	kf.quad(Vector3(30, 0, 0), Vector3(-20, 0, -18), Vector3(-20, 6, 0), Vector3(30, 0, 0), Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, Vector3.UP)
	kf.quad(Vector3(30, 0, 0), Vector3(-20, 6, 0), Vector3(-20, 0, 18), Vector3(30, 0, 0), Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, Vector3.UP)
	var fn := func(i: int, tt: float) -> Transform3D:
		var u := fmod(tt * 0.12 + i * 0.37, 1.0)
		return Transform3D(Basis(Vector3(0, 0, 1), -0.15 + sin(tt * 2.0 + i) * 0.1).scaled(Vector3(1.6, 1.6, 1.6)), Vector3(CX - 2200.0 + u * 4400.0, FY + 200.0 + i * 140.0 - u * 260.0 + sin(tt * 1.5 + i) * 40.0, -600.0 - i * 120.0))
	swarm(kf, "toon_flat", 4, fn)
	ground(Color(0.25, 0.28, 0.33))
	sky_grad([Color(0.6, 0.78, 0.95), Color(0.45, 0.68, 0.95)])


# ================================================================== Rheinturm

func _rheinturm(logic) -> void:
	sky = Color(0.95, 0.55, 0.35)
	light = {"dir": Vector3(0.6, 0.55, 0.5), "key": Color(1.0, 0.78, 0.55), "top": Color(0.62, 0.55, 0.78), "bot": Color(0.45, 0.32, 0.38), "rim": Color(1.0, 0.55, 0.3), "key_amt": 0.7}
	var D := 520.0
	# Turmkorb: runde Plattform, Glasbrüstung
	kt.box(Vector3(CX, FY - 13, 0), Vector3(R - L, 26, D), Color(0.78, 0.78, 0.8))
	kt.xf = Transform3D(Basis(), Vector3(CX, FY - 26, 0))
	kt.extrude(PackedVector2Array([Vector2(L - CX + 10, 0), Vector2(R - CX - 10, 0), Vector2(R - CX - 160, -220), Vector2(L - CX + 160, -220)]), D - 40, Color(0.85, 0.86, 0.88), Color(0.6, 0.62, 0.66))
	kt.xf = Transform3D.IDENTITY
	for i in 30:
		ku.box(Vector3(lerpf(L + 80, R - 80, i / 29.0), FY - 120, D * 0.5 - 18), Vector3(18, 60, 3), Color(0.35, 0.55, 0.9))
	# Schaft nach unten
	kn.loft([{"y": FY - 2600.0, "x": CX, "z": -100.0, "rx": 150.0, "rz": 150.0}, {"y": FY - 240.0, "x": CX, "z": -100.0, "rx": 120.0, "rz": 120.0}], Color(0.75, 0.75, 0.78), 16, false, false)
	# Antenne und Flugwarnlicht
	kn.loft([{"y": FY + 700.0, "x": CX, "z": -260.0, "rx": 30.0, "rz": 30.0}, {"y": FY + 1900.0, "x": CX, "z": -260.0, "rx": 8.0, "rz": 8.0}], Color(0.85, 0.2, 0.2), 8)
	var kw := MeshKit.new()
	halo(kw, Vector3(0, 0, 10), 120.0, Color(1, 0.2, 0.15), 0.9)
	kw.ball(Vector3.ZERO, Vector3(16, 16, 16), Color(1, 0.3, 0.2), 8, 5)
	var warn := part(kw, "glow", Vector3(CX, FY + 1900.0, -250.0))
	pulse(warn, 3.0, 0.05)
	# Restaurant-Kuppel hinten
	kt.xf = Transform3D(Basis(), Vector3(CX, FY - 20, -330))
	kt.sell(Vector3(R - L - 180, 700, 240) * 0.5, 0.7, 1.0, Color(0.7, 0.75, 0.82), 24, 8)
	kt.xf = Transform3D.IDENTITY
	for i in 16:
		var a := lerpf(0.15, PI - 0.15, i / 15.0)
		ku.box(Vector3(CX + cos(a) * (R - L - 220) * 0.5, FY + 40 + sin(a) * 220, -230), Vector3(40, 70, 2), Color(1.0, 0.85, 0.55))
	# kreisende Glasplattformen
	for p in logic.plats:
		var d := pb(p)
		var k: MeshKit = d.k
		k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(d.x, d.y - 8, 0))
		k.extrude(MeshKit.circle(d.w * 0.5, 20, 90.0), 16.0, Color(0.9, 0.9, 0.95))
		k.xf = Transform3D.IDENTITY
		(d.g as MeshKit).quad(Vector3(d.x - d.w * 0.5, d.y - 18, 92), Vector3(d.x + d.w * 0.5, d.y - 18, 92), Vector3(d.x + d.w * 0.4, d.y - 70, 92), Vector3(d.x - d.w * 0.4, d.y - 70, 92), Color(0.4, 0.8, 1.0, 0.5), Color(0.4, 0.8, 1.0, 0.5), Color(0.4, 0.8, 1.0, 0.0), Color(0.4, 0.8, 1.0, 0.0))
		(d.u as MeshKit).box(Vector3(d.x, d.y - 17, 91), Vector3(d.w - 20, 3, 2), Color(0.5, 0.9, 1.0))
		plat_commit(d.h)
	# Stadt tief unten: Rhein, Brücke, Häuser, Lichter
	var gy := FY - 2600.0
	ku.quad(Vector3(CX - 20000, gy, -1500), Vector3(CX + 20000, gy, -1500), Vector3(CX + 20000, gy, -14000), Vector3(CX - 20000, gy, -14000), Color(0.3, 0.28, 0.36), Color(0.3, 0.28, 0.36), Color(0.55, 0.45, 0.55), Color(0.55, 0.45, 0.55), Vector3.UP)
	ku.quad(Vector3(CX - 20000, gy + 4, -5200), Vector3(CX + 20000, gy + 4, -3800), Vector3(CX + 20000, gy + 4, -5600), Vector3(CX - 20000, gy + 4, -7000), Color(0.95, 0.65, 0.45), Color(0.95, 0.65, 0.45), Color(0.85, 0.55, 0.5), Color(0.85, 0.55, 0.5), Vector3.UP)
	for i in 120:
		var bx := CX + rng.randf_range(-14000, 14000)
		var bz := rng.randf_range(-13000, -1600)
		if bz < -3700 and bz > -7200:
			continue
		var bh := rng.randf_range(80, 500) * (2.5 if rng.randf() < 0.06 else 1.0)
		var bw := rng.randf_range(150, 400)
		ku.box(Vector3(bx, gy + bh * 0.5, bz), Vector3(bw, bh, bw), Color(0.42, 0.36, 0.48).lerp(Color(0.7, 0.55, 0.6), rng.randf()))
		if rng.randf() < 0.5:
			ku.box(Vector3(bx, gy + bh * 0.6, bz + bw * 0.5 + 2), Vector3(bw * 0.6, bh * 0.4, 2), Color(1.0, 0.85, 0.5))
	# Kniebrücke (Pylon + Seile)
	var bxp := CX + 2500.0
	ku.box(Vector3(bxp, gy + 40, -5000), Vector3(200, 30, 4200), Color(0.55, 0.5, 0.58))
	ku.box(Vector3(bxp, gy + 600, -4300), Vector3(60, 1200, 60), Color(0.75, 0.72, 0.78))
	for i in 6:
		ku.pipe(PackedVector3Array([Vector3(bxp, gy + 1150, -4300), Vector3(bxp, gy + 50, -4500 - i * 350.0)]), 6.0, Color(0.85, 0.82, 0.88), 3, false)
	# Wolken ziehen, Vögel, ein Flugzeug startet vom Flughafen
	for i in 6:
		var kcl := MeshKit.new()
		for j in 5:
			kcl.ball(Vector3(j * 160.0 - 320.0, sin(j * 1.3) * 40.0, cos(j) * 60.0), Vector3(200, 100, 120), Color(1.0, 0.82, 0.72), 10, 6)
		passer(kcl, "unlit", FY - 900.0 + i * 500.0, -2500.0 - i * 900.0, CX - 9000.0, CX + 9000.0, 55.0 + i * 10.0, i * 13.0)
	birds(8, Vector3(CX, FY + 300.0, -900.0), Vector3(1500, 200, 400), Color(0.2, 0.15, 0.2), 0.04)
	var kp := plane_kit(Color(0.97, 0.97, 0.98))
	var pl := add_kit(kp, "toon_flat")
	anim.append(func(tt: float) -> void:
		var u := fmod(tt, 30.0) / 30.0
		pl.position = Vector3(CX - 8000.0 + u * 16000.0, FY - 1800.0 + u * 3800.0, -6000.0) * S
		pl.rotation.z = 0.22)
	sky_grad([Color(0.98, 0.62, 0.35), Color(0.95, 0.5, 0.45), Color(0.55, 0.4, 0.7), Color(0.2, 0.22, 0.45)], -15000.0, 90000.0, FY - 3000.0, 9000.0)
	ku.ball(Vector3(CX - 2600, FY - 200, -14000), Vector3(700, 700, 10), Color(1.0, 0.85, 0.5), 20, 10)
	halo(kg, Vector3(CX - 2600, FY - 200, -13900), 2600.0, Color(1.0, 0.6, 0.3), 0.35)


# ================================================================== Rheinkirmes (Riesenrad)

func _kirmes(logic) -> void:
	sky = Color(0.12, 0.08, 0.25)
	light = {"dir": Vector3(-0.3, 0.8, 0.6), "key": Color(1.0, 0.85, 0.7), "top": Color(0.55, 0.45, 0.8), "bot": Color(0.4, 0.25, 0.35), "rim": Color(1.0, 0.4, 0.7), "key_amt": 0.6}
	var D := 560.0
	main_body(Color(0.55, 0.42, 0.32), Color(0.32, 0.24, 0.2), D, 24.0, 260.0, 120.0)
	for i in 20:
		kt.box(Vector3(lerpf(L + 40, R - 40, i / 19.0), FY + 0.5, 0), Vector3(4, 1, D - 20), Color(0.45, 0.34, 0.26))
	edge_light(Color(1.0, 0.3, 0.6), D)
	var hub := Vector3(CX, FY + 470.0, -150.0)
	var r := 330.0
	# Gestell des Riesenrads
	for s: float in [-1.0, 1.0]:
		kt.pipe(PackedVector3Array([hub, Vector3(CX + s * 420.0, FY, -150.0)]), 14.0, Color(0.85, 0.85, 0.9), 8, true)
	kt.ball(hub, Vector3(40, 40, 60), Color(0.9, 0.3, 0.4), 10, 6)
	# drehendes Rad (Speichen, Felge mit Lichtern)
	var kw := MeshKit.new()
	var kwl := MeshKit.new()
	var rim := PackedVector3Array()
	for i in 49:
		var a := TAU * i / 48.0
		rim.append(Vector3(cos(a) * r, sin(a) * r, -40))
	kw.pipe(rim, 7.0, Color(0.95, 0.95, 1.0), 6, false)
	var rim2 := PackedVector3Array()
	for v in rim:
		rim2.append(v * 0.82 + Vector3(0, 0, 0))
	kw.pipe(rim2, 4.0, Color(0.9, 0.9, 0.95), 5, false)
	for i in 12:
		var a := TAU * i / 12.0
		kw.pipe(PackedVector3Array([Vector3(0, 0, -40), Vector3(cos(a) * r, sin(a) * r, -40)]), 4.0, Color(0.9, 0.9, 0.95), 5, false)
	var lc := [Color(1, 0.3, 0.5), Color(1, 0.85, 0.2), Color(0.3, 0.8, 1.0)]
	for i in 36:
		var a := TAU * i / 36.0
		kwl.ball(Vector3(cos(a) * r, sin(a) * r, -30), Vector3(8, 8, 8), lc[i % 3], 6, 4)
		halo(kwl, Vector3(cos(a) * r, sin(a) * r, -26), 34.0, lc[i % 3], 0.5)
	var wheel := Node3D.new()
	wheel.position = hub * S
	add_child(wheel)
	add_kit(kw, "toon", wheel)
	add_kit(kwl, "glow", wheel)
	var spd := 0.045
	for p in logic.plats:
		if mode(p) == "circle":
			spd = float(mvd(p).spd)
	if logic.calm:
		spd = 0.0
	anim.append(func(tt: float) -> void:
		wheel.rotation.z = TAU * tt * spd)
	for p in logic.plats:
		var d := pb(p)
		var k: MeshKit = d.k
		if mode(p) == "circle":
			# Gondel: Dach ist die Plattform, Kabine hängt darunter
			var gc: Color = [Color(0.95, 0.3, 0.35), Color(0.25, 0.55, 0.95), Color(0.98, 0.8, 0.2), Color(0.35, 0.75, 0.45), Color(0.75, 0.4, 0.85), Color(1.0, 0.55, 0.2)][plat_nodes.size() % 6]
			k.xf = Transform3D(Basis(), Vector3(d.x, d.y - 10, 0))
			k.sell(Vector3(d.w * 0.5, 14, 80), 0.4, 1.0, gc.lightened(0.3), 14, 4)
			k.xf = Transform3D.IDENTITY
			k.box(Vector3(d.x, d.y - 85, 0), Vector3(d.w - 20, 110, 130), gc)
			(d.u as MeshKit).box(Vector3(d.x, d.y - 70, 66), Vector3(d.w - 50, 50, 2), Color(1.0, 0.9, 0.6))
			k.pipe(PackedVector3Array([Vector3(d.x, d.y, -40), Vector3(d.x, d.y + 30, -40)]), 5.0, Color(0.85, 0.85, 0.9), 5, false)
		else:
			# Bude mit gestreiftem Dach
			var n := int(d.w / 30.0)
			for i in n:
				k.box(Vector3(d.x - d.w * 0.5 + (i + 0.5) * d.w / n, d.y - 8, 0), Vector3(d.w / n + 0.5, 16, 190), [Color(0.95, 0.95, 0.95), Color(0.9, 0.2, 0.3)][i % 2])
			k.box(Vector3(d.x, d.y - 120, -40), Vector3(d.w - 30, 200, 120), Color(0.85, 0.6, 0.3))
			(d.u as MeshKit).xf = Transform3D(Basis(), Vector3(d.x, d.y - 60, 21))
			(d.u as MeshKit).text("LOSE" if d.x < CX else "MANDELN", 3.5, 2.0, Color(1, 0.9, 0.3))
			(d.u as MeshKit).xf = Transform3D.IDENTITY
			for i in 6:
				halo(d.g, Vector3(d.x - d.w * 0.5 + 15 + i * (d.w - 30) / 5.0, d.y - 18, 100), 26.0, lc[i % 3], 0.7)
		plat_commit(d.h)
	# Kirmes-Hintergrund: Buden, Lichterketten, Achterbahn, Kettenkarussell, Menschenmenge
	for i in 9:
		var bx := CX - 3200.0 + i * 800.0
		kn.box(Vector3(bx, FY - 180, -1000), Vector3(560, 260, 200), Color.from_hsv(rng.randf(), 0.55, 0.75))
		kn.box(Vector3(bx, FY - 30, -980), Vector3(600, 40, 240), Color.from_hsv(rng.randf(), 0.6, 0.9))
		light_string(PackedVector3Array([Vector3(bx - 300, FY + 10, -860), Vector3(bx, FY - 30, -860), Vector3(bx + 300, FY + 10, -860)]), 9, lc)
	crowd(CX - 2600.0, CX + 2600.0, FY - 310.0, -820.0, 2, 1.4, 10.0, false, [], Color(0, 0, 0, 0), "", 0.0, 120.0)
	walkers(8, CX - 2600.0, CX + 2600.0, FY - 300.0, -650.0, 60.0, 1.4)
	# Kettenkarussell links hinten (dreht, Sitze fliegen nach außen)
	var kk := MeshKit.new()
	kk.xf = Transform3D(Basis(), Vector3(0, 0, 0))
	kk.sell(Vector3(320, 60, 320), 0.5, 1.0, Color(0.95, 0.85, 0.3), 16, 5)
	kk.xf = Transform3D.IDENTITY
	for i in 12:
		var a := TAU * i / 12.0
		var o := Vector3(cos(a) * 300.0, 0, sin(a) * 300.0)
		var s2 := Vector3(cos(a) * 470.0, -320, sin(a) * 470.0)
		kk.pipe(PackedVector3Array([o, s2]), 2.0, Color(0.8, 0.8, 0.85), 3, false)
		kk.box(s2 + Vector3(0, -12, 0), Vector3(36, 24, 36), lc[i % 3])
	var carou := part(kk, "toon_flat", Vector3(CX - 2000.0, FY + 500.0, -1800.0))
	kn.loft([{"y": FY - 300.0, "x": CX - 2000.0, "z": -1800.0, "rx": 30.0, "rz": 30.0}, {"y": FY + 500.0, "x": CX - 2000.0, "z": -1800.0, "rx": 24.0, "rz": 24.0}], Color(0.85, 0.3, 0.4), 10)
	spin(carou, Vector3.UP, 1.1)
	# Achterbahn rechts hinten mit fahrendem Zug
	var track := PackedVector3Array()
	for i in 41:
		var u := i / 40.0
		track.append(Vector3(CX + 1200.0 + u * 2600.0, FY + 100.0 + sin(u * TAU * 2.0) * 260.0 + (1.0 - u) * 300.0, -2200.0))
	kn.pipe(track, 10.0, Color(0.9, 0.3, 0.3), 5, false)
	for i in 14:
		var tp := track[i * 3]
		kn.pipe(PackedVector3Array([tp, Vector3(tp.x, FY - 300.0, tp.z)]), 6.0, Color(0.8, 0.8, 0.85), 4, false)
	var kz := MeshKit.new()
	for j in 3:
		kz.box(Vector3(-j * 75.0, 22, 0), Vector3(66, 44, 60), Color(0.2, 0.5, 0.95))
	var tr := add_kit(kz, "toon_flat")
	anim.append(func(tt: float) -> void:
		var u := fmod(tt * 0.12, 1.0)
		var f := u * 40.0
		var a: Vector3 = track[int(f)]
		var b: Vector3 = track[mini(int(f) + 1, 40)]
		tr.position = a.lerp(b, f - int(f)) * S
		tr.rotation.z = atan2(b.y - a.y, b.x - a.x))
	fireworks(4, AABB(Vector3(CX - 2500, 800, -4500), Vector3(5000, 900, 300)), [Color(1, 0.4, 0.6), Color(0.4, 0.8, 1.0), Color(1, 0.85, 0.3), Color(0.5, 1.0, 0.5)], 2.8)
	ground(Color(0.2, 0.16, 0.2), FY - 300.0)
	sky_grad([Color(0.08, 0.05, 0.18), Color(0.25, 0.12, 0.35), Color(0.06, 0.05, 0.15)])


# ================================================================== U-Bahnhof

func _ubahn(logic) -> void:
	sky = Color(0.08, 0.08, 0.1)
	light = {"dir": Vector3(-0.2, 0.9, 0.4), "key": Color(0.95, 1.0, 0.95), "top": Color(0.65, 0.7, 0.72), "bot": Color(0.35, 0.35, 0.38), "rim": Color(0.6, 0.9, 1.0), "key_amt": 0.5}
	var D := 520.0
	main_body(Color(0.62, 0.62, 0.6), Color(0.35, 0.35, 0.36), D, 26.0, 240.0, 40.0)
	ku.box(Vector3(CX, FY + 0.6, D * 0.5 - 30), Vector3(R - L, 1, 24), Color(0.95, 0.85, 0.15))
	for i in 40:
		ku.box(Vector3(lerpf(L + 20, R - 20, i / 39.0), FY + 0.8, D * 0.5 - 60), Vector3(14, 1, 14), Color(0.95, 0.85, 0.15))
	for p in logic.plats:
		var d := pb(p)
		var k: MeshKit = d.k
		if mode(p) == "shuttle":
			# Stadtbahn-Zug: Dach = Plattform
			var w: float = d.w
			var y: float = d.y
			k.box(Vector3(d.x, y - 10, -140), Vector3(w, 20, 240), Color(0.75, 0.76, 0.78))
			k.box(Vector3(d.x, y - 130, -140), Vector3(w, 220, 250), Color(0.92, 0.92, 0.94))
			k.box(Vector3(d.x, y - 228, -140), Vector3(w + 6, 24, 256), Color(0.85, 0.2, 0.25))
			(d.u as MeshKit).box(Vector3(d.x, y - 105, -14), Vector3(w - 30, 70, 2), Color(0.3, 0.42, 0.55))
			for i in int(w / 160.0) + 1:
				k.box(Vector3(d.x - w * 0.5 + i * 160.0, y - 115, -13), Vector3(10, 200, 3), Color(0.7, 0.7, 0.72))
			for s: float in [-1.0, 1.0]:
				(d.g as MeshKit).quad(Vector3(d.x + s * w * 0.5, y - 200, -40), Vector3(d.x + s * (w * 0.5 + 400), y - 230, -40), Vector3(d.x + s * (w * 0.5 + 400), y - 130, -40), Vector3(d.x + s * w * 0.5, y - 160, -40), Color(1, 0.95, 0.8, 0.4), Color(1, 0.95, 0.8, 0.0), Color(1, 0.95, 0.8, 0.0), Color(1, 0.95, 0.8, 0.4))
			(d.u as MeshKit).xf = Transform3D(Basis(), Vector3(d.x, y - 40, -12))
			(d.u as MeshKit).text("RHEINBAHN", 5.0, 2.0, Color(1.0, 0.7, 0.2))
			(d.u as MeshKit).xf = Transform3D.IDENTITY
			warn_lamps(p, d.h[0], [Vector3(d.x - w * 0.45, y + 14, -40), Vector3(d.x, y + 14, -40), Vector3(d.x + w * 0.45, y + 14, -40)])
		else:
			# Hängende Anzeigetafel / Brücke
			slab(d, Color(0.25, 0.27, 0.3), 140.0, 22.0)
			(d.u as MeshKit).box(Vector3(d.x, d.y - 11, 71), Vector3(d.w - 20, 14, 2), Color(1.0, 0.6, 0.15))
			for s: float in [-0.4, 0.4]:
				k.pipe(PackedVector3Array([Vector3(d.x + s * d.w, d.y, -20), Vector3(d.x + s * d.w, d.y + 600, -20)]), 3.0, Color(0.3, 0.3, 0.32), 4, false)
		plat_commit(d.h)
	# Gleisbett hinter der Bühne, Gegenzug fährt durch
	kn.box(Vector3(CX, FY - 260, -800), Vector3(9000, 20, 600), Color(0.22, 0.2, 0.2))
	for i in 60:
		kn.box(Vector3(CX - 4500.0 + i * 150.0, FY - 245, -800), Vector3(40, 10, 380), Color(0.35, 0.3, 0.26))
	for zz: float in [-680.0, -920.0]:
		ku.box(Vector3(CX, FY - 236, zz), Vector3(9000, 8, 10), Color(0.7, 0.7, 0.75))
	var kz := MeshKit.new()
	for j in 3:
		kz.box(Vector3(j * 760.0, 130, 0), Vector3(740, 240, 240), Color(0.92, 0.92, 0.94))
		kz.box(Vector3(j * 760.0, 30, 0), Vector3(744, 30, 246), Color(0.85, 0.2, 0.25))
		kz.box(Vector3(j * 760.0, 160, 122), Vector3(700, 70, 2), Color(1.0, 0.92, 0.6))
	passer(kz, "toon_flat", FY - 250.0, -800.0, CX + 6000.0, CX - 8000.0, 14.0, 6.0)
	# Gegenbahnsteig mit Wartenden, Wand mit Kacheln, Werbung, Uhr, Lampen
	kn.box(Vector3(CX, FY - 160, -1250), Vector3(9000, 200, 300), Color(0.55, 0.55, 0.55))
	walkers(10, CX - 3000.0, CX + 3000.0, FY - 60.0, -1250.0, 160.0, 1.4, [], "bag")
	var wz := -1500.0
	ku.quad(Vector3(CX - 5000, FY - 60, wz), Vector3(CX + 5000, FY - 60, wz), Vector3(CX + 5000, 900, wz), Vector3(CX - 5000, 900, wz), Color(0.75, 0.82, 0.78), Color(0.75, 0.82, 0.78), Color(0.6, 0.68, 0.66), Color(0.6, 0.68, 0.66), Vector3.BACK)
	for i in 50:
		ku.box(Vector3(CX - 5000.0 + i * 200.0, 420, wz + 2), Vector3(3, 960, 1), Color(0.55, 0.62, 0.6))
	for i in 10:
		ku.box(Vector3(CX, FY - 60.0 + i * 96.0, wz + 2), Vector3(10000, 3, 1), Color(0.55, 0.62, 0.6))
	ku.box(Vector3(CX, 200, wz + 6), Vector3(10000, 80, 4), Color(0.1, 0.25, 0.6))
	ku.xf = Transform3D(Basis(), Vector3(CX, 200, wz + 10))
	ku.text("HEINRICH-HEINE-ALLEE", 9.0, 2.0, Color(1, 1, 1))
	ku.xf = Transform3D.IDENTITY
	var ads := [Color(0.95, 0.4, 0.2), Color(0.3, 0.6, 0.95), Color(0.95, 0.8, 0.25), Color(0.6, 0.35, 0.8)]
	for i in 6:
		var ax := CX - 2500.0 + i * 1000.0
		kn.box(Vector3(ax, 500, wz + 4), Vector3(620, 380, 10), Color(0.15, 0.15, 0.17))
		var kad := MeshKit.new()
		kad.quad(Vector3(ax - 290, 320, wz + 10), Vector3(ax + 290, 320, wz + 10), Vector3(ax + 290, 680, wz + 10), Vector3(ax - 290, 680, wz + 10), ads[i % 4], ads[(i + 1) % 4], ads[(i + 2) % 4], ads[i % 4], Vector3.BACK)
		kad.xf = Transform3D(Basis(), Vector3(ax, 500, wz + 12))
		kad.text(["CREW BRAWL", "H+R", "ALTBIER", "HELAU"][i % 4], 10.0, 2.0, Color(1, 1, 1))
		pulse(part(kad, "unlit", Vector3.ZERO), 1.2 + i * 0.3, 0.75, i)
	for i in 10:
		var lx := CX - 2700.0 + i * 600.0
		ku.box(Vector3(lx, 880, -600), Vector3(420, 12, 40), Color(0.95, 1.0, 0.95))
		cone(kg, Vector3(lx, 870, -600), FY - 100.0, 200.0, 420.0, Color(0.9, 1.0, 0.95), 0.06)
	var kfl := MeshKit.new()
	kfl.box(Vector3.ZERO, Vector3(420, 12, 40), Color(0.2, 0.22, 0.2))
	var fl := part(kfl, "unlit", Vector3(CX + 900.0, 880.0, -598.0))
	anim.append(func(tt: float) -> void:
		fl.visible = fmod(tt * 7.0, 5.0) < 0.6 or fmod(tt, 4.0) < 0.15)
	kn.box(Vector3(CX, 920, -900), Vector3(10000, 40, 2200), Color(0.4, 0.42, 0.42))
	ground(Color(0.1, 0.1, 0.11), FY - 700.0)


# ================================================================== Stadion

func _stadion(logic) -> void:
	sky = Color(0.04, 0.06, 0.16)
	light = {"dir": Vector3(0.2, 0.9, 0.5), "key": Color(1, 1, 0.98), "top": Color(0.6, 0.66, 0.8), "bot": Color(0.25, 0.4, 0.28), "rim": Color(0.9, 0.95, 1.0), "key_amt": 0.75}
	var D := 620.0
	main_body(Color(0.3, 0.68, 0.3), Color(0.45, 0.35, 0.28), D, 26.0, 260.0, 60.0)
	for i in 10:
		ku.box(Vector3(lerpf(L, R, (i + 0.5) / 10.0), FY + 0.5, 0), Vector3((R - L) / 10.0 - 1.0, 1, D - 10), Color(0.33, 0.72, 0.33) if i % 2 == 0 else Color(0.28, 0.64, 0.28))
	ku.box(Vector3(CX, FY + 1.0, 0), Vector3(6, 1, D - 20), Color(1, 1, 1))
	var ring := PackedVector3Array()
	for i in 33:
		var a := TAU * i / 32.0
		ring.append(Vector3(CX + cos(a) * 160.0, FY + 1.2, sin(a) * 160.0))
	ku.pipe(ring, 3.0, Color(1, 1, 1), 3, false)
	# Werbebanden vorne (LED-Laufband)
	var kb := MeshKit.new()
	kb.text("HEKTOR + RYDZEWSKI  *  CREW BRAWL  *  TOOOR  *  ", 5.0, 2.0, Color(1.0, 0.85, 0.2))
	kn.box(Vector3(CX, FY - 60, D * 0.5 + 6), Vector3(R - L, 80, 10), Color(0.05, 0.05, 0.1))
	var band := part(kb, "unlit", Vector3(CX, FY - 60, D * 0.5 + 12))
	anim.append(func(tt: float) -> void:
		band.position = Vector3(CX + 900.0 - fposmod(tt * 300.0, 1800.0), FY - 60.0, D * 0.5 + 12.0) * S)
	for p in logic.plats:
		var d := pb(p)
		var k: MeshKit = d.k
		if mode(p) == "v":
			# schwebende Anzeigetafel mit Spielstand
			slab(d, Color(0.15, 0.15, 0.18), 120.0, 16.0)
			k.box(Vector3(d.x, d.y - 110, -20), Vector3(d.w, 200, 60), Color(0.1, 0.1, 0.12))
			(d.u as MeshKit).box(Vector3(d.x, d.y - 110, 11), Vector3(d.w - 24, 176, 2), Color(0.05, 0.08, 0.2))
			(d.u as MeshKit).xf = Transform3D(Basis(), Vector3(d.x, d.y - 80, 14))
			(d.u as MeshKit).text("H+R 3:2", 8.0, 2.0, Color(1.0, 0.85, 0.2))
			(d.u as MeshKit).xf = Transform3D(Basis(), Vector3(d.x, d.y - 150, 14))
			(d.u as MeshKit).text("90+3", 5.0, 2.0, Color(1, 1, 1))
			(d.u as MeshKit).xf = Transform3D.IDENTITY
			for s: float in [-0.4, 0.4]:
				k.pipe(PackedVector3Array([Vector3(d.x + s * d.w, d.y, -20), Vector3(d.x + s * d.w, d.y + 1500, -20)]), 3.0, Color(0.3, 0.3, 0.32), 4, false)
		elif float(p.base_h) < 300.0:
			# Tor: Latte ist die Plattform
			for s: float in [-1.0, 1.0]:
				k.pipe(PackedVector3Array([Vector3(d.x + s * d.w * 0.5, d.y, 60), Vector3(d.x + s * d.w * 0.5, FY, 60)]), 9.0, Color(1, 1, 1), 8, false)
			k.box(Vector3(d.x, d.y - 9, 60), Vector3(d.w + 18, 18, 18), Color(1, 1, 1))
			for i in 7:
				(d.u as MeshKit).box(Vector3(d.x - d.w * 0.5 + i * d.w / 6.0, (d.y + FY) * 0.5, -60), Vector3(1.5, d.y - FY, 1.5), Color(0.9, 0.9, 0.9))
			for i in 6:
				(d.u as MeshKit).box(Vector3(d.x, FY + i * (d.y - FY) / 5.0, -60), Vector3(d.w, 1.5, 1.5), Color(0.9, 0.9, 0.9))
			k.box(Vector3(d.x, d.y - 3, -10), Vector3(d.w, 4, 140), Color(0.85, 0.85, 0.85))
		else:
			# Kamerapodest an Seilen (Spidercam)
			slab(d, Color(0.2, 0.2, 0.24), 110.0, 14.0)
			k.box(Vector3(d.x, d.y - 50, 0), Vector3(60, 70, 60), Color(0.12, 0.12, 0.14))
			for s: float in [-1.0, 1.0]:
				k.pipe(PackedVector3Array([Vector3(d.x + s * d.w * 0.5, d.y, 0), Vector3(d.x + s * 2000.0, d.y + 1200, -600)]), 1.5, Color(0.25, 0.25, 0.28), 3, false)
		plat_commit(d.h)
	# Tribünen ringsum mit tobender Menge (La-Ola), Fahnen, Blitzlichter
	for row in 8:
		kn.box(Vector3(CX, FY - 140.0 + row * 90.0, -900.0 - row * 140.0), Vector3(7000, 40, 140), Color(0.25, 0.25, 0.3))
	crowd(CX - 3300.0, CX + 3300.0, FY - 120.0, -900.0, 8, 1.35, 22.0, true, [Color(0.9, 0.15, 0.2), Color(0.95, 0.95, 0.95), Color(0.9, 0.15, 0.2), Color(0.95, 0.8, 0.2)], Color(0.9, 0.15, 0.2), "flag", 90.0, 140.0)
	var kfl := MeshKit.new()
	halo(kfl, Vector3.ZERO, 30.0, Color(1, 1, 1), 1.0)
	var fn := func(i: int, tt: float) -> Transform3D:
		var r := RandomNumberGenerator.new()
		r.seed = i * 31 + int(tt * 3.0 + i * 0.37)
		var on := fmod(tt * 3.0 + i * 0.37, 1.0) < 0.15
		return Transform3D(Basis().scaled(Vector3.ONE * (1.0 if on else 0.001)), Vector3(CX + r.randf_range(-3000, 3000), FY + r.randf_range(-100, 650), -1000.0 - r.randf() * 900.0))
	swarm(kfl, "glow", 24, fn)
	# Dach und Flutlichtmasten
	kn.box(Vector3(CX, 1000, -1800), Vector3(8000, 60, 900), Color(0.75, 0.78, 0.82))
	for s: float in [-1.0, 1.0]:
		var mp := Vector3(CX + s * 3000.0, 1300, -1500)
		kn.box(mp + Vector3(0, -900, 0), Vector3(60, 1800, 60), Color(0.6, 0.62, 0.66))
		kn.box(mp + Vector3(0, 120, 0), Vector3(500, 240, 40), Color(0.3, 0.3, 0.34))
		for j in 12:
			ku.ball(mp + Vector3(-200.0 + (j % 4) * 133.0, 50.0 + int(j / 4) * 70.0, 24), Vector3(22, 22, 4), Color(1, 1, 0.95), 8, 4)
		halo(kg, mp + Vector3(0, 120, 40), 900.0, Color(0.9, 0.95, 1.0), 0.35)
		cone(kg, mp + Vector3(0, 100, 60), FY, 260.0, 1500.0, Color(0.9, 0.95, 1.0), 0.07)
	particles(70, AABB(Vector3(CX - 1600, FY, -700), Vector3(3200, 1600, 900)), Vector2(12, 8), [Color(0.95, 0.15, 0.2), Color(1, 1, 1)], 90.0, 40.0, 3.0)
	ground(Color(0.2, 0.45, 0.22), FY - 300.0)
	sky_grad([Color(0.02, 0.03, 0.1), Color(0.06, 0.08, 0.22), Color(0.02, 0.03, 0.1)])


# ================================================================== Medienhafen

func _medienhafen(logic) -> void:
	sky = Color(0.55, 0.72, 0.9)
	light = {"dir": Vector3(-0.5, 0.75, 0.5), "key": Color(1, 0.96, 0.88), "top": Color(0.7, 0.78, 0.92), "bot": Color(0.35, 0.4, 0.5), "rim": Color(1.0, 0.85, 0.6), "key_amt": 0.68}
	var D := 520.0
	main_body(Color(0.55, 0.5, 0.45), Color(0.4, 0.35, 0.32), D, 26.0, 300.0, 50.0)
	for i in 18:
		kt.box(Vector3(lerpf(L + 40, R - 40, i / 17.0), FY + 0.5, 0), Vector3(3, 1, D - 20), Color(0.45, 0.42, 0.38))
	for s: float in [-1.0, 1.0]:
		for j in 2:
			kt.loft([{"y": FY, "x": CX + s * (R - L) * (0.2 + j * 0.25), "z": D * 0.5 - 30.0, "rx": 16.0, "rz": 16.0}, {"y": FY + 40.0, "x": CX + s * (R - L) * (0.2 + j * 0.25), "z": D * 0.5 - 30.0, "rx": 20.0, "rz": 20.0}], Color(0.2, 0.22, 0.25), 10)
	var crane_x := CX
	for p in logic.plats:
		var d := pb(p)
		var k: MeshKit = d.k
		if mode(p) == "path":
			# Container am Kran
			var cc := Color(0.15, 0.45, 0.75)
			k.box(Vector3(d.x, d.y - 75, 0), Vector3(d.w, 150, 150), cc)
			for i in int(d.w / 24.0):
				k.box(Vector3(d.x - d.w * 0.5 + 12 + i * 24.0, d.y - 75, 76), Vector3(6, 140, 2), cc.darkened(0.25))
			(d.u as MeshKit).xf = Transform3D(Basis(), Vector3(d.x, d.y - 60, 78))
			(d.u as MeshKit).text("H+R", 8.0, 2.0, Color(1, 1, 1))
			(d.u as MeshKit).xf = Transform3D.IDENTITY
			for s: float in [-1.0, 1.0]:
				k.pipe(PackedVector3Array([Vector3(d.x + s * d.w * 0.45, d.y, 0), Vector3(d.x, d.y + 90, 0)]), 2.0, Color(0.2, 0.2, 0.2), 4, false)
			k.pipe(PackedVector3Array([Vector3(d.x, d.y + 90, 0), Vector3(d.x, d.y + 1500, 0)]), 3.0, Color(0.15, 0.15, 0.15), 4, false)
			k.box(Vector3(d.x, d.y + 1500, 0), Vector3(120, 60, 120), Color(0.95, 0.75, 0.15))
		else:
			# Poller-Steg aus Holz
			slab(d, Color(0.6, 0.45, 0.3), 160.0, 18.0, Color(0.4, 0.3, 0.22))
			for s: float in [-0.4, 0.4]:
				k.loft([{"y": d.y - 18.0, "x": d.x + s * d.w, "z": 0.0, "rx": 14.0, "rz": 14.0}, {"y": FY - 300.0, "x": d.x + s * d.w, "z": 0.0, "rx": 14.0, "rz": 14.0}], Color(0.35, 0.28, 0.22), 8, false, false)
		plat_commit(d.h)
	# Kranbrücke oben quer
	kn.box(Vector3(crane_x, FY + 1530, -40), Vector3(1600, 50, 60), Color(0.95, 0.75, 0.15))
	for s: float in [-1.0, 1.0]:
		kn.box(Vector3(crane_x + s * 800.0, FY + 600, -500), Vector3(60, 1900, 60), Color(0.95, 0.75, 0.15))
	# Hafenbecken
	var wy := FY - 330.0
	ku.quad(Vector3(CX - 9000, wy, 1200), Vector3(CX + 9000, wy, 1200), Vector3(CX + 9000, wy, -3000), Vector3(CX - 9000, wy, -3000), Color(0.2, 0.42, 0.6), Color(0.2, 0.42, 0.6), Color(0.35, 0.55, 0.72), Color(0.35, 0.55, 0.72), Vector3.UP)
	var kwv := MeshKit.new()
	kwv.quad(Vector3(-60, 0, -4), Vector3(60, 0, -4), Vector3(60, 0, 4), Vector3(-60, 0, 4), Color(0.8, 0.9, 1.0, 0.5), Color(0.8, 0.9, 1.0, 0.5), Color(0.8, 0.9, 1.0, 0.5), Color(0.8, 0.9, 1.0, 0.5), Vector3.UP)
	var fnw := func(i: int, tt: float) -> Transform3D:
		var r := RandomNumberGenerator.new()
		r.seed = i
		var x := CX - 3000.0 + r.randf() * 6000.0 + sin(tt * 0.5 + i) * 60.0
		var sc := 0.5 + 0.5 * sin(tt * 1.5 + i * 1.3)
		return Transform3D(Basis().scaled(Vector3(sc + 0.1, 1, 1)), Vector3(x, wy + 2, -2800.0 + r.randf() * 3000.0))
	swarm(kwv, "glow", 60, fnw, 2)
	# Gehry-Bauten (geschwungen) und Stadttor
	var gcols := [Color(0.92, 0.92, 0.9), Color(0.75, 0.35, 0.25), Color(0.8, 0.82, 0.85)]
	for b in 3:
		var bx := CX - 1500.0 + b * 900.0
		var rings := []
		for j in 8:
			rings.append({"y": wy + j * 160.0, "x": bx + sin(j * 0.9 + b) * 80.0, "z": -3500.0, "rx": 260.0 + sin(j * 1.3 + b) * 60.0, "rz": 220.0, "e": 0.45})
		kn.loft(rings, gcols[b], 16)
		for j in 7:
			for c in 5:
				ku.box(Vector3(bx + sin(j * 0.9 + b) * 80.0 - 160 + c * 80.0, wy + 80.0 + j * 160.0, -3270.0), Vector3(40, 70, 2), Color(0.25, 0.3, 0.4) if (j + c) % 3 else Color(1.0, 0.85, 0.5))
	kn.box(Vector3(CX + 2400, wy + 900, -4200), Vector3(700, 1800, 400), Color(0.55, 0.65, 0.75))
	windows(CX + 2100, CX + 2700, wy + 100, wy + 1700, -3999, 60, 50, 100, 90, Color(0.75, 0.85, 0.95), Color(0.4, 0.5, 0.6), 7, 0.7)
	# Rheinturm in der Ferne
	kn.loft([{"y": wy, "x": CX - 3200.0, "z": -6000.0, "rx": 90.0, "rz": 90.0}, {"y": wy + 2600.0, "x": CX - 3200.0, "z": -6000.0, "rx": 45.0, "rz": 45.0}], Color(0.75, 0.76, 0.8), 12)
	kn.ball(Vector3(CX - 3200, wy + 2700, -6000), Vector3(170, 90, 170), Color(0.8, 0.82, 0.86), 14, 6)
	kn.loft([{"y": wy + 2780.0, "x": CX - 3200.0, "z": -6000.0, "rx": 18.0, "rz": 18.0}, {"y": wy + 3600.0, "x": CX - 3200.0, "z": -6000.0, "rx": 6.0, "rz": 6.0}], Color(0.85, 0.85, 0.88), 6)
	# Möwen, Boote, Spaziergänger auf der Promenade
	birds(10, Vector3(CX, FY + 600, -1200), Vector3(1800, 180, 500), Color(0.97, 0.97, 0.97), 0.06)
	var kbo := MeshKit.new()
	kbo.extrude(PackedVector2Array([Vector2(-150, 30), Vector2(170, 30), Vector2(120, -20), Vector2(-130, -20)]), 80.0, Color(0.95, 0.95, 0.97))
	kbo.box(Vector3(-20, 60, 0), Vector3(120, 60, 60), Color(0.3, 0.5, 0.75))
	passer(kbo, "toon_flat", wy, -2000.0, CX - 6000.0, CX + 6000.0, 40.0, 0.0, 8.0)
	walkers(8, CX - 3000.0, CX + 3000.0, wy + 20.0, -3000.0, 80.0, 1.5)
	ground(Color(0.15, 0.3, 0.45), FY - 340.0)
	sky_grad([Color(0.72, 0.82, 0.95), Color(0.5, 0.7, 0.92), Color(0.35, 0.55, 0.88)])


# ================================================================== Weihnachtsmarkt

func _weihnachtsmarkt(logic) -> void:
	sky = Color(0.06, 0.08, 0.2)
	light = {"dir": Vector3(-0.3, 0.8, 0.6), "key": Color(1.0, 0.85, 0.65), "top": Color(0.55, 0.6, 0.85), "bot": Color(0.45, 0.32, 0.3), "rim": Color(1.0, 0.75, 0.4), "key_amt": 0.6}
	var D := 560.0
	main_body(Color(0.95, 0.96, 1.0), Color(0.42, 0.36, 0.34), D, 30.0, 260.0, 100.0)
	for i in 30:
		kt.ball(Vector3(lerpf(L + 30, R - 30, i / 29.0), FY + 2, D * 0.5 - 20), Vector3(34, 10, 24), Color(0.97, 0.98, 1.0), 8, 4)
	var lc := [Color(1, 0.8, 0.35), Color(1, 0.3, 0.25), Color(0.4, 0.8, 0.4)]
	for p in logic.plats:
		var d := pb(p)
		var k: MeshKit = d.k
		if mode(p) == "circle":
			# Karussell-Gondel (Schlitten)
			k.box(Vector3(d.x, d.y - 10, 0), Vector3(d.w, 20, 130), Color(0.95, 0.96, 1.0))
			k.xf = Transform3D(Basis(), Vector3(d.x, d.y - 20, 0))
			k.extrude(PackedVector2Array([Vector2(-d.w * 0.5, 0), Vector2(d.w * 0.5, 0), Vector2(d.w * 0.5 + 20, -60), Vector2(-d.w * 0.5 + 10, -70)]), 120.0, Color(0.85, 0.15, 0.2))
			k.xf = Transform3D.IDENTITY
			k.pipe(PackedVector3Array([Vector3(d.x, d.y, -30), Vector3(d.x, d.y + 600, -30)]), 4.0, Color(0.95, 0.85, 0.4), 6, false)
		else:
			# Budendach mit Schnee, Bude darunter
			k.xf = Transform3D(Basis(), Vector3(d.x, d.y - 40, 0))
			k.extrude(PackedVector2Array([Vector2(-d.w * 0.5 - 10, 0), Vector2(d.w * 0.5 + 10, 0), Vector2(0, 40)]), 200.0, Color(0.5, 0.3, 0.2))
			k.xf = Transform3D.IDENTITY
			k.box(Vector3(d.x, d.y - 6, 0), Vector3(d.w, 12, 200), Color(0.97, 0.98, 1.0))
			if float(p.base_h) < 350.0:
				k.box(Vector3(d.x, (d.y - 40 + FY) * 0.5, -20), Vector3(d.w - 30, d.y - 40 - FY, 150), Color(0.6, 0.38, 0.22))
				(d.u as MeshKit).box(Vector3(d.x, d.y - 110, 56), Vector3(d.w - 60, 70, 2), Color(1.0, 0.75, 0.4))
			else:
				# hängender Adventskranz-Balkon an Ketten
				for s: float in [-0.4, 0.4]:
					k.pipe(PackedVector3Array([Vector3(d.x + s * d.w, d.y, 0), Vector3(d.x + s * d.w, d.y + 900, 0)]), 2.5, Color(0.75, 0.65, 0.35), 4, false)
				k.loft([{"y": d.y - 70.0, "x": d.x, "z": 0.0, "rx": d.w * 0.35, "rz": 60.0}, {"y": d.y - 40.0, "x": d.x, "z": 0.0, "rx": d.w * 0.42, "rz": 70.0}], Color(0.15, 0.4, 0.2), 16)
				for i in 4:
					(d.u as MeshKit).box(Vector3(d.x - d.w * 0.3 + i * d.w * 0.2, d.y - 20, 40), Vector3(12, 40, 12), Color(0.85, 0.15, 0.2))
					halo(d.g, Vector3(d.x - d.w * 0.3 + i * d.w * 0.2, d.y + 6, 46), 26.0, Color(1, 0.8, 0.4), 0.9)
			for i in 7:
				halo(d.g, Vector3(d.x - d.w * 0.5 + i * d.w / 6.0, d.y - 42, 104), 22.0, lc[i % 3], 0.8)
		plat_commit(d.h)
	# Karussell-Dach in der Mitte (dreht)
	for p in logic.plats:
		if mode(p) != "circle":
			continue
		var mv: Dictionary = mvd(p)
		var ck := MeshKit.new()
		ck.xf = Transform3D(Basis(), Vector3(0, 0, 0))
		ck.sell(Vector3(260, 80, 200), 0.7, 1.0, Color(0.85, 0.15, 0.2), 16, 5)
		ck.xf = Transform3D.IDENTITY
		for i in 16:
			var a := TAU * i / 16.0
			ck.ball(Vector3(cos(a) * 255.0, -10, sin(a) * 195.0), Vector3(10, 10, 10), Color(1, 0.85, 0.4), 6, 4)
		var cn := part(ck, "toon", Vector3(CX + float(mv.get("cx", 0.0)), FY + float(mv.ch) + 640.0, -30.0))
		if not logic.calm:
			spin(cn, Vector3.UP, TAU * float(mv.spd))
		kt.loft([{"y": FY, "x": CX, "z": -30.0, "rx": 18.0, "rz": 18.0}, {"y": FY + float(mv.ch) + 600.0, "x": CX, "z": -30.0, "rx": 14.0, "rz": 14.0}], Color(0.95, 0.85, 0.4), 10)
		break
	# Weihnachtsbaum mit Lichtern hinten, Buden-Reihe, Glühwein-Menge
	var tx := CX + 1500.0
	for j in 5:
		kn.xf = Transform3D(Basis(), Vector3(tx, FY - 280.0 + j * 260.0, -1500))
		kn.extrude(PackedVector2Array([Vector2(-500 + j * 90, 0), Vector2(500 - j * 90, 0), Vector2(0, 420)]), 300.0, Color(0.12, 0.38, 0.2))
	kn.xf = Transform3D.IDENTITY
	for i in 40:
		var hy := rng.randf() * 1200.0
		var hw := (1.0 - hy / 1500.0) * 420.0
		var bp := Vector3(tx + rng.randf_range(-hw, hw), FY - 260.0 + hy, -1340.0)
		ku.ball(bp, Vector3(12, 12, 12), lc[i % 3], 6, 4)
		halo(kg, bp + Vector3(0, 0, 6), 50.0, lc[i % 3], 0.6)
	kn.xf = Transform3D(Basis(), Vector3(tx, FY + 1100, -1340))
	kn.extrude(PackedVector2Array([Vector2(0, 70), Vector2(20, 20), Vector2(70, 20), Vector2(30, -10), Vector2(45, -60), Vector2(0, -30), Vector2(-45, -60), Vector2(-30, -10), Vector2(-70, 20), Vector2(-20, 20)]), 20.0, Color(1, 0.85, 0.3))
	kn.xf = Transform3D.IDENTITY
	halo(kg, Vector3(tx, FY + 1100, -1320), 260.0, Color(1, 0.85, 0.4), 0.6)
	for i in 8:
		var bx := CX - 3000.0 + i * 700.0
		if absf(bx - tx) < 500.0:
			continue
		kn.box(Vector3(bx, FY - 160, -1100), Vector3(520, 260, 220), Color(0.55, 0.34, 0.2))
		kn.xf = Transform3D(Basis(), Vector3(bx, FY - 30, -1100))
		kn.extrude(PackedVector2Array([Vector2(-300, 0), Vector2(300, 0), Vector2(0, 160)]), 260.0, Color(0.95, 0.96, 1.0))
		kn.xf = Transform3D.IDENTITY
		ku.box(Vector3(bx, FY - 130, -988), Vector3(420, 90, 2), Color(1.0, 0.72, 0.35))
		light_string(PackedVector3Array([Vector3(bx - 290, FY - 30, -965), Vector3(bx, FY - 70, -965), Vector3(bx + 290, FY - 30, -965)]), 8, lc)
	crowd(CX - 2800.0, CX + 2800.0, FY - 300.0, -820.0, 2, 1.4, 6.0, false, [Color(0.6, 0.15, 0.2), Color(0.2, 0.3, 0.5), Color(0.35, 0.35, 0.38), Color(0.2, 0.45, 0.3)], Color(0.85, 0.15, 0.2), "glass", 0.0, 120.0)
	walkers(8, CX - 2800.0, CX + 2800.0, FY - 300.0, -650.0, 60.0, 1.4, [Color(0.55, 0.2, 0.2), Color(0.25, 0.3, 0.5)], "bag")
	# Schnee
	particles(200, AABB(Vector3(CX - 2000, FY - 400, -1600), Vector3(4000, 2600, 2000)), Vector2(10, 10), [Color(1, 1, 1)], 70.0, 50.0, 0.0)
	# verschneite Altstadt dahinter, Kirchturm
	for i in 14:
		building(CX - 4200.0 + i * 650.0 + rng.randf() * 100.0, -2600.0, rng.randf_range(420, 600), rng.randf_range(700, 1100), 300, Color(0.45, 0.38, 0.42).lerp(Color(0.6, 0.55, 0.6), rng.randf()), Color(1.0, 0.8, 0.5), rng.randi(), "gable", FY - 300.0, 0.6)
	kn.box(Vector3(CX - 800, FY + 900, -3200), Vector3(260, 2400, 260), Color(0.5, 0.45, 0.5))
	kn.xf = Transform3D(Basis(), Vector3(CX - 800, FY + 2100, -3200))
	kn.extrude(PackedVector2Array([Vector2(-140, 0), Vector2(140, 0), Vector2(0, 700)]), 270.0, Color(0.3, 0.45, 0.4))
	kn.xf = Transform3D.IDENTITY
	ground(Color(0.92, 0.94, 0.98), FY - 300.0)
	sky_grad([Color(0.04, 0.05, 0.14), Color(0.1, 0.12, 0.3), Color(0.04, 0.05, 0.16)])


# ================================================================== Altbier-Brauerei

func _brauerei(logic) -> void:
	sky = Color(0.12, 0.07, 0.04)
	light = {"dir": Vector3(-0.4, 0.8, 0.5), "key": Color(1.0, 0.82, 0.55), "top": Color(0.62, 0.48, 0.38), "bot": Color(0.35, 0.22, 0.15), "rim": Color(1.0, 0.65, 0.3), "key_amt": 0.62}
	var D := 540.0
	main_body(Color(0.55, 0.36, 0.2), Color(0.35, 0.22, 0.14), D, 26.0, 240.0, 80.0)
	for i in 24:
		kt.box(Vector3(lerpf(L + 30, R - 30, i / 23.0), FY + 0.5, 0), Vector3(4, 1, D - 20), Color(0.42, 0.26, 0.14))
	edge_light(Color(1.0, 0.6, 0.2), D)
	for p in logic.plats:
		var d := pb(p)
		var k: MeshKit = d.k
		if mode(p) == "path" or float(p.base_h) < 300.0:
			# Fass (liegend); Oberseite = Plattform
			var rr: float = 60.0
			k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(d.x, d.y - rr, 0))
			k.loft([{"y": -90.0, "rx": d.w * 0.45, "rz": rr * 0.9}, {"y": 0.0, "rx": d.w * 0.5, "rz": rr}, {"y": 90.0, "rx": d.w * 0.45, "rz": rr * 0.9}], Color(0.55, 0.32, 0.15), 16)
			for s: float in [-60.0, 60.0]:
				k.loft([{"y": s - 4.0, "rx": d.w * 0.48 + 2.0, "rz": rr * 0.97 + 2.0}, {"y": s + 4.0, "rx": d.w * 0.48 + 2.0, "rz": rr * 0.97 + 2.0}], Color(0.3, 0.28, 0.27), 16)
			k.xf = Transform3D.IDENTITY
			k.box(Vector3(d.x, d.y - 3, 0), Vector3(d.w * 0.95, 6, 120), Color(0.6, 0.38, 0.18))
			if mode(p) == "path":
				k.pipe(PackedVector3Array([Vector3(d.x, d.y, 0), Vector3(d.x, d.y + 520, 0)]), 3.0, Color(0.75, 0.65, 0.45), 4, false)
				k.box(Vector3(d.x, d.y + 520, 0), Vector3(70, 30, 70), Color(0.3, 0.3, 0.32))
			else:
				k.box(Vector3(d.x, (d.y - 2.0 * rr + FY) * 0.5, -40), Vector3(d.w - 20, maxf(10.0, d.y - 2.0 * rr - FY), 130), Color(0.5, 0.3, 0.14))
		else:
			# Laufsteg am Sudkessel
			slab(d, Color(0.45, 0.45, 0.48), 150.0, 14.0)
			for i in 9:
				k.box(Vector3(d.x - d.w * 0.5 + i * d.w / 8.0, d.y + 28, 70), Vector3(4, 56, 4), Color(0.3, 0.3, 0.32))
			k.box(Vector3(d.x, d.y + 56, 70), Vector3(d.w, 5, 5), Color(0.3, 0.3, 0.32))
		plat_commit(d.h)
	# Schienen für das Seil-Fass
	kn.box(Vector3(CX, FY + 780, 0), Vector3(1000, 30, 30), Color(0.3, 0.3, 0.32))
	# Kupferne Sudkessel mit Dampf
	for s: float in [-1.0, 1.0]:
		var kx := CX + s * 1100.0
		kn.loft([{"y": FY - 300.0, "x": kx, "z": -900.0, "rx": 330.0, "rz": 330.0}, {"y": FY + 200.0, "x": kx, "z": -900.0, "rx": 340.0, "rz": 340.0}, {"y": FY + 420.0, "x": kx, "z": -900.0, "rx": 200.0, "rz": 200.0}, {"y": FY + 700.0, "x": kx, "z": -900.0, "rx": 50.0, "rz": 50.0}], Color(0.85, 0.5, 0.28), 20)
		kn.pipe(PackedVector3Array([Vector3(kx, FY + 700, -900), Vector3(kx, FY + 1100, -900), Vector3(kx - s * 500, FY + 1200, -900)]), 40.0, Color(0.8, 0.48, 0.26), 10, false)
		particles(24, AABB(Vector3(kx - 120, FY + 700, -950), Vector3(240, 900, 100)), Vector2(70, 70), [Color(1, 1, 1, 0.15)], -120.0, 50.0, 0.0, "glow")
	# Fässer-Wand, Holzbalken, Laternen, Köbes mit Tabletts
	for row in 4:
		for i in 22:
			var fx := CX - 2700.0 + i * 260.0 + (row % 2) * 130.0
			var fy := FY - 230.0 + row * 200.0
			kn.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(fx, fy, -1500))
			kn.loft([{"y": -100.0, "rx": 110.0, "rz": 110.0}, {"y": 0.0, "rx": 125.0, "rz": 125.0}, {"y": 100.0, "rx": 110.0, "rz": 110.0}], Color(0.5, 0.3, 0.15).lerp(Color(0.62, 0.4, 0.2), rng.randf()), 12, true, false)
	kn.xf = Transform3D.IDENTITY
	for i in 8:
		kn.box(Vector3(CX - 2800.0 + i * 800.0, 400, -1200), Vector3(60, 2400, 60), Color(0.32, 0.2, 0.12))
	kn.box(Vector3(CX, 950, -900), Vector3(7000, 60, 2000), Color(0.3, 0.18, 0.1))
	for i in 6:
		var lx := CX - 1500.0 + i * 600.0
		var kl2 := MeshKit.new()
		kl2.pipe(PackedVector3Array([Vector3.ZERO, Vector3(0, -260, 0)]), 2.0, Color(0.1, 0.1, 0.1), 4, false)
		kl2.ball(Vector3(0, -290, 0), Vector3(30, 30, 30), Color(1.0, 0.75, 0.4), 8, 5)
		halo(kl2, Vector3(0, -290, 10), 160.0, Color(1.0, 0.65, 0.3), 0.4)
		var lamp := part(kl2, "glow", Vector3(lx, 940, -500))
		var ph := i * 0.8
		anim.append(func(tt: float) -> void:
			lamp.rotation.z = sin(tt * 1.2 + ph) * 0.08)
	crowd(CX - 2600.0, CX + 2600.0, FY - 260.0, -700.0, 2, 1.4, 8.0, false, [Color(0.3, 0.3, 0.35), Color(0.55, 0.25, 0.2), Color(0.25, 0.35, 0.5)], Color(0, 0, 0, 0), "glass", 0.0, 140.0)
	walkers(4, CX - 2600.0, CX + 2600.0, FY - 260.0, -500.0, 40.0, 1.5, [Color(0.2, 0.25, 0.5)], "glass")
	ground(Color(0.25, 0.15, 0.08), FY - 270.0)
	sky_grad([Color(0.1, 0.06, 0.03), Color(0.18, 0.1, 0.05)])


# ================================================================== Flughafen

func _flughafen(logic) -> void:
	sky = Color(0.95, 0.55, 0.4)
	light = {"dir": Vector3(0.5, 0.6, 0.6), "key": Color(1.0, 0.8, 0.62), "top": Color(0.6, 0.62, 0.85), "bot": Color(0.4, 0.35, 0.4), "rim": Color(1.0, 0.6, 0.35), "key_amt": 0.7}
	var D := 620.0
	main_body(Color(0.45, 0.46, 0.5), Color(0.3, 0.3, 0.34), D, 26.0, 260.0, 60.0)
	ku.box(Vector3(CX, FY + 0.6, 0), Vector3(R - L, 1, 14), Color(0.95, 0.85, 0.2))
	for i in 9:
		ku.box(Vector3(lerpf(L + 80, R - 80, i / 8.0), FY + 0.6, 100), Vector3(80, 1, 10), Color(1, 1, 1))
	for i in 20:
		var kl2 := MeshKit.new()
		halo(kl2, Vector3.ZERO, 30.0, Color(0.3, 0.6, 1.0), 0.9)
		pulse(part(kl2, "glow", Vector3(lerpf(L + 20, R - 20, i / 19.0), FY - 20, D * 0.5 - 4)), 4.0, 0.1, i * 0.4)
	for p in logic.plats:
		var d := pb(p)
		var k: MeshKit = d.k
		match mode(p):
			"h":
				# Gepäckband-Wagen mit Koffern
				slab(d, Color(0.2, 0.2, 0.22), 150.0, 16.0, Color(0.95, 0.75, 0.15))
				for i in int(d.w / 50.0):
					k.box(Vector3(d.x - d.w * 0.5 + 25 + i * 50.0, d.y - 16, 76), Vector3(4, 14, 2), Color(0.4, 0.4, 0.42))
				for s: float in [-1.0, 1.0]:
					k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(d.x + s * d.w * 0.35, d.y - 60, 60))
					k.sell(Vector3(22, 10, 22), 0.3, 1.0, Color(0.08, 0.08, 0.08), 10, 3)
				k.xf = Transform3D.IDENTITY
			"blink":
				# Tragfläche eines Jets, der rollt (taucht auf/verschwindet)
				k.xf = Transform3D(Basis(), Vector3(d.x, d.y - 24, 0))
				k.extrude(PackedVector2Array([Vector2(-d.w * 0.5, 0), Vector2(d.w * 0.5, 0), Vector2(d.w * 0.5 - 40, 24), Vector2(-d.w * 0.5 + 120, 24)]), 220.0, Color(0.92, 0.93, 0.95))
				k.xf = Transform3D.IDENTITY
				k.xf = Transform3D(Basis(Vector3(0, 0, 1), -PI * 0.5), Vector3(d.x - 60, d.y - 90, 0))
				k.loft([{"y": -120.0, "rx": 46.0, "rz": 46.0}, {"y": 120.0, "rx": 52.0, "rz": 52.0}], Color(0.75, 0.76, 0.8), 14)
				k.xf = Transform3D.IDENTITY
				(d.g as MeshKit).quad(Vector3(d.x + d.w * 0.5, d.y - 10, 0), Vector3(d.x + d.w * 0.5, d.y - 10, 0), Vector3(d.x + d.w * 0.5 + 60, d.y - 40, 0), Vector3(d.x + d.w * 0.5 + 60, d.y + 20, 0), Color(1, 0.2, 0.2, 0.8), Color(1, 0.2, 0.2, 0.8), Color(1, 0.2, 0.2, 0.0), Color(1, 0.2, 0.2, 0.0))
				halo(d.g, Vector3(d.x - d.w * 0.5, d.y - 12, 112), 70.0, Color(0.2, 1.0, 0.3), 0.9)
			_:
				# Treppenwagen-Podest
				slab(d, Color(0.95, 0.95, 0.96), 150.0, 16.0)
				for i in 6:
					k.box(Vector3(d.x - d.w * 0.5 - 20 - i * 30.0 if d.x < CX else d.x + d.w * 0.5 + 20 + i * 30.0, d.y - 20 - i * 32.0, 0), Vector3(30, 8, 120), Color(0.75, 0.76, 0.8))
				k.box(Vector3(d.x, (d.y + FY) * 0.5 - 30, -20), Vector3(d.w - 60, d.y - FY - 60, 110), Color(0.92, 0.75, 0.2))
		plat_commit(d.h)
	# Rollfeld mit Befeuerung, Terminal, Tower, startende Flugzeuge
	var ry := FY - 260.0
	ku.quad(Vector3(CX - 12000, ry, -600), Vector3(CX + 12000, ry, -600), Vector3(CX + 12000, ry, -9000), Vector3(CX - 12000, ry, -9000), Color(0.35, 0.36, 0.4), Color(0.35, 0.36, 0.4), Color(0.5, 0.45, 0.5), Color(0.5, 0.45, 0.5), Vector3.UP)
	ku.box(Vector3(CX, ry + 1, -2200), Vector3(24000, 1, 30), Color(1, 1, 1))
	var krl := MeshKit.new()
	halo(krl, Vector3.ZERO, 26.0, Color(1.0, 0.9, 0.4), 1.0)
	var fnl := func(i: int, tt: float) -> Transform3D:
		var x := CX - 6000.0 + i * 300.0
		var on := fposmod(tt * 2.5 - i * 0.08, 1.0) < 0.12
		return Transform3D(Basis().scaled(Vector3.ONE * (1.6 if on else 0.6)), Vector3(x, ry + 6, -1600.0))
	swarm(krl, "glow", 40, fnl)
	kn.box(Vector3(CX - 1200, ry + 300, -3400), Vector3(4200, 600, 500), Color(0.75, 0.78, 0.82))
	ku.box(Vector3(CX - 1200, ry + 330, -3148), Vector3(4000, 300, 2), Color(0.55, 0.7, 0.85))
	ku.xf = Transform3D(Basis(), Vector3(CX - 1200, ry + 560, -3140))
	ku.text("DUS", 30.0, 4.0, Color(1, 1, 1))
	ku.xf = Transform3D.IDENTITY
	kn.loft([{"y": ry, "x": CX + 2000.0, "z": -3600.0, "rx": 90.0, "rz": 90.0}, {"y": ry + 1500.0, "x": CX + 2000.0, "z": -3600.0, "rx": 70.0, "rz": 70.0}], Color(0.8, 0.82, 0.86), 12)
	kn.loft([{"y": ry + 1500.0, "x": CX + 2000.0, "z": -3600.0, "rx": 150.0, "rz": 150.0, "e": 0.7}, {"y": ry + 1700.0, "x": CX + 2000.0, "z": -3600.0, "rx": 170.0, "rz": 170.0, "e": 0.7}, {"y": ry + 1760.0, "x": CX + 2000.0, "z": -3600.0, "rx": 60.0, "rz": 60.0}], Color(0.35, 0.5, 0.65), 14)
	var kp := plane_kit(Color(0.97, 0.97, 0.98))
	var pl := add_kit(kp, "toon_flat")
	pl.scale = Vector3.ONE * S * 2.2
	anim.append(func(tt: float) -> void:
		var u := fmod(tt, 20.0) / 20.0
		var x := CX - 7000.0 + u * 14000.0
		var lift := maxf(0.0, u - 0.45) * 5000.0
		pl.position = Vector3(x, ry + 120.0 + lift, -2200.0) * S
		pl.rotation.z = 0.25 if u > 0.45 else 0.0)
	var kp2 := plane_kit(Color(0.9, 0.92, 0.98))
	var pl2 := add_kit(kp2, "toon_flat")
	anim.append(func(tt: float) -> void:
		var u := fmod(tt + 9.0, 34.0) / 34.0
		pl2.position = Vector3(CX + 9000.0 - u * 18000.0, 2600.0 - u * 1000.0, -6000.0) * S
		pl2.rotation.y = PI)
	# Bodenpersonal: Einweiser, Gepäckwagen fahren
	walkers(6, CX - 2500.0, CX + 2500.0, ry, -900.0, 200.0, 1.5, [Color(1.0, 0.55, 0.1), Color(0.95, 0.85, 0.2)], "", Color(0.95, 0.95, 0.95))
	var ktr := MeshKit.new()
	ktr.box(Vector3(0, 40, 0), Vector3(120, 60, 90), Color(0.95, 0.75, 0.15))
	for j in 3:
		ktr.box(Vector3(-150 - j * 150, 40, 0), Vector3(130, 50, 90), Color(0.5, 0.52, 0.55))
		ktr.box(Vector3(-150 - j * 150, 80, 0), Vector3(90, 40, 60), [Color(0.85, 0.2, 0.25), Color(0.2, 0.45, 0.85), Color(0.2, 0.2, 0.2)][j])
	passer(ktr, "toon_flat", ry, -1200.0, CX - 5000.0, CX + 5000.0, 18.0)
	ground(Color(0.3, 0.32, 0.3), FY - 280.0)
	sky_grad([Color(0.98, 0.65, 0.4), Color(0.9, 0.55, 0.55), Color(0.5, 0.5, 0.8), Color(0.25, 0.3, 0.6)])


# ================================================================== Japan-Tag

func _japantag(logic) -> void:
	sky = Color(0.04, 0.04, 0.12)
	light = {"dir": Vector3(-0.3, 0.7, 0.7), "key": Color(1.0, 0.75, 0.6), "top": Color(0.45, 0.45, 0.75), "bot": Color(0.4, 0.22, 0.3), "rim": Color(1.0, 0.45, 0.35), "key_amt": 0.6}
	var D := 520.0
	main_body(Color(0.55, 0.45, 0.38), Color(0.3, 0.22, 0.2), D, 24.0, 240.0, 90.0)
	edge_light(Color(1.0, 0.35, 0.25), D)
	for p in logic.plats:
		var d := pb(p)
		var k: MeshKit = d.k
		if mode(p) == "v":
			# schwebende Papierlaterne; Oberseite begehbar
			var lcol: Color = [Color(1.0, 0.35, 0.25), Color(1.0, 0.75, 0.3), Color(1.0, 0.5, 0.6)][plat_nodes.size() % 3]
			k.box(Vector3(d.x, d.y - 8, 0), Vector3(d.w, 16, 120), Color(0.15, 0.12, 0.12))
			(d.u as MeshKit).xf = Transform3D(Basis(), Vector3(d.x, d.y - 80, 0))
			(d.u as MeshKit).sell(Vector3(d.w * 0.48, 64, 58), 0.8, 1.0, lcol, 16, 8)
			(d.u as MeshKit).xf = Transform3D.IDENTITY
			for j in 4:
				(d.u as MeshKit).box(Vector3(d.x, d.y - 40 - j * 26, 59), Vector3(d.w * 0.9, 2, 2), lcol.darkened(0.3))
			k.box(Vector3(d.x, d.y - 150, 0), Vector3(d.w * 0.6, 10, 80), Color(0.15, 0.12, 0.12))
			halo(d.g, Vector3(d.x, d.y - 80, 70), d.w * 1.4, lcol, 0.45)
		else:
			# Torii-Querbalken
			k.box(Vector3(d.x, d.y - 14, 0), Vector3(d.w + 120, 28, 110), Color(0.12, 0.1, 0.1))
			k.xf = Transform3D(Basis(), Vector3(d.x, d.y - 28, 0))
			k.extrude(PackedVector2Array([Vector2(-d.w * 0.5 - 80, 0), Vector2(d.w * 0.5 + 80, 0), Vector2(d.w * 0.5 + 40, -40), Vector2(-d.w * 0.5 - 40, -40)]), 100.0, Color(0.85, 0.15, 0.12))
			k.xf = Transform3D.IDENTITY
			k.box(Vector3(d.x, d.y - 140, 0), Vector3(d.w - 40, 30, 80), Color(0.85, 0.15, 0.12))
			for s: float in [-1.0, 1.0]:
				k.loft([{"y": FY, "x": d.x + s * (d.w * 0.5 - 50), "z": -20.0, "rx": 24.0, "rz": 24.0}, {"y": d.y - 68.0, "x": d.x + s * (d.w * 0.5 - 50), "z": -20.0, "rx": 20.0, "rz": 20.0}], Color(0.85, 0.15, 0.12), 10)
		plat_commit(d.h)
	# Rhein bei Nacht, Brücke und Skyline, großes Feuerwerk
	var wy := FY - 360.0
	ku.quad(Vector3(CX - 12000, wy, -1200), Vector3(CX + 12000, wy, -1200), Vector3(CX + 12000, wy, -6000), Vector3(CX - 12000, wy, -6000), Color(0.05, 0.06, 0.16), Color(0.05, 0.06, 0.16), Color(0.1, 0.08, 0.2), Color(0.1, 0.08, 0.2), Vector3.UP)
	var kr := MeshKit.new()
	kr.quad(Vector3(-200, 0, -6), Vector3(200, 0, -6), Vector3(200, 0, 6), Vector3(-200, 0, 6), Color(1, 0.6, 0.4, 0.4), Color(1, 0.6, 0.4, 0.4), Color(1, 0.6, 0.4, 0.4), Color(1, 0.6, 0.4, 0.4), Vector3.UP)
	var fnr := func(i: int, tt: float) -> Transform3D:
		var r := RandomNumberGenerator.new()
		r.seed = i
		var sc := 0.4 + 0.6 * absf(sin(tt * 1.3 + i))
		return Transform3D(Basis().scaled(Vector3(sc, 1, 1)), Vector3(CX - 2500.0 + r.randf() * 5000.0, wy + 2, -1400.0 - r.randf() * 4000.0))
	swarm(kr, "glow", 50, fnr, 2)
	for i in 30:
		var bx := CX - 7000.0 + i * 480.0
		var bh := rng.randf_range(300, 1600)
		ku.box(Vector3(bx, wy + bh * 0.5, -6400), Vector3(rng.randf_range(260, 440), bh, 30), Color(0.08, 0.08, 0.18))
		windows(bx - 150, bx + 150, wy + 60, wy + bh - 60, -6380, 30, 40, 80, 90, Color(1.0, 0.8, 0.5), Color(0.08, 0.08, 0.18), rng.randi(), 0.35)
	kn.loft([{"y": wy, "x": CX + 2600.0, "z": -6300.0, "rx": 60.0, "rz": 60.0}, {"y": wy + 1800.0, "x": CX + 2600.0, "z": -6300.0, "rx": 30.0, "rz": 30.0}], Color(0.2, 0.2, 0.3), 10)
	kn.ball(Vector3(CX + 2600, wy + 1880, -6300), Vector3(110, 60, 110), Color(0.25, 0.25, 0.35), 12, 5)
	fireworks(7, AABB(Vector3(CX - 3000, 700, -5500), Vector3(6000, 1400, 600)), [Color(1, 0.4, 0.5), Color(1, 0.85, 0.3), Color(0.4, 0.8, 1.0), Color(0.6, 1.0, 0.5), Color(1, 0.55, 0.2)], 2.4)
	# Kirschblüten fallen, Laternenketten, Menschenmenge mit Fächern
	particles(120, AABB(Vector3(CX - 1800, FY - 300, -1000), Vector3(3600, 2200, 1300)), Vector2(12, 9), [Color(1.0, 0.75, 0.85), Color(1.0, 0.88, 0.92)], 60.0, 80.0, 2.0)
	for i in 4:
		var x0 := CX - 2600.0 + i * 1300.0
		light_string(PackedVector3Array([Vector3(x0, FY + 400, -800), Vector3(x0 + 650, FY + 300, -800), Vector3(x0 + 1300, FY + 400, -800)]), 7, [Color(1.0, 0.35, 0.25), Color(1.0, 0.75, 0.3)], 14.0)
	crowd(CX - 2800.0, CX + 2800.0, FY - 330.0, -1000.0, 3, 1.4, 10.0, false, [Color(0.3, 0.3, 0.6), Color(0.85, 0.3, 0.4), Color(0.95, 0.95, 0.95), Color(0.2, 0.5, 0.45)], Color(0, 0, 0, 0), "", 0.0, 130.0)
	ground(Color(0.08, 0.07, 0.12), FY - 340.0)
	sky_grad([Color(0.03, 0.03, 0.1), Color(0.08, 0.05, 0.2), Color(0.03, 0.03, 0.1)])


# ================================================================== Baustelle

func _baustelle(logic) -> void:
	sky = Color(0.62, 0.78, 0.95)
	light = {"dir": Vector3(-0.5, 0.8, 0.4), "key": Color(1, 0.96, 0.85), "top": Color(0.7, 0.78, 0.9), "bot": Color(0.5, 0.42, 0.35), "rim": Color(1.0, 0.85, 0.5), "key_amt": 0.7}
	var D := 560.0
	main_body(Color(0.55, 0.52, 0.48), Color(0.45, 0.35, 0.25), D, 26.0, 280.0, 70.0)
	for i in 18:
		ku.box(Vector3(lerpf(L + 30, R - 30, i / 17.0), FY - 26, D * 0.5 - 12), Vector3((R - L) / 36.0, 10, 2), Color(0.95, 0.8, 0.1) if i % 2 == 0 else Color(0.1, 0.1, 0.1))
	var scaffold_done := false
	for p in logic.plats:
		var d := pb(p)
		var k: MeshKit = d.k
		match mode(p):
			"swing":
				# Kranhaken mit Stahlträger
				k.box(Vector3(d.x, d.y - 15, 0), Vector3(d.w, 30, 90), Color(0.85, 0.25, 0.15))
				k.box(Vector3(d.x, d.y - 15, 0), Vector3(d.w - 20, 14, 100), Color(0.7, 0.2, 0.12))
				for s: float in [-1.0, 1.0]:
					k.pipe(PackedVector3Array([Vector3(d.x + s * d.w * 0.45, d.y, 0), Vector3(d.x, d.y + 110, 0)]), 2.0, Color(0.15, 0.15, 0.15), 4, false)
				k.box(Vector3(d.x, d.y + 125, 0), Vector3(36, 36, 36), Color(0.95, 0.8, 0.1))
			_:
				if d.x < CX - 400.0:
					# Gerüstbohle
					k.box(Vector3(d.x, d.y - 6, 0), Vector3(d.w, 12, 160), Color(0.72, 0.58, 0.35))
					if not scaffold_done:
						scaffold_done = true
						for s: float in [-1.0, 1.0]:
							for zz: float in [-75.0, 75.0]:
								kt.pipe(PackedVector3Array([Vector3(d.x + s * d.w * 0.5, FY, zz), Vector3(d.x + s * d.w * 0.5, FY + 600, zz)]), 5.0, Color(0.75, 0.76, 0.8), 6, false)
						for j in 4:
							kt.pipe(PackedVector3Array([Vector3(d.x - d.w * 0.5, FY + j * 170.0, -75), Vector3(d.x + d.w * 0.5, FY + (j + 1) * 170.0, -75)]), 4.0, Color(0.75, 0.76, 0.8), 6, false)
						kn.quad(Vector3(d.x - d.w * 0.5, FY, -90), Vector3(d.x + d.w * 0.5, FY, -90), Vector3(d.x + d.w * 0.5, FY + 600, -90), Vector3(d.x - d.w * 0.5, FY + 600, -90), Color(0.3, 0.55, 0.35), Color(0.3, 0.55, 0.35), Color(0.3, 0.55, 0.35), Color(0.3, 0.55, 0.35), Vector3.BACK)
				else:
					# Baucontainer
					k.box(Vector3(d.x, (d.y + FY) * 0.5, -20), Vector3(d.w, d.y - FY, 200), Color(0.85, 0.85, 0.82))
					for i in int(d.w / 24.0):
						k.box(Vector3(d.x - d.w * 0.5 + 12 + i * 24.0, (d.y + FY) * 0.5, 81), Vector3(5, d.y - FY - 20, 2), Color(0.72, 0.72, 0.7))
					(d.u as MeshKit).box(Vector3(d.x - 50, d.y - 100, 82), Vector3(90, 60, 2), Color(0.55, 0.75, 0.95))
					(d.u as MeshKit).xf = Transform3D(Basis(), Vector3(d.x + 60, d.y - 60, 83))
					(d.u as MeshKit).text("BAULEITUNG", 2.5, 1.0, Color(0.1, 0.3, 0.6))
					(d.u as MeshKit).xf = Transform3D.IDENTITY
		plat_commit(d.h)
	# Turmdrehkran: Pivot passt zum Pendelhaken
	var hk: Dictionary = {}
	for p in logic.plats:
		if mode(p) == "swing":
			hk = p
	if not hk.is_empty():
		var mv: Dictionary = mvd(hk)
		var piv := Vector3(CX + float(mv.cx), FY + float(mv.ch), 0.0)
		kn.box(Vector3(piv.x, (piv.y + FY - 300) * 0.5, -500), Vector3(90, piv.y - FY + 300, 90), Color(0.95, 0.75, 0.1))
		kn.box(Vector3(piv.x - 300, piv.y + 30, -250), Vector3(1800, 60, 60), Color(0.95, 0.75, 0.1))
		kn.box(Vector3(piv.x - 1050, piv.y - 30, -250), Vector3(200, 160, 120), Color(0.5, 0.5, 0.52))
		var rope := MeshInstance3D.new()
		var im := ImmediateMesh.new()
		rope.mesh = im
		var rm := mat("unlit")
		rope.material_override = rm
		add_child(rope)
		var hp: Dictionary = hk
		anim.append(func(_tt: float) -> void:
			var m: Vector2 = logic_ref.plat_mid(hp)
			var top := Vector3(piv.x, piv.y, 0.0) * S
			var bot := Vector3(m.x, FY + m.y + 140.0, 0.0) * S
			var side := Vector3(3.0, 0, 0) * S
			im.clear_surfaces()
			im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			im.surface_set_color(Color(0.1, 0.1, 0.1))
			for v in [top - side, top + side, bot + side, top - side, bot + side, bot - side]:
				im.surface_add_vertex(v)
			im.surface_end())
	# zweiter großer Kran im Hintergrund dreht seinen Ausleger
	var bc := Vector3(CX - 2200.0, FY + 1800.0, -3000.0)
	kn.box(Vector3(bc.x, (bc.y + FY - 300) * 0.5, bc.z), Vector3(120, bc.y - FY + 300, 120), Color(0.95, 0.75, 0.1))
	var kj := MeshKit.new()
	kj.box(Vector3(700, 0, 0), Vector3(2400, 70, 70), Color(0.95, 0.75, 0.1))
	kj.box(Vector3(-700, -40, 0), Vector3(300, 180, 140), Color(0.5, 0.5, 0.52))
	kj.pipe(PackedVector3Array([Vector3(1400, 0, 0), Vector3(1400, -900, 0)]), 4.0, Color(0.1, 0.1, 0.1), 4, false)
	kj.box(Vector3(1400, -940, 0), Vector3(200, 60, 200), Color(0.6, 0.35, 0.2))
	var jib := part(kj, "toon_flat", bc)
	anim.append(func(tt: float) -> void:
		jib.rotation.y = sin(tt * 0.1) * 1.2)
	# Rohbau mit Etagen, Bagger mit wippender Schaufel, Arbeiter, Staub, Warnlichter
	for f in 6:
		kn.box(Vector3(CX + 1600, FY - 300 + f * 300.0, -1800), Vector3(1600, 30, 800), Color(0.7, 0.7, 0.68))
		for c in 5:
			kn.box(Vector3(CX + 900 + c * 350.0, FY - 150 + f * 300.0, -1450), Vector3(40, 300, 40), Color(0.65, 0.65, 0.62))
	var kx := MeshKit.new()
	kx.box(Vector3(0, 80, 0), Vector3(320, 140, 200), Color(0.95, 0.7, 0.1))
	kx.box(Vector3(-40, 190, 0), Vector3(150, 120, 150), Color(0.95, 0.7, 0.1))
	kx.box(Vector3(0, 20, 0), Vector3(380, 50, 240), Color(0.15, 0.15, 0.15))
	var exc := part(kx, "toon_flat", Vector3(CX - 1000.0, FY - 300.0, -900.0))
	var ka := MeshKit.new()
	ka.box(Vector3(200, 0, 0), Vector3(420, 40, 40), Color(0.95, 0.7, 0.1))
	ka.box(Vector3(420, -60, 0), Vector3(80, 120, 120), Color(0.3, 0.3, 0.32))
	var arm := part(ka, "toon_flat", Vector3(CX - 900.0, FY - 80.0, -900.0))
	anim.append(func(tt: float) -> void:
		arm.rotation.z = -0.3 + sin(tt * 0.9) * 0.45
		exc.rotation.y = sin(tt * 0.3) * 0.2)
	walkers(8, CX - 2800.0, CX + 2800.0, FY - 300.0, -700.0, 200.0, 1.5, [Color(1.0, 0.55, 0.1), Color(0.95, 0.85, 0.2), Color(0.2, 0.35, 0.6)], "", Color(0.98, 0.98, 0.98))
	particles(50, AABB(Vector3(CX - 1800, FY - 300, -1200), Vector3(3600, 500, 1200)), Vector2(30, 30), [Color(0.85, 0.75, 0.6, 0.12)], -30.0, 120.0, 0.0, "glow")
	for s: float in [-1.0, 1.0]:
		var kwl := MeshKit.new()
		kwl.ball(Vector3.ZERO, Vector3(14, 14, 14), Color(1.0, 0.6, 0.1), 8, 5)
		halo(kwl, Vector3(0, 0, 8), 90.0, Color(1.0, 0.6, 0.1), 0.9)
		var wl := part(kwl, "glow", Vector3(CX + s * (R - L) * 0.5, FY + 10, D * 0.5 - 10))
		anim.append(func(tt: float) -> void:
			wl.visible = fmod(tt * 1.5 + (0.5 if s > 0 else 0.0), 1.0) < 0.5)
	ground(Color(0.5, 0.4, 0.3), FY - 300.0)
	sky_grad([Color(0.72, 0.84, 0.97), Color(0.5, 0.7, 0.95)])


# ================================================================== Eishalle

func _eishalle(logic) -> void:
	sky = Color(0.04, 0.05, 0.1)
	light = {"dir": Vector3(0.0, 1.0, 0.35), "key": Color(0.95, 0.98, 1.0), "top": Color(0.7, 0.8, 0.95), "bot": Color(0.45, 0.55, 0.7), "rim": Color(0.7, 0.85, 1.0), "key_amt": 0.6}
	var D := 600.0
	main_body(Color(0.9, 0.95, 1.0), Color(0.85, 0.88, 0.95), D, 24.0, 240.0, 30.0)
	ku.box(Vector3(CX, FY + 0.6, 0), Vector3(10, 1, D - 20), Color(0.85, 0.15, 0.2))
	for s: float in [-1.0, 1.0]:
		ku.box(Vector3(CX + s * 320.0, FY + 0.6, 0), Vector3(8, 1, D - 20), Color(0.2, 0.35, 0.85))
	var ringf := PackedVector3Array()
	for i in 33:
		var a := TAU * i / 32.0
		ringf.append(Vector3(CX + cos(a) * 140.0, FY + 0.8, sin(a) * 140.0))
	ku.pipe(ringf, 3.0, Color(0.2, 0.35, 0.85), 3, false)
	kg.quad(Vector3(L, FY + 1.5, D * 0.5), Vector3(R, FY + 1.5, D * 0.5), Vector3(R, FY + 1.5, -D * 0.5), Vector3(L, FY + 1.5, -D * 0.5), Color(0.8, 0.9, 1.0, 0.25), Color(0.8, 0.9, 1.0, 0.25), Color(0.8, 0.9, 1.0, 0.05), Color(0.8, 0.9, 1.0, 0.05))
	# Bande vorn
	kn.box(Vector3(CX, FY - 50, D * 0.5 + 4), Vector3(R - L, 100, 8), Color(0.95, 0.95, 0.97))
	ku.box(Vector3(CX, FY - 92, D * 0.5 + 9), Vector3(R - L, 14, 2), Color(0.85, 0.15, 0.2))
	for p in logic.plats:
		var d := pb(p)
		var k: MeshKit = d.k
		match mode(p):
			"v":
				# Videowürfel
				slab(d, Color(0.15, 0.15, 0.18), 160.0, 14.0)
				k.box(Vector3(d.x, d.y - 120, 0), Vector3(d.w - 30, 210, 150), Color(0.12, 0.12, 0.14))
				var kc := MeshKit.new()
				kc.quad(Vector3(-d.w * 0.5 + 25, -205, 76), Vector3(d.w * 0.5 - 25, -205, 76), Vector3(d.w * 0.5 - 25, -35, 76), Vector3(-d.w * 0.5 + 25, -35, 76), Color(0.85, 0.15, 0.2), Color(0.95, 0.8, 0.15), Color(0.85, 0.15, 0.2), Color(0.95, 0.8, 0.15), Vector3.BACK)
				kc.xf = Transform3D(Basis(), Vector3(0, -110, 78))
				kc.text("GOAL!", 9.0, 2.0, Color(1, 1, 1))
				var scr := part(kc, "unlit", Vector3(d.x, d.y, 0), d.h[0])
				pulse(scr, 5.0, 0.55)
				for s: float in [-0.4, 0.4]:
					k.pipe(PackedVector3Array([Vector3(d.x + s * d.w, d.y, 0), Vector3(d.x + s * d.w, d.y + 1600, 0)]), 3.0, Color(0.3, 0.3, 0.32), 4, false)
			"blink":
				# Plexiglas-Bandenteil, das hochfährt/verschwindet
				k.box(Vector3(d.x, d.y - 8, 0), Vector3(d.w, 16, 140), Color(0.95, 0.95, 0.97))
				(d.g as MeshKit).quad(Vector3(d.x - d.w * 0.5, d.y - 16, 72), Vector3(d.x + d.w * 0.5, d.y - 16, 72), Vector3(d.x + d.w * 0.5, d.y - 120, 72), Vector3(d.x - d.w * 0.5, d.y - 120, 72), Color(0.7, 0.9, 1.0, 0.35), Color(0.7, 0.9, 1.0, 0.35), Color(0.7, 0.9, 1.0, 0.05), Color(0.7, 0.9, 1.0, 0.05))
				(d.u as MeshKit).box(Vector3(d.x, d.y - 4, 71), Vector3(d.w, 4, 2), Color(0.85, 0.15, 0.2))
			_:
				# Spielerbank-Dach
				slab(d, Color(0.85, 0.15, 0.2), 170.0, 18.0)
				k.box(Vector3(d.x, (d.y + FY) * 0.5, -60), Vector3(d.w, d.y - FY, 20), Color(0.95, 0.95, 0.97))
				(d.u as MeshKit).xf = Transform3D(Basis(), Vector3(d.x, d.y - 9, 86))
				(d.u as MeshKit).text("DEG", 4.0, 2.0, Color(0.95, 0.8, 0.15))
				(d.u as MeshKit).xf = Transform3D.IDENTITY
		plat_commit(d.h)
	# Eisfläche nach hinten, Tore, Eismaschine, Tribünen mit Fans (rot-gelb)
	var iy := FY - 240.0
	ku.quad(Vector3(CX - 3200, iy, -500), Vector3(CX + 3200, iy, -500), Vector3(CX + 3200, iy, -1600), Vector3(CX - 3200, iy, -1600), Color(0.9, 0.95, 1.0), Color(0.9, 0.95, 1.0), Color(0.8, 0.88, 0.98), Color(0.8, 0.88, 0.98), Vector3.UP)
	kn.box(Vector3(CX, iy + 50, -1650), Vector3(6400, 100, 20), Color(0.95, 0.95, 0.97))
	var kz := MeshKit.new()
	kz.box(Vector3(0, 70, 0), Vector3(280, 120, 160), Color(0.95, 0.95, 0.97))
	kz.box(Vector3(-40, 160, 0), Vector3(120, 70, 120), Color(0.35, 0.55, 0.85))
	kz.box(Vector3(140, 20, 0), Vector3(30, 40, 170), Color(0.3, 0.3, 0.32))
	passer(kz, "toon_flat", iy, -1100.0, CX - 3200.0, CX + 3200.0, 22.0)
	walkers(4, CX - 2800.0, CX + 2800.0, iy, -1000.0, 400.0, 1.4, [Color(0.85, 0.15, 0.2), Color(0.95, 0.8, 0.15)], "", Color(0.85, 0.15, 0.2))
	for row in 7:
		kn.box(Vector3(CX, iy + 80.0 + row * 100.0, -1800.0 - row * 140.0), Vector3(7000, 40, 140), Color(0.2, 0.2, 0.24))
	crowd(CX - 3200.0, CX + 3200.0, iy + 100.0, -1800.0, 7, 1.35, 22.0, true, [Color(0.85, 0.15, 0.2), Color(0.95, 0.8, 0.15)], Color(0.85, 0.15, 0.2), "flag", 100.0, 140.0)
	# Hallendach mit Scheinwerfern
	kn.box(Vector3(CX, 1300, -1500), Vector3(8000, 40, 3600), Color(0.18, 0.18, 0.22))
	var cols := [Color(1.0, 0.3, 0.3), Color(1.0, 0.85, 0.3), Color(0.5, 0.7, 1.0)]
	for i in 6:
		var kc2 := MeshKit.new()
		cone(kc2, Vector3.ZERO, -1900.0, 30.0, 380.0, cols[i % 3], 0.22)
		halo(kc2, Vector3(0, 0, 4), 70.0, cols[i % 3], 0.7)
		var sp := part(kc2, "glow", Vector3(CX - 1500.0 + i * 600.0, 1260.0, -400.0))
		var ph := i * 1.1
		anim.append(func(tt: float) -> void:
			sp.rotation.z = sin(tt * 0.9 + ph) * 0.5)
	particles(40, AABB(Vector3(CX - 1500, FY, -500), Vector3(3000, 300, 900)), Vector2(6, 6), [Color(0.9, 0.95, 1.0, 0.6)], 10.0, 30.0, 0.0, "glow")
	ground(Color(0.85, 0.9, 0.98), FY - 250.0)
	sky_grad([Color(0.04, 0.05, 0.1), Color(0.08, 0.09, 0.16)])


# ================================================================== Pixelwelt (Retro)

func _retro(logic) -> void:
	sky = Color(0.38, 0.62, 1.0)
	light = {"dir": Vector3(-0.4, 0.85, 0.4), "key": Color(1, 1, 1), "top": Color(0.85, 0.9, 1.0), "bot": Color(0.55, 0.5, 0.6), "rim": Color(1, 1, 1), "key_amt": 0.5}
	var D := 400.0
	# Boden aus Pixelblöcken
	var bw := 64.0
	var nb := int((R - L) / bw)
	for i in nb:
		var x := L + (i + 0.5) * (R - L) / nb
		kt.box(Vector3(x, FY - 32, 0), Vector3((R - L) / nb - 2, 64, D), Color(0.3, 0.75, 0.25))
		kt.box(Vector3(x, FY - 140, 0), Vector3((R - L) / nb - 2, 150, D - 10), Color(0.72, 0.45, 0.25) if i % 2 == 0 else Color(0.65, 0.4, 0.22))
	var qc := [Color(0.95, 0.65, 0.15), Color(0.75, 0.35, 0.2)]
	for p in logic.plats:
		var d := pb(p)
		var k: MeshKit = d.k
		var n := maxi(1, int(round(d.w / bw)))
		for i in n:
			var x: float = d.x - d.w * 0.5 + (i + 0.5) * d.w / n
			var c: Color = qc[0] if (mode(p) == "blink" and i == n / 2) else qc[1]
			k.box(Vector3(x, d.y - 30, 0), Vector3(d.w / n - 3, 60, 64), c)
			if c == qc[0]:
				(d.u as MeshKit).xf = Transform3D(Basis(), Vector3(x, d.y - 30, 33))
				(d.u as MeshKit).text("?", 8.0, 2.0, Color(1, 1, 1))
				(d.u as MeshKit).xf = Transform3D.IDENTITY
			else:
				(d.u as MeshKit).box(Vector3(x, d.y - 30, 33), Vector3(d.w / n - 10, 3, 1), Color(0.35, 0.18, 0.1))
		plat_commit(d.h)
	# Pixelhügel, Röhren, Pixelwolken, sich drehende Münzen, hüpfende Pixel-Gegner
	for i in 7:
		var hx := CX - 3000.0 + i * 1000.0
		var steps := 4 + i % 3
		for j in steps:
			kn.box(Vector3(hx, FY - 250 + j * 80.0, -1200), Vector3((steps - j) * 160.0, 80, 200), Color(0.25, 0.6, 0.25).lightened(j * 0.04))
	for s: float in [-1.0, 1.0]:
		var px2 := CX + s * 1300.0
		kn.box(Vector3(px2, FY - 50, -500), Vector3(180, 500, 180), Color(0.2, 0.7, 0.25))
		kn.box(Vector3(px2, FY + 220, -500), Vector3(220, 60, 220), Color(0.25, 0.8, 0.3))
	for i in 6:
		var kcl := MeshKit.new()
		for j in 3:
			kcl.box(Vector3(j * 90.0 - 90.0, (1 - absi(j - 1)) * 40.0, 0), Vector3(110, 80 + (1 - absi(j - 1)) * 40.0, 20), Color(1, 1, 1))
		passer(kcl, "unlit", 300.0 + (i % 3) * 350.0, -2500.0 - i * 200.0, CX - 5000.0, CX + 5000.0, 50.0 + i * 8.0, i * 9.0)
	var kco := MeshKit.new()
	kco.box(Vector3.ZERO, Vector3(36, 52, 8), Color(1.0, 0.85, 0.15))
	kco.box(Vector3(0, 0, 5), Vector3(10, 34, 2), Color(1.0, 0.95, 0.6))
	var fnc := func(i: int, tt: float) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, tt * 3.0 + i), Vector3(CX - 1500.0 + i * 250.0, FY + 700.0 + sin(tt * 2.0 + i) * 20.0, -300.0))
	swarm(kco, "toon", 13, fnc)
	var kg2 := MeshKit.new()
	kg2.box(Vector3(0, 30, 0), Vector3(70, 50, 60), Color(0.6, 0.35, 0.2))
	kg2.box(Vector3(0, 6, 0), Vector3(80, 14, 50), Color(0.3, 0.2, 0.15))
	kg2.box(Vector3(-15, 40, 31), Vector3(10, 16, 2), Color(1, 1, 1))
	kg2.box(Vector3(15, 40, 31), Vector3(10, 16, 2), Color(1, 1, 1))
	var fng := func(i: int, tt: float) -> Transform3D:
		var x := CX - 2400.0 + fposmod(i * 700.0 + tt * 90.0 * (1.0 if i % 2 == 0 else -1.0), 4800.0)
		var hop := absf(sin(tt * 4.0 + i)) * 30.0
		return Transform3D(Basis().scaled(Vector3(1.4, 1.4, 1.4)), Vector3(x, FY - 250.0 + 80.0 + hop, -900.0))
	swarm(kg2, "toon_flat", 6, fng)
	kn.box(Vector3(CX, FY - 260, -1100), Vector3(9000, 20, 1200), Color(0.72, 0.45, 0.25))
	kn.box(Vector3(CX, FY - 250 + 70, -800), Vector3(9000, 20, 400), Color(0.3, 0.75, 0.25))
	# Pixel-Sterne funkeln
	var ks := MeshKit.new()
	ks.box(Vector3.ZERO, Vector3(16, 16, 2), Color(1, 1, 0.8))
	var fns := func(i: int, tt: float) -> Transform3D:
		var r := RandomNumberGenerator.new()
		r.seed = i
		var sc := 0.3 + absf(sin(tt * 3.0 + i))
		return Transform3D(Basis().scaled(Vector3.ONE * sc), Vector3(CX + r.randf_range(-4000, 4000), r.randf_range(500, 2200), -3500.0))
	swarm(ks, "glow", 30, fns)
	ground(Color(0.72, 0.45, 0.25), FY - 400.0)
	sky_grad([Color(0.55, 0.75, 1.0), Color(0.38, 0.62, 1.0), Color(0.3, 0.5, 0.95)])


# ================================================================== Grafenberger Wald

func _wald(logic) -> void:
	sky = Color(0.55, 0.75, 0.55)
	light = {"dir": Vector3(0.5, 0.8, 0.35), "key": Color(1.0, 0.95, 0.75), "top": Color(0.6, 0.75, 0.6), "bot": Color(0.35, 0.3, 0.22), "rim": Color(1.0, 0.9, 0.55), "key_amt": 0.65}
	var D := 560.0
	main_body(Color(0.35, 0.58, 0.25), Color(0.4, 0.3, 0.2), D, 30.0, 280.0, 140.0)
	for i in 40:
		kt.ball(Vector3(lerpf(L + 20, R - 20, rng.randf()), FY + 2, rng.randf_range(-D * 0.45, D * 0.45)), Vector3(14, 10, 14), Color(0.3, 0.55 + rng.randf() * 0.15, 0.22), 6, 4)
	for i in 6:
		var mx := lerpf(L + 80, R - 80, rng.randf())
		kt.loft([{"y": FY, "x": mx, "z": D * 0.4, "rx": 5.0, "rz": 5.0}, {"y": FY + 20.0, "x": mx, "z": D * 0.4, "rx": 5.0, "rz": 5.0}], Color(0.95, 0.92, 0.85), 6)
		kt.ball(Vector3(mx, FY + 22, D * 0.4), Vector3(16, 9, 16), Color(0.85, 0.2, 0.15), 8, 4, 1.0, 1.0)
	for p in logic.plats:
		var d := pb(p)
		var k: MeshKit = d.k
		if float(p.base_h) < 200.0:
			# Baumstumpf
			k.loft([{"y": FY, "x": d.x, "z": 0.0, "rx": d.w * 0.58, "rz": 90.0}, {"y": d.y - 10.0, "x": d.x, "z": 0.0, "rx": d.w * 0.5, "rz": 80.0}, {"y": d.y, "x": d.x, "z": 0.0, "rx": d.w * 0.5, "rz": 80.0}], Color(0.45, 0.32, 0.2), 16)
			k.xf = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(d.x, d.y + 0.5, 0))
			k.extrude(MeshKit.circle(d.w * 0.48, 16, 76.0), 1.0, Color(0.82, 0.68, 0.45))
			k.xf = Transform3D.IDENTITY
		else:
			# Ast mit Laub
			var side := -1.0 if d.x < CX else 1.0
			if absf(d.x - CX) < 200.0:
				side = 0.0
			k.pipe(PackedVector3Array([Vector3(d.x - d.w * 0.5, d.y - 16, 0), Vector3(d.x + d.w * 0.5, d.y - 16, 0)]), 18.0, Color(0.45, 0.32, 0.2), 10, true)
			k.box(Vector3(d.x, d.y - 4, 0), Vector3(d.w, 8, 60), Color(0.52, 0.38, 0.24))
			for j in 4:
				k.ball(Vector3(d.x - d.w * 0.4 + j * d.w * 0.27, d.y + 30 + (j % 2) * 20.0, -70), Vector3(70, 50, 60), Color(0.3, 0.58, 0.25).lightened((j % 2) * 0.08), 10, 6)
			if side != 0.0:
				k.pipe(PackedVector3Array([Vector3(d.x + side * d.w * 0.5, d.y - 16, 0), Vector3(d.x + side * (d.w * 0.5 + 200), d.y - 16, -100)]), 22.0, Color(0.42, 0.3, 0.19), 10, false)
		plat_commit(d.h)
	# Baumstämme vorne/hinten, Bach, Sonnenstrahlen, Glühwürmchen, fallende Blätter, Rehe, Vögel
	for i in 18:
		var tx := CX - 3600.0 + i * 420.0 + rng.randf() * 120.0
		var tz := -700.0 - rng.randf() * 1800.0
		var th := rng.randf_range(1800, 2600)
		kn.loft([{"y": FY - 300.0, "x": tx, "z": tz, "rx": 60.0, "rz": 60.0}, {"y": FY - 300.0 + th, "x": tx, "z": tz, "rx": 38.0, "rz": 38.0}], Color(0.38, 0.28, 0.2).lerp(Color(0.48, 0.38, 0.28), rng.randf()), 10)
		for j in 3:
			kn.ball(Vector3(tx + rng.randf_range(-120, 120), FY - 300.0 + th - j * 200.0, tz), Vector3(320, 220, 260), Color(0.22, 0.45, 0.2).lerp(Color(0.4, 0.6, 0.25), rng.randf()), 10, 6)
	for s: float in [-1.0, 1.0]:
		kn.loft([{"y": FY - 600.0, "x": CX + s * 1300.0, "z": 500.0, "rx": 90.0, "rz": 90.0}, {"y": FY + 2500.0, "x": CX + s * 1300.0, "z": 500.0, "rx": 70.0, "rz": 70.0}], Color(0.3, 0.22, 0.16), 12)
	var wy := FY - 300.0
	ku.quad(Vector3(CX - 8000, wy + 2, -500), Vector3(CX + 8000, wy + 2, -500), Vector3(CX + 8000, wy + 2, -900), Vector3(CX - 8000, wy + 2, -900), Color(0.35, 0.6, 0.75), Color(0.35, 0.6, 0.75), Color(0.45, 0.7, 0.8), Color(0.45, 0.7, 0.8), Vector3.UP)
	for i in 5:
		var kr := MeshKit.new()
		cone(kr, Vector3.ZERO, -3200.0, 60.0, 500.0, Color(1.0, 0.95, 0.7), 0.12)
		var ray := part(kr, "glow", Vector3(CX - 1600.0 + i * 800.0, 1800.0, -900.0))
		ray.rotation.z = -0.35
		pulse(ray, 0.6, 0.4, i * 1.3)
	var kf := MeshKit.new()
	kf.ball(Vector3.ZERO, Vector3(5, 5, 5), Color(1.0, 1.0, 0.5), 6, 3)
	halo(kf, Vector3(0, 0, 3), 26.0, Color(0.9, 1.0, 0.4), 0.7)
	var fnf := func(i: int, tt: float) -> Transform3D:
		var r := RandomNumberGenerator.new()
		r.seed = i
		var p := Vector3(CX + r.randf_range(-1700, 1700) + sin(tt * 0.7 + i) * 80.0, FY + r.randf_range(-100, 800) + cos(tt * 0.9 + i * 1.7) * 60.0, r.randf_range(-700, 200))
		var on := 0.2 + absf(sin(tt * 1.7 + i * 2.1))
		return Transform3D(Basis().scaled(Vector3.ONE * on), p)
	swarm(kf, "glow", 30, fnf)
	particles(70, AABB(Vector3(CX - 1800, FY - 300, -900), Vector3(3600, 2200, 1200)), Vector2(16, 11), [Color(0.85, 0.55, 0.15), Color(0.75, 0.3, 0.12), Color(0.9, 0.75, 0.2)], 80.0, 90.0, 2.0, "toon_flat")
	birds(6, Vector3(CX, FY + 1200, -1400), Vector3(1500, 150, 400), Color(0.25, 0.2, 0.18), 0.05)
	var kd := MeshKit.new()
	kd.ball(Vector3(0, 90, 0), Vector3(70, 34, 28), Color(0.65, 0.42, 0.25), 10, 6)
	kd.ball(Vector3(70, 140, 0), Vector3(20, 22, 18), Color(0.65, 0.42, 0.25), 8, 5)
	kd.ball(Vector3(90, 136, 0), Vector3(14, 8, 8), Color(0.2, 0.15, 0.12), 6, 3)
	for s: float in [-1.0, 1.0]:
		for f: float in [-40.0, 40.0]:
			kd.pipe(PackedVector3Array([Vector3(f, 80, s * 14), Vector3(f, 0, s * 14)]), 5.0, Color(0.55, 0.36, 0.22), 5, false)
	passer(kd, "toon_flat", wy, -1300.0, CX - 4500.0, CX + 4500.0, 45.0, 8.0)
	ground(Color(0.25, 0.4, 0.18), FY - 310.0)
	sky_grad([Color(0.85, 0.95, 0.75), Color(0.55, 0.78, 0.6), Color(0.35, 0.6, 0.5)])
