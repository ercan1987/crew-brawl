extends Node
## Hauptszene: wechselt zwischen Titel, Charakterauswahl und Level.

const SCREENS := {
	"title": "res://scripts/title_screen.gd",
	"select": "res://scripts/select_screen.gd",
	"stage": "res://scripts/stage.gd",
}

var current: Node = null


func _ready() -> void:
	Game.main = self
	var args := OS.get_cmdline_user_args()
	if "--stage" in args:
		goto("stage")
	elif "--select" in args:
		goto("select")
	else:
		goto("title")


func goto(screen: String, args := {}) -> void:
	get_tree().paused = false
	if current:
		current.queue_free()
		current = null
	var scr: GDScript = load(SCREENS[screen])
	current = scr.new()
	if current.has_method("setup"):
		current.setup(args)
	add_child(current)
