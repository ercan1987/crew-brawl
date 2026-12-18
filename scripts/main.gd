extends Node
## Hauptszene: wechselt zwischen Titel, Menü, Charakterwahl, VS-Bildschirm und Arena.

const SCREENS := {
	"title": "res://scripts/title_screen.gd",
	"menu": "res://scripts/menu.gd",
	"select": "res://scripts/char_select.gd",
	"vs": "res://scripts/vs_screen.gd",
	"arena": "res://scripts/arena.gd",
	"online": "res://scripts/online_menu.gd",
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
	# Testmodi: --brawl8, --arcade, --street, --training (nur für automatische Tests)
	if "--online" in args:
		goto("online")
		return
	for a in args:
		if a in ["--brawl8", "--arcade", "--street", "--training", "--team"]:
			_test_match(a)
			return
	goto("title")


func _test_match(a: String) -> void:
	var n := Game.characters.size()
	var players := []
	match a:
		"--brawl8", "--team":
			for i in 8:
				players.append({"char": (i * 5) % n, "cpu": true, "level": 3 + i % 3, "team": (i % 2) if a == "--team" else i})
			Game.match = {"mode": "team" if a == "--team" else "brawl", "players": players, "stage": "dach" if "--dach" in _args else ("strasse" if "--strasse" in _args else "studio")}
		"--arcade":
			Game.arcade = {"ladder": [3, 8, 12], "round": 0, "wins": 0, "char": 17, "device": "cpu"}
			Game.match = {"mode": "arcade", "players": [{"char": 17, "cpu": true, "level": 5}, {"char": 3, "cpu": true, "level": 3}], "stage": "strasse"}
		"--street":
			Game.match = {"mode": "street", "players": [{"char": 17, "cpu": true, "level": 5}, {"char": 0, "cpu": true, "level": 5}], "stage": "street"}
		"--training":
			Game.match = {"mode": "training", "players": [{"char": 17, "cpu": true, "level": 4}, {"char": 5, "cpu": true, "level": 3}], "stage": "studio"}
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
