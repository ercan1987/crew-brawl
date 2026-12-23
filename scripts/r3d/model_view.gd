class_name ModelView
extends SubViewport
## Kleine 3D-Bühne für Menüs (Charakterwahl): zeigt einen Kämpfer mit seiner Kampfhaltung.

var model: CharModel
var cam: Camera3D
var cur := -1
var fake = null
var want := -1
var outfit := 0
var want_o := 0
var want_t := 0.0
var victory := false
var frame_h := 2.75
var look_y := 1.2
var turn := 0.0


func _init(sz: Vector2i) -> void:
	size = sz
	transparent_bg = true
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	msaa_3d = Viewport.MSAA_DISABLED


func _ready() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = e
	add_child(we)
	cam = Camera3D.new()
	cam.fov = 30.0
	add_child(cam)
	cam.current = true


## Wechsel erst, wenn der Cursor kurz stehen bleibt (Bauen kostet ein paar Millisekunden)
func show_char(i: int, o := 0) -> void:
	if i == want and o == want_o:
		return
	want = i
	want_o = o
	want_t = 0.0 if cur < 0 else 0.12


func _build(i: int) -> void:
	if model:
		model.queue_free()
	model = null
	cur = i
	if i < 0 or i >= Game.characters.size():
		return
	outfit = want_o
	model = CharModel.new()
	add_child(model)
	var dd: Dictionary = Game.cdata(i)
	if outfit > 0:
		dd = dd.duplicate(true)
		dd.outfit = outfit
	model.build(dd)
	model.set_rim(Game.color(Game.characters[i], "accent", "#ffaa33"), 0.6)
	fake = load("res://scripts/fighter.gd").new()
	fake.setup(i, {"preview": true})


func _process(delta: float) -> void:
	if want != cur or want_o != outfit:
		want_t -= delta
		if want_t <= 0.0:
			_build(want)
	if model == null or fake == null:
		return
	fake.state = Fighter.S.VICTORY if victory else Fighter.S.IDLE
	if victory:
		fake.st += delta
	else:
		fake.st = 0.0
	var p: Dictionary = fake._target_pose()
	model.apply(p, Vector2.ZERO, 0.0, true, 1, 1.0, Vector2.ONE)
	if turn != 0.0:
		model.rotate_y(turn)
	var dist := frame_h * 0.5 / tan(deg_to_rad(15.0))
	cam.position = Vector3(0.15, look_y, dist)


func _exit_tree() -> void:
	if fake:
		fake.free()
		fake = null
