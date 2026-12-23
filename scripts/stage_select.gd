extends Node2D
## Arena-Auswahl: 20 Arenen + Zufall, mit live laufender 3D-Vorschau der markierten Arena.

const SmashStageScript := preload("res://scripts/smash_stage.gd")
const COLS := 7
const PREV := Rect2(40, 92, 640, 360)

## Kachelfarben (oben/unten) je Arena
const TINT := {
	"random": [Color(0.35, 0.35, 0.45), Color(0.15, 0.15, 0.22)],
	"studio": [Color(1.0, 0.55, 0.2), Color(0.25, 0.08, 0.35)], "strasse": [Color(0.3, 0.3, 0.6), Color(0.08, 0.06, 0.2)],
	"dach": [Color(1.0, 0.6, 0.35), Color(0.45, 0.25, 0.45)], "rhein": [Color(1.0, 0.65, 0.5), Color(0.35, 0.3, 0.5)],
	"karneval": [Color(0.95, 0.3, 0.35), Color(0.95, 0.8, 0.2)], "server": [Color(0.2, 0.8, 0.9), Color(0.05, 0.1, 0.2)],
	"buero": [Color(0.65, 0.82, 0.98), Color(0.4, 0.45, 0.55)], "rheinturm": [Color(0.98, 0.6, 0.35), Color(0.35, 0.3, 0.6)],
	"kirmes": [Color(0.9, 0.3, 0.6), Color(0.2, 0.1, 0.35)], "ubahn": [Color(0.75, 0.82, 0.78), Color(0.1, 0.25, 0.6)],
	"stadion": [Color(0.3, 0.7, 0.3), Color(0.06, 0.08, 0.2)], "medienhafen": [Color(0.6, 0.78, 0.95), Color(0.2, 0.42, 0.6)],
	"weihnachtsmarkt": [Color(0.9, 0.2, 0.25), Color(0.06, 0.1, 0.25)], "brauerei": [Color(0.85, 0.5, 0.25), Color(0.25, 0.14, 0.06)],
	"flughafen": [Color(0.98, 0.62, 0.4), Color(0.3, 0.35, 0.6)], "japantag": [Color(0.9, 0.2, 0.15), Color(0.05, 0.05, 0.15)],
	"baustelle": [Color(0.95, 0.75, 0.1), Color(0.5, 0.4, 0.3)], "eishalle": [Color(0.9, 0.95, 1.0), Color(0.85, 0.15, 0.2)],
	"retro": [Color(0.38, 0.62, 1.0), Color(0.3, 0.75, 0.25)], "wald": [Color(0.55, 0.78, 0.5), Color(0.3, 0.22, 0.15)],
}

var ids: Array = []
var sel := 0
var t := 0.0
var leaving := false
var view: SubViewport
var world: Node3D
var cam: Camera3D
var env: Environment
var stage3d: StageWorld
var logic = null
var want := ""
var want_t := 0.0
var built := ""
var calm := false


func setup(_args: Dictionary) -> void:
	pass


func _ready() -> void:
	ids = ["random"] + Game.STAGES
	var cur: String = str(Game.settings.get("stage", "random"))
	sel = maxi(0, ids.find(cur))
	calm = bool(Game.settings.get("calm", false))
	view = SubViewport.new()
	view.size = Vector2i(640, 360)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.scaling_3d_scale = 0.8 if int(Game.settings.get("gfx", 2)) < 2 else 1.0
	add_child(view)
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env
	view.add_child(we)
	cam = Camera3D.new()
	cam.fov = 30.0
	cam.near = 0.3
	cam.far = 600.0
	view.add_child(cam)
	cam.current = true
	_want(ids[sel], 0.0)
	Game.announce("arena")


func _want(id: String, delay := 0.3) -> void:
	want = id
	want_t = delay


func _build(id: String) -> void:
	built = id
	if stage3d:
		stage3d.queue_free()
		stage3d = null
	if logic:
		logic.queue_free()
		logic = null
	if id == "random":
		return
	logic = SmashStageScript.new()
	logic.visible = false
	logic.quiet = true
	view.add_child(logic)
	logic.setup(id, 1000.0)
	if calm:
		logic.freeze()
	stage3d = StageWorld.new()
	view.add_child(stage3d)
	stage3d.build(id, logic)
	env.background_color = stage3d.sky
	# Kamera: ganze Bühne samt Ebenen im Bild
	var half: float = logic.half
	var vis_w := half * 2.0 + 500.0
	var vis_h := vis_w * 9.0 / 16.0
	var cy := -600.0 + 250.0
	var dist := vis_h * 0.5 / tan(deg_to_rad(15.0))
	cam.position = Vector3(1000.0 * Stage3D.S, cy * Stage3D.S, dist * Stage3D.S)


func _process(delta: float) -> void:
	t += delta
	if want_t > 0.0:
		want_t -= delta
	elif want != built:
		_build(want)
	if stage3d and logic:
		stage3d.update(logic)
	if leaving:
		queue_redraw()
		return
	var m = Game.menu_ctrl
	if m.nav.x != 0:
		_move(m.nav.x)
	if m.nav.y != 0:
		_move(m.nav.y * COLS)
	if m.alt:
		_toggle_calm()
	if m.accept:
		_choose()
	elif m.back:
		Game.play_sfx("back", -6.0)
		Game.goto("select")
	queue_redraw()


func _move(d: int) -> void:
	sel = wrapi(sel + d, 0, ids.size())
	Game.play_sfx("cursor", -10.0)
	_want(ids[sel])


func _toggle_calm() -> void:
	calm = not calm
	Game.settings.calm = calm
	Game.play_sfx("cursor", -6.0, 1.3)
	built = ""
	_want(ids[sel], 0.05)


func _calm_rect() -> Rect2:
	return Rect2(712, 380, 270, 66)


func _choose() -> void:
	if leaving:
		return
	leaving = true
	var id: String = ids[sel]
	Game.settings.stage = id
	Game.save_settings()
	if id == "random":
		id = Game.STAGES[randi() % Game.STAGES.size()]
	Game.match.stage = id
	Game.match.calm = calm
	Game.play_sfx("gong", -4.0)
	Game.announce("stage_" + id)
	Game.goto("vs")


func _tile(i: int) -> Rect2:
	var w := 170.0
	var h := 70.0
	var x0 := (1280.0 - (COLS * w + (COLS - 1) * 8.0)) * 0.5
	return Rect2(x0 + (i % COLS) * (w + 8.0), 474.0 + int(i / COLS) * (h + 8.0), w, h)


func _unhandled_input(event: InputEvent) -> void:
	if leaving or not ((event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed):
		return
	var p: Vector2 = event.position
	if Rect2(20, 20, 150, 50).has_point(p):
		Game.goto("select")
		return
	if _calm_rect().has_point(p):
		_toggle_calm()
		return
	if _go_rect().has_point(p) or PREV.has_point(p):
		_choose()
		return
	for i in ids.size():
		if _tile(i).has_point(p):
			if i == sel:
				_choose()
			else:
				sel = i
				Game.play_sfx("cursor", -10.0)
				_want(ids[sel], 0.05)
			return


func _go_rect() -> Rect2:
	return Rect2(1000, 380, 240, 66)


func _draw() -> void:
	Game.blue_bg(self, t)
	Game.text(self, Vector2(0, 58), "ARENA WÄHLEN", 44, Color(1, 0.85, 0.25), HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 10)
	Game.rrect(self, Rect2(20, 20, 150, 50), Color(0, 0, 0, 0.45), 10)
	Game.text(self, Vector2(20, 54), "< ZURÜCK", 22, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, 150.0, 5)
	var id: String = ids[sel]
	# Vorschau
	Game.rrect(self, PREV.grow(6), Color(1, 0.85, 0.25), 14)
	var tc: Array = TINT.get(id, TINT.random)
	draw_rect(PREV, (tc[1] as Color))
	if id == "random" or built != id or stage3d == null:
		Game.text(self, PREV.position + Vector2(0, PREV.size.y * 0.5 + 40), "?" if id == "random" else "…", 120, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER, PREV.size.x, 12)
	else:
		draw_texture_rect(view.get_texture(), PREV, false)
	# Infos
	var name: String = Game.STAGE_NAMES.get(id, id)
	Game.text(self, Vector2(710, 150), name.to_upper(), 40, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_LEFT, 540.0, 9)
	var info: String = "Jede Runde eine andere Arena – lass dich überraschen!" if id == "random" else str(Game.STAGE_INFO.get(id, ""))
	Game.text_wrapped(self, Vector2(712, 200), info, 24, Color(0.92, 0.95, 1.0), 520.0, 32.0, 5)
	if id != "random" and logic:
		var moving := 0
		for p in logic.plats:
			if not (p.mv as Dictionary).is_empty():
				moving += 1
		var mtxt := "alle Ebenen stehen still" if calm else "%d bewegen sich" % moving
		Game.text(self, Vector2(712, 320), "%d Ebenen  ·  %s" % [logic.plats.size() + 1, mtxt], 22, Color(1, 0.85, 0.3), HORIZONTAL_ALIGNMENT_LEFT, 520.0, 5)
	var cr := _calm_rect()
	Game.rrect(self, cr, Color(0.2, 0.55, 0.9) if calm else Color(0, 0, 0, 0.45), 14)
	Game.text(self, cr.position + Vector2(0, 30), "EBENEN: " + ("RUHIG" if calm else "BEWEGT"), 24, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, 5)
	Game.text(self, cr.position + Vector2(0, 54), "Q / Y-Taste oder antippen", 15, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, 3)
	var gr := _go_rect()
	var pulse := 0.5 + 0.5 * sin(t * 5.0)
	Game.rrect(self, gr, Color(0.95, 0.35, 0.2).lerp(Color(1, 0.6, 0.2), pulse), 14)
	Game.text(self, gr.position + Vector2(0, 46), "LOS!", 38, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, gr.size.x, 8)
	# Kacheln
	for i in ids.size():
		var r := _tile(i)
		var c: Array = TINT.get(ids[i], TINT.random)
		var on := i == sel
		if on:
			Game.rrect(self, r.grow(5 + 2 * pulse), Color(1, 0.85, 0.25), 12)
		var top: Color = c[0]
		var bot: Color = c[1]
		draw_polygon(PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]), PackedColorArray([top, top, bot, bot]))
		if not on:
			draw_rect(r, Color(0, 0, 0, 0.25))
		var nm: String = "ZUFALL" if ids[i] == "random" else str(Game.STAGE_NAMES.get(ids[i], ids[i])).to_upper()
		Game.text(self, Vector2(r.position.x + 4, r.position.y + r.size.y - 14), nm, 15 if nm.length() < 16 else 12, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8, 5)
		Game.text(self, r.position + Vector2(8, 22), str(i) if i > 0 else "?", 14, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 4)
