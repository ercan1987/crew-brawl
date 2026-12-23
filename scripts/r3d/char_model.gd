class_name CharModel
extends Node3D
## 3D-Kämpfer: Skelett, das die 2D-Posen (Winkel) übernimmt, ein gehäutetes Netz für Körper,
## Kleidung und Ausrüstung, ein eigenes Netz für den vorderen Arm und der Foto-Kopf.
## Modellraum in Pixeln wie das 2D-Spiel (y nach oben), Knoten skaliert mit S.

const S := 0.01
const THIGH := 34.0
const SHIN := 32.0
const TORSO := 50.0
const UPPER := 27.0
const FORE := 24.0
const HEAD_FACE := 84.0
const FOOT_LIFT := 7.0
const YAW := 0.78           # Drehung zur Kamera (≈ 45°, Outfit gut sichtbar)
const INK := Color(0.07, 0.05, 0.1)

const ToonShader := preload("res://shaders/toon.gdshader")
const ToonFront := preload("res://shaders/toon_front.gdshader")
const OutlineShader := preload("res://shaders/outline.gdshader")
const OutlineFront := preload("res://shaders/outline_front.gdshader")
const HeadShader := preload("res://shaders/head.gdshader")

enum { B_ROOT, B_HIPS, B_SPINE, B_NECK, B_HEAD, B_UA_F, B_FA_F, B_HA_F, B_UA_B, B_FA_B, B_HA_B,
	B_TH_F, B_SH_F, B_FO_F, B_TH_B, B_SH_B, B_FO_B }

var data := {}
var D := {}                 # aufgelöstes Design
var skel: Skeleton3D
var body_mi: MeshInstance3D
var front_mi: MeshInstance3D
var prop_b_mi: MeshInstance3D
var prop_f_mi: MeshInstance3D
var head_mi: MeshInstance3D
var hat_mi: MeshInstance3D
var text_mis: Array = []    # [normal, gespiegelt] je Durchgang
var prop_bm_mi: MeshInstance3D
var prop_fm_mi: MeshInstance3D
var mats: Array = []        # alle Materialien mit tint/flash/dim
var head_mat: ShaderMaterial

# Körpermaße (Modellraum)
var bh := 1.0
var bw := 1.28
var bsh := 1.0
var bel := 0.0
var bhead := 1.0
var hip0 := 66.0
var TL := 50.0
var hw := 21.0
var cw := 25.0
var sw := 30.0
var sz := 30.0
var hz := 10.0
var arm_r := 10.0
var head_size := Vector2(100, 140)
var head_off := Vector2.ZERO
var head_top := 120.0       # Abstand Kinn -> Scheitel (Pixel, für Hüte)

# Farben
var col_top := Color.GRAY
var col_pants := Color.DIM_GRAY
var col_shoes := Color.BLACK
var col_skin := Color.BISQUE
var col_accent := Color.ORANGE
var col_hair := Color(0.3, 0.2, 0.15)

# Laufzeit
var hand_f_world := Vector3.ZERO
var hand_b_world := Vector3.ZERO
var head_world := Vector3.ZERO
var head_squash := Vector2.ONE    # Mimik: Treffer = gestaucht, Jubel = wippend
var head_roll := 0.0
var facing := 1
var cur_tint := Color.WHITE
var zoff := 0.0             # Tiefen-Versatz (Straßen-Modus: hintere Kämpfer weiter weg)


# ------------------------------------------------------------------ Aufbau

func build(d: Dictionary) -> void:
	data = d
	D = CharDesigns.resolve(d)
	var lk: Dictionary = d.get("look", {})
	bh = float(lk.get("h", 1.0))
	bw = float(lk.get("w", 1.0)) * 1.28
	bsh = float(lk.get("sh", 1.0))
	bel = float(lk.get("belly", 0.0)) * 13.0
	bhead = float(lk.get("head", 1.0))
	hip0 = (THIGH + SHIN) * bh
	TL = TORSO * bh
	hw = 17.0 * bw
	cw = 20.0 * bw * sqrt(bsh)
	sw = 24.0 * bw * bsh
	arm_r = 8.2 * bw
	sz = cw * 0.95 + arm_r * 0.55
	hz = hw * 0.47
	col_skin = Game.color(d, "skin", "#e0b090")
	col_accent = Game.color(d, "accent", "#ffaa33")
	col_hair = Game.color(d, "hair", "#3a2a20")
	_build_skeleton()
	_build_meshes()
	_build_head()


func _bone(name: String, parent: int, pos: Vector3) -> int:
	var i := skel.get_bone_count()
	skel.add_bone(name)
	if parent >= 0:
		skel.set_bone_parent(i, parent)
	skel.set_bone_rest(i, Transform3D(Basis(), pos))
	skel.set_bone_pose_position(i, pos)
	skel.set_bone_pose_rotation(i, Quaternion())
	skel.set_bone_pose_scale(i, Vector3.ONE)
	return i


func _build_skeleton() -> void:
	skel = Skeleton3D.new()
	skel.name = "Skel"
	skel.position = Vector3(0, FOOT_LIFT, 0)
	add_child(skel)
	_bone("root", -1, Vector3.ZERO)
	_bone("hips", B_ROOT, Vector3(0, hip0, 0))
	_bone("spine", B_HIPS, Vector3.ZERO)
	_bone("neck", B_SPINE, Vector3(0, TL, 0))
	_bone("head", B_NECK, Vector3(0, 10, 0))
	var shy := TL - 9.0
	_bone("ua_f", B_SPINE, Vector3(0, shy, sz))
	_bone("fa_f", B_UA_F, Vector3(0, -UPPER * bh, 0))
	_bone("ha_f", B_FA_F, Vector3(0, -FORE * bh, 0))
	_bone("ua_b", B_SPINE, Vector3(0, shy, -sz))
	_bone("fa_b", B_UA_B, Vector3(0, -UPPER * bh, 0))
	_bone("ha_b", B_FA_B, Vector3(0, -FORE * bh, 0))
	_bone("th_f", B_HIPS, Vector3(0, 0, hz))
	_bone("sh_f", B_TH_F, Vector3(0, -THIGH * bh, 0))
	_bone("fo_f", B_SH_F, Vector3(0, -SHIN * bh, 0))
	_bone("th_b", B_HIPS, Vector3(0, 0, -hz))
	_bone("sh_b", B_TH_B, Vector3(0, -THIGH * bh, 0))
	_bone("fo_b", B_SH_B, Vector3(0, -SHIN * bh, 0))


## Ruhe-Position eines Gelenks im Modellraum
func rest(b: int) -> Vector3:
	return skel.get_bone_global_rest(b).origin


func _mat(shader: Shader, prio := 0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = prio
	mats.append(m)
	return m


func _skinned(mesh: ArrayMesh, front: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	skel.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.skin = skel.create_skin_from_rest_transforms()
	var m := _mat(ToonFront if front else ToonShader, 2 if front else 0)
	var o := _mat(OutlineFront if front else OutlineShader, 2 if front else 0)
	o.set_shader_parameter("width", 2.4)
	m.next_pass = o
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 200.0
	return mi


static var mesh_cache := {}   # id -> fertige Netze (Charakterwahl, Revanche: nur einmal bauen)


func _build_meshes() -> void:
	var id := str(data.get("id", "")) + "_o%d" % int(data.get("outfit", 0))
	var c: Dictionary = mesh_cache.get(id, {})
	if c.is_empty():
		c = _make_meshes()
		mesh_cache[id] = c
	body_mi = _skinned(c.body, false)
	front_mi = _skinned(c.front, true)
	for e in c.texts:
		var mi := _skinned(e[0], int(e[1]) >= 2)
		mi.visible = int(e[1]) % 2 == 0
		text_mis.append([mi, int(e[1]) % 2 == 1])
	if c.prop != null:
		prop_b_mi = _rigid_mi(c.prop, false)
		prop_f_mi = _rigid_mi(c.prop, true)
		prop_bm_mi = _rigid_mi(c.propm, false)
		prop_fm_mi = _rigid_mi(c.propm, true)
		prop_f_mi.visible = false
		prop_bm_mi.visible = false
		prop_fm_mi.visible = false


func _make_meshes() -> Dictionary:
	var kb := MeshKit.new()
	var kf := MeshKit.new()
	var g := Gear3D.new(self)
	g.kt = [MeshKit.new(), MeshKit.new(), MeshKit.new(), MeshKit.new()]
	g.build_body(kb, kf)
	g.build_outfit(kb, kf)
	var out := {"body": kb.commit(), "front": kf.commit(), "texts": [], "prop": null, "propm": null}
	for i in 4:
		var t: MeshKit = g.kt[i]
		if t.vert_count() > 0:
			out.texts.append([t.commit(), i])
	var pr: Dictionary = D.get("prop", {})
	if not pr.is_empty():
		g.kt = []
		var pb := MeshKit.new()
		g.build_prop(pb, pr)
		if pb.vert_count() > 0:
			var pbm := MeshKit.new()
			g.mirror_text = true
			g.build_prop(pbm, pr)
			out.prop = pb.commit(false)
			out.propm = pbm.commit(false)
	return out


func _rigid_mi(mesh: ArrayMesh, front: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.top_level = true
	add_child(mi)
	var m := _mat(ToonFront if front else ToonShader, 2 if front else 0)
	var o := _mat(OutlineFront if front else OutlineShader, 2 if front else 0)
	o.set_shader_parameter("width", 2.0)
	m.next_pass = o
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 100.0
	return mi


func _build_head() -> void:
	var tex: Texture2D = Game.chead(Game.char_index(str(data.get("id", ""))))
	head_mi = MeshInstance3D.new()
	head_mi.top_level = true
	add_child(head_mi)
	if tex == null:
		return
	var hm: Dictionary = data.get("head_meta", {})
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var fw: float = float(hm.get("face_w", 0.6)) * tw
	var sc := HEAD_FACE * bhead / maxf(fw, 1.0)
	var cx: float = float(hm.get("face_cx", 0.5)) * tw * sc
	var cy: float = float(hm.get("chin", 0.85)) * th * sc
	head_size = Vector2(tw * sc, th * sc)
	head_top = cy - float(hm.get("top", 0.04)) * th * sc
	# Viereck in Pixeln, Ursprung = Kinn
	var x0 := -cx
	var x1 := tw * sc - cx
	var y0 := cy - th * sc     # unten (3D: y nach oben)
	var y1 := cy
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(x0, y1, 0), Vector3(x1, y1, 0), Vector3(x1, y0, 0), Vector3(x0, y0, 0)])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	head_mi.mesh = m
	head_mat = ShaderMaterial.new()
	head_mat.shader = HeadShader
	head_mat.render_priority = 1
	head_mat.set_shader_parameter("tex", tex)
	head_mi.material_override = head_mat
	head_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head_mi.extra_cull_margin = 200.0
	var hat: Dictionary = D.get("hat", {})
	if not hat.is_empty():
		var hk := MeshKit.new()
		Gear3D.new(self).build_hat(hk, hat)
		if hk.vert_count() > 0:
			hat_mi = MeshInstance3D.new()
			hat_mi.mesh = hk.commit(false)
			var m2 := _mat(ToonFront, 1)
			var o2 := _mat(OutlineFront, 1)
			o2.set_shader_parameter("width", 2.4)
			m2.next_pass = o2
			hat_mi.material_override = m2
			hat_mi.top_level = true
			hat_mi.extra_cull_margin = 200.0
			add_child(hat_mi)


# ------------------------------------------------------------------ Posen (aus dem 2D-Wörterbuch)

static func leg_height(h: float, k: float, b_h: float) -> float:
	return THIGH * b_h * cos(deg_to_rad(h)) + SHIN * b_h * cos(deg_to_rad(h - k))


func _rz(b: int, deg: float) -> void:
	skel.set_bone_pose_rotation(b, Quaternion(Vector3(0, 0, 1), deg_to_rad(deg)))


## p: Posen-Wörterbuch des Kämpfers; feet: Fußpunkt (2D-Welt, Pixel); zz: Höhe; grounded: auf dem Boden
func apply(p: Dictionary, feet: Vector2, zz: float, grounded: bool, fc: int, size: float, sq: Vector2, flip_override := 0) -> void:
	if p.is_empty():
		return
	var flip := fc if flip_override == 0 else flip_override
	facing = flip
	var rot: float = p.get("rot", 0.0)
	var lift := 0.0
	var hip_h := hip0
	if absf(rot) > 5.0 and absf(rot) < 300.0:
		lift = 14.0 * minf(absf(rot), 90.0) / 90.0
	elif zz <= 0.5 or grounded:
		hip_h = maxf(leg_height(p.fh, p.fk, bh), leg_height(p.bh, p.bk, bh))
	var lean: float = p.lean
	skel.set_bone_pose_position(B_HIPS, Vector3(0, hip_h - float(p.bob), 0))
	_rz(B_SPINE, -lean)
	var head_ang: float = lean * 0.6 + float(p.head)
	_rz(B_NECK, lean - head_ang)
	_rz(B_UA_F, float(p.fs) + lean)
	_rz(B_FA_F, float(p.fe))
	_rz(B_UA_B, float(p.bs) + lean)
	_rz(B_FA_B, float(p.be))
	_rz(B_TH_F, float(p.fh))
	_rz(B_SH_F, -float(p.fk))
	_rz(B_TH_B, float(p.bh))
	_rz(B_SH_B, -float(p.bk))
	_rz(B_FO_F, float(p.fk) - float(p.fh) + clampf(float(p.fh) - float(p.fk), -25.0, 25.0))
	_rz(B_FO_B, float(p.bk) - float(p.bh) + clampf(float(p.bh) - float(p.bk), -25.0, 25.0))
	var yaw := Basis(Vector3.UP, -YAW * flip)
	var mir := Basis.from_scale(Vector3(flip, 1, 1))
	var scl := Basis.from_scale(Vector3(size * sq.x, size * sq.y, size * sq.x) * S)
	var origin := Vector3(feet.x * S, -(feet.y - zz) * S, zoff)
	transform = Transform3D(yaw * mir * scl, origin) * Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(-rot)), Vector3(0, lift, 0))
	# Kopf: immer zur Kamera, nur geneigt
	var hg: Transform3D = global_transform * skel.transform * skel.get_bone_global_pose(B_HEAD)
	head_world = hg.origin
	head_roll = -deg_to_rad(rot + head_ang) * flip
	var hb := Basis(Vector3(0, 0, 1), head_roll) * Basis.from_scale(Vector3(flip * size * S * head_squash.x, size * S * head_squash.y, size * S))
	var fwd_z := 0.34 * size
	if head_mi:
		head_mi.global_transform = Transform3D(hb, head_world + Vector3(0, 0, fwd_z))
	if hat_mi:
		hat_mi.global_transform = Transform3D(hb, head_world + Vector3(0, 0, fwd_z + 0.01))
	var hf: Transform3D = global_transform * skel.transform * skel.get_bone_global_pose(B_HA_F)
	hand_f_world = hf * Vector3(1, -7, 0)
	var hbk: Transform3D = global_transform * skel.transform * skel.get_bone_global_pose(B_HA_B)
	hand_b_world = hbk * Vector3(1, -7, 0)
	for e in text_mis:
		(e[0] as MeshInstance3D).visible = (flip < 0) == bool(e[1])
	if prop_b_mi:
		var pbasis := yaw * mir * scl
		var pb_n: MeshInstance3D = prop_b_mi if flip > 0 else prop_bm_mi
		var pf_n: MeshInstance3D = prop_f_mi if flip > 0 else prop_fm_mi
		prop_b_mi.visible = show_b and flip > 0
		prop_bm_mi.visible = show_b and flip < 0
		prop_f_mi.visible = show_f and flip > 0
		prop_fm_mi.visible = show_f and flip < 0
		pb_n.global_transform = Transform3D(pbasis, hand_b_world)
		pf_n.global_transform = Transform3D(pbasis, hand_f_world)


func set_look(tint: Color, flash: float, hurt: bool, dim: float) -> void:
	cur_tint = tint
	for m in mats:
		(m as ShaderMaterial).set_shader_parameter("tint", tint)
		(m as ShaderMaterial).set_shader_parameter("dim", dim)
		if m.shader == ToonShader or m.shader == ToonFront:
			(m as ShaderMaterial).set_shader_parameter("flash", flash)
	if head_mat:
		var ht := tint
		if hurt:
			ht = ht * Color(1.0, 0.8, 0.76)
		head_mat.set_shader_parameter("tint", ht)
		head_mat.set_shader_parameter("flash", flash)
		head_mat.set_shader_parameter("dim", dim)


func set_rim(c: Color, amt: float) -> void:
	for m in mats:
		if m.shader == ToonShader or m.shader == ToonFront:
			(m as ShaderMaterial).set_shader_parameter("rim_col", c)
			(m as ShaderMaterial).set_shader_parameter("rim_amt", amt)


func set_light(key_dir: Vector3, key: Color, top: Color, bot: Color) -> void:
	for m in mats:
		if m.shader == ToonShader or m.shader == ToonFront:
			(m as ShaderMaterial).set_shader_parameter("key_dir", key_dir)
			(m as ShaderMaterial).set_shader_parameter("key_col", key)
			(m as ShaderMaterial).set_shader_parameter("amb_top", top)
			(m as ShaderMaterial).set_shader_parameter("amb_bot", bot)


var show_b := true
var show_f := false


func show_prop(back: bool, front: bool) -> void:
	show_b = back
	show_f = front
