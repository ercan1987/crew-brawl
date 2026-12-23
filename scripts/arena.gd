extends Node2D
## Ein Match: Brawl (bis 8), Team, Arcade (1 gegen 1, Runden), Training, Straßen-Modus (Koop).

const FighterScript := preload("res://scripts/fighter.gd")
const SmashFighterScript := preload("res://scripts/smash_fighter.gd")
const SmashBrainScript := preload("res://scripts/smash_brain.gd")
const SmashStageScript := preload("res://scripts/smash_stage.gd")
const FLOOR := 600.0
const BrainScript := preload("res://scripts/brain.gd")
const ControlsScript := preload("res://scripts/controls.gd")
const ItemScript := preload("res://scripts/item.gd")
const ProjScript := preload("res://scripts/projectile.gd")
const CrateScript := preload("res://scripts/crate.gd")
const BgScript := preload("res://scripts/arena_bg.gd")
const StreetBg := preload("res://scripts/backdrop.gd")
const S := Fighter.S

const Y_MIN := 440.0
const Y_MAX := 690.0

const StageSelectScript := preload("res://scripts/stage_select.gd")
## 2D-Notlösung (ohne 3D): neue Arenen leihen sich eine passende alte Kulisse
const BG_BASE := {"buero": "dach", "rheinturm": "dach", "kirmes": "karneval", "ubahn": "server", "stadion": "studio", "medienhafen": "rhein",
	"weihnachtsmarkt": "karneval", "brauerei": "strasse", "flughafen": "dach", "japantag": "rhein", "baustelle": "dach", "eishalle": "studio",
	"retro": "studio", "wald": "rhein"}

const AchMod := preload("res://scripts/achievements.gd")
const UI_GOLD := Color(1, 0.84, 0.25)
var mode := "brawl"
var stage_name := "studio"
var aw := 2000.0
var open_edges := false
var edge_l := 140.0
var edge_r := 1860.0

var fighters: Array = []
var pinfos := {}
var world: Node2D
var fx
var cam: Camera2D
var hud
var touch
var bg_layers: Array = []

var hitstop := 0.0
var shake := 0.0
var screen_flash := 0.0
var dim := 0.0           # Hintergrund abdunkeln (Super)
var cam_punch := 0.0     # kurzer Zoom-Stoß bei harten Treffern
var dimmer: Node2D
var pct_mode := false     # Smash-Regeln
var smash := false        # echtes 2D wie Smash (alle Modi außer Straße/Abenteuer)
var stage = null          # SmashStage
const PARTY_MODES := ["koth", "potato", "coins", "boss"]
var party = null
var scroller := false      # Straßen- und Abenteuer-Modus (seitlich scrollend)
var chapter := {}
const AdvData := preload("res://scripts/adventure_data.gd")
const AdvBg := preload("res://scripts/adv_backdrop.gd")
var hazards = null
var broke_wall := {}
var time_left := -1.0
var phase := "intro"
var phase_t := 0.0
var overlay := ""
var pause_sel := 0
var results := {}
var round_wins := [0, 0]
var rounds_to_win := 2
var round_no := 1
var items: Array = []
var item_timer := 6.0
var sequences: Array = []
var slowmo_t := 0.0
var _bal_dbg := 0.0
var dummy_mode := 0
var traps := {}

# Straßen-Modus
var score := 0
var boss = null
var show_go := false
var level_len := 6400.0
var waves: Array = []
var wave_idx := 0
var wave_active := false
var lock_x := -1.0
var spawn_queue: Array = []
var spawn_timer := 0.0
var cam_min := 727.0
var crates: Array = []
var mob_pool: Array = []
var bot := false

# Online
const PHASES := ["intro", "fight", "ko", "roundend", "results"]
const PKINDS := ["shot", "pull", "wave", "rain", "trap"]
const PSHAPES := ["orb", "paper", "book", "staple", "bug", "mic", "clapper", "cup", "hook"]
const IMODES := ["falling", "ground", "held", "flying"]
var net_role := "offline"     # offline, host, client
var net_events: Array = []
var pid_fighter := {}
var last_counts := {}
var lost_t := {}
var snap_t := 0.0
var snap_seq := 0
var last_seq := -1
var next_nid := 1
var client_ctrl = null
var tut = null           # Tutorial (Training mit Anleitung)
var world3d = null       # 3D-Ebene (Kämpfer + Bühne)
var overlay_node: Node2D = null
var local_fighter = null
var net_items := {}
var net_projs := {}
var host_lost := 0.0
var _in_seq := 0


func setup(_args: Dictionary) -> void:
	bot = "--bot" in OS.get_cmdline_user_args()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mode = Game.match.get("mode", "brawl")
	scroller = mode in ["street", "adventure"]
	if mode == "adventure":
		chapter = AdvData.CHAPTERS[clampi(int(Game.adventure.get("chapter", 0)), 0, AdvData.CHAPTERS.size() - 1)]
		level_len = float(chapter.len)
	net_role = Game.match.get("net", "offline")
	stage_name = Game.match.get("stage", "studio")
	if stage_name == "random":
		stage_name = Game.STAGES[randi() % Game.STAGES.size()]
	if scroller:
		stage_name = "street"
	smash = not scroller
	open_edges = stage_name == "dach" and not smash
	pct_mode = mode in ["brawl", "team", "koth", "potato", "coins", "boss"] and Game.settings.get("rules", "percent") == "percent"
	if smash:
		pct_mode = Game.settings.get("rules", "percent") == "percent" or mode in ["arcade", "training"]
	_build_bg()
	if smash:
		stage = SmashStageScript.new()
		stage.setup(stage_name, aw * 0.5)
		if (mode == "training" and Game.match.get("tutorial", false)) or Game.match.get("calm", false):
			stage.freeze()
		add_child(stage)
	dimmer = Node2D.new()
	dimmer.draw.connect(func():
		if dim > 0.0:
			FD.rect(dimmer, Rect2(-6000, -6000, 16000, 14000), Color(0.02, 0.0, 0.08, minf(dim, 1.0) * 0.62)))
	add_child(dimmer)
	if mode in PARTY_MODES:
		party = load("res://scripts/party.gd").new()
		party.setup(self, mode)
		add_child(party)
	if mode in ["brawl", "team"] + PARTY_MODES and stage_name != "street" and (Game.settings.get("events", true) or net_role == "client"):
		hazards = load("res://scripts/hazards.gd").new()
		hazards.setup(self)
		add_child(hazards)
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	if stage_name != "street":
		var lights = BgScript.new()
		lights.stage = stage_name
		lights.layer = "lights"
		lights.aw = aw
		add_child(lights)
		bg_layers.append([lights, 0.0])
	fx = load("res://scripts/effects.gd").new()
	fx.z_index = 50
	add_child(fx)
	cam = Camera2D.new()
	cam.position = Vector2(aw * 0.5, 470)
	add_child(cam)
	cam.make_current()
	add_child(load("res://scripts/vignette.gd").new())
	if smash and Game.use_3d():
		world3d = Arena3D.new()
		world3d.setup(self)
		add_child(world3d)
		for b in bg_layers:
			(b[0] as CanvasItem).visible = false
		stage.visible = false
		dimmer.visible = false
	elif Game.use_3d():
		_setup_overlay3d()
	hud = load("res://scripts/hud.gd").new()
	hud.arena = self
	add_child(hud)
	touch = load("res://scripts/touch_controls.gd").new()
	touch.arena = self
	add_child(touch)
	_spawn_players()
	if net_role == "host":
		fx.hook = func(n, args): net_events.append(["fx", n, args])
		Game.sfx_hook = func(n, v, p): net_events.append(["sfx", n, v, p])
	elif net_role == "client":
		client_ctrl = ControlsScript.new()
		client_ctrl.device = "local"
		client_ctrl.smash_layout = smash
		client_ctrl.simple = Game.settings.get("controls", "simple") == "simple"
		client_ctrl.tap_jump = smash and (client_ctrl.simple or Game.settings.get("tap_jump", true))
	if net_role != "offline":
		Online.back_to_room.connect(_on_back_to_room)
	match mode:
		"arcade":
			time_left = 99.0
		"training":
			time_left = -1.0
		"street", "adventure":
			_setup_street()
		"koth", "coins":
			var tl: int = Game.settings.time
			time_left = float(tl) if tl > 0 else (180.0 if mode == "koth" else 120.0)
		"potato", "boss":
			time_left = -1.0
		_:
			var tl: int = Game.settings.time
			time_left = float(tl) if tl > 0 else -1.0
	if net_role == "client":
		phase = "intro"
	else:
		_start_intro()
	if smash and Game.main and "--recover" in Game.main._args:
		_recover_test = 1
	if smash and Game.main and "--poses" in Game.main._args:
		_pose_gallery()
	if smash and Game.main and "--itest" in Game.main._args:
		_itest = 0.0
		var ia: Array = Game.main._args
		var ii := ia.find("--itest")
		if ii + 1 < ia.size() and ITESTS.has(str(ia[ii + 1]).trim_prefix("--")):
			_itest_name = str(ia[ii + 1]).trim_prefix("--")
		if _itest_name == "ledge":
			fighters[0].position.x = stage.stage_l + 150.0
		if _itest_name == "grab":
			fighters[1].position.x = fighters[0].position.x + 130.0
		fighters[0].brain = null
		fighters[1].brain.dummy = "stand"
		if _itest_name != "grab":
			fighters[1].position.x = stage.stage_r - 100.0
	var mus := "boss" if mode == "boss" else ("stage" if scroller else ("fight1" if randf() < 0.5 else "fight2"))
	if smash and mode != "boss" and ResourceLoader.exists("res://assets/music/arena_%s.ogg" % stage_name):
		mus = "arena_" + stage_name
	Game.play_music(mus)
	Game.music_intense(false)


## Straße/Abenteuer: 3D-Kämpfer in eigener Ansicht, als Bild über den 2D-Hintergrund gelegt
func _setup_overlay3d() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720) * 3 / 2
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	world3d = Arena3D.new()
	world3d.overlay = true
	world3d.setup(self)
	vp.add_child(world3d)
	var ov := Node2D.new()
	ov.z_index = 5
	ov.set_meta("vp", vp)
	ov.draw.connect(func():
		var c: Vector2 = cam.get_screen_center_position()
		var sz := Vector2(Game.W, Game.H) / cam.zoom
		ov.draw_texture_rect(vp.get_texture(), Rect2(c - sz * 0.5, sz), false))
	ov.set_process(true)
	add_child(ov)
	overlay_node = ov


func _build_bg() -> void:
	if mode == "adventure" and chapter.theme != "street":
		for l in [["far", 0.8], ["anim", 0.8], ["mid", 0.45], ["ground", 0.0]]:
			var b = AdvBg.new()
			b.theme = chapter.theme
			b.layer = l[0]
			b.length = level_len
			add_child(b)
			bg_layers.append([b, l[1]])
		return
	if stage_name == "street":
		for l in [["far", 0.8], ["mid", 0.45], ["ground", 0.0]]:
			var b = StreetBg.new()
			b.layer = l[0]
			b.length = level_len
			add_child(b)
			bg_layers.append([b, l[1]])
		return
	var ls := [["far", 0.6], ["mid", 0.3], ["anim", 0.3], ["floor", 0.0]]
	var bg_name: String = BG_BASE.get(stage_name, stage_name)
	if stage_name == "studio":
		ls = [["far", 0.6], ["mid", 0.3], ["anim", 0.3], ["crowd", 0.45], ["floor", 0.0]]
	elif stage_name == "dach":
		ls = [["far", 0.6], ["anim", 0.6], ["mid", 0.3], ["floor", 0.0]]
	elif stage_name in ["rhein", "server"]:
		ls = [["far", 0.6], ["anim", 0.6], ["mid", 0.3]]
	if smash:
		ls = ls.filter(func(l): return l[0] != "floor")
		var sky := Node2D.new()
		var sc: Array = {"studio": [Color(0.02, 0.02, 0.06), Color(0.08, 0.06, 0.16)], "strasse": [Color(0.03, 0.04, 0.16), Color(0.1, 0.08, 0.18)],
			"dach": [Color(0.25, 0.12, 0.38), Color(0.2, 0.08, 0.2)], "rhein": [Color(0.12, 0.1, 0.32), Color(0.12, 0.1, 0.3)],
			"karneval": [Color(0.05, 0.06, 0.2), Color(0.08, 0.05, 0.15)], "server": [Color(0.02, 0.04, 0.08), Color(0.03, 0.08, 0.12)]}.get(stage_name, [])
		if sc.is_empty():
			var tc: Array = StageSelectScript.TINT.get(stage_name, [Color(0.1, 0.1, 0.2), Color(0.05, 0.05, 0.1)])
			sc = [(tc[0] as Color).darkened(0.35), (tc[1] as Color).darkened(0.2)]
		sky.draw.connect(func():
			sky.draw_rect(Rect2(-6000, -6000, 14000, 5200), sc[0])
			sky.draw_rect(Rect2(-6000, -800, 14000, 9000), sc[1]))
		sky.set_meta("sky", true)
		add_child(sky)
		bg_layers.append([sky, 0.9])
	for l in ls:
		var b = BgScript.new()
		b.stage = bg_name
		b.layer = l[0]
		b.aw = aw
		if smash:
			b.set_meta("oy", {"far": 170.0, "mid": 150.0, "anim": 150.0, "crowd": 380.0}.get(l[0], 0.0))
			# Hintergrund etwas zurücknehmen, damit Bühne und Kämpfer klar vorne stehen
			b.modulate = Color(0.62, 0.6, 0.72) if l[0] in ["far", "mid", "anim"] else Color(0.55, 0.55, 0.65)
		add_child(b)
		bg_layers.append([b, l[1]])


func _spawn_players() -> void:
	var plist: Array = Game.match.get("players", []).duplicate()
	if mode == "boss":
		# Riesen-Chef als Gegner für alle
		var bc: int = int(Game.match.get("boss_char", -1))
		if bc < 0:
			var ids := ["TH", "UR", "V12", "DI"]
			var want: String = ids[0] if net_role != "offline" else ids[randi() % ids.size()]
			bc = 0
			for k in Game.characters.size():
				if Game.characters[k].id == want:
					bc = k
		plist.append({"char": bc, "cpu": true, "level": 5, "team": 9, "boss": true, "scale": 1.55,
			"hp": 200.0 + 110.0 * plist.size(), "device": "cpu"})
	var n := plist.size()
	var hp := 120.0
	if mode == "arcade":
		hp = 150.0
	elif mode == "training":
		hp = 150.0
	elif mode == "adventure":
		hp = 160.0
	for i in n:
		var p: Dictionary = plist[i]
		var f = SmashFighterScript.new() if smash else FighterScript.new()
		var team: int = p.get("team", i)
		if scroller or (mode == "boss" and not p.get("boss", false)):
			team = 0
		f.setup(p.char, {"team": team, "slot": i, "hp": p.get("hp", hp), "scale": p.get("scale", 1.0), "boss": p.get("boss", false), "pct": pct_mode and not p.get("boss", false), "outfit": int(p.get("outfit", 0))})
		if p.get("boss", false):
			boss = f
		f.world = self
		var c = ControlsScript.new()
		c.device = p.get("device", "cpu") if not p.get("cpu", false) else "cpu"
		c.smash_layout = smash
		c.simple = Game.settings.get("controls", "simple") == "simple" and c.device != "cpu"
		c.tap_jump = smash and (c.simple or Game.settings.get("tap_jump", true))
		f.ctrl = c
		if net_role == "client":
			f.puppet = true
			f.ctrl = null
			f.net_pos = f.position
			if p.get("me", false):
				local_fighter = f
		elif net_role == "host":
			if p.get("me", false):
				local_fighter = f
			if c.device == "net":
				pid_fighter[int(p.get("pid", 0))] = f
		if p.get("cpu", false) and net_role != "client":
			var b = SmashBrainScript.new() if smash else BrainScript.new()
			b.setup(p.get("level", Game.settings.cpu_level))
			if mode == "training" and i == 1:
				b.dummy = "stand"
			f.brain = b
		var x := aw * 0.5 + (float(i) - (n - 1) * 0.5) * minf(260.0, 1400.0 / maxf(n, 1))
		if scroller:
			x = 260.0 + i * 70.0
		if p.get("boss", false):
			x = aw * 0.5 + 520.0
		elif mode == "boss":
			x = aw * 0.5 - 520.0 + i * 90.0
		f.position = Vector2(x, 560.0 + (i % 3 - 1) * 50.0)
		f.facing = 1 if x < aw * 0.5 else -1
		if smash:
			var span: float = stage.half * 1.4
			x = stage.cx + (float(i) - (n - 1) * 0.5) * minf(260.0, span / maxf(n - 1, 1))
			if p.get("boss", false):
				x = stage.cx + stage.half * 0.45
			elif mode == "boss":
				x = stage.cx - stage.half * 0.6 + i * 70.0
			f.position = Vector2(x, FLOOR)
			f.facing = 1 if x < stage.cx else -1
			f.stage = stage
			if Game.main and "--hitboxes" in Game.main._args:
				f.show_hb = true
		f.died.connect(_on_died)
		world.add_child(f)
		fighters.append(f)
		pinfos[f] = {"slot": i, "cpu": p.get("cpu", false), "stocks": (1 if p.get("boss", false) else (int(Game.match.get("stocks", 0)) if int(Game.match.get("stocks", 0)) > 0 else Game.settings.stocks)) if mode in ["brawl", "team", "potato", "boss"] else 3,
			"out": false, "mob": false, "device": c.device}


func pinfo(f) -> Dictionary:
	return pinfos.get(f, {})


func layout_1v1() -> bool:
	if smash:
		return false
	return mode in ["arcade", "training"] or (fighters.size() == 2 and not scroller and not pct_mode)


func uses_stocks() -> bool:
	return mode in ["brawl", "team", "street", "adventure", "potato", "boss"] and time_left < 0.0


func dummy_label() -> String:
	return ["Stehen", "Blocken", "CPU kämpft"][dummy_mode]


# ------------------------------------------------------------------ Ablauf

func _start_intro() -> void:
	phase = "intro"
	phase_t = 0.0
	if mode == "arcade":
		hud.message("RUNDE %d" % round_no, str(fighters[0].data.short).to_upper() + "  VS  " + str(fighters[1].data.short).to_upper(), 1.2)
		if round_no > 1 and round_wins[0] == rounds_to_win - 1 and round_wins[1] == rounds_to_win - 1:
			Game.announce("runde_final")
	elif mode == "adventure":
		hud.message("KAPITEL %d" % (int(Game.adventure.get("chapter", 0)) + 1), str(chapter.title).to_upper(), 1.6)
	elif scroller:
		hud.message("LOS GEHT'S!", "Räumt die Straße auf!", 1.4)
	elif mode == "training" and Game.match.get("tutorial", false):
		tut = load("res://scripts/tutorial.gd").new()
		tut.setup(self, fighters[0], fighters[1])
		hud.message("TUTORIAL", "Folge den Anweisungen oben", 1.4)
	elif mode == "training":
		hud.message("TRAINING", "", 1.0)
	elif mode in PARTY_MODES:
		var rule: String = {"koth": "Bleib allein in der Zone!", "potato": "Gib die Bombe per Treffer weiter!",
			"coins": "Treffer lassen Münzen fliegen – sammeln!", "boss": "Alle gegen den Riesen-Chef!"}[mode]
		hud.message(str(Game.MODE_NAMES[mode]).to_upper(), rule, 1.6)
	else:
		hud.message("BEREIT?", "%d KÄMPFER · %s" % [fighters.size(), _stage_label()], 1.2)
	Game.play_sfx("bell", -6.0)


func _stage_label() -> String:
	return str(Game.STAGE_NAMES.get(stage_name, "STRASSE")).to_upper()


func accepts_input(f) -> bool:
	if net_role != "offline":
		return phase == "fight" and not (overlay in ["pause", "moves"] and f == local_fighter)
	return phase == "fight" and overlay == ""


func _process(delta: float) -> void:
	if overlay_node:
		overlay_node.queue_redraw()
	var real := delta / maxf(Engine.time_scale, 0.05)
	if net_role == "client":
		_net_client(real)
		if overlay != "":
			_menu_input()
		elif client_ctrl and client_ctrl.take("pause"):
			_open_pause()
		_update_camera(real)
		return
	if net_role == "host":
		_net_host(real)
	_comment_tick(real)
	_auto_gfx(real)
	screen_flash = maxf(0.0, screen_flash - real)
	if slowmo_t > 0.0:
		slowmo_t -= real
		if slowmo_t <= 0.0:
			Engine.time_scale = 1.0
	if overlay != "":
		_menu_input()
		return
	# Pause durch menschliche Spieler
	for f in fighters:
		var info: Dictionary = pinfo(f)
		if is_instance_valid(f) and not info.get("cpu", true) and f.ctrl and f.ctrl.take("pause") and phase == "fight":
			_open_pause()
			return
	if Game.touch_state.get("pause", false) and phase == "fight":
		Game.touch_state.pause = false
		_open_pause()
		return
	phase_t += real
	match phase:
		"intro":
			if phase_t > 1.3 and phase_t - real <= 1.3:
				hud.message("FIGHT!", "", 0.7)
				Game.play_sfx("crowd_cheer", -14.0)
			if phase_t > 1.6:
				phase = "fight"
				phase_t = 0.0
		"fight":
			if hitstop > 0.0:
				hitstop -= delta
			else:
				if time_left > 0.0:
					time_left -= delta
					if time_left <= 0.0:
						time_left = 0.0
						_time_up()
				_update_items(delta)
				_update_sequences(delta)
				if _itest >= 0.0:
					_itest_update(delta)
				if _recover_test == 1 and phase_t > 0.05:
					_apply_recover_test()
				if Game.main and "--movelist" in Game.main._args and not _test_moves_done and phase_t > 1.0:
					_test_moves_done = true
					_open_pause()
					overlay = "moves"
				if Game.main and "--results" in Game.main._args and not _test_moves_done and phase_t > 2.0:
					_test_moves_done = true
					_finish("SIEG!")
				if party:
					party.update(delta)
				if hazards and net_role != "client":
					hazards.update(delta)
				if scroller:
					_update_street(delta)
				if mode == "training":
					_update_training()
				if bot:
					_bot_log(delta)
		"ko":
			if phase_t > 2.2:
				_after_ko()
		"roundend":
			if phase_t > 1.6:
				_next_round()
	_update_camera(real)


var _test_moves_done := false
var _recover_test := 0
var _itest := -1.0
var _itest_log := ""
## Eingabe-Tests: [Zeit, Bewegung, drücken, halten (Liste), halten bis]
const ITESTS := {
	"basic": [[0.3, Vector2.ZERO, "J", ["J"], 0.5], [1.4, Vector2.ZERO, "J", [], 0.0], [2.3, Vector2.ZERO, "J", ["J"], 2.5], [2.75, Vector2.ZERO, "J", [], 0.0]],
	"macro": [[0.3, Vector2.ZERO, "J", ["J"], 0.4], [0.3, Vector2.ZERO, "P", [], 0.0]],
	"smash": [[0.3, Vector2(1, 0), "K", ["K"], 1.0], [1.0, Vector2.ZERO, "", [], 0.0], [2.0, Vector2(0, -1), "K", [], 0.0], [3.0, Vector2(0, 1), "K", [], 0.0]],
	"shield": [[0.3, Vector2.ZERO, "B", ["B"], 2.0], [0.8, Vector2(1, 0), "", ["B"], 1.0], [1.6, Vector2.ZERO, "", ["B"], 2.0], [2.2, Vector2.ZERO, "B", ["B"], 2.8], [2.4, Vector2(0, 1), "", ["B"], 2.8], [3.0, Vector2.ZERO, "", [], 0.0]],
	"air": [[0.3, Vector2.ZERO, "J", ["J"], 0.5], [0.6, Vector2(1, -1), "B", [], 0.0], [1.6, Vector2.ZERO, "J", ["J"], 1.8], [1.9, Vector2(0, 1), "", [], 0.0], [2.0, Vector2.ZERO, "", [], 0.0]],
	"plat": [[0.3, Vector2.ZERO, "J", ["J"], 0.5], [1.2, Vector2(0, 1), "", [], 0.0], [1.3, Vector2.ZERO, "", [], 0.0], [2.0, Vector2.ZERO, "J", ["J"], 2.2], [2.9, Vector2(0, 1), "", [], 0.0], [3.6, Vector2.ZERO, "", [], 0.0]],
	"ledge": [[0.3, Vector2(-1, 0), "", [], 0.0], [0.7, Vector2.ZERO, "", [], 0.0], [1.5, Vector2(0, -1), "", [], 0.0], [1.6, Vector2.ZERO, "", [], 0.0], [2.4, Vector2(-1, 0), "", [], 0.0], [2.8, Vector2.ZERO, "", [], 0.0], [3.6, Vector2.ZERO, "J", [], 0.0], [4.6, Vector2(-1, 0), "", [], 0.0], [5.1, Vector2.ZERO, "", [], 0.0], [5.8, Vector2.ZERO, "B", [], 0.0], [6.8, Vector2(-1, 0), "", [], 0.0], [7.3, Vector2.ZERO, "", [], 0.0], [8.0, Vector2.ZERO, "P", [], 0.0]],
	"grab": [[0.3, Vector2(1, 0), "", [], 0.0], [0.45, Vector2.ZERO, "G", [], 0.0], [0.9, Vector2(0, -1), "", [], 0.0], [1.0, Vector2.ZERO, "", [], 0.0], [2.5, Vector2.ZERO, "G", [], 0.0], [3.0, Vector2.ZERO, "P", [], 0.0], [3.3, Vector2.ZERO, "P", [], 0.0], [3.7, Vector2(-1, 0), "", [], 0.0], [3.8, Vector2.ZERO, "", [], 0.0]],
}
var _itest_name := "basic"


func _itest_update(delta: float) -> void:
	var f = fighters[0]
	var c = f.ctrl
	_itest += delta
	c.cpu_held.clear()
	var mv := Vector2.ZERO
	for e in ITESTS[_itest_name]:
		if _itest >= e[0]:
			mv = e[1]
			if e[4] > _itest:
				for h in e[3]:
					c.cpu_held[h] = true
		if _itest >= e[0] and _itest - delta < e[0] and e[2] != "":
			c.cpu_press(e[2])
	c.cpu_move = mv
	print("IT %.2f x=%d z=%d vx=%d vz=%d s=%s fl=%s a=%s d=%s pct2=%d" % [_itest, int(f.position.x), int(f.z), int(f.vel.x), int(f.vz), S.keys()[f.state], f.on_floor, f.attack_name if f.state == S.ATTACK else "", f.dodge_kind if f.state == S.DODGE else "", int(fighters[1].pct)])


func _pose_gallery() -> void:
	var states := [[S.IDLE, ""], [S.CROUCH, ""], [S.JSQUAT, ""], [S.BLOCK, ""], [S.DODGE, "air"], [S.AIR, "help"], [S.KNOCKDOWN, "tumble"], [S.LEDGE, ""]]
	for i in states.size():
		var f = fighters[i % fighters.size()] if i < fighters.size() else null
		if f == null:
			f = SmashFighterScript.new()
			f.setup(fighters[0].idx, {"slot": i, "pct": true})
			f.world = self
			f.stage = stage
			world.add_child(f)
		f.brain = null
		f.ctrl = null
		var st_i: int = states[i][0]
		f.state = st_i
		f.st = 0.12
		f.position = Vector2(stage.stage_l + 120.0 + i * 160.0, FLOOR)
		f.z = 0.0
		f.on_floor = true
		f.facing = 1
		match states[i][1]:
			"air":
				f.dodge_kind = "air"
				f.on_floor = false
				f.z = 120.0
			"help":
				f.helpless = true
				f.on_floor = false
				f.z = 150.0
			"tumble":
				f.tumble = true
				f.hitstun = 1.0
				f.on_floor = false
				f.z = 150.0
				f.st = 0.2
		if st_i == S.LEDGE:
			f.ledge_side = -1
			f.position.x = stage.stage_l - 40.0
			f.z = -168.0
			f.facing = 1
			f.on_floor = false
		f.pose = f._target_pose()
		f.set_process(false)
		f.queue_redraw()


func _apply_recover_test() -> void:
	_recover_test = 2
	var args: Array = Game.main._args
	var i := args.find("--recover")
	var dist := 450.0
	var depth := 150.0
	if i + 1 < args.size() and str(args[i + 1]).is_valid_float():
		dist = float(args[i + 1])
	if i + 2 < args.size() and str(args[i + 2]).is_valid_float():
		depth = float(args[i + 2])
	var rf = fighters[0]
	rf.position.x = stage.stage_l - dist
	rf.z = -depth
	rf.on_floor = false
	rf.plat = -2
	rf.jumps_left = 1
	rf.vz = 0.0
	rf._set_state(S.AIR)


func _open_pause() -> void:
	overlay = "pause"
	pause_sel = 0
	if net_role != "offline":
		return
	world.process_mode = Node.PROCESS_MODE_DISABLED
	fx.process_mode = Node.PROCESS_MODE_DISABLED
	if stage:
		stage.process_mode = Node.PROCESS_MODE_DISABLED
	touch.release_all()
	Game.play_sfx("select", -4.0)


func _close_overlay() -> void:
	overlay = ""
	if net_role != "offline":
		return
	world.process_mode = Node.PROCESS_MODE_INHERIT
	fx.process_mode = Node.PROCESS_MODE_INHERIT
	if stage:
		stage.process_mode = Node.PROCESS_MODE_INHERIT
	for f in fighters:
		if is_instance_valid(f) and f.ctrl:
			f.ctrl.clear()


## Menschliche Spieler auf diesem Gerät (für Tasten-Hinweise)
func hint_humans() -> Array:
	var r := []
	for f in fighters:
		if is_instance_valid(f) and f.ctrl and f.ctrl.device != "cpu" and f.ctrl.device != "net" and f.ctrl.simple:
			r.append(f)
	if net_role == "client" and local_fighter and is_instance_valid(local_fighter) and client_ctrl and client_ctrl.simple:
		r.append(local_fighter)
	return r


## Grafik automatisch absenken, wenn das Gerät nicht hinterherkommt (nur Einstellung "Automatisch")
var _fps_t := 0.0
var _fps_n := 0
var _fps_bad := 0


func _auto_gfx(real: float) -> void:
	if Game.settings.get("gfx", "auto") != "auto" or phase != "fight":
		return
	_fps_t += real
	_fps_n += 1
	if _fps_t >= 2.0:
		var fps := _fps_n / _fps_t
		if Game.main and "--perf" in Game.main._args:
			print("GFX fps=", fps, " level=", Game.gfx_level)
		_fps_t = 0.0
		_fps_n = 0
		if fps < 44.0:
			_fps_bad += 1
		else:
			_fps_bad = 0
		if _fps_bad >= 2 and Game.gfx_level > 0:
			Game.gfx_level -= 1
			Game.settings.gfx_auto = Game.gfx_level
			Game.save_settings()
			_fps_bad = 0
			for l in bg_layers:
				if is_instance_valid(l[0]):
					l[0].queue_redraw()
			print("Grafik automatisch gesenkt auf Stufe ", Game.gfx_level)


func pause_options() -> Array:
	if net_role != "offline":
		return ["Weiter", "Befehlsliste", "Match verlassen"]
	var o := ["Weiter", "Befehlsliste"]
	if mode == "training":
		o.append("Dummy: " + dummy_label())
	o.append_array(["Neustart", "Charakterwahl", "Hauptmenü"])
	return o


## Knopf-Position auf dem Ergebnis-Bildschirm (passt sich der Anzahl an)
func result_rect(i: int, n: int) -> Rect2:
	var w := minf(380.0, (1220.0 - (n - 1) * 20.0) / n)
	var x0 := Game.W * 0.5 - (n * w + (n - 1) * 20.0) * 0.5
	return Rect2(x0 + i * (w + 20.0), 560, w, 56)


func result_options() -> Array:
	if net_role == "host":
		return ["Zurück in den Raum", "Hauptmenü"]
	if net_role == "client":
		return ["Raum verlassen"]
	if mode == "arcade" and results.get("arcade_next", false):
		return ["Weiter", "Charakterwahl", "Hauptmenü"]
	if mode == "adventure":
		if str(results.get("title", "")).begins_with("KAPITEL"):
			return ["Weiter", "Nochmal", "Zur Karte"]
		return ["Nochmal", "Zur Karte"]
	if mode in ["brawl", "team", "koth", "potato", "coins", "boss"]:
		return ["Revanche", "Andere Arena", "Charakterwahl", "Hauptmenü"]
	return ["Revanche", "Charakterwahl", "Hauptmenü"]


func moves_fighter():
	if local_fighter and is_instance_valid(local_fighter):
		return local_fighter
	for f in fighters:
		if is_instance_valid(f) and not pinfo(f).get("cpu", true):
			return f
	return fighters[0] if fighters.size() > 0 else null


func _menu_input() -> void:
	var m = Game.menu_ctrl
	var touch_tap: bool = touch.consume_tap()
	match overlay:
		"pause":
			var opts := pause_options()
			if m.nav.y != 0:
				pause_sel = wrapi(pause_sel + m.nav.y, 0, opts.size())
				Game.play_sfx("move", -6.0)
			var pick := -1
			var tp: Vector2 = touch.last_tap
			if touch_tap:
				for i in opts.size():
					if Rect2(Game.W * 0.5 - 220, 220 + i * 62, 440, 52).has_point(tp):
						pick = i
			if m.accept:
				pick = pause_sel
			if m.back:
				_close_overlay()
				return
			if pick >= 0:
				Game.play_sfx("confirm", -6.0)
				var o: String = opts[pick]
				if o == "Weiter":
					_close_overlay()
				elif o == "Befehlsliste":
					overlay = "moves"
				elif o.begins_with("Dummy"):
					dummy_mode = (dummy_mode + 1) % 3
					_apply_dummy()
				elif o == "Neustart":
					_restart()
				elif o == "Match verlassen":
					_net_leave()
				elif o == "Charakterwahl":
					_leave("select")
				elif o == "Hauptmenü":
					_leave("menu")
		"moves":
			if m.back or m.accept or touch_tap:
				overlay = "pause"
		"results":
			var opts := result_options()
			if m.nav.x != 0:
				pause_sel = wrapi(pause_sel + m.nav.x, 0, opts.size())
				Game.play_sfx("move", -6.0)
			var pick := -1
			if touch_tap:
				for i in opts.size():
					if result_rect(i, opts.size()).has_point(touch.last_tap):
						pick = i
			if m.accept and phase_t > 0.8:
				pick = pause_sel
			if pick >= 0:
				Game.play_sfx("confirm", -4.0)
				var o: String = opts[pick]
				if o == "Zurück in den Raum":
					Online.host_back()
				elif o == "Raum verlassen":
					_net_leave()
				elif o == "Nochmal" or o == "Revanche":
					_restart()
				elif o == "Andere Arena":
					Engine.time_scale = 1.0
					Game.goto("stage")
				elif o == "Weiter" and mode == "adventure":
					Game.goto("adventure", {"phase": "outro"})
				elif o == "Zur Karte":
					_leave("adventure")
				elif o == "Weiter":
					Game.goto("vs")
				elif o == "Charakterwahl":
					_leave("select")
				else:
					_leave("menu")
	phase_t += get_process_delta_time()


func _restart() -> void:
	Engine.time_scale = 1.0
	if mode == "arcade":
		Game.goto("vs")
	else:
		Game.goto("arena")


func _leave(screen: String) -> void:
	Engine.time_scale = 1.0
	Game.goto(screen)


func _apply_dummy() -> void:
	if fighters.size() < 2:
		return
	var d = fighters[1]
	if d.brain:
		d.brain.dummy = ["stand", "block", ""][dummy_mode]


# ------------------------------------------------------------------ Tod, Runden, Ende

func _on_died(f) -> void:
	var info: Dictionary = pinfo(f)
	if info.get("mob", false):
		score += 2500 if f == boss else 500
		if f == boss:
			boss = null
		fighters.erase(f)
		pinfos.erase(f)
		f.queue_free()
		return
	if smash and phase == "fight":
		_comment_ko(f)
	if f.ring_out:
		fx.popup(Vector2(clampf(f.position.x, cam.position.x - 500, cam.position.x + 500), 400), "RING OUT!", Color(1, 0.4, 0.3), 60)
		Game.play_sfx("ko", -2.0)
	f.stats.falls += 1
	if party and party.on_died(f):
		return
	match mode:
		"arcade":
			_round_ko(f)
		"training":
			f.respawn(_respawn_pos() if smash else Vector2(aw * 0.5, 560))
		_:
			if time_left >= 0.0 and not scroller:
				# Zeitmodus: sofort wieder rein
				f.respawn(_respawn_pos())
				return
			info.stocks -= 1
			if info.stocks > 0:
				f.respawn(_respawn_pos())
				if info.stocks == 1 and smash and _alive_sides().size() >= 2:
					_cm_t = 0.0
					comment("letztes_leben", 0.8)
			else:
				info.out = true
				f.visible = false
				f.process_mode = Node.PROCESS_MODE_DISABLED
				_check_end()


func _respawn_pos() -> Vector2:
	if smash:
		return Vector2(stage.cx + randf_range(-220.0, 220.0), FLOOR)
	if scroller:
		return Vector2(cam.position.x - 200.0, 560)
	return Vector2(clampf(cam.position.x, edge_l + 200.0, edge_r - 200.0) if open_edges else cam.position.x, 560)


func _alive_sides() -> Array:
	var sides := []
	for f in fighters:
		var info: Dictionary = pinfo(f)
		if is_instance_valid(f) and not info.get("out", false) and not info.get("mob", false):
			if not (f.team in sides):
				sides.append(f.team)
	return sides


func _check_end() -> void:
	if scroller:
		if _alive_sides().is_empty():
			_finish("GAME OVER")
		return
	var sides := _alive_sides()
	if sides.size() <= 1:
		_final_ko()


func _final_ko() -> void:
	phase = "ko"
	phase_t = 0.0
	hud.message("K.O.!", "", 1.6)
	Game.play_sfx("ko", 0.0)
	Game.play_sfx("crowd_cheer", -8.0)


func _round_ko(loser) -> void:
	var li := fighters.find(loser)
	var wi := 1 - li
	round_wins[wi] += 1
	phase = "ko"
	phase_t = 0.0
	hud.message("K.O.!", "", 1.6)
	Game.play_sfx("ko", 0.0)
	Game.play_sfx("crowd_cheer", -8.0)


func _time_up() -> void:
	hud.message("ZEIT!", "", 1.4)
	Game.play_sfx("gong", -2.0)
	if mode == "arcade":
		var a = fighters[0]
		var b = fighters[1]
		var li := 0 if a.hp / a.max_hp < b.hp / b.max_hp else 1
		if pct_mode:
			li = 0 if a.pct > b.pct else 1
		round_wins[1 - li] += 1
		phase = "ko"
		phase_t = 0.0
	elif not scroller:
		_finish("ZEIT!")


func _after_ko() -> void:
	Engine.time_scale = 1.0
	if mode == "arcade":
		if round_wins[0] >= rounds_to_win or round_wins[1] >= rounds_to_win:
			var won: bool = round_wins[0] >= rounds_to_win
			if won:
				Game.arcade.round += 1
				if Game.arcade.round >= Game.arcade.ladder.size():
					_finish("ARCADE GESCHAFFT!")
				else:
					_finish("SIEG!", true)
			else:
				_finish("NIEDERLAGE")
		else:
			phase = "roundend"
			phase_t = 0.0
			for f in fighters:
				if is_instance_valid(f) and not f.dying:
					f.victory()
		return
	_finish("SIEG!")


func _next_round() -> void:
	round_no += 1
	time_left = 99.0
	for i in fighters.size():
		var f = fighters[i]
		f.respawn(Vector2(aw * 0.5 + (i * 2 - 1) * 260.0, 560))
		f.z = 0.0
		if smash:
			f.position = Vector2(stage.cx + (i * 2 - 1) * 300.0, FLOOR)
			f.revive_t = 0.0
			f.on_floor = true
			f.plat = -1
			f.pct = 0.0
		f._set_state(S.IDLE)
		f.invuln = 0.0
		f.meter = minf(f.meter + 20.0, 100.0)
		f.facing = 1 if i == 0 else -1
	_start_intro()


func _finish(title: String, arcade_next := false) -> void:
	if net_role != "client" and mode != "training" and hint_humans().size() > 0:
		Game.settings.hint_fights = int(Game.settings.hint_fights) + 1
		Game.save_settings()
	phase = "results"
	phase_t = 0.0
	Engine.time_scale = 1.0
	var rank: Array = []
	for f in fighters:
		if is_instance_valid(f) and not pinfo(f).get("mob", false):
			rank.append(f)
	rank.sort_custom(func(a, b):
		var ia: Dictionary = pinfo(a)
		var ib: Dictionary = pinfo(b)
		var sa: float = (0.0 if ia.out else 1000.0) + ia.stocks * 100.0 + a.stats.kos * 10.0 - a.stats.falls * 10.0 + a.hp * 0.01
		var sb: float = (0.0 if ib.out else 1000.0) + ib.stocks * 100.0 + b.stats.kos * 10.0 - b.stats.falls * 10.0 + b.hp * 0.01
		return sa > sb)
	if mode == "arcade":
		rank = [fighters[0], fighters[1]] if round_wins[0] >= round_wins[1] else [fighters[1], fighters[0]]
	if mode in ["koth", "coins"]:
		rank.sort_custom(func(a, b): return party.score(a) > party.score(b))
	var winner = rank[0] if rank.size() > 0 else null
	var t := title
	if winner and title in ["SIEG!", "ZEIT!"] and mode != "arcade":
		t = str(winner.data.short).to_upper() + " GEWINNT!"
		if mode == "team":
			t = "TEAM %d GEWINNT!" % (winner.team + 1)
		if mode == "boss":
			t = "CHEF BESIEGT!" if winner.team != 9 else str(winner.data.short).to_upper() + " GEWINNT!"
	results = {"title": t, "rank": rank, "arcade_next": arcade_next}
	if net_role == "host":
		var slots := []
		for f in rank:
			slots.append(f.slot)
		net_events.append(["results", t, slots])
	for f in fighters:
		if is_instance_valid(f) and f == winner:
			f.victory()
	if scroller:
		Game.high_score = maxi(Game.high_score, score)
	if net_role != "client" and not (mode == "training" or Game.match.get("balance", false)) and not bot:
		var any := false
		for f in fighters:
			if is_instance_valid(f) and f.ctrl and f.ctrl.device != "cpu" and not pinfo(f).get("mob", false):
				var won: bool = f == winner or (mode == "team" and winner and f.team == winner.team)
				Game.record_fight(str(f.data.id), won, int(f.stats.kos))
				any = true
		if any:
			Game.stats.matches = int(Game.stats.matches) + 1
			Game.save_stats()
		_check_achievements(winner)
	overlay = "results"
	pause_sel = 0
	if bot:
		print("RESULT ", t)
	if Game.match.get("balance", false):
		var wid := str(winner.data.id) if winner and is_instance_valid(winner) else "-"
		var lid := "-"
		for f in fighters:
			if is_instance_valid(f) and f != winner and not pinfo(f).get("mob", false):
				lid = str(f.data.id)
		var st := []
		for f in fighters:
			if is_instance_valid(f) and not pinfo(f).get("mob", false):
				st.append("%s,%d,%d,%d" % [f.data.id, f.stats.kos, f.stats.falls, int(f.stats.dmg)])
		print("BAL ", wid, " ", lid, " ", " ".join(st))
		Game.main.call_deferred("next_balance")
	Game.results_audio(t, str(winner.data.get("id", "")) if winner and is_instance_valid(winner) and t.ends_with(" GEWINNT!") else "")


# ------------------------------------------------------------------ Kamera

func _update_camera(real: float) -> void:
	if smash:
		_smash_camera(real)
		return
	var pts := []
	for f in fighters:
		if is_instance_valid(f) and f.visible and f.state != S.FALLING and not pinfo(f).get("out", false):
			if pct_mode and f.state == S.KNOCKDOWN and (f.z > 600.0 or f.position.x < -60.0 or f.position.x > aw + 60.0):
				continue
			pts.append(f.position + Vector2(0, -90.0 - minf(f.z, 500.0) * 0.6))
	if pts.is_empty():
		return
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	var center := r.get_center()
	var zoom := 1.0
	if scroller:
		var px := 0.0
		var cnt := 0
		for f in fighters:
			if is_instance_valid(f) and not pinfo(f).get("mob", false) and not pinfo(f).get("out", false):
				px += f.position.x
				cnt += 1
		if cnt > 0:
			px /= cnt
		var tx := maxf(px + 80.0, cam_min)
		if lock_x >= 0.0:
			tx = lock_x
		elif wave_idx < waves.size():
			tx = minf(tx, minf(waves[wave_idx].x, level_len - 727.0))
		tx = clampf(tx, 727.0, level_len - 727.0)
		cam.position.x = lerpf(cam.position.x, tx, 1.0 - exp(-real * 6.0))
		cam.position.y = 405.0
		cam_min = maxf(cam_min, cam.position.x - 40.0)
		cam.zoom = Vector2(0.88, 0.88) * (1.0 + cam_punch)
		cam_punch = maxf(0.0, cam_punch - real * 0.4)
		var left := cam.position.x - 727.0
		for l in bg_layers:
			l[0].position.x = left * l[1]
	else:
		var need := r.size + Vector2(560, 420)
		zoom = clampf(minf(Game.W / need.x, Game.H / need.y), 0.6, 1.15)
		if phase == "ko" or overlay == "results":
			zoom = minf(zoom * 1.25, 1.35)
		var z := lerpf(cam.zoom.x / (1.0 + cam_punch), zoom, 1.0 - exp(-real * 4.0))
		cam_punch = maxf(0.0, cam_punch - real * 0.4)
		cam.zoom = Vector2(z, z) * (1.0 + cam_punch)
		var half := Game.W * 0.5 / z
		var lo := -320.0 + half
		var hi := aw + 320.0 - half
		var cx: float = aw * 0.5 if lo > hi else clampf(center.x, lo, hi)
		# Vordere Bodenkante knapp über der HUD-Leiste, Köpfe nie abgeschnitten
		var cy: float = minf(Y_MAX + 40.0 - 240.0 / z, r.position.y - 150.0 + 330.0 / z)
		cam.position = cam.position.lerp(Vector2(cx, cy), 1.0 - exp(-real * 6.0))
		for l in bg_layers:
			l[0].position = Vector2((cam.position.x - aw * 0.5) * l[1], (cam.position.y - 470.0) * l[1] * 0.6)
	shake = maxf(0.0, shake - real * 30.0)
	if dim > 0.0 or dimmer.get_meta("was", false):
		dim = maxf(0.0, dim - real * 1.6)
		dimmer.set_meta("was", dim > 0.0)
		dimmer.queue_redraw()
	var tt := Time.get_ticks_msec() / 1000.0
	cam.offset = Vector2(sin(tt * 47.0), sin(tt * 59.0 + 1.3)) * shake


## Smash-Kamera: alle Kämpfer im Bild, Bühne bleibt sichtbar, nie über die Blast-Zones hinaus
func _smash_camera(real: float) -> void:
	var b: Dictionary = stage.blast
	var pts := [Vector2(stage.cx - stage.half * 0.35, FLOOR + 40.0), Vector2(stage.cx + stage.half * 0.35, FLOOR + 40.0), Vector2(stage.cx, FLOOR - 300.0)]
	for f in fighters:
		if is_instance_valid(f) and f.visible and not pinfo(f).get("out", false) and not f.blasted:
			var fx_ := clampf(f.position.x, b.l + 500.0, b.r - 500.0)
			var fz := clampf(f.z, b.bottom + 300.0, b.top - 350.0)
			pts.append(Vector2(fx_, FLOOR - fz - 110.0 * f.size_scale))
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	var need := r.size + Vector2(700, 480)
	var zoom := clampf(minf(Game.W / need.x, Game.H / need.y), 0.4, 0.9)
	if phase == "ko" or overlay == "results":
		zoom = minf(zoom * 1.2, 1.1)
	var zl := lerpf(cam.zoom.x / (1.0 + cam_punch), zoom, 1.0 - exp(-real * 3.5))
	cam_punch = maxf(0.0, cam_punch - real * 0.4)
	cam.zoom = Vector2(zl, zl) * (1.0 + cam_punch)
	var c := r.get_center() + Vector2(0, 20.0)
	var hw := Game.W * 0.5 / zl
	var hh := Game.H * 0.5 / zl
	c.x = clampf(c.x, b.l + hw * 0.6, b.r - hw * 0.6)
	c.y = clampf(c.y, FLOOR - b.top + hh * 0.6, FLOOR - b.bottom - hh)
	cam.position = cam.position.lerp(c, 1.0 - exp(-real * 5.0))
	for l in bg_layers:
		var k: float = l[1]
		l[0].position = Vector2((cam.position.x - aw * 0.5) * k, (cam.position.y - 470.0) * k * 0.6 + float(l[0].get_meta("oy", 0.0)))
		if l[0].has_meta("sky"):
			l[0].position = Vector2.ZERO
	shake = maxf(0.0, shake - real * 30.0)
	if dim > 0.0 or dimmer.get_meta("was", false):
		dim = maxf(0.0, dim - real * 1.6)
		dimmer.set_meta("was", dim > 0.0)
		dimmer.queue_redraw()
	var tt := Time.get_ticks_msec() / 1000.0
	cam.offset = Vector2(sin(tt * 47.0), sin(tt * 59.0 + 1.3)) * shake


func world_to_screen(p: Vector2) -> Vector2:
	return (p - cam.get_screen_center_position()) * cam.zoom + Vector2(Game.W * 0.5, Game.H * 0.5)


func add_shake(a: float) -> void:
	if fighters.size() > 2:
		a *= 0.6
	shake = maxf(shake, a)
	if net_role == "host":
		net_events.append(["shake", a])


# ------------------------------------------------------------------ Schnittstelle für Kämpfer

func clamp_position(f, pos: Vector2) -> Vector2:
	if smash:
		pos.y = FLOOR
		return pos
	pos.y = clampf(pos.y, Y_MIN, Y_MAX)
	if scroller:
		var cx: float = cam.position.x
		var lim := 690.0
		if pinfo(f).get("mob", false):
			if not f.get_meta("entered", false) and absf(pos.x - cx) < 660.0:
				f.set_meta("entered", true)
			lim = 690.0 if f.get_meta("entered", false) else 880.0
		pos.x = clampf(pos.x, maxf(cx - lim, 40.0), minf(cx + lim, level_len - 40.0))
		return pos
	if open_edges:
		if pos.x < edge_l or pos.x > edge_r:
			var safe: bool = f.state in [S.IDLE, S.WALK, S.BLOCK, S.BLOCKSTUN, S.GRABBING, S.GRABBED, S.STUN, S.VICTORY] or (f.state == S.ATTACK and f.z <= 0.5)
			if safe or f.invuln > 1.0:
				pos.x = clampf(pos.x, edge_l, edge_r)
			elif f.z <= 0.5 and f.state != S.FALLING and f.state != S.AIR:
				f.start_fall()
			pos.x = clampf(pos.x, edge_l - 260.0, edge_r + 260.0)
		return pos
	if pct_mode and f is Fighter and f.state in [S.KNOCKDOWN, S.DEAD, S.FALLING] and (absf(f.vel.x) > 640.0 or pos.x < 40.0 - 30.0 or pos.x > aw - 10.0):
		if (pos.x < 40.0 or pos.x > aw - 40.0) and not broke_wall.get(f, false):
			broke_wall[f] = true
			var wx := 40.0 if pos.x < 40.0 else aw - 40.0
			fx.debris(Vector2(wx, pos.y - 120.0), Color(0.35, 0.3, 0.45))
			fx.impact(Vector2(wx, pos.y - 120.0 - f.z), Color(1, 0.6, 0.2), true)
			fx.popup(Vector2(wx, pos.y - 260.0), "WANDDURCHBRUCH!", Color(1, 0.55, 0.2), 40)
			add_shake(10.0)
			Game.play_sfx("explode", -4.0)
		return pos
	pos.x = clampf(pos.x, 40.0, aw - 40.0)
	return pos


func check_blast(f) -> void:
	## Smash-K.O.: seitlich aus dem Bild oder in den Himmel geschleudert
	if smash:
		_check_blast_smash(f)
		return
	var bl := -420.0
	var br := aw + 420.0
	var kind := ""
	if f.position.x < bl or f.position.x > br:
		kind = "side"
	elif f.z > 1150.0:
		kind = "star"
	if kind == "":
		return
	if tut:
		tut.respawn(f)
		return
	var col: Color = f.col_accent
	var p: Vector2 = Vector2(clampf(f.position.x, cam.position.x - 560.0, cam.position.x + 560.0), f.position.y - 120.0)
	if kind == "side":
		fx.blast(p, -1 if f.position.x < bl else 1, col)
		add_shake(14.0)
		Game.play_sfx("blast", 0.0)
		Game.play_sfx("crowd_ooh", -9.0)
	else:
		fx.star_ko(Vector2(f.position.x, f.position.y - 700.0), col)
		Game.play_sfx("star", -2.0)
		Game.play_sfx("crowd_ooh", -10.0)
	broke_wall.erase(f)
	f.blast_out()


func _check_blast_smash(f) -> void:
	if f.blasted or (f.state == S.DEAD and not f.visible):
		return
	var b: Dictionary = stage.blast
	var kind := ""
	if f.position.x < b.l or f.position.x > b.r:
		kind = "side"
	elif f.z < b.bottom:
		kind = "bottom"
	elif f.z > b.top:
		kind = "star" if randf() < 0.6 else "side"
	if kind == "":
		return
	var col: Color = f.col_accent
	var vx := clampf(f.position.x, cam.position.x - 600.0, cam.position.x + 600.0)
	var vy := clampf(FLOOR - f.z, cam.position.y - 300.0, cam.position.y + 300.0)
	if kind == "star":
		fx.star_ko(Vector2(f.position.x, FLOOR - f.z + 400.0), col)
		Game.play_sfx("star", -2.0)
		Game.play_sfx("crowd_ooh", -10.0)
		_cm_t = 0.0
		comment("sternko", 0.9)
		var la = f.last_attacker if "last_attacker" in f else null
		if la and is_instance_valid(la) and la != f and la.ctrl and not la.ctrl.device in ["cpu", "net"] and net_role != "client":
			if AchMod.grant("sternko"):
				fx.popup(Vector2(cam.position.x, cam.position.y - 250), "ERFOLG: BIS ZU DEN STERNEN!", UI_GOLD, 40)
	else:
		var dirx := -1 if f.position.x < stage.cx else 1
		if kind == "bottom":
			dirx = -1 if f.position.x < stage.cx else 1
		fx.blast(Vector2(vx, vy), dirx, col)
		add_shake(14.0)
		punch(0.05)
		screen_flash = maxf(screen_flash, 0.12)
		Game.play_sfx("blast", 0.0)
		Game.play_sfx("crowd_ooh", -9.0)
	if f.dying:
		# Ausdauer-K.O. fliegt raus
		f.blasted = true
		f.visible = false
		f.kbv = Vector2.ZERO
		f._set_state(S.DEAD)
		f.st = 0.35
	else:
		f.blast_out()


func clamp_item(pos: Vector2) -> Vector2:
	if smash:
		pos.y = FLOOR
		pos.x = clampf(pos.x, stage.stage_l + 50.0, stage.stage_r - 50.0)
		return pos
	pos.y = clampf(pos.y, Y_MIN, Y_MAX)
	if scroller:
		pos.x = clampf(pos.x, cam.position.x - 620.0, cam.position.x + 620.0)
	else:
		pos.x = clampf(pos.x, edge_l if open_edges else 40.0, edge_r if open_edges else aw - 40.0)
	return pos


func _opponent(f, o) -> bool:
	if not is_instance_valid(f) or o == f or not is_instance_valid(o) or o.team == f.team:
		return false
	var info: Dictionary = pinfo(o)
	return not info.get("out", false) and o.visible


func get_hittables(f) -> Array:
	var arr := []
	for o in fighters:
		if _opponent(f, o):
			arr.append(o)
	if not pinfo(f).get("mob", false):
		for c in crates:
			if is_instance_valid(c):
				arr.append(c)
	return arr


func nearest_opponent(f, maxd: float):
	var best = null
	var bd := maxd
	for o in fighters:
		if not _opponent(f, o) or o.dying or o.state == S.FALLING:
			continue
		var d := absf(o.position.x - f.position.x) + absf(o.position.y - f.position.y) * 1.5
		if smash:
			d = absf(o.position.x - f.position.x) + absf(o.z - f.z) * 0.8
		if d < bd:
			bd = d
			best = o
	return best


func pick_target(f):
	var cands := []
	for o in fighters:
		if _opponent(f, o) and o.alive():
			cands.append(o)
	if cands.is_empty():
		return null
	if randf() < 0.65:
		return nearest_opponent(f, 99999.0)
	return cands[randi() % cands.size()]


func threat_near(f, r: float):
	for o in fighters:
		if not _opponent(f, o):
			continue
		if o.state == S.ATTACK and o.st < o.attack.get("a0", 0.0) + 0.05 and absf(o.position.x - f.position.x) < r and absf(o.position.y - f.position.y) < 50.0 and absf(o.z - f.z) < 200.0:
			if signf(f.position.x - o.position.x) == o.facing:
				return o
	for p in world.get_children():
		if p is Node2D and p.get_script() == ProjScript and p.shooter != f and is_instance_valid(p.shooter) and p.shooter.team != f.team:
			if absf(p.position.x - f.position.x) < r * 1.6 and absf(p.position.y - f.position.y) < 50.0 and signf(f.position.x - p.position.x) == p.dir:
				return p
	return null


func count_opponents_near(f, r: float) -> int:
	var n := 0
	for o in fighters:
		if _opponent(f, o) and o.alive() and o.position.distance_to(f.position) < r:
			n += 1
	return n


# ------------------------------------------------------------------ Treffer

func on_hit(att, tgt, info: Dictionary, res: String) -> void:
	var heavy: bool = info.get("heavy", false)
	var p: Vector2 = tgt.position + Vector2(-att.facing * 12.0, -110.0 * tgt.get_size_scale() - tgt.z)
	match res:
		"blocked":
			_hitlag(att, tgt, 0.05)
			fx.block_spark(p)
		"parried":
			_hitlag(att, tgt, 0.14)
			fx.ring(p, Color(0.5, 0.9, 1.0), 90.0)
			fx.popup(tgt.position + Vector2(0, -220), "PARIERT!", Color(0.5, 0.9, 1.0))
		_:
			var strong := heavy or res == "counter"
			if smash:
				strong = strong or float(info.get("dmg", 0.0)) >= 11.0 or (tgt is Fighter and tgt.state == S.KNOCKDOWN)
				_hitlag(att, tgt, clampf((float(info.get("dmg", 0.0)) * 0.65 + 6.0) / 60.0, 0.06, 0.28))
			else:
				_hitlag(att, tgt, (0.09 if strong else 0.045) + minf(float(info.get("dmg", 0.0)), 30.0) * 0.0015)
			if strong:
				add_shake(6.0)
				var ko: bool = tgt is Fighter and tgt.dying
				fx.impact(p, att.col_accent if att is Fighter else Color(1, 0.9, 0.3), ko or res == "counter")
				punch(0.06 if ko else 0.035)
				for l in bg_layers:
					if "hype" in l[0]:
						l[0].hype = minf(1.0, l[0].hype + (0.8 if ko else 0.25))
				crowd_hype(0.8 if ko else 0.25)
				if ko:
					comment("treffer", 0.35)
			fx.spark(p, strong, att.col_accent.lightened(0.4) if att is Fighter else Color(1, 0.95, 0.4))
			if res == "counter":
				fx.popup(tgt.position + Vector2(0, -230), "KONTER!", Color(1, 0.35, 0.3), 40)
				Game.play_sfx("counter", -4.0)
			if pct_mode and tgt is Fighter and tgt.state == S.KNOCKDOWN and _will_blast(tgt):
				_hitlag(att, tgt, 0.22)
				fx.impact(p, att.col_accent if att is Fighter else Color(1, 0.9, 0.3), true)
				punch(0.08)
				set_dim(0.7)
				if pinfo(tgt).get("stocks", 1) <= 1 and _alive_sides().size() <= 2 and slowmo_t <= 0.0:
					Engine.time_scale = 0.3
					slowmo_t = 0.8
					screen_flash = 0.2
			if tgt is Fighter and tgt.dying and slowmo_t <= 0.0 and not pinfo(tgt).get("mob", false):
				if mode == "arcade" or (pinfo(tgt).get("stocks", 1) <= 1 and _alive_sides().size() <= 2 and mode != "training"):
					Engine.time_scale = 0.3
					slowmo_t = 1.0
					set_dim(1.0)
					screen_flash = 0.25
			if att is Fighter and tgt is Fighter:
				hud.add_combo(att, info.get("dmg", 0.0))
				if scroller and not pinfo(att).get("mob", false):
					score += int(info.get("dmg", 0.0) * 10.0)
				if att.ctrl:
					Game.rumble(att.ctrl.device, 0.2, 0.3 if strong else 0.0, 0.08)
	if party and net_role != "client":
		party.on_hit(att, tgt, info, res)


# ------------------------------------------------------------------ Live-Kommentar & Publikum

var _cm_t := 0.0                 # Abstand zwischen Kommentaren
var _first_ko := true
var _ko_log := []                # [Zeit, Angreifer]
var _streak := {}                # Angreifer -> K.O.s ohne eigenen Fall
var _ten_said := false
var match_secs := 0.0
var _intense := false


## Erfolge und Tagesaufgabe nach dem Match
func _check_achievements(winner) -> void:
	var new := []
	var secs := match_secs
	for f in fighters:
		if not (is_instance_valid(f) and f.ctrl and not f.ctrl.device in ["cpu", "net"] and not pinfo(f).get("mob", false)):
			continue
		var won: bool = f == winner or (mode == "team" and winner and f.team == winner.team)
		var st: int = int(Game.match.get("stocks", 0)) if int(Game.match.get("stocks", 0)) > 0 else int(Game.settings.stocks)
		for id in AchMod.on_match(mode, stage_name, str(f.data.id), won, int(f.stats.kos), int(f.stats.falls), st if uses_stocks() else 0, secs, net_role != "offline"):
			if not id in new:
				new.append(id)
		if won and Game.match.get("daily", false) and AchMod.daily_won():
			results.daily = true
			for id in ["tagesheld"] + (["tagesheld_7"] if int(Game.settings.ach_prog.dailies) >= 7 else []):
				if AchMod.grant(id):
					new.append(id)
	_add_ach(new)


func _add_ach(new: Array) -> void:
	if new.is_empty():
		return
	var cur: Array = results.get("ach", [])
	results.ach = cur + new
	Game.play_sfx("star", -4.0, 1.3)
	_cm_t = 0.0
	comment("erfolg")


func crowd_hype(v: float) -> void:
	for l in bg_layers:
		if "hype" in l[0]:
			l[0].hype = minf(1.0, l[0].hype + v)
	if world3d and world3d.stage3d:
		world3d.stage3d.hype = minf(1.0, world3d.stage3d.hype + v)


## Ansager kommentiert das Geschehen (nicht zu oft, nie über anderen Ansagen)
func comment(key: String, chance := 1.0) -> void:
	if net_role == "client" or Game.match.get("balance", false) or mode == "training":
		return
	if _cm_t > 0.0 or randf() > chance or Game.voice_busy():
		return
	_cm_t = 4.0
	Game.announce("cm_" + key)
	if net_role == "host":
		net_events.append(["say", "cm_" + key])


func _comment_ko(f) -> void:
	var att = f.last_attacker if "last_attacker" in f else null
	var now := Time.get_ticks_msec() / 1000.0
	crowd_hype(1.0)
	_streak[f] = 0
	if _first_ko:
		_first_ko = false
		comment("erster_ko", 0.8)
		return
	if att and is_instance_valid(att) and att != f:
		_streak[att] = int(_streak.get(att, 0)) + 1
		_ko_log.append([now, att])
		var recent := 0
		for e in _ko_log:
			if now - float(e[0]) < 3.0 and e[1] == att:
				recent += 1
		if recent >= 2:
			comment("doppel_ko")
			return
		if int(_streak[att]) >= 3:
			comment("unaufhaltsam", 0.8)
			return
		if uses_stocks() and int(pinfo(att).get("stocks", 9)) == 1 and int(pinfo(f).get("stocks", 0)) >= 2:
			comment("comeback", 0.9)
			return
	if absf(f.position.y) > 1400.0 or f.position.y < -300.0:
		comment("weit", 0.7)
		return
	comment("ko_" + str(randi() % 3), 0.5)


func _comment_tick(real: float) -> void:
	_cm_t = maxf(0.0, _cm_t - real)
	if phase == "fight":
		match_secs += real
	# Musik zieht an: Schlussphase (letzte Leben im Duell oder letzte 20 Sekunden)
	if smash and phase == "fight" and not _intense:
		var sides := _alive_sides()
		var last := false
		if uses_stocks() and sides.size() == 2:
			last = true
			for f in fighters:
				if is_instance_valid(f) and not pinfo(f).get("out", false) and not pinfo(f).get("mob", false) and int(pinfo(f).get("stocks", 9)) > 1:
					last = false
		if last or (time_left > 0.0 and time_left < 20.0):
			_intense = true
			Game.music_intense(true)
	if phase == "fight" and time_left > 0.0 and time_left < 10.5 and not _ten_said:
		_ten_said = true
		_cm_t = 0.0
		comment("zehn_sekunden")


func _will_blast(f) -> bool:
	if smash:
		return f.has_method("predict_blast") and f.predict_blast()
	var t_air: float = 2.0 * maxf(f.vz, 0.0) / 2000.0 + 0.3
	var x: float = f.position.x + f.vel.x * t_air
	var peak: float = f.z + maxf(f.vz, 0.0) * maxf(f.vz, 0.0) / 4000.0
	return x < -420.0 or x > aw + 420.0 or peak > 1150.0


func party_goal(f):
	return party.bot_goal(f) if party else null


func _hitlag(att, tgt, t: float) -> void:
	## Nur Angreifer und Getroffener frieren kurz ein – alle anderen laufen weiter (wie Smash).
	if att is Fighter:
		att.hitlag = maxf(att.hitlag, t)
	if tgt is Fighter:
		tgt.hitlag = maxf(tgt.hitlag, t)


func spawn_projectile(f, a: Dictionary) -> void:
	var t: String = a.get("type", "projectile")
	var count := int(a.get("count", 1))
	for i in count:
		var p = ProjScript.new()
		p.setup_from(f, a, 0.0)
		if t == "pull":
			p.kind = "pull"
			p.shape = "hook"
			p.speed = 1000.0
			p.life = 0.55
		elif t == "wave":
			p.kind = "wave"
			p.speed = 640.0
			p.col = f.col_accent
			p.life = 1.0
			p.max_hits = 4
		p.set_meta("nid", _nid())
		if count > 1:
			if a.get("spread", false):
				p.vy = (i - (count - 1) * 0.5) * 90.0
			else:
				p.position.x -= f.facing * i * 46.0
		world.add_child(p)
	Game.play_sfx("zap", -6.0, 1.2 if t == "projectile" else 0.8)


func spawn_trap(f, a: Dictionary) -> void:
	if traps.has(f) and is_instance_valid(traps[f]):
		traps[f].queue_free()
	var p = ProjScript.new()
	p.world = self
	p.shooter = f
	p.kind = "trap"
	p.dmg = float(a.get("dmg", 14.0)) * f.eff_power()
	p.life = 12.0
	p.position = clamp_item(f.position + Vector2(f.facing * 90.0, 0))
	p.set_meta("nid", _nid())
	world.add_child(p)
	traps[f] = p
	Game.play_sfx("item", -8.0, 0.6)


func explosion(pos: Vector2, owner, dmg: float, pz := 0.0) -> void:
	fx.explosion(pos + Vector2(0, -pz) if smash else pos)
	Game.play_sfx("explode", -2.0)
	add_shake(10.0)
	for o in fighters:
		if not is_instance_valid(o) or not o.can_be_hit():
			continue
		if owner and is_instance_valid(owner) and (o == owner or o.team == owner.team):
			continue
		var near := Vector2(o.position.x - pos.x, (o.position.y - pos.y) * 1.6).length() < 150.0
		if smash:
			near = Vector2(o.position.x - pos.x, o.z - pz).length() < 170.0
		if near:
			var d := 1 if o.position.x >= pos.x else -1
			var info := {"dmg": dmg, "knock": 360.0, "launch": 640.0, "heavy": true, "unblockable": true}
			o.take_hit(info, d, owner if owner and is_instance_valid(owner) else o)
			o.hitlag = maxf(o.hitlag, 0.08)


func punch(a: float) -> void:
	cam_punch = maxf(cam_punch, a)
	if net_role == "host":
		net_events.append(["punch", a])


func set_dim(a: float) -> void:
	dim = maxf(dim, a)
	if net_role == "host":
		net_events.append(["dim", a])


func super_start(f, name: String) -> void:
	hitstop = 0.9
	set_dim(1.6)
	punch(0.08)
	screen_flash = 0.15
	hud.cutin(f, name)
	Game.play_sfx("special", 0.0, 0.8)


func super_fire(f, t: String) -> void:
	screen_flash = 0.3
	add_shake(12.0)
	match t:
		"screen":
			var info := {"dmg": 24.0 * f.eff_power(), "knock": 380.0, "launch": 580.0, "heavy": true, "unblockable": true}
			for o in fighters:
				if _opponent(f, o) and o.can_be_hit() and absf(o.position.x - cam.position.x) < 900.0:
					var d := 1 if o.position.x >= f.position.x else -1
					var res: String = o.take_hit(info, d, f)
					on_hit(f, o, info, res)
			Game.play_sfx("explode", 0.0, 0.8)
		"barrage":
			var tg = nearest_opponent(f, 900.0)
			if tg:
				f.position = clamp_position(f, tg.position + Vector2(-tg.facing * 70.0, 0))
				f.facing = 1 if tg.position.x >= f.position.x else -1
				if smash:
					f.z = tg.z
					f.on_floor = tg.on_floor
					f.plat = tg.plat
				f.ghost_t = 0.3
				sequences.append({"f": f, "tg": tg, "n": 0, "t": 0.0})
				tg._set_state(S.STUN)
				tg.stun_t = 1.6
		"rain":
			var k := 0
			for o in fighters:
				if _opponent(f, o) and o.alive():
					for j in 4:
						var p = ProjScript.new()
						p.world = self
						p.shooter = f
						p.kind = "rain"
						p.dmg = 15.0 * f.eff_power()
						p.col = f.col_accent
						p.shape = "clapper"
						p.position = clamp_item(o.position + Vector2(randf_range(-45, 45), randf_range(-15, 15)))
						p.z = 700.0 + (k * 4 + j) * 120.0
						p.life = 5.0
						p.set_meta("nid", _nid())
						world.add_child(p)
					k += 1


func _update_sequences(delta: float) -> void:
	for s in sequences:
		s.t -= delta
		if s.t > 0.0:
			continue
		var f = s.f
		var tg = s.tg
		if not is_instance_valid(f) or not is_instance_valid(tg):
			s.n = 99
			continue
		s.t = 0.07
		s.n += 1
		var last: bool = s.n >= 10
		var info := {"dmg": (14.0 if last else 3.0) * f.eff_power(), "stun": 0.4, "unblockable": true}
		if last:
			info.merge({"knock": 420.0, "launch": 760.0, "heavy": true})
		f.attack = {"pose": ["jab", "cross", "hook", "kick", "upper"][s.n % 5], "dur": 0.1, "a0": 0.0, "a1": 0.0}
		f.st = 0.05
		tg.invuln = 0.0
		var res: String = tg.take_hit(info, f.facing, f)
		on_hit(f, tg, info, res)
		if not last and tg.state == S.HURT:
			tg.position = f.position + Vector2(f.facing * 70.0, 0)
	sequences = sequences.filter(func(s): return s.n < 10)


# ------------------------------------------------------------------ Items

func _update_items(delta: float) -> void:
	items = items.filter(func(i): return is_instance_valid(i))
	if Game.settings.items and Game.match.get("items", true) and mode in ["brawl", "team", "arcade"]:
		item_timer -= delta
		if item_timer <= 0.0:
			var lvl := clampi(int(Game.settings.get("items_level", 2)), 1, 3)
			item_timer = (randf_range(6.0, 11.0) if mode != "arcade" else randf_range(12.0, 18.0)) * [1.0, 1.8, 1.0, 0.55][lvl]
			var ground := 0
			for it in items:
				if it.mode == "ground":
					ground += 1
			if ground < [0, 2, 3, 5][lvl]:
				var k: String = ItemScript.SPAWN_TABLE[randi() % ItemScript.SPAWN_TABLE.size()]
				var si: Array = ItemScript.STAGE_ITEMS.get(stage_name, [])
				if si.size() > 0 and randf() < 0.4:
					k = si[randi() % si.size()]
				var x := randf_range((edge_l if open_edges else 0.0) + 120.0, (edge_r if open_edges else aw) - 120.0)
				spawn_item(k, Vector2(x, randf_range(Y_MIN + 20, Y_MAX - 20)), true)
	# Essen und Power-ups sofort einsammeln
	for it in items:
		if not is_instance_valid(it) or it.mode != "ground":
			continue
		var info: Dictionary = it.kind_info()
		if not (info.type in ["food", "power"]):
			continue
		for f in fighters:
			if not is_instance_valid(f) or f.dying or not f.visible or pinfo(f).get("mob", false):
				continue
			if absf(f.position.x - it.position.x) < 50.0 and absf(f.position.y - it.position.y) < 36.0 and f.z < 40.0:
				if info.has("heal"): f.heal(info.heal)
				if info.has("meter"): f.meter = 100.0
				if info.has("invuln"): f.invuln = info.invuln
				if info.has("life"): pinfo(f).stocks += 1
				fx.popup(it.position + Vector2(0, -90), info.label, Color(0.5, 1, 0.5))
				Game.play_sfx("pickup", -4.0)
				it.queue_free()
				break


func spawn_item(k: String, pos: Vector2, from_sky := true) -> void:
	var it = ItemScript.new()
	it.world = self
	it.setup(k)
	it.position = clamp_item(pos)
	if from_sky:
		it.mode = "falling"
		it.z = 700.0
	it.set_meta("nid", _nid())
	world.add_child(it)
	items.append(it)


func item_near(f, r := 70.0):
	for it in items:
		if is_instance_valid(it) and it.mode == "ground" and it.kind_info().type in ["weapon", "throw"]:
			if absf(it.position.x - f.position.x) < r and absf(it.position.y - f.position.y) < r * 0.6:
				return it
	return null


func pick_item(f, it) -> void:
	it.mode = "held"
	it.visible = false
	f.held_item = it
	Game.play_sfx("item", -4.0)
	fx.popup(f.position + Vector2(0, -230), str(it.kind_info().label).to_upper(), Color(1, 1, 0.6), 26)


func throw_item(f, it) -> void:
	it.throw_from(f)


func drop_item(f, it) -> void:
	it.mode = "ground"
	it.visible = true
	it.life = 8.0
	it.position = clamp_item(f.position + Vector2(-f.facing * 40.0, 0))


func break_item(it) -> void:
	fx.debris(it.position + Vector2(0, -60), Color(0.7, 0.5, 0.3))
	Game.play_sfx("hit_heavy", -6.0, 1.3)
	it.queue_free()


# ------------------------------------------------------------------ Training

func _update_training() -> void:
	if fighters.size() < 2:
		return
	var d = fighters[1]
	var p = fighters[0]
	if tut:
		tut.update(get_process_delta_time())
	for f in [d, p]:
		if f.state in [S.IDLE, S.WALK, S.BLOCK] and f.hp < f.max_hp:
			f.hp = minf(f.max_hp, f.hp + 60.0 * get_process_delta_time())
	p.meter = maxf(p.meter, 0.0)


# ------------------------------------------------------------------ Straßen-Modus

func _setup_street() -> void:
	if mode == "adventure":
		_setup_adventure()
		return
	waves = [
		{"x": 1000.0, "count": 3}, {"x": 2200.0, "count": 4}, {"x": 3400.0, "count": 5},
		{"x": 4600.0, "count": 6}, {"x": 5760.0, "count": 3, "boss": true}]
	var used := []
	for f in fighters:
		used.append(f.idx)
	for i in Game.characters.size():
		if not (i in used):
			mob_pool.append(i)
	mob_pool.shuffle()
	var drops := ["cola", "bat", "pizza", "oneup", "bomb", "doener", "tripod", "doener", "energy", "pizza"]
	var cx := [700.0, 1400.0, 1800.0, 2700.0, 3000.0, 3800.0, 4250.0, 4900.0, 5300.0, 5600.0]
	for k in cx.size():
		var c = CrateScript.new()
		c.world = self
		c.drop = drops[k]
		c.position = Vector2(cx[k], 455.0 + (k % 3) * 25.0)
		world.add_child(c)
		crates.append(c)
	for f in fighters:
		pinfo(f).stocks = 3


func _setup_adventure() -> void:
	waves = []
	for w in chapter.waves:
		var e: Dictionary = w.duplicate(true)
		e["count"] = e.mobs.size()
		if e.has("boss"):
			e["boss_id"] = e.boss
			e["boss"] = true
		waves.append(e)
	var drops: Array = chapter.crates
	for k in drops.size():
		var c = CrateScript.new()
		c.world = self
		c.drop = drops[k]
		c.position = Vector2(600.0 + k * (level_len - 1200.0) / maxf(drops.size() - 1, 1) + randf_range(-80, 80), 455.0 + (k % 3) * 25.0)
		world.add_child(c)
		crates.append(c)
	for f in fighters:
		pinfo(f).stocks = 3


func _resolve_char(id: String) -> int:
	for k in Game.mobs.size():
		if Game.mobs[k].id == id:
			return Game.MOB_BASE + k
	return Game.char_index(id)


var _phase2 := false
var _phase3 := false


func _update_street(delta: float) -> void:
	# Finale: Dr. Änderung ruft Verstärkung und wird wütend
	if mode == "adventure" and boss and is_instance_valid(boss) and chapter.waves[-1].get("final", false):
		var r: float = boss.hp / boss.max_hp
		if r < 0.6 and not _phase2:
			_phase2 = true
			hud.message("\"KLEINE KORREKTURSCHLEIFE!\"", "Dr. Änderung ruft Verstärkung", 1.6)
			for k in 2 + fighters.size() / 3:
				spawn_queue.append({"boss": false, "side": 1 if k % 2 == 0 else -1, "mob": ["SUIT", "CLOCK", "SPAM"][k % 3]})
		if r < 0.3 and not _phase3:
			_phase3 = true
			boss.buff_t = 999.0
			hud.message("\"ALLES NOCHMAL VON VORN!\"", "Dr. Änderung ist wütend!", 1.6)
			set_dim(1.0)
			for k in 3:
				spawn_queue.append({"boss": false, "side": 1 if k % 2 == 0 else -1, "mob": ["BUG", "SUIT", "SPAM"][k % 3]})
	crates = crates.filter(func(c): return is_instance_valid(c))
	show_go = false
	var mobs := 0
	for f in fighters:
		if pinfo(f).get("mob", false):
			mobs += 1
	if wave_active:
		spawn_timer -= delta
		if spawn_queue.size() > 0 and spawn_timer <= 0.0:
			_spawn_mob(spawn_queue.pop_front())
			spawn_timer = 0.5
		if spawn_queue.is_empty() and mobs == 0:
			wave_active = false
			lock_x = -1.0
			var w: Dictionary = waves[wave_idx]
			wave_idx += 1
			if w.get("boss", false):
				_finish("KAPITEL GESCHAFFT!" if mode == "adventure" else "STAGE CLEAR!")
				return
			score += 1000
			for f in fighters:
				if is_instance_valid(f) and not pinfo(f).get("out", false):
					f.heal(25.0)
			hud.message("GESCHAFFT!", "+1000 · +25 HP", 1.2)
	elif wave_idx < waves.size():
		var w: Dictionary = waves[wave_idx]
		var wx: float = minf(w.x, level_len - 727.0)
		if cam.position.x >= wx - 30.0:
			wave_active = true
			lock_x = wx
			spawn_queue.clear()
			var humans := 0
			for f in fighters:
				if not pinfo(f).get("mob", false):
					humans += 1
			var cnt: int = w.count + maxi(0, humans - 1)
			for k in cnt:
				var e := {"boss": false, "side": 1 if k % 2 == 0 else -1}
				if w.has("mobs"):
					e["mob"] = w.mobs[k % w.mobs.size()]
				spawn_queue.append(e)
			if w.get("boss", false):
				spawn_queue.push_front({"boss": true, "side": 1, "id": w.get("boss_id", ""), "name": w.get("boss_name", ""), "final": w.get("final", false)})
			spawn_timer = 0.3
			hud.message("RUNDE %d" % (wave_idx + 1) if not w.get("boss", false) else "BOSS!", "", 1.0)
		else:
			show_go = wave_idx > 0


func _spawn_mob(info: Dictionary) -> void:
	if mob_pool.is_empty():
		for i in Game.characters.size():
			mob_pool.append(i)
		mob_pool.shuffle()
	var idx: int = mob_pool.pop_front()
	if info.has("mob"):
		idx = _resolve_char(info.mob)
	if info.get("id", "") != "":
		idx = _resolve_char(info.id)
	var f = FighterScript.new()
	var lvl := clampi(Game.settings.cpu_level - 1 + int(wave_idx / 2), 1, 5)
	var humans := 0
	for o in fighters:
		if not pinfo(o).get("mob", false):
			humans += 1
	if info.boss:
		var hpb := 320.0
		var scl := 1.35
		if mode == "adventure":
			var chn := int(Game.adventure.get("chapter", 0))
			hpb = 200.0 + 70.0 * humans + chn * 30.0
			if info.get("final", false):
				hpb = 380.0 + 120.0 * humans
				scl = 1.55
		f.setup(idx, {"team": 9, "slot": 20, "hp": hpb, "scale": scl, "boss": true})
		if info.get("name", "") != "":
			f.data = f.data.duplicate()
			f.data.name = info.name
			f.data.short = info.name
		if mode == "adventure" and idx < Game.MOB_BASE:
			f.set_meta("hypno", true)
		boss = f
		lvl = clampi(Game.settings.cpu_level + (1 if mode != "adventure" or info.get("final", false) else 0), 1, 5)
	else:
		f.setup(idx, {"team": 9, "slot": 20, "hp": 40.0 + wave_idx * 8.0 + (int(Game.adventure.get("chapter", 0)) * 6.0 if mode == "adventure" else 0.0)})
		f.power *= 0.8
	f.world = self
	var c = ControlsScript.new()
	c.device = "cpu"
	f.ctrl = c
	var b = BrainScript.new()
	b.setup(lvl)
	b.mob = not info.boss
	if not info.boss:
		b.aggression *= 0.7
	f.brain = b
	f.position = Vector2(cam.position.x + info.side * 800.0, randf_range(Y_MIN + 30.0, Y_MAX - 20.0))
	f.facing = -info.side
	f.died.connect(_on_died)
	world.add_child(f)
	fighters.append(f)
	pinfos[f] = {"slot": 20, "cpu": true, "stocks": 1, "out": false, "mob": true}
	if info.boss:
		hud.message("BOSS: " + str(f.data.name).to_upper(), "\"" + str(f.data.nickname) + "\"", 1.8)
		Game.play_music("boss")


# ------------------------------------------------------------------ Test-Ausgabe

var _log_t := 0.0

func _bot_log(delta: float) -> void:
	_log_t += delta
	if _log_t < (0.2 if Game.main and "--recover" in Game.main._args else 3.0):
		return
	_log_t = 0.0
	var s := "t mode=%s alive=%d " % [mode, _alive_sides().size()]
	for f in fighters:
		if is_instance_valid(f) and not pinfo(f).get("mob", false):
			s += "[%s hp=%d pct=%d st=%d k=%d m=%d" % [f.data.short, int(f.hp), int(f.pct), pinfo(f).stocks, f.stats.kos, int(f.meter)]
			if smash:
				s += " x=%d z=%d s=%s" % [int(f.position.x), int(f.z), S.keys()[f.state]]
			s += "] "
	if scroller:
		s += "wave=%d mobs=%d cam=%d" % [wave_idx, fighters.size(), int(cam.position.x)]
		if boss and is_instance_valid(boss):
			s += " boss=%d/%d" % [int(boss.hp), int(boss.max_hp)]
	print(s)



# ------------------------------------------------------------------ Online: Host

func _nid() -> int:
	next_nid = (next_nid % 60000) + 1
	return next_nid


func net_event(ev: Array) -> void:
	if net_role == "host":
		net_events.append(ev)


func _exit_tree() -> void:
	if net_role == "host":
		Game.sfx_hook = Callable()
	Engine.time_scale = 1.0


func _net_host(real: float) -> void:
	for pk in Online.read_packets():
		var data: PackedByteArray = pk[1]
		if data.size() >= 13 and data[0] == 2:
			_apply_input(int(pk[0]), data)
	# Snapshot 30x pro Sekunde
	snap_t += real
	if snap_t >= 1.0 / 30.0 and not pid_fighter.is_empty():
		snap_t = 0.0
		var s := _net_snapshot()
		for pid in pid_fighter:
			Online.send_packet(s, pid, false)
	if not net_events.is_empty():
		var bytes := PackedByteArray([3])
		bytes.append_array(var_to_bytes(net_events))
		for pid in pid_fighter:
			Online.send_packet(bytes, pid, true)
		net_events.clear()
	# Verbindungsabbrüche: Spieler wird zur CPU
	for pid in pid_fighter.keys():
		var f = pid_fighter[pid]
		if Online.peer_alive(pid):
			lost_t[pid] = 0.0
			continue
		lost_t[pid] = lost_t.get(pid, 0.0) + real
		if lost_t[pid] > 4.0 and is_instance_valid(f) and f.brain == null:
			var b = BrainScript.new()
			b.setup(3)
			f.brain = b
			f.ctrl.device = "cpu"
			pinfo(f).cpu = true
			fx.popup(f.position + Vector2(0, -240), "VERBINDUNG WEG – CPU ÜBERNIMMT", Color(1, 0.6, 0.3), 24)
			pid_fighter.erase(pid)


func _apply_input(pid: int, data: PackedByteArray) -> void:
	if not pid_fighter.has(pid):
		return
	var f = pid_fighter[pid]
	if not is_instance_valid(f) or f.ctrl == null:
		return
	var b := StreamPeerBuffer.new()
	b.data_array = data
	b.get_u8()
	b.get_u16()
	var mx := b.get_8() / 100.0
	var my := b.get_8() / 100.0
	var bits := b.get_u8()
	var c = f.ctrl
	c.net_move = Vector2(mx, my)
	var keys := ["P", "K", "S", "J", "B", "G", "X", "pause"]
	var last: Array = last_counts.get(pid, [0, 0, 0, 0, 0, 0, 0, 0])
	var now := []
	for i in 8:
		c.net_held[keys[i]] = (bits & (1 << i)) != 0
		var cnt := b.get_u8()
		now.append(cnt)
		if cnt != last[i] and keys[i] != "pause":
			c.net_press[keys[i]] = 1
	last_counts[pid] = now
	if b.get_available_bytes() >= 2:
		var kc := b.get_u8()
		c.k_dir = Vector2i(kc / 3 - 1, kc % 3 - 1)
		var fc := b.get_u8()
		c.analog = (fc & 32) != 0
		if (fc & 16) != 0:
			var f3 := fc & 15
			c.flick_dir = Vector2i(f3 / 3 - 1, f3 % 3 - 1)
			c.flick_t = c.t


func _net_snapshot() -> PackedByteArray:
	snap_seq = (snap_seq + 1) % 65536
	var b := StreamPeerBuffer.new()
	b.put_u8(1)
	b.put_u16(snap_seq)
	b.put_u8(maxi(PHASES.find(phase), 0))
	b.put_16(clampi(int(time_left * 10.0), -1, 32000))
	b.put_u8(clampi(int(screen_flash * 100.0), 0, 255))
	b.put_u8(round_wins[0])
	b.put_u8(round_wins[1])
	b.put_float(stage.t if smash else 0.0)
	b.put_u8(fighters.size())
	for f in fighters:
		f.net_write(b)
		var info: Dictionary = pinfo(f)
		b.put_u8(clampi(int(info.get("stocks", 0)), 0, 255))
		b.put_u8(1 if info.get("out", false) else 0)
	var its := []
	for it in items:
		if is_instance_valid(it) and it.has_meta("nid") and it.mode != "held":
			its.append(it)
	b.put_u8(mini(its.size(), 40))
	for i in mini(its.size(), 40):
		var it = its[i]
		b.put_u16(it.get_meta("nid"))
		b.put_u8(it.KINDS.keys().find(it.kind))
		b.put_u8(IMODES.find(it.mode))
		b.put_16(int(it.position.x * 2.0))
		b.put_16(int(it.position.y * 2.0))
		b.put_16(int(it.z * 2.0))
	var prs := []
	for n in world.get_children():
		if n.get_script() == ProjScript and n.has_meta("nid") and not n.is_queued_for_deletion():
			prs.append(n)
	b.put_u8(mini(prs.size(), 60))
	for i in mini(prs.size(), 60):
		var p = prs[i]
		b.put_u16(p.get_meta("nid"))
		b.put_u8(maxi(PKINDS.find(p.kind), 0))
		b.put_u8(maxi(PSHAPES.find(p.shape), 0))
		b.put_16(clampi(int(p.position.x * 2.0), -32000, 32000))
		b.put_16(clampi(int(p.position.y * 2.0), -32000, 32000))
		b.put_16(clampi(int(p.z * 2.0), -32000, 32000))
		b.put_8(p.dir)
		b.put_u8(int(p.col.r8))
		b.put_u8(int(p.col.g8))
		b.put_u8(int(p.col.b8))
		b.put_u8(clampi(int(p.life * 40.0), 0, 255))
		b.put_u8(1 if p.armed <= 0.0 else 0)
	if party:
		party.net_write(b)
	return b.data_array


# ------------------------------------------------------------------ Online: Client

func _net_client(real: float) -> void:
	# Eingaben an den Host (60x pro Sekunde, klein)
	Online.ping_tick(real)
	if client_ctrl:
		if local_fighter and is_instance_valid(local_fighter):
			client_ctrl.airborne = local_fighter.z > 1.0
		client_ctrl.poll(real)
		var b := StreamPeerBuffer.new()
		_in_seq = (_in_seq + 1) % 65536
		b.put_u8(2)
		b.put_u16(_in_seq)
		var m: Vector2 = client_ctrl.move if overlay == "" else Vector2.ZERO
		b.put_8(clampi(int(m.x * 100.0), -100, 100))
		b.put_8(clampi(int(m.y * 100.0), -100, 100))
		var keys := ["P", "K", "S", "J", "B", "G", "X", "pause"]
		var bits := 0
		for i in 8:
			if client_ctrl.is_held(keys[i]) and overlay == "":
				bits |= 1 << i
		b.put_u8(bits)
		for i in 8:
			b.put_u8(int(client_ctrl.press_count.get(keys[i], 0)) if overlay == "" else int(last_counts.get(i, 0)))
		if overlay == "":
			for i in 8:
				last_counts[i] = int(client_ctrl.press_count.get(keys[i], 0))
		# Smash: Richtung der Smash-Taste/C-Stick und Stick-Schnippen
		var kd: Vector2i = client_ctrl.k_dir
		b.put_u8((kd.x + 1) * 3 + (kd.y + 1))
		var fd: Vector2i = client_ctrl.flick_dir
		b.put_u8(((fd.x + 1) * 3 + (fd.y + 1)) | (16 if client_ctrl.flicked(0.09) else 0) | (32 if client_ctrl.analog else 0))
		Online.send_packet(b.data_array, 1, false)
	for pk in Online.read_packets():
		var data: PackedByteArray = pk[1]
		if data.is_empty():
			continue
		if data[0] == 1:
			_apply_snapshot(data)
		elif data[0] == 3:
			var evs = bytes_to_var(data.slice(1))
			if evs is Array:
				for e in evs:
					_replay(e)
	screen_flash = maxf(0.0, screen_flash - real)
	shake = maxf(0.0, shake - real * 30.0)
	# Host weg?
	if Online.peer_alive(1):
		host_lost = 0.0
	else:
		host_lost += real
		if host_lost > 5.0:
			host_lost = -999.0
			hud.message("VERBINDUNG ZUM HOST WEG", "", 2.0)
			get_tree().create_timer(2.0).timeout.connect(func(): _net_leave())


func _apply_snapshot(data: PackedByteArray) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = data
	b.get_u8()
	var seq := b.get_u16()
	if last_seq >= 0 and ((seq - last_seq + 65536) % 65536) > 32768:
		return
	last_seq = seq
	var ph: String = PHASES[clampi(b.get_u8(), 0, PHASES.size() - 1)]
	if ph != "results":
		phase = ph
	time_left = b.get_16() / 10.0
	screen_flash = maxf(screen_flash, b.get_u8() / 100.0)
	round_wins = [b.get_u8(), b.get_u8()]
	var stt := b.get_float()
	if smash and absf(stage.t - stt) > 0.05:
		stage.t = stt
	var n := b.get_u8()
	for i in n:
		var slot := b.get_u8()
		var f = fighters[slot] if slot < fighters.size() else null
		if f == null:
			return
		f.net_read(b)
		var info: Dictionary = pinfo(f)
		info.stocks = b.get_u8()
		info.out = b.get_u8() == 1
	# Items
	var seen := {}
	var ni := b.get_u8()
	for i in ni:
		var nid := b.get_u16()
		var k := b.get_u8()
		var md := b.get_u8()
		var pos := Vector2(b.get_16() / 2.0, b.get_16() / 2.0)
		var zz := b.get_16() / 2.0
		seen[nid] = true
		var it = net_items.get(nid)
		if it == null or not is_instance_valid(it):
			it = ItemScript.new()
			it.world = self
			it.puppet = true
			it.setup(ItemScript.KINDS.keys()[k])
			it.position = pos
			world.add_child(it)
			net_items[nid] = it
		it.mode = IMODES[md]
		it.position = it.position.lerp(pos, 0.6)
		it.z = zz
	for nid in net_items.keys():
		if not seen.has(nid):
			if is_instance_valid(net_items[nid]):
				net_items[nid].queue_free()
			net_items.erase(nid)
	# Geschosse
	seen = {}
	var np := b.get_u8()
	for i in np:
		var nid := b.get_u16()
		var kd: String = PKINDS[clampi(b.get_u8(), 0, PKINDS.size() - 1)]
		var sh: String = PSHAPES[clampi(b.get_u8(), 0, PSHAPES.size() - 1)]
		var pos := Vector2(b.get_16() / 2.0, b.get_16() / 2.0)
		var zz := b.get_16() / 2.0
		var dr := b.get_8()
		var col := Color8(b.get_u8(), b.get_u8(), b.get_u8())
		var lf := b.get_u8() / 40.0
		var armed := b.get_u8() == 1
		seen[nid] = true
		var p = net_projs.get(nid)
		if p == null or not is_instance_valid(p):
			p = ProjScript.new()
			p.world = self
			p.puppet = true
			p.position = pos
			world.add_child(p)
			net_projs[nid] = p
		p.kind = kd
		p.shape = sh
		p.position = pos
		p.z = zz
		p.dir = dr
		p.col = col
		p.life = lf
		p.armed = 0.0 if armed else 1.0
	for nid in net_projs.keys():
		if not seen.has(nid):
			if is_instance_valid(net_projs[nid]):
				net_projs[nid].queue_free()
			net_projs.erase(nid)
	if party and b.get_available_bytes() > 0:
		party.net_read(b)


func _replay(e) -> void:
	if not (e is Array) or e.is_empty():
		return
	match str(e[0]):
		"fx":
			fx.callv(str(e[1]), e[2])
		"sfx":
			Game.play_sfx(str(e[1]), float(e[2]), float(e[3]))
		"shake":
			shake = maxf(shake, float(e[1]))
		"say":
			Game.announce(str(e[1]))
			crowd_hype(0.6)
		"punch":
			cam_punch = maxf(cam_punch, float(e[1]))
		"hz":
			if hazards:
				hazards.start(str(e[1]), e[2])
		"dim":
			dim = maxf(dim, float(e[1]))
		"msg":
			hud.message(str(e[1]), str(e[2]), float(e[3]))
		"cutin":
			var s := int(e[1])
			if s < fighters.size():
				hud.cutin(fighters[s], str(e[2]))
		"combo":
			var s := int(e[1])
			if s < fighters.size():
				hud.add_combo(fighters[s], float(e[2]))
		"results":
			var got_online := AchMod.grant("online")
			var rank := []
			for s in e[2]:
				if int(s) < fighters.size():
					rank.append(fighters[int(s)])
			results = {"title": str(e[1]), "rank": rank}
			if got_online:
				results.ach = ["online"]
			Game.results_audio(str(e[1]), str(rank[0].data.get("id", "")) if rank.size() > 0 and str(e[1]).ends_with(" GEWINNT!") else "")
			phase = "results"
			overlay = "results"
			pause_sel = 0
			phase_t = 0.0


func _on_back_to_room() -> void:
	Engine.time_scale = 1.0
	Game.goto("online")


func _net_leave() -> void:
	Engine.time_scale = 1.0
	if net_role == "host":
		Online.host_back()
	else:
		Online.leave()
		Game.goto("online")
