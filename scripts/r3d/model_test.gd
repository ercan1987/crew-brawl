extends Node3D
## Testbühne: zeigt mehrere 3D-Kämpfer nebeneinander (Aufruf: ?test=model3d&ids=TH,UR,...)

var models: Array = []
var poses := [
	{"lean": 6.0, "fs": 35.0, "fe": 105.0, "bs": 15.0, "be": 115.0, "fh": 12.0, "fk": 20.0, "bh": -14.0, "bk": 20.0, "bob": 0.0, "head": 0.0, "rot": 0.0},
	{"lean": 14.0, "fs": 95.0, "fe": 5.0, "bs": 25.0, "be": 120.0, "fh": 20.0, "fk": 30.0, "bh": -20.0, "bk": 15.0, "bob": 2.0, "head": 0.0, "rot": 0.0},
	{"lean": -10.0, "fs": 60.0, "fe": 90.0, "bs": -20.0, "be": 60.0, "fh": 95.0, "fk": 5.0, "bh": -10.0, "bk": 10.0, "bob": 0.0, "head": -4.0, "rot": 0.0},
	{"lean": 2.0, "fs": 22.0, "fe": 35.0, "bs": -12.0, "be": 30.0, "fh": 8.0, "fk": 6.0, "bh": -8.0, "bk": 6.0, "bob": 0.0, "head": 0.0, "rot": 0.0},
]
var cam: Camera3D
var ids: Array = []
var facing_mix := false
var zoom := 1.0
var pose_i := -1
var atks: Array = []
var fakes: Array = []


func setup(args: Array) -> void:
	for a in args:
		var s := str(a)
		if s.begins_with("--ids="):
			ids = Array(s.substr(6).split(","))
		if s == "--flip":
			facing_mix = true
		if s.begins_with("--zoom="):
			zoom = float(s.substr(7))
		if s.begins_with("--atk="):
			atks = Array(s.substr(6).split(","))
		if s.begins_with("--pose="):
			pose_i = int(s.substr(7))


func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.18, 0.3)
	env.environment = e
	add_child(env)
	cam = Camera3D.new()
	cam.fov = 30.0
	add_child(cam)
	cam.make_current()
	if ids.is_empty():
		ids = ["TH", "UR", "MI", "SD", "MT"]
	var n := ids.size()
	var t0 := Time.get_ticks_usec()
	for i in n:
		var m := CharModel.new()
		add_child(m)
		var d: Dictionary = Game.cdata(Game.char_index(str(ids[i])))
		m.build(d)
		models.append(m)
		if not atks.is_empty():
			var f = load("res://scripts/smash_fighter.gd").new()
			f.setup(Game.char_index(str(ids[i])), {"pct": true})
			f.state = Fighter.S.ATTACK
			f.attack = {"pose": str(atks[i % atks.size()]), "a0": 0.05, "a1": 0.3, "dur": 0.5}
			f.st = 0.15
			fakes.append(f)
	print("MODEL BUILD ms/each=", (Time.get_ticks_usec() - t0) / 1000.0 / n)
	var per := mini(n, 5)
	var rows := int(ceil(n / float(per)))
	var h := maxf(3.4 * rows, 1.7 * per * 0.5625) / zoom
	cam.position = Vector3(0, -6.0 + 1.3 - (rows - 1) * 1.6, (h * 0.5) / tan(deg_to_rad(15.0)))


func _process(_d: float) -> void:
	var n := models.size()
	var t := Time.get_ticks_msec() / 1000.0
	for i in n:
		var m: CharModel = models[i]
		var pi := (i + int(t / 2.0)) % poses.size() if pose_i < 0 else pose_i
		var p: Dictionary = (poses[pi] as Dictionary).duplicate()
		if not fakes.is_empty():
			p = fakes[i]._target_pose()
		if fakes.is_empty():
			p.bob = 3.0 + sin(t * 4.5 + i) * 2.5
		var per := mini(n, 5)
		var col := i % per
		var row := int(i / per)
		var x := (col - (per - 1) * 0.5) * 170.0
		var fc := -1 if (facing_mix and i % 2 == 1) else 1
		m.apply(p, Vector2(x, 600 + row * 320.0), 0.0, true, fc, 1.0, Vector2.ONE)
