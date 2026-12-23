extends Node
## Hauptszene: wechselt zwischen Titel, Menü, Charakterwahl, VS-Bildschirm und Arena.

const SCREENS := {
	"title": "res://scripts/title_screen.gd",
	"menu": "res://scripts/menu.gd",
	"select": "res://scripts/char_select.gd",
	"vs": "res://scripts/vs_screen.gd",
	"stage": "res://scripts/stage_select.gd",
	"arena": "res://scripts/arena.gd",
	"online": "res://scripts/online_menu.gd",
	"lineup": "res://scripts/lineup.gd",
	"adventure": "res://scripts/adventure.gd",
}

var current: Node = null
var _args: Array = []


func _ready() -> void:
	Game.main = self
	var args := Array(OS.get_cmdline_user_args())
	if OS.has_feature("web"):
		var q = JavaScriptBridge.eval("location.search", true)
		if q is String:
			for part in String(q).trim_prefix("?").split("&"):
				if part.begins_with("test="):
					args.append("--" + part.substr(5))
				elif part != "":
					args.append("--" + part)
	_args = args
	if "--perf" in args:
		_start_perf()
	# Testmodi: --brawl8, --arcade, --street, --training (nur für automatische Tests)
	if "--select" in args:
		Game.match = {"mode": "brawl", "players": [], "stage": "studio"}
		goto("select")
		return
	if "--gfxhigh" in args:
		Game.settings.gfx = "high"
		Game.apply_gfx()
	if "--stagesel" in args:
		Game.match = {"mode": "brawl", "players": [{"char": 0, "cpu": true, "level": 3, "team": 0}, {"char": 5, "cpu": true, "level": 3, "team": 1}], "stage": "studio"}
		goto("stage")
		return
	if "--model3d" in args:
		var mt = load("res://scripts/r3d/model_test.gd").new()
		mt.setup(args)
		add_child(mt)
		return
	if "--menu" in args:
		goto("menu")
		return
	if "--records" in args:
		Game.stats = {"matches": 0, "chars": {}}
		for i in 12:
			for k in 3 + i % 5:
				Game.record_fight(str(Game.characters[(i * 7) % Game.characters.size()].id), k % 2 == 0, k)
			Game.stats.matches += 3
		goto("menu")
		current.in_records = true
		return
	if "--advmap" in args:
		goto("adventure")
		return
	if "--lineup" in args:
		goto("lineup")
		return
	if "--online" in args:
		goto("online")
		return
	for a in args:
		if a.begins_with("--adv") and a.length() == 6:
			Game.adventure = {"chapter": int(a.substr(5)) - 1}
			Game.match = {"mode": "adventure", "players": [{"char": 17, "cpu": true, "level": 5}, {"char": 5, "cpu": true, "level": 5}], "stage": "street"}
			if "--story" in args:
				goto("adventure", {"phase": "intro"})
			else:
				goto("arena")
			return
		if a == "--balance":
			_bal_left = int(_args[_args.find("--balance") + 1].trim_prefix("--")) if _args.find("--balance") + 1 < _args.size() else 100
			Game.settings.items = false
			Game.settings.stocks = 2
			Game.settings.time = (60 if "--short" in _args else 90) if not "--long" in _args else 150
			Game.settings.events = false
			next_balance()
			return
		if a == "--tutorial":
			load("res://scripts/menu.gd").start_tutorial()
			return
		if a in ["--brawl8", "--duel", "--arcade", "--street", "--training", "--team", "--koth", "--potato", "--coins", "--boss"]:
			_test_match(a)
			return
	goto("title")


func _test_stage() -> String:
	for st in Game.STAGES:
		if "--" + st in _args:
			return st
	return "studio"


func _test_match(a: String) -> void:
	var n := Game.characters.size()
	var players := []
	match a:
		"--brawl8", "--team":
			var off := -1
			for x in _args:
				if x.begins_with("--off="):
					off = int(x.substr(6))
			for i in 8:
				players.append({"char": ((i * 5) % n) if off < 0 else (off + i) % n, "cpu": true, "level": 3 + i % 3, "team": (i % 2) if a == "--team" else i})
			Game.match = {"mode": "team" if a == "--team" else "brawl", "players": players, "stage": _test_stage()}
		"--duel":
			players = [{"char": 15, "cpu": true, "level": 5, "team": 0}, {"char": 23, "cpu": true, "level": 4, "team": 1}]
			Game.match = {"mode": "brawl", "players": players, "stage": _test_stage()}
		"--koth", "--potato", "--coins", "--boss":
			var cnt := 4 if a == "--boss" else 6
			for i in cnt:
				players.append({"char": (i * 7 + 3) % n, "cpu": true, "level": 3 + i % 3, "team": i})
			Game.match = {"mode": a.substr(2), "players": players, "stage": _test_stage()}
		"--arcade":
			Game.arcade = {"ladder": [3, 8, 12], "round": 0, "wins": 0, "char": 17, "device": "cpu"}
			Game.match = {"mode": "arcade", "players": [{"char": 17, "cpu": true, "level": 5}, {"char": 3, "cpu": true, "level": 3}], "stage": "strasse"}
		"--street":
			Game.match = {"mode": "street", "players": [{"char": 17, "cpu": true, "level": 5}, {"char": 0, "cpu": true, "level": 5}], "stage": "street"}
		"--training":
			Game.match = {"mode": "training", "players": [{"char": 17, "cpu": true, "level": 4}, {"char": 5, "cpu": true, "level": 3}], "stage": "studio"}
	goto("arena")


## Balance-Test: viele CPU-Duelle hintereinander, Ergebnis als "BAL sieger verlierer"
var _bal_left := 0
var _bal_i := 0


func next_balance() -> void:
	if _bal_left <= 0:
		print("BALANCE FERTIG")
		get_tree().quit()
		return
	_bal_left -= 1
	var n := Game.characters.size()
	var a := _bal_i % n
	var b := (a + 1 + randi() % (n - 1)) % n
	if "--odd" in _args:
		a = (_bal_i * 2 + 1) % n
	for x in _args:
		if str(x).begins_with("--ids="):
			var ids: PackedStringArray = str(x).substr(6).split(",")
			a = maxi(0, Game.char_index(ids[_bal_i % ids.size()]))
			b = (a + 1 + randi() % (n - 1)) % n
	_bal_i += 1
	Game.match = {"mode": "brawl", "balance": true, "stage": "studio",
		"players": [{"char": a, "cpu": true, "level": 5, "team": 0}, {"char": b, "cpu": true, "level": 5, "team": 1}]}
	goto("arena")


func goto(screen: String, args := {}) -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	if current:
		current.queue_free()
		current = null
	var scr: GDScript = load(SCREENS[screen])
	current = scr.new()
	if current.has_method("setup"):
		current.setup(args)
	add_child(current)


# ------------------------------------------------------------------ Messung (nur Tests)

var _perf_t := 0.0
var _perf_frames := 0
var _perf_proc := 0.0
var _perf_worst := 0.0
var _perf_on := false


func _start_perf() -> void:
	_perf_on = true


func _process(delta: float) -> void:
	if not _perf_on:
		return
	_perf_t += delta
	_perf_frames += 1
	_perf_proc += Performance.get_monitor(Performance.TIME_PROCESS)
	_perf_worst = maxf(_perf_worst, delta)
	if _perf_t >= 1.0:
		print("PERF fps=%d proc=%.2fms worst=%.1fms draws=%d objs=%d nodes=%d" % [_perf_frames, _perf_proc / _perf_frames * 1000.0, _perf_worst * 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		_perf_t = 0.0
		_perf_frames = 0
		_perf_proc = 0.0
		_perf_worst = 0.0
