extends Node
## Globaler Zustand (Autoload "Game"): Kader, Einstellungen, Eingabegeräte, Sound, Szenenwechsel.

const W := 1280.0
const H := 720.0
const Controls := preload("res://scripts/controls.gd")

var characters: Array = []
var heads: Array = []
var busts: Array = []
var portraits: Array = []   # quadratische Porträts für Auswahl/HUD
## Gegner für den Abenteuer-Modus (nicht auswählbar). Index ab MOB_BASE.
const MOB_BASE := 1000
var mobs: Array = []
var mob_heads: Array = []
var mob_busts: Array = []
var font: Font
var main: Node = null
var high_score := 0

const MODE_NAMES := {"brawl": "Brawl", "team": "Team-Brawl", "koth": "King of the Hill", "potato": "Heisse Kartoffel",
	"coins": "Münzjagd", "boss": "Chef-Kampf", "arcade": "Arcade", "street": "Straßen-Modus", "training": "Training", "adventure": "Abenteuer"}

## Einstellungen (im Menü änderbar)
var settings := {
	"stocks": 3,
	"time": 0,          # 0 = unbegrenzt, sonst Sekunden
	"items": true,
	"cpu_level": 3,     # 1..5
	"stage": "random",
	"rumble": true,
	"rules": "percent",  # percent (Smash) oder hp (Lebensbalken)
	"events": true,      # Arena-Ereignisse
}

## Aktuelles Match: wird von Auswahl -> VS -> Arena weitergereicht
var match := {
	"mode": "brawl",    # brawl, team, arcade, street, training
	"players": [],      # [{device, char, team, cpu, level}]
	"stage": "studio",
}
var arcade := {"ladder": [], "round": 0, "wins": 0}
var adventure := {"chapter": 0}

var touch_state := {"move": Vector2.ZERO, "P": false, "K": false, "S": false, "J": false, "B": false, "G": false, "pause": false}
var menu_ctrl
var sfx_hook := Callable()   # Online: Host schickt Sounds an die Clients

var _sfx := {}
var _players: Array = []
var _music: AudioStreamPlayer
var _music_name := ""

const SFX_NAMES := ["whoosh", "hit", "hit_heavy", "fall", "jump", "pickup", "select", "confirm", "special",
	"block", "parry", "grab", "throw", "explode", "ko", "gong", "zap", "beam", "counter", "move", "item", "flash"]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = load("res://assets/fonts/Bangers-Regular.ttf")
	if font == null:
		font = ThemeDB.fallback_font
	_load_characters()
	for n in SFX_NAMES:
		_sfx[n] = load("res://assets/sfx/%s.wav" % n)
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.volume_db = -10.0
	add_child(_music)
	_music.finished.connect(func(): _music.play())
	menu_ctrl = Controls.new()
	menu_ctrl.device = "menu"


func _process(delta: float) -> void:
	menu_ctrl.poll(delta)


func _load_characters() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/characters.json"))
	if parsed == null:
		push_error("characters.json konnte nicht gelesen werden")
		return
	characters = parsed["characters"]
	for c in characters:
		heads.append(load(c["head"]))
		busts.append(load(c["bust"]))
		var pp := "res://assets/portraits/%s.png" % c["id"]
		portraits.append(load(pp) if ResourceLoader.exists(pp) else busts[-1])
	var pm = JSON.parse_string(FileAccess.get_file_as_string("res://data/mobs.json"))
	if pm != null:
		mobs = pm["mobs"]
		for c in mobs:
			mob_heads.append(load(c["head"]))
			mob_busts.append(load(c["bust"]))


func cdata(i: int) -> Dictionary:
	return mobs[i - MOB_BASE] if i >= MOB_BASE else characters[i]


func chead(i: int) -> Texture2D:
	return mob_heads[i - MOB_BASE] if i >= MOB_BASE else heads[i]


func cportrait(i: int) -> Texture2D:
	return mob_busts[i - MOB_BASE] if i >= MOB_BASE else portraits[i]


## Bild mit Seitenverhältnis in ein Rechteck zeichnen (zentriert, ohne Verzerrung)
func draw_fit(ci: CanvasItem, tex: Texture2D, r: Rect2, cover := false, mod := Color.WHITE) -> void:
	if tex == null:
		return
	var ts := tex.get_size()
	var sc := minf(r.size.x / ts.x, r.size.y / ts.y) if not cover else maxf(r.size.x / ts.x, r.size.y / ts.y)
	if not cover:
		var sz := ts * sc
		ci.draw_texture_rect(tex, Rect2(r.position + (r.size - sz) * Vector2(0.5, 1.0), sz), false, mod)
	else:
		var src_sz := r.size / sc
		var src := Rect2((ts.x - src_sz.x) * 0.5, 0.0, src_sz.x, src_sz.y)
		ci.draw_texture_rect_region(tex, r, src, mod)


func cbust(i: int) -> Texture2D:
	return mob_busts[i - MOB_BASE] if i >= MOB_BASE else busts[i]


func mob_index(id: String) -> int:
	for k in mobs.size():
		if mobs[k].id == id:
			return MOB_BASE + k
	return 0


func char_index(id: String) -> int:
	for k in characters.size():
		if characters[k].id == id:
			return k
	return 0


## Liste der Eingabegeräte, die gerade benutzt werden können
func available_devices() -> Array:
	var d := ["kb1", "kb2"]
	for j in Input.get_connected_joypads():
		d.append("pad:%d" % j)
	if DisplayServer.is_touchscreen_available():
		d.append("touch")
	return d


func device_label(dev: String) -> String:
	if dev == "kb_solo":
		return "Tastatur"
	if dev == "kb1":
		return "Tastatur links"
	if dev == "kb2":
		return "Tastatur rechts"
	if dev == "touch":
		return "Touch"
	if dev.begins_with("pad:"):
		return "Gamepad %d" % (int(dev.substr(4)) + 1)
	return "CPU"


func play_sfx(sfx_name: String, volume_db := 0.0, pitch := 1.0) -> void:
	if sfx_hook.is_valid():
		sfx_hook.call(sfx_name, volume_db, pitch)
	if not _sfx.has(sfx_name) or _sfx[sfx_name] == null:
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
	player.pitch_scale = pitch * randf_range(0.95, 1.05)
	player.play()


func play_music(music_name: String) -> void:
	if _music_name == music_name and _music.playing:
		return
	_music_name = music_name
	_music.stream = load("res://assets/music/%s.wav" % music_name)
	_music.play()


func rumble(dev: String, weak: float, strong: float, dur: float) -> void:
	if settings.rumble and dev.begins_with("pad:"):
		Input.start_joy_vibration(int(dev.substr(4)), weak, strong, dur)


func goto(screen: String, args := {}) -> void:
	if main:
		main.goto(screen, args)


func color(c: Dictionary, key: String, fallback := "#888888") -> Color:
	var v = c.get(key, fallback)
	if v == null:
		v = fallback
	return Color.html(str(v))


## Text mit dicker Kontur (Comic-Look)
func text(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 8, outline_col := Color(0.05, 0.04, 0.12)) -> void:
	if outline > 0:
		ci.draw_string_outline(font, pos, s, align, width, size, outline, outline_col)
	ci.draw_string(font, pos, s, align, width, size, col)


## Text mit Zeilenumbruch innerhalb einer Breite
func text_wrapped(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, width: float, line_h := 0.0, outline := 5) -> void:
	var lh := line_h if line_h > 0.0 else size * 1.2
	var cur := ""
	var y := pos.y
	for w in s.split(" "):
		var test := w if cur == "" else cur + " " + w
		if font.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width and cur != "":
			text(ci, Vector2(pos.x, y), cur, size, col, HORIZONTAL_ALIGNMENT_LEFT, -1, outline)
			y += lh
			cur = w
		else:
			cur = test
	if cur != "":
		text(ci, Vector2(pos.x, y), cur, size, col, HORIZONTAL_ALIGNMENT_LEFT, -1, outline)


## Abgerundetes Rechteck
func rrect(ci: CanvasItem, r: Rect2, col: Color, radius := 12.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	ci.draw_style_box(sb, r)


func blue_bg(ci: CanvasItem, time: float) -> void:
	var pts := PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, H), Vector2(0, H)])
	ci.draw_polygon(pts, PackedColorArray([Color(0.05, 0.06, 0.25), Color(0.2, 0.35, 0.9), Color(0.1, 0.2, 0.7), Color(0.02, 0.03, 0.15)]))
	for i in 7:
		var r := 120.0 + i * 110.0 + fmod(time * 40.0, 110.0)
		ci.draw_arc(Vector2(W * 0.72, H * 0.5), r, 0, TAU, 64, Color(0.6, 0.8, 1, 0.07), 3.0)
	for i in 18:
		var y := fmod(i * 97.0 + time * 60.0 * (1 + i % 3), H + 40.0) - 20.0
		ci.draw_line(Vector2(0, y), Vector2(W, y - 120), Color(1, 1, 1, 0.025), 14.0)
