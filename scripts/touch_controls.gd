extends CanvasLayer
## Touch-Steuerung (Handy/Tablet): schwebender Joystick links, 6 Knöpfe rechts + Super + Pause.
## Schreibt in Game.touch_state; der Spieler mit Gerät "touch" liest das aus.

const BUTTONS := [
	{"b": "P", "label": "SCHLAG", "pos": Vector2(1060, 610), "r": 58.0, "col": Color(1, 0.55, 0.15)},
	{"b": "K", "label": "TRITT", "pos": Vector2(1190, 530), "r": 54.0, "col": Color(0.3, 0.75, 1)},
	{"b": "J", "label": "SPRUNG", "pos": Vector2(1195, 660), "r": 48.0, "col": Color(0.45, 0.9, 0.4)},
	{"b": "S", "label": "SPEZIAL", "pos": Vector2(935, 655), "r": 48.0, "col": Color(1, 0.85, 0.2)},
	{"b": "B", "label": "BLOCK", "pos": Vector2(1070, 470), "r": 44.0, "col": Color(0.7, 0.7, 0.8)},
	{"b": "G", "label": "GRIFF", "pos": Vector2(945, 530), "r": 42.0, "col": Color(0.95, 0.45, 0.6)},
	{"b": "X", "label": "SUPER", "pos": Vector2(1200, 400), "r": 40.0, "col": Color(1, 0.4, 0.95)},
	{"b": "pause", "label": "II", "pos": Vector2(46, 134), "r": 30.0, "col": Color(1, 1, 1)},
]
## Einfache Belegung: 4 große Knöpfe im Bogen um den Daumen + Super, wenn die Leiste voll ist
const BUTTONS_SIMPLE := [
	{"b": "P", "label": "ANGRIFF", "pos": Vector2(1075, 600), "r": 66.0, "col": Color(1, 0.55, 0.15)},
	{"b": "J", "label": "SPRUNG", "pos": Vector2(1200, 500), "r": 56.0, "col": Color(0.45, 0.9, 0.4)},
	{"b": "S", "label": "SPEZIAL", "pos": Vector2(935, 655), "r": 54.0, "col": Color(1, 0.85, 0.2)},
	{"b": "B", "label": "SCHILD", "pos": Vector2(1200, 650), "r": 46.0, "col": Color(0.6, 0.75, 1.0)},
	{"b": "X", "label": "SUPER", "pos": Vector2(1060, 440), "r": 44.0, "col": Color(1, 0.4, 0.95)},
	{"b": "pause", "label": "II", "pos": Vector2(46, 134), "r": 30.0, "col": Color(1, 1, 1)},
]
const STICK_R := 90.0
var buttons: Array = BUTTONS

var arena = null
var canvas: Node2D
var stick_finger := -1
var stick_origin := Vector2(190, 560)
var stick_pos := Vector2(190, 560)
var fingers := {}
var last_tap := Vector2.ZERO
var _tapped := false
var active := false


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	active = DisplayServer.is_touchscreen_available() and _has_touch_player()
	if Game.settings.get("controls", "simple") == "simple":
		buttons = BUTTONS_SIMPLE
	visible = active
	canvas = Node2D.new()
	add_child(canvas)
	canvas.draw.connect(_on_draw)


func _has_touch_player() -> bool:
	for p in Game.match.get("players", []):
		if p.get("device", "") == "touch":
			return true
	return false


func consume_tap() -> bool:
	var t := _tapped
	_tapped = false
	return t


func _input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		last_tap = event.position
		_tapped = true
	if not active:
		return
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	var pos: Vector2 = event.position
	var id: int = event.index
	if event is InputEventScreenTouch:
		if event.pressed:
			if arena and arena.overlay != "":
				return
			for b in buttons:
				if pos.distance_to(b.pos) < b.r * 1.3:
					fingers[id] = b.b
					Game.touch_state[b.b] = true
					get_viewport().set_input_as_handled()
					return
			if pos.x < Game.W * 0.5 and stick_finger == -1:
				stick_finger = id
				stick_origin = pos
				stick_pos = pos
				get_viewport().set_input_as_handled()
		else:
			if fingers.has(id):
				if fingers[id] != "pause":
					Game.touch_state[fingers[id]] = false
				fingers.erase(id)
			if id == stick_finger:
				stick_finger = -1
				stick_origin = Vector2(190, 560)
				stick_pos = stick_origin
				Game.touch_state.move = Vector2.ZERO
	elif event is InputEventScreenDrag and id == stick_finger:
		var d := pos - stick_origin
		if d.length() > STICK_R:
			stick_origin += d.normalized() * (d.length() - STICK_R)  # Joystick wandert mit
			d = d.normalized() * STICK_R
		stick_pos = stick_origin + d
		var v := d / STICK_R
		Game.touch_state.move = v if v.length() > 0.2 else Vector2.ZERO


func release_all() -> void:
	for k in Game.touch_state.keys():
		Game.touch_state[k] = Vector2.ZERO if k == "move" else false
	fingers.clear()
	stick_finger = -1


func _process(_d: float) -> void:
	if active:
		canvas.queue_redraw()


func _on_draw() -> void:
	if arena and arena.overlay != "":
		return
	FD.circle(canvas, stick_origin, STICK_R, Color(1, 1, 1, 0.1))
	FD.arc(canvas, stick_origin, STICK_R, 0, TAU, 40, Color(1, 1, 1, 0.35), 3)
	FD.circle(canvas, stick_pos, 38, Color(1, 1, 1, 0.4))
	var p1 = null
	if arena:
		for f in arena.fighters:
			if is_instance_valid(f) and f.ctrl and f.ctrl.device == "touch":
				p1 = f
	for b in buttons:
		var on: bool = Game.touch_state.get(b.b, false) == true
		var c: Color = b.col
		c.a = 0.75 if on else 0.35
		if b.b == "X":
			var ready: bool = p1 != null and p1.meter >= 100.0
			c.a = (0.9 if int(Time.get_ticks_msec() / 150) % 2 == 0 else 0.6) if ready else 0.12
		FD.circle(canvas, b.pos, b.r, c)
		FD.arc(canvas, b.pos, b.r, 0, TAU, 32, Color(1, 1, 1, 0.6), 3)
		var lab: String = b.label
		if arena and arena.smash and buttons == BUTTONS:
			lab = {"P": "ANGRIFF", "K": "SMASH", "B": "SCHILD", "X": "FINAL"}.get(b.b, b.label)
		var fs := 20 if lab.length() > 2 else 30
		canvas.draw_string(Game.font, b.pos + Vector2(-b.r, fs * 0.35), lab, HORIZONTAL_ALIGNMENT_CENTER, b.r * 2.0, fs, Color(1, 1, 1, 0.95))
