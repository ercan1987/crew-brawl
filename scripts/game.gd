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

## Kampf-Arenen (Smash-Modi). Neue Arenen hier eintragen.
const STAGES := ["studio", "strasse", "dach", "rhein", "karneval", "server", "buero", "rheinturm", "kirmes", "ubahn",
	"stadion", "medienhafen", "weihnachtsmarkt", "brauerei", "flughafen", "japantag", "baustelle", "eishalle", "retro", "wald"]
const STAGE_NAMES := {"random": "Zufall", "studio": "H+R Studio", "strasse": "Straße bei Nacht", "dach": "Dach (Sonnenuntergang)",
	"rhein": "Rheinufer", "karneval": "Altstadt (Karneval)", "server": "Serverraum", "buero": "Großraumbüro", "rheinturm": "Rheinturm",
	"kirmes": "Rheinkirmes", "ubahn": "U-Bahnhof", "stadion": "Stadion", "medienhafen": "Medienhafen", "weihnachtsmarkt": "Weihnachtsmarkt",
	"brauerei": "Altbier-Brauerei", "flughafen": "Flughafen", "japantag": "Japan-Tag", "baustelle": "Baustelle", "eishalle": "Eishalle",
	"retro": "Pixelwelt", "wald": "Grafenberger Wald"}
const STAGE_INFO := {"studio": "Kamerakran schwenkt über die Bühne", "strasse": "Ein Bus fährt durch – aufs Dach springen!",
	"dach": "Gondel hoch und runter, Lastenhaken pendelt", "rhein": "Ausflugsschiff, Anleger und Boje", "karneval": "Der Wagen rollt, Konfetti fliegt",
	"server": "Zwei Lastenaufzüge im Gegentakt", "buero": "Schreibtische, Regale, zwei Fahrstühle", "rheinturm": "Drei Plattformen kreisen um die Spitze",
	"kirmes": "Sechs Riesenrad-Gondeln als Plattformen", "ubahn": "Der Zug hält – sein Dach wird zur Bühne", "stadion": "Anzeigetafel schwebt über dem Rasen",
	"medienhafen": "Ein Kran trägt den Container umher", "weihnachtsmarkt": "Buden auf vielen Höhen, Karussell dreht sich",
	"brauerei": "Fässer stapeln, Fass am Seil fährt mit", "flughafen": "Gepäckband und ein Flügel, der kommt und geht",
	"japantag": "Laternen steigen und sinken, Feuerwerk", "baustelle": "Gerüst mit drei Etagen, Kranhaken pendelt",
	"eishalle": "Videowürfel und Banden, die verschwinden", "retro": "Pixel-Blöcke erscheinen im Takt", "wald": "Äste in vielen Höhen, Floß-Ast schwankt"}

## Einstellungen (im Menü änderbar, werden gespeichert)
var settings := {
	"stocks": 3,
	"time": 0,          # 0 = unbegrenzt, sonst Sekunden
	"items": true,
	"cpu_level": 3,     # 1..5
	"stage": "random",
	"rumble": true,
	"rules": "percent",  # percent (Smash) oder hp (Lebensbalken)
	"events": true,      # Arena-Ereignisse
	"tap_jump": true,    # Smash: Analogstick nach oben = Sprung
	"controls": "simple",  # "simple" = 4 Tasten (Standard), "pro" = volle Smash-Belegung
	"vol_music": 8,      # 0..10
	"vol_sfx": 9,
	"vol_voice": 9,
	"gfx": "auto",       # auto, high, mid, low
	"tutorial_done": false,
	"gfx_auto": 2,       # von "Automatisch" ermittelte Stufe
	"hint_fights": 0,    # wie viele Kämpfe schon mit Tasten-Einblendung gespielt wurden
}
const SAVED_SETTINGS := ["stocks", "time", "items", "cpu_level", "stage", "rumble", "rules", "events", "tap_jump", "controls", "vol_music", "vol_sfx", "vol_voice", "gfx", "tutorial_done", "hint_fights", "gfx_auto", "last_char", "calm", "achievements", "outfits", "items_level", "items_off", "daily_done", "ach_prog"]


## Tasten der einfachen Steuerung je Gerät, als Text mit {Tasten} für UI.prompt
func keys(dev: String) -> Dictionary:
	if dev.begins_with("pad:"):
		return {"move": "{stick}", "left": "{stick:LEFT}", "right": "{stick:RIGHT}", "up": "{stick:UP}", "down": "{stick:DOWN}",
			"jump": "{pad:A}", "attack": "{pad:X}", "special": "{pad:B}", "shield": "{pad:RB}", "super": "{pad:X} + {pad:B}", "pause": "{pad:START}"}
	if dev == "touch":
		return {"move": "{JOYSTICK}", "left": "{JOYSTICK}", "right": "{JOYSTICK}", "up": "{JOYSTICK HOCH}", "down": "{JOYSTICK RUNTER}",
			"jump": "{SPRUNG}", "attack": "{ANGRIFF}", "special": "{SPEZIAL}", "shield": "{SCHILD}", "super": "{SUPER}", "pause": "{II}"}
	if dev == "kb1":
		return {"move": "{A}{D}", "left": "{A}", "right": "{D}", "up": "{W}", "down": "{S}",
			"jump": "{LEERTASTE}", "attack": "{F}", "special": "{G}", "shield": "{R}", "super": "{F} + {G}", "pause": "{ESC}"}
	if dev == "kb2":
		return {"move": "{LEFT}{RIGHT}", "left": "{LEFT}", "right": "{RIGHT}", "up": "{UP}", "down": "{DOWN}",
			"jump": "{L}", "attack": "{J}", "special": "{K}", "shield": "{I}", "super": "{J} + {K}", "pause": "{ENTER}"}
	return {"move": "{A}{D}", "left": "{A}", "right": "{D}", "up": "{W}", "down": "{S}",
		"jump": "{LEERTASTE}", "attack": "{J}", "special": "{K}", "shield": "{SHIFT}", "super": "{J} + {K}", "pause": "{ESC}"}


func save_settings() -> void:
	var d := {}
	for k in SAVED_SETTINGS:
		d[k] = settings[k]
	var f := FileAccess.open("user://settings.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))


# ------------------------------------------------------------------ Rekorde (lokal gespeichert)

var stats := {"matches": 0, "chars": {}}


## 3D-Darstellung (ab Dez. 2026 Standard); mit ?2d im Browser abschaltbar
func use_3d() -> bool:
	if Game.main and "--2d" in Game.main._args:
		return false
	return true


func load_stats() -> void:
	var f := FileAccess.open("user://stats.json", FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary and d.get("chars") is Dictionary:
		stats = d


func save_stats() -> void:
	var f := FileAccess.open("user://stats.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(stats))


## Ein Kampf eines menschlichen Spielers: gespielt, gewonnen?, KOs
func record_fight(cid: String, won: bool, kos: int) -> void:
	var c: Dictionary = stats.chars.get(cid, {"p": 0, "w": 0, "ko": 0})
	c.p = int(c.p) + 1
	c.w = int(c.w) + (1 if won else 0)
	c.ko = int(c.ko) + kos
	stats.chars[cid] = c


func load_settings() -> void:
	var f := FileAccess.open("user://settings.json", FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary):
		return
	for k in SAVED_SETTINGS:
		if d.has(k) and typeof(d[k]) == typeof(settings[k]) or (d.has(k) and typeof(settings[k]) == TYPE_INT and typeof(d[k]) == TYPE_FLOAT):
			settings[k] = int(d[k]) if typeof(settings[k]) == TYPE_INT else d[k]
	if not (settings.stage in STAGES or settings.stage == "random"):
		settings.stage = "random"


## Zuletzt benutztes Eingabegerät ("kb", "pad", "touch") – für Tasten-Hinweise
var last_device := "kb"


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		last_device = "pad"
	elif event is InputEventKey:
		last_device = "kb"
	elif event is InputEventScreenTouch:
		last_device = "touch"


## Grafik-Stufe: 0 = niedrig, 1 = mittel, 2 = hoch (bei "auto" passt die Arena sie an die Bildrate an)
var gfx_level := 2


func apply_gfx() -> void:
	match str(settings.get("gfx", "auto")):
		"low": gfx_level = 0
		"mid": gfx_level = 1
		_: gfx_level = clampi(int(settings.get("gfx_auto", 2)), 0, 2)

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

var _sfx := {}               # Name -> Array[AudioStream] (Varianten)
var _players: Array = []
var _player_t: Array = []
var _recent := {}            # Name -> [Zeit, Anzahl] gegen Sound-Stapel bei Massenkeilereien
var _music: AudioStreamPlayer
var _music_name := ""
var _music_db := 0.0
var _voice: AudioStreamPlayer
var _duck := 0.0
var _voice_cache := {}

const SFX_NAMES := ["horn", "coaster", "firework", "crash", "engine", "whoosh", "whoosh_heavy", "hit_light", "hit_med", "hit_heavy", "hit_kick", "hit_ko", "fall", "land",
	"jump", "djump", "dash", "fastfall", "charge", "pickup", "coin", "tick", "select", "confirm", "back", "error", "special",
	"block", "parry", "grab", "throw", "explode", "blast", "star", "wallbreak", "gong", "bell", "zap", "beam", "counter",
	"move", "item", "flash", "crowd_cheer", "crowd_ooh"]
## alte Namen -> neue Klangfamilien
const SFX_ALIAS := {"hit": "hit_med", "ko": "hit_ko"}
const MUSIC_BASE_DB := -6.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = load("res://assets/fonts/Bangers-Regular.ttf")
	if font == null:
		font = ThemeDB.fallback_font
	load_settings()
	load_stats()
	apply_gfx()
	_load_characters()
	for n in SFX_NAMES:
		var arr: Array = []
		var base := "res://assets/sfx/%s.wav" % n
		if ResourceLoader.exists(base):
			arr.append(load(base))
		for v in range(1, 10):
			var vp := "res://assets/sfx/%s_%d.wav" % [n, v]
			if not ResourceLoader.exists(vp):
				break
			arr.append(load(vp))
		_sfx[n] = arr
	for i in 20:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
		_player_t.append(0.0)
	_music = AudioStreamPlayer.new()
	add_child(_music)
	_voice = AudioStreamPlayer.new()
	add_child(_voice)
	menu_ctrl = Controls.new()
	menu_ctrl.device = "menu"


func _process(delta: float) -> void:
	menu_ctrl.poll(delta)
	# Musik unter dem Ansager absenken (Ducking)
	var want := -7.0 if (_voice and _voice.playing) else 0.0
	_duck = move_toward(_duck, want, delta * (40.0 if want < _duck else 9.0))
	if _music and _music.playing:
		_music.volume_db = _music_db + _duck + vol_db("vol_music") + MUSIC_BASE_DB


func vol_db(key: String) -> float:
	var v := float(settings.get(key, 8))
	return -80.0 if v <= 0.0 else linear_to_db(pow(v / 10.0, 1.6))


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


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
	var key: String = SFX_ALIAS.get(sfx_name, sfx_name)
	var arr = _sfx.get(key)
	if arr == null or arr.is_empty():
		return
	# Gleicher Sound mehrfach im selben Moment (8 Kämpfer): leiser statt lauter Matsch
	var now := _now()
	var r = _recent.get(key, [-1.0, 0])
	if now - float(r[0]) < 0.045:
		r[1] = int(r[1]) + 1
		if int(r[1]) > 3:
			return
		volume_db -= 3.5 * float(r[1])
	else:
		r = [now, 0]
	_recent[key] = r
	var idx := -1
	var oldest := 1e9
	for i in _players.size():
		if not _players[i].playing:
			idx = i
			break
		if _player_t[i] < oldest:
			oldest = _player_t[i]
			idx = i
	var player: AudioStreamPlayer = _players[idx]
	_player_t[idx] = now
	player.stream = arr[randi() % arr.size()]
	player.volume_db = volume_db + vol_db("vol_sfx")
	player.pitch_scale = pitch * randf_range(0.96, 1.04)
	player.play()


## Ansager (deutsche Stimme). key = Dateiname in assets/voice
func voice_busy() -> bool:
	return _voice != null and _voice.playing


func announce(key: String) -> void:
	if key == "" or settings.get("vol_voice", 9) <= 0:
		return
	var path := "res://assets/voice/%s.ogg" % key
	if not _voice_cache.has(key):
		_voice_cache[key] = load(path) if ResourceLoader.exists(path) else null
	var st = _voice_cache[key]
	if st == null:
		return
	_voice.stream = st
	_voice.volume_db = vol_db("vol_voice") + 1.0
	_voice.play()


## Ansager-Text zu HUD-Meldungen
func announce_for_message(m: String) -> void:
	var u := m.to_upper()
	if u.begins_with("RUNDE "):
		var n := int(u.substr(6))
		announce("runde_%d" % n if n <= 5 else "runde_final")
	elif u.begins_with("KAPITEL "):
		announce("kapitel")
	elif u.begins_with("BOSS"):
		announce("boss")
	else:
		var map := {"FIGHT!": "kampf", "K.O.!": "ko", "ZEIT!": "zeit", "BEREIT?": "bereit", "LOS GEHT'S!": "los",
			"GESCHAFFT!": "geschafft", "TRAINING": "training", "KING OF THE HILL": "king_of_the_hill",
			"HEISSE KARTOFFEL": "heisse_kartoffel", "MÜNZJAGD": "muenzjagd", "CHEF-KAMPF": "chef_kampf",
			"ZONE WANDERT!": "zone", "WINDBÖE!": "windboe", "BRAWL": "brawl", "TEAM-BRAWL": "brawl", "NEUER REKORD!": "neuer_rekord"}
		announce(map.get(u, ""))


## Ansager + Musik für den Ergebnis-Bildschirm
func results_audio(title: String, winner_id := "") -> void:
	var u := title.to_upper()
	var key := ""
	var good := true
	if u.ends_with(" GEWINNT!"):
		key = ("win_" + winner_id) if winner_id != "" else "sieg"
		if u.begins_with("TEAM "):
			key = "team_%d" % int(u.substr(5, 1))
	else:
		key = {"SIEG!": "sieg", "NIEDERLAGE": "niederlage", "GAME OVER": "game_over", "KAPITEL GESCHAFFT!": "kapitel_geschafft",
			"STAGE CLEAR!": "stage_clear", "ARCADE GESCHAFFT!": "arcade_geschafft", "CHEF BESIEGT!": "chef_besiegt", "ZEIT!": "zeit"}.get(u, "")
		good = not (u in ["NIEDERLAGE", "GAME OVER"])
	play_music("victory" if good else "defeat", false)
	if good:
		play_sfx("crowd_cheer", -6.0)
	announce(key)


## Schlussphase: Musik schneller und höher (wie Smash), false setzt zurück
func music_intense(on: bool) -> void:
	var tw := create_tween()
	tw.tween_property(_music, "pitch_scale", 1.08 if on else 1.0, 0.8 if on else 0.1)


func play_music(music_name: String, loop := true) -> void:
	if _music_name == music_name and _music.playing:
		return
	_music_name = music_name
	_music.pitch_scale = 1.0
	var st = load("res://assets/music/%s.ogg" % music_name)
	if st == null:
		return
	if st is AudioStreamOggVorbis:
		st.loop = loop
	_music.stream = st
	_music_db = -18.0
	_music.volume_db = _music_db + vol_db("vol_music") + MUSIC_BASE_DB
	_music.play()
	var tw := create_tween()
	tw.tween_property(self, "_music_db", 0.0, 0.35)


func stop_music() -> void:
	_music.stop()
	_music_name = ""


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


## Abgerundetes Rechteck (Paneel mit Schatten, Glanz und Kante)
func rrect(ci: CanvasItem, r: Rect2, col: Color, radius := 12.0) -> void:
	UI.panel(ci, r, col, radius)


func blue_bg(ci: CanvasItem, time: float) -> void:
	UI.bg(ci, time)
