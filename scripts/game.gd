extends Node
## Globaler Spielzustand (Autoload "Game"): Charakterdaten, Steuerung, Sound, Szenenwechsel.

const W := 1280.0
const H := 720.0

var characters: Array = []
var faces: Array = []
var portraits: Array = []
var selected := 4
var font: Font
var main: Node = null
var high_score := 0

var _sfx := {}
var _players: Array = []
var _music: AudioStreamPlayer
var _music_name := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = load("res://assets/fonts/Bangers-Regular.ttf")
	if font == null:
		font = ThemeDB.fallback_font
	_load_characters()
	_setup_input()
	for n in ["whoosh", "hit", "hit_heavy", "fall", "jump", "pickup", "select", "confirm", "special"]:
		_sfx[n] = load("res://assets/sfx/%s.wav" % n)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -9.0
	add_child(_music)
	_music.finished.connect(func(): _music.play())


func _load_characters() -> void:
	var txt := FileAccess.get_file_as_string("res://data/characters.json")
	var parsed = JSON.parse_string(txt)
	if parsed == null:
		push_error("characters.json konnte nicht gelesen werden")
		return
	characters = parsed["characters"]
	for c in characters:
		faces.append(load(c["face"]))
		portraits.append(load(c["portrait"]))


func _add_action(action: String, keys: Array, buttons: Array = [], axis := -1, axis_value := 0.0) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.3)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
	for b in buttons:
		var jb := InputEventJoypadButton.new()
		jb.button_index = b
		InputMap.action_add_event(action, jb)
	if axis >= 0:
		var ja := InputEventJoypadMotion.new()
		ja.axis = axis
		ja.axis_value = axis_value
		InputMap.action_add_event(action, ja)


func _setup_input() -> void:
	_add_action("move_left", [KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_add_action("move_right", [KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_add_action("move_up", [KEY_UP, KEY_W], [JOY_BUTTON_DPAD_UP], JOY_AXIS_LEFT_Y, -1.0)
	_add_action("move_down", [KEY_DOWN, KEY_S], [JOY_BUTTON_DPAD_DOWN], JOY_AXIS_LEFT_Y, 1.0)
	_add_action("punch", [KEY_J], [JOY_BUTTON_X])
	_add_action("kick", [KEY_K], [JOY_BUTTON_B])
	_add_action("jump", [KEY_L, KEY_SPACE], [JOY_BUTTON_A])
	_add_action("special", [KEY_U], [JOY_BUTTON_Y])
	_add_action("super", [KEY_I, KEY_O], [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_LEFT_SHOULDER])
	_add_action("confirm", [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J], [JOY_BUTTON_A, JOY_BUTTON_START])
	_add_action("back", [KEY_ESCAPE, KEY_BACKSPACE], [JOY_BUTTON_B, JOY_BUTTON_BACK])
	_add_action("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START])


func play_sfx(sfx_name: String, volume_db := 0.0, pitch := 1.0) -> void:
	if not _sfx.has(sfx_name):
		return
	var player: AudioStreamPlayer = null
	for p in _players:
		if not p.playing:
			player = p
			break
	if player == null:
		player = _players[randi() % _players.size()]
	player.stream = _sfx[sfx_name]
	player.volume_db = volume_db
	player.pitch_scale = pitch * randf_range(0.94, 1.06)
	player.play()


func play_music(music_name: String) -> void:
	if _music_name == music_name and _music.playing:
		return
	_music_name = music_name
	_music.stream = load("res://assets/music/%s.wav" % music_name)
	_music.play()


func goto(screen: String, args := {}) -> void:
	if main:
		main.goto(screen, args)


func color(c: Dictionary, key: String) -> Color:
	return Color.html(str(c.get(key, "#888888")))


## Hilfsfunktion: Text mit dicker Kontur zeichnen (Comic-Look)
func text(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 8, outline_col := Color(0.05, 0.04, 0.12)) -> void:
	if outline > 0:
		ci.draw_string_outline(font, pos, s, align, width, size, outline, outline_col)
	ci.draw_string(font, pos, s, align, width, size, col)
