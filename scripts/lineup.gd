extends Node2D
## Nur für Tests: alle Kämpfer nebeneinander (Aufruf ?test=lineup, optional &victory)

const FighterScript := preload("res://scripts/fighter.gd")
var t := 0.0


func _ready() -> void:
	var n := Game.characters.size()
	var vic: bool = "--victory" in Game.main._args
	for i in n:
		var f = FighterScript.new()
		f.setup(i, {"preview": true, "scale": 0.62})
		f.position = Vector2(70 + (i % 11) * 114, 225 + (i / 11) * 235)
		f.facing = 1
		if vic:
			f._set_state(Fighter.S.VICTORY)
		add_child(f)


func _process(delta: float) -> void:
	t += delta
	queue_redraw()
	for f in get_children():
		if "--victory" in Game.main._args:
			f.st = 0.0
			f.state = Fighter.S.VICTORY


func _draw() -> void:
	draw_rect(Rect2(0, 0, Game.W, Game.H), Color(0.16, 0.2, 0.42))
	for i in Game.characters.size():
		Game.text(self, Vector2(10 + (i % 11) * 114, 250 + (i / 11) * 235), str(Game.characters[i].short), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 114, 4)
