class_name Arena3D
extends Node3D
## 3D-Ebene der Kampfmodi: Kamera passend zur 2D-Kamera, Bühne, Kämpfer-Modelle mit Schatten.
## Die 2D-Welt (Effekte, Items, Anzeigen) wird darüber gezeichnet und deckt sich auf der Ebene z = 0.

const S := CharModel.S
const ShadowShader := preload("res://shaders/shadow.gdshader")

var arena
var cam: Camera3D
var env: Environment
var stage3d: Stage3D
var models := {}          # Fighter -> CharModel
var shadows := {}         # Fighter -> MeshInstance3D
var light := {}
var _dim := 0.0
var _gfx := -1
var overlay := false      # Straßen-/Abenteuer-Modus: 3D-Kämpfer über 2D-Hintergrund (eigene Ansicht)
static var cache := {}    # id -> gebautes Modell (für schnellen Neustart wird neu gebaut, Netze bleiben gecacht)


func setup(a) -> void:
	arena = a
	process_priority = 100


func _ready() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.05, 0.1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env
	add_child(we)
	cam = Camera3D.new()
	cam.fov = 30.0
	cam.near = 0.3
	cam.far = 600.0
	add_child(cam)
	cam.make_current()
	if overlay:
		env.background_mode = Environment.BG_CLEAR_COLOR
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		light = {"dir": Vector3(-0.45, 0.8, 0.55), "key": Color(1, 0.95, 0.88), "top": Color(0.62, 0.64, 0.82), "bot": Color(0.36, 0.3, 0.42), "rim": Color(1, 0.75, 0.45)}
	else:
		stage3d = StageWorld.new()
		add_child(stage3d)
		stage3d.build(arena.stage_name, arena.stage)
		light = stage3d.light
		env.background_color = stage3d.sky
		if Game.main and "--s3off" in Game.main._args:
			stage3d.visible = false
		if Game.main and "--s3noglow" in Game.main._args:
			for c in stage3d.get_children():
				if c is GeometryInstance3D and c.material_override and (c.material_override as ShaderMaterial).shader == Stage3D.GlowShader:
					c.visible = false
		if Game.main and "--s3noswarm" in Game.main._args:
			for c in stage3d.get_children():
				if c is MultiMeshInstance3D:
					c.visible = false
	_sync_camera()


func model_for(f) -> CharModel:
	if models.has(f):
		return models[f]
	var m := CharModel.new()
	add_child(m)
	m.build(f.data)
	m.set_light(light.get("dir", Vector3(-0.45, 0.8, 0.55)), light.get("key", Color(1, 0.95, 0.88)), light.get("top", Color(0.62, 0.64, 0.82)), light.get("bot", Color(0.36, 0.3, 0.42)))
	m.set_rim(f.col_accent.lerp(light.get("rim", Color(1, 0.8, 0.5)), 0.5), 0.5)
	models[f] = m
	var sh := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.orientation = PlaneMesh.FACE_Y
	sh.mesh = q
	var sm := ShaderMaterial.new()
	sm.shader = ShadowShader
	sm.set_shader_parameter("ring", f.col_accent)
	sh.material_override = sm
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sh)
	shadows[f] = sh
	f.body3d = true
	return m


func _sync_camera() -> void:
	var c2: Camera2D = arena.cam
	if c2 == null:
		return
	var center: Vector2 = c2.get_screen_center_position()
	var z: float = c2.zoom.y
	var vis_h := 720.0 / z * S
	if overlay:
		cam.size = vis_h
		cam.position = Vector3(center.x * S, -center.y * S, 60.0)
		return
	var dist := vis_h * 0.5 / tan(deg_to_rad(cam.fov * 0.5))
	cam.position = Vector3(center.x * S, -center.y * S, dist)


## Grafikstufe: 3D-Auflösung und Lichteffekte anpassen (schwache Geräte)
func _apply_gfx() -> void:
	_gfx = Game.gfx_level
	var vp := get_viewport()
	if vp and not overlay:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = [0.6, 0.8, 1.0][clampi(_gfx, 0, 2)]
	if stage3d:
		stage3d.swarm_skip = [3, 2, 1][clampi(_gfx, 0, 2)]
		for c in stage3d.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).material_override and ((c as MeshInstance3D).material_override as ShaderMaterial).shader == Stage3D.GlowShader:
				(c as MeshInstance3D).visible = _gfx > 0


func _exit_tree() -> void:
	var vp := get_viewport()
	if vp and not overlay:
		vp.scaling_3d_scale = 1.0


func _process(_delta: float) -> void:
	if Game.gfx_level != _gfx:
		_apply_gfx()
	_sync_camera()
	var alive := {}
	for f in arena.fighters:
		if not is_instance_valid(f):
			continue
		alive[f] = true
		var m := model_for(f)
		_sync_fighter(f, m)
	for f in models.keys():
		if not alive.has(f):
			(models[f] as CharModel).queue_free()
			(shadows[f] as Node).queue_free()
			models.erase(f)
			shadows.erase(f)
	if stage3d:
		var d: float = arena.dim
		if absf(d - _dim) > 0.001:
			_dim = d
			stage3d.set_dim(d)
		stage3d.update(arena.stage)


func _sync_fighter(f, m: CharModel) -> void:
	var vis: bool = f.visible and f.modulate.a > 0.01 and not f.vanished
	m.visible = vis
	var sh: MeshInstance3D = shadows[f]
	if not vis:
		sh.visible = false
		return
	var flip: int = f.facing
	if f.state == Fighter.S.ATTACK and str(f.attack.get("type", "")) == "spin" and f.st > float(f.attack.get("a0", 0.0)) and f.st < float(f.attack.get("a1", 0.0)):
		flip = 1 if int(f.st / 0.06) % 2 == 0 else -1
	var feet: Vector2 = f.position + f._lag_offset()
	if overlay:
		m.zoff = (f.position.y - 400.0) * S * 0.6
		f.z_index = 6
	m.head_squash = f.face_squash() if Game.gfx_level > 0 else Vector2.ONE
	m.apply(f.pose, feet, f.z, f.on_floor, f.facing, f.size_scale, f.sq, flip)
	var flash := 0.32 if f.flash_t > 0.0 else 0.0
	m.set_look(Color(1, 1, 1, f.modulate.a), flash, f._hurt_face(), 0.0)
	var show_prop: bool = f.prop != "" and f.held_item == null and f.state in [Fighter.S.IDLE, Fighter.S.WALK, Fighter.S.VICTORY, Fighter.S.BLOCK]
	var front_prop: bool = f.prop != "" and f.state == Fighter.S.ATTACK and f.attack.get("prop_hit", false)
	m.show_prop(show_prop, front_prop)
	f.hand3d = Vector2(m.hand_f_world.x / S, -m.hand_f_world.y / S)
	f.head3d = Vector2(m.head_world.x / S, -m.head_world.y / S)
	f.head3d_roll = m.head_roll
	sh.visible = f.shadow_on and f.state != Fighter.S.FALLING
	if sh.visible:
		var sh_scale := clampf(1.0 - (f.z - f.shadow_z) / 500.0, 0.4, 1.0)
		var w: float = 1.08 * f.size_scale * sh_scale * f.b_w
		sh.global_transform = Transform3D(Basis.from_scale(Vector3(w, 1, w * 0.62)), Vector3(f.position.x * S, -(f.position.y - f.shadow_z) * S + 0.012, m.zoff))
		if overlay:
			# Ortho-Ansicht von vorn: Schatten leicht zur Kamera kippen, damit er sichtbar bleibt
			sh.global_transform = Transform3D(Basis(Vector3.RIGHT, 1.25) * Basis.from_scale(Vector3(w, 1, w * 0.62)), Vector3(f.position.x * S, -(f.position.y - f.shadow_z) * S, m.zoff - 0.4))
