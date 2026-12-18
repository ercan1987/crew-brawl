extends CanvasLayer
## Bildschirm-Steuerung für Handy/Tablet: Joystick links, Knöpfe rechts.

const BUTTONS := [
	{"action": "punch", "label": "SCHLAG", "pos": Vector2(1050, 600), "r": 62.0, "col": Color(1, 0.55, 0.15)},
	{"action": "kick", "label": "TRITT", "pos": Vector2(1185, 515), "r": 56.0, "col": Color(0.3, 0.75, 1)},
	{"action": "jump", "label": "SPRUNG", "pos": Vector2(1185, 655), "r": 50.0, "col": Color(0.45, 0.9, 0.4)},
	{"action": "special", "label": "SPEZIAL", "pos": Vector2(915, 650), "r": 48.0, "col": Color(1, 0.85, 0.2)},
	{"action": "super", "label": "SUPER", "pos": Vector2(930, 525), "r": 44.0, "col": Color(1, 0.4, 0.9)},
	{"action": "pause", "label": "II", "pos": Vector2(640, 40), "r": 30.0, "col": Color(1, 1, 1)},
]
const STICK_R := 90.0

var canvas: Node2D
var stage = null
var stick_finger := -1
var stick_origin := Vector2(190, 560)
var stick_pos := Vector2(190, 560)
var button_fingers := {}  # finger -> action


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = DisplayServer.is_touchscreen_available()
	canvas = Node2D.new()
	add_child(canvas)
	canvas.draw.connect(_on_draw)


func _input(event: InputEvent) -> void:
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	if not visible:
		visible = true
	var pos: Vector2 = event.position
	var idx: int = event.index
	if event is InputEventScreenTouch:
		if event.pressed:
			for b in BUTTONS:
				if pos.distance_to(b.pos) < b.r * 1.35:
					button_fingers[idx] = b.action
					Input.action_press(b.action)
					get_viewport().set_input_as_handled()
					canvas.queue_redraw()
					return
			if pos.x < Game.W * 0.5 and stick_finger == -1:
				stick_finger = idx
				stick_origin = pos
				stick_pos = pos
				get_viewport().set_input_as_handled()
		else:
			if button_fingers.has(idx):
				Input.action_release(button_fingers[idx])
				button_fingers.erase(idx)
			if idx == stick_finger:
				stick_finger = -1
				stick_origin = Vector2(190, 560)
				stick_pos = stick_origin
				_apply_stick(Vector2.ZERO)
		canvas.queue_redraw()
	elif event is InputEventScreenDrag and idx == stick_finger:
		var d := pos - stick_origin
		if d.length() > STICK_R:
			d = d.normalized() * STICK_R
		stick_pos = stick_origin + d
		_apply_stick(d / STICK_R)
		canvas.queue_redraw()


func _process(_delta: float) -> void:
	if visible:
		canvas.queue_redraw()


func _apply_stick(v: Vector2) -> void:
	var dead := 0.22
	_axis("move_right", v.x, dead)
	_axis("move_left", -v.x, dead)
	_axis("move_down", v.y, dead)
	_axis("move_up", -v.y, dead)


func _axis(action: String, val: float, dead: float) -> void:
	if val > dead:
		Input.action_press(action, clampf(val, 0.0, 1.0))
	else:
		Input.action_release(action)


func release_all() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down", "punch", "kick", "jump", "special", "super", "pause"]:
		Input.action_release(a)
	button_fingers.clear()
	stick_finger = -1


func _on_draw() -> void:
	canvas.draw_circle(stick_origin, STICK_R, Color(1, 1, 1, 0.12))
	canvas.draw_arc(stick_origin, STICK_R, 0, TAU, 40, Color(1, 1, 1, 0.35), 3)
	canvas.draw_circle(stick_pos, 38, Color(1, 1, 1, 0.4))
	for b in BUTTONS:
		var pressed: bool = b.action in button_fingers.values()
		var c: Color = b.col
		c.a = 0.75 if pressed else 0.38
		if b.action == "super":
			var ready: bool = stage != null and stage.player != null and stage.player.meter >= 100.0
			c.a = (0.85 if int(Time.get_ticks_msec() / 150) % 2 == 0 else 0.55) if ready else 0.15
		canvas.draw_circle(b.pos, b.r, c)
		canvas.draw_arc(b.pos, b.r, 0, TAU, 36, Color(1, 1, 1, 0.6), 3)
		var fs := 22 if b.label.length() > 2 else 30
		canvas.draw_string(Game.font, b.pos + Vector2(-b.r, fs * 0.35), b.label, HORIZONTAL_ALIGNMENT_CENTER, b.r * 2.0, fs, Color(1, 1, 1, 0.95))
