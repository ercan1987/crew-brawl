extends RefCounted
## Eingabe für EINEN Spieler (Tastatur links/rechts/solo, Gamepad, Touch oder CPU).
## Puffert Tasten, erkennt Doppeltippen und Tastenkombinationen (Schlag+Tritt = Griff, Spezial+Block = Super).
## Tasten: P Schlag, K Tritt, S Spezial, J Sprung, B Block, G Griff/Werfen, X Super, pause

const BTNS := ["P", "K", "S", "J", "B", "G", "X", "pause"]
const BUFFER := 0.16
const CHORD := 0.07
const DEAD := 0.3

var device := "kb_solo"
var move := Vector2.ZERO
var held := {}
var buf := {}
var dir_just := Vector2i.ZERO      # Richtung frisch gedrückt (für Ausweichen)
# Smash: Analogstick-Schnippen (Smash-Angriff, Dash), C-Stick (rechter Stick) und Tap-Jump
var analog := false                # Eingabe kommt gerade von einem Analogstick
var flick_t := -9.0                # Zeitpunkt des letzten Schnippens
var flick_dir := Vector2i.ZERO
var k_dir := Vector2i.ZERO         # Richtung für die Smash-Taste / den C-Stick
var tap_jump := false
var smash_layout := false          # Smash-Belegung am Gamepad (sonst Beat-'em-up-Belegung)
var _cstick_prev := false
var _hist: Array = []
var double_x := 0                  # Doppeltipp links/rechts in diesem Frame
var cpu_move := Vector2.ZERO
var cpu_held := {}
# Online: Eingaben eines entfernten Spielers (beim Host) bzw. Zähler für gedrückte Tasten (beim Client)
var net_move := Vector2.ZERO
var net_held := {}
var net_press := {}
var press_count := {}
var t := 0.0
var _press_t := {}
var _prev_dir := Vector2i.ZERO
var _tap_t := {-1: -9.0, 1: -9.0}
# Menü-Navigation mit Tastenwiederholung
var nav := Vector2i.ZERO
var _nav_hold := 0.0
var _nav_prev := Vector2i.ZERO
var accept := false
var back := false
var any := false
var _accept_prev := false
var _back_prev := false
var _any_prev := false


static func _k(keys: Array) -> bool:
	for k in keys:
		if Input.is_physical_key_pressed(k):
			return true
	return false


func _pad_vec(j: int) -> Vector2:
	var v := Vector2(Input.get_joy_axis(j, JOY_AXIS_LEFT_X), Input.get_joy_axis(j, JOY_AXIS_LEFT_Y))
	if v.length() < DEAD:
		v = Vector2.ZERO
	if Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_LEFT): v.x = -1
	if Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_RIGHT): v.x = 1
	if Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_UP): v.y = -1
	if Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_DOWN): v.y = 1
	return v.limit_length(1.0)


func _pad_btns(j: int) -> Dictionary:
	## Smash-Belegung (Position wie beim Switch-Controller): rechts = Angriff, unten = Spezial,
	## links/oben = Sprung, R = Schild, L = Greifen, ZL = Final, rechter Stick = Smash
	if not smash_layout:
		return {
			"P": Input.is_joy_button_pressed(j, JOY_BUTTON_X),
			"K": Input.is_joy_button_pressed(j, JOY_BUTTON_B),
			"J": Input.is_joy_button_pressed(j, JOY_BUTTON_A),
			"S": Input.is_joy_button_pressed(j, JOY_BUTTON_Y),
			"B": Input.is_joy_button_pressed(j, JOY_BUTTON_RIGHT_SHOULDER) or Input.get_joy_axis(j, JOY_AXIS_TRIGGER_RIGHT) > 0.5,
			"G": Input.is_joy_button_pressed(j, JOY_BUTTON_LEFT_SHOULDER),
			"X": Input.get_joy_axis(j, JOY_AXIS_TRIGGER_LEFT) > 0.5,
			"pause": Input.is_joy_button_pressed(j, JOY_BUTTON_START),
		}
	return {
		"P": Input.is_joy_button_pressed(j, JOY_BUTTON_B),
		"K": false,
		"J": Input.is_joy_button_pressed(j, JOY_BUTTON_X) or Input.is_joy_button_pressed(j, JOY_BUTTON_Y),
		"S": Input.is_joy_button_pressed(j, JOY_BUTTON_A),
		"B": Input.is_joy_button_pressed(j, JOY_BUTTON_RIGHT_SHOULDER) or Input.get_joy_axis(j, JOY_AXIS_TRIGGER_RIGHT) > 0.5,
		"G": Input.is_joy_button_pressed(j, JOY_BUTTON_LEFT_SHOULDER),
		"X": Input.get_joy_axis(j, JOY_AXIS_TRIGGER_LEFT) > 0.5,
		"pause": Input.is_joy_button_pressed(j, JOY_BUTTON_START),
	}


func _cstick(j: int) -> Vector2:
	if not smash_layout:
		return Vector2.ZERO
	var v := Vector2(Input.get_joy_axis(j, JOY_AXIS_RIGHT_X), Input.get_joy_axis(j, JOY_AXIS_RIGHT_Y))
	return v if v.length() > 0.65 else Vector2.ZERO


func _vec(l: Array, r: Array, u: Array, d: Array) -> Vector2:
	var v := Vector2((1.0 if _k(r) else 0.0) - (1.0 if _k(l) else 0.0), (1.0 if _k(d) else 0.0) - (1.0 if _k(u) else 0.0))
	return v.normalized() if v.length() > 1.0 else v


func _read() -> Array:
	var m := Vector2.ZERO
	var h := {}
	var cs := Vector2.ZERO
	if device != "net":
		analog = false
	match device:
		"kb_solo":
			m = _vec([KEY_A, KEY_LEFT], [KEY_D, KEY_RIGHT], [KEY_W, KEY_UP], [KEY_S, KEY_DOWN])
			h = {"P": _k([KEY_J]), "K": _k([KEY_K]), "J": _k([KEY_L, KEY_SPACE]), "S": _k([KEY_U]),
				"B": _k([KEY_I, KEY_SHIFT]), "G": _k([KEY_O]), "X": _k([KEY_P]), "pause": _k([KEY_ESCAPE, KEY_ENTER])}
		"kb1":
			m = _vec([KEY_A], [KEY_D], [KEY_W], [KEY_S])
			h = {"P": _k([KEY_F]), "K": _k([KEY_G]), "J": _k([KEY_SPACE]), "S": _k([KEY_H]),
				"B": _k([KEY_R]), "G": _k([KEY_T]), "X": _k([KEY_V]), "pause": _k([KEY_ESCAPE])}
		"kb2":
			m = _vec([KEY_LEFT], [KEY_RIGHT], [KEY_UP], [KEY_DOWN])
			h = {"P": _k([KEY_J, KEY_KP_1]), "K": _k([KEY_K, KEY_KP_2]), "J": _k([KEY_L, KEY_KP_0]), "S": _k([KEY_U, KEY_KP_3]),
				"B": _k([KEY_I, KEY_KP_4]), "G": _k([KEY_O, KEY_KP_5]), "X": _k([KEY_P, KEY_KP_6]), "pause": _k([KEY_ENTER, KEY_KP_ENTER])}
		"touch":
			var ts: Dictionary = Game.touch_state
			m = ts.move
			for b in BTNS:
				h[b] = ts.get(b, false)
		"cpu":
			m = cpu_move
			h = cpu_held.duplicate()
		"net":
			m = net_move
			h = net_held.duplicate()
		"local":
			# Online: Tastatur, alle Gamepads und Touch zusammen
			m = _vec([KEY_A, KEY_LEFT], [KEY_D, KEY_RIGHT], [KEY_W, KEY_UP], [KEY_S, KEY_DOWN])
			h = {"P": _k([KEY_J, KEY_F]), "K": _k([KEY_K, KEY_G]), "J": _k([KEY_L, KEY_SPACE]), "S": _k([KEY_U, KEY_H]),
				"B": _k([KEY_I, KEY_SHIFT, KEY_R]), "G": _k([KEY_O, KEY_T]), "X": _k([KEY_P, KEY_V]), "pause": _k([KEY_ESCAPE])}
			for j in Input.get_connected_joypads():
				var pv := _pad_vec(j)
				if pv.length() > m.length():
					m = pv
					analog = true
				var cv := _cstick(j)
				if cv != Vector2.ZERO:
					cs = cv
				var pb := _pad_btns(j)
				for b in pb:
					if pb[b]:
						h[b] = true
			var ts: Dictionary = Game.touch_state
			if ts.move.length() > m.length():
				m = ts.move
			for b in BTNS:
				if ts.get(b, false) == true:
					h[b] = true
		_:
			if device.begins_with("pad:"):
				var j := int(device.substr(4))
				m = _pad_vec(j)
				h = _pad_btns(j)
				cs = _cstick(j)
				analog = true
	return [m, h, cs]


func poll(delta: float) -> void:
	t += delta
	if device == "menu":
		_poll_menu(delta)
		return
	var r := _read()
	move = r[0]
	var h: Dictionary = r[1]
	var cs: Vector2 = r[2]
	# C-Stick: wie Smash-Taste mit Richtung
	if cs != Vector2.ZERO and not _cstick_prev:
		k_dir = Vector2i(int(signf(cs.x)), 0) if absf(cs.x) >= absf(cs.y) else Vector2i(0, int(signf(cs.y)))
		buf["K"] = BUFFER
		_press_t["K"] = t
	_cstick_prev = cs != Vector2.ZERO
	if h.get("K", false) and not held.get("K", false):
		k_dir = Vector2i.ZERO
	# Analogstick schnell durchgedrückt = Schnippen (Smash-Angriff / Dash / Tap-Jump)
	_hist.push_back(move)
	if _hist.size() > 4:
		_hist.pop_front()
	if analog and move.length() > 0.8 and _hist[0].length() < 0.35:
		var fd := Vector2i(int(signf(move.x)), 0) if absf(move.x) >= absf(move.y) else Vector2i(0, int(signf(move.y)))
		if fd != flick_dir or t - flick_t > 0.12:
			flick_t = t
			flick_dir = fd
			if fd.y < 0 and tap_jump:
				buf["J"] = BUFFER
				_press_t["J"] = t
	for b in BTNS:
		var now: bool = h.get(b, false)
		if now and not held.get(b, false):
			buf[b] = BUFFER
			_press_t[b] = t
			press_count[b] = (int(press_count.get(b, 0)) + 1) % 256
		elif buf.has(b):
			buf[b] -= delta
		held[b] = now
	# Online: Tastendrücke, die zwischen zwei Paketen passiert sind
	if device == "net":
		for b in net_press:
			if net_press[b] > 0:
				buf[b] = BUFFER
				_press_t[b] = t
		net_press.clear()
	# Kombinationen
	if buf.get("P", 0.0) > 0.0 and buf.get("K", 0.0) > 0.0 and absf(_press_t.get("P", -9.0) - _press_t.get("K", -9.0)) < CHORD:
		buf["P"] = 0.0
		buf["K"] = 0.0
		buf["G"] = BUFFER
	if buf.get("S", 0.0) > 0.0 and (held.get("B", false) or buf.get("B", 0.0) > 0.0):
		buf["S"] = 0.0
		buf["X"] = BUFFER
	# Richtungen / Doppeltippen
	var d := Vector2i(int(signf(move.x)) if absf(move.x) > 0.5 else 0, int(signf(move.y)) if absf(move.y) > 0.5 else 0)
	dir_just = Vector2i(d.x if d.x != _prev_dir.x else 0, d.y if d.y != _prev_dir.y else 0)
	double_x = 0
	if dir_just.x != 0:
		if t - _tap_t[dir_just.x] < 0.28:
			double_x = dir_just.x
		_tap_t[dir_just.x] = t
	_prev_dir = d


## Wurde der Stick gerade (innerhalb window Sekunden) geschnippt?
func flicked(window := 0.09) -> bool:
	return analog and t - flick_t <= window


func take(b: String) -> bool:
	if buf.get(b, 0.0) > 0.0:
		buf[b] = 0.0
		return true
	return false


func peek(b: String) -> bool:
	return buf.get(b, 0.0) > 0.0


func is_held(b: String) -> bool:
	return held.get(b, false)


func clear() -> void:
	buf.clear()
	cpu_held.clear()
	cpu_move = Vector2.ZERO


## Für die CPU: Taste für einen Frame drücken
func cpu_press(b: String) -> void:
	buf[b] = BUFFER


# ------------------------------------------------------------------ Menü (alle Geräte zusammen)

func _poll_menu(delta: float) -> void:
	var v := Vector2((1.0 if _k([KEY_RIGHT, KEY_D]) else 0.0) - (1.0 if _k([KEY_LEFT, KEY_A]) else 0.0),
		(1.0 if _k([KEY_DOWN, KEY_S]) else 0.0) - (1.0 if _k([KEY_UP, KEY_W]) else 0.0))
	var acc := _k([KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J, KEY_F])
	var bk := _k([KEY_ESCAPE, KEY_BACKSPACE, KEY_K, KEY_G])
	var anyk := acc
	for j in Input.get_connected_joypads():
		var pv := _pad_vec(j)
		if pv.length() > 0.5:
			v = pv
		if Input.is_joy_button_pressed(j, JOY_BUTTON_A) or Input.is_joy_button_pressed(j, JOY_BUTTON_START):
			acc = true
		if Input.is_joy_button_pressed(j, JOY_BUTTON_B) or Input.is_joy_button_pressed(j, JOY_BUTTON_BACK):
			bk = true
	var d := Vector2i(int(signf(v.x)) if absf(v.x) > 0.5 else 0, int(signf(v.y)) if absf(v.y) > 0.5 else 0)
	nav = Vector2i.ZERO
	if d != _nav_prev:
		nav = d
		_nav_hold = 0.0
	elif d != Vector2i.ZERO:
		_nav_hold += delta
		if _nav_hold > 0.35:
			_nav_hold -= 0.09
			nav = d
	_nav_prev = d
	accept = acc and not _accept_prev
	back = bk and not _back_prev
	any = anyk and not _any_prev
	_accept_prev = acc
	_back_prev = bk
	_any_prev = anyk
