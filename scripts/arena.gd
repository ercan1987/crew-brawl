extends Node2D
## Ein Match: Brawl (bis 8), Team, Arcade (1 gegen 1, Runden), Training, Straßen-Modus (Koop).

const FighterScript := preload("res://scripts/fighter.gd")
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
const STAGES := ["studio", "strasse", "dach"]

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
var cam_min := 640.0
var crates: Array = []
var mob_pool: Array = []
var bot := false


func setup(_args: Dictionary) -> void:
	bot = "--bot" in OS.get_cmdline_user_args()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mode = Game.match.get("mode", "brawl")
	stage_name = Game.match.get("stage", "studio")
	if stage_name == "random":
		stage_name = STAGES[randi() % STAGES.size()]
	if mode == "street":
		stage_name = "street"
	open_edges = stage_name == "dach"
	_build_bg()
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
	hud = load("res://scripts/hud.gd").new()
	hud.arena = self
	add_child(hud)
	touch = load("res://scripts/touch_controls.gd").new()
	touch.arena = self
	add_child(touch)
	_spawn_players()
	match mode:
		"arcade":
			time_left = 99.0
		"training":
			time_left = -1.0
		"street":
			_setup_street()
		_:
			var tl: int = Game.settings.time
			time_left = float(tl) if tl > 0 else -1.0
	_start_intro()
	Game.play_music("stage" if mode == "street" else ("fight1" if randf() < 0.5 else "fight2"))


func _build_bg() -> void:
	if stage_name == "street":
		for l in [["far", 0.8], ["mid", 0.45], ["ground", 0.0]]:
			var b = StreetBg.new()
			b.layer = l[0]
			b.length = level_len
			add_child(b)
			bg_layers.append([b, l[1]])
		return
	for l in [["far", 0.6], ["mid", 0.3], ["floor", 0.0]]:
		var b = BgScript.new()
		b.stage = stage_name
		b.layer = l[0]
		b.aw = aw
		add_child(b)
		bg_layers.append([b, l[1]])


func _spawn_players() -> void:
	var plist: Array = Game.match.get("players", [])
	var n := plist.size()
	var hp := 120.0
	if mode == "arcade":
		hp = 150.0
	elif mode == "training":
		hp = 150.0
	for i in n:
		var p: Dictionary = plist[i]
		var f = FighterScript.new()
		var team: int = p.get("team", i)
		if mode == "street":
			team = 0
		f.setup(p.char, {"team": team, "slot": i, "hp": hp, "scale": p.get("scale", 1.0), "boss": p.get("boss", false)})
		f.world = self
		var c = ControlsScript.new()
		c.device = p.get("device", "cpu") if not p.get("cpu", false) else "cpu"
		f.ctrl = c
		if p.get("cpu", false):
			var b = BrainScript.new()
			b.setup(p.get("level", Game.settings.cpu_level))
			if mode == "training" and i == 1:
				b.dummy = "stand"
			f.brain = b
		var x := aw * 0.5 + (float(i) - (n - 1) * 0.5) * minf(260.0, 1400.0 / maxf(n, 1))
		if mode == "street":
			x = 260.0 + i * 70.0
		f.position = Vector2(x, 560.0 + (i % 3 - 1) * 50.0)
		f.facing = 1 if x < aw * 0.5 else -1
		f.died.connect(_on_died)
		world.add_child(f)
		fighters.append(f)
		pinfos[f] = {"slot": i, "cpu": p.get("cpu", false), "stocks": Game.settings.stocks if mode in ["brawl", "team"] else 3,
			"out": false, "mob": false, "device": c.device}


func pinfo(f) -> Dictionary:
	return pinfos.get(f, {})


func layout_1v1() -> bool:
	return mode in ["arcade", "training"] or (fighters.size() == 2 and mode != "street")


func uses_stocks() -> bool:
	return mode in ["brawl", "team", "street"] and time_left < 0.0


func dummy_label() -> String:
	return ["Stehen", "Blocken", "CPU kämpft"][dummy_mode]


# ------------------------------------------------------------------ Ablauf

func _start_intro() -> void:
	phase = "intro"
	phase_t = 0.0
	if mode == "arcade":
		hud.message("RUNDE %d" % round_no, str(fighters[0].data.short).to_upper() + "  VS  " + str(fighters[1].data.short).to_upper(), 1.2)
	elif mode == "street":
		hud.message("LOS GEHT'S!", "Räumt die Straße auf!", 1.4)
	elif mode == "training":
		hud.message("TRAINING", "", 1.0)
	else:
		hud.message("BEREIT?", "%d KÄMPFER · %s" % [fighters.size(), _stage_label()], 1.2)
	Game.play_sfx("gong", -4.0)


func _stage_label() -> String:
	return {"studio": "H+R STUDIO", "strasse": "STRASSE", "dach": "DACH (RING-OUT!)", "street": "STRASSE"}.get(stage_name, "")


func accepts_input(_f) -> bool:
	return phase == "fight" and overlay == ""


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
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
				Game.play_sfx("confirm", -2.0)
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
				if mode == "street":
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


func _open_pause() -> void:
	overlay = "pause"
	pause_sel = 0
	world.process_mode = Node.PROCESS_MODE_DISABLED
	fx.process_mode = Node.PROCESS_MODE_DISABLED
	touch.release_all()
	Game.play_sfx("select", -4.0)


func _close_overlay() -> void:
	overlay = ""
	world.process_mode = Node.PROCESS_MODE_INHERIT
	fx.process_mode = Node.PROCESS_MODE_INHERIT
	for f in fighters:
		if is_instance_valid(f) and f.ctrl:
			f.ctrl.clear()


func pause_options() -> Array:
	var o := ["Weiter", "Befehlsliste"]
	if mode == "training":
		o.append("Dummy: " + dummy_label())
	o.append_array(["Neustart", "Charakterwahl", "Hauptmenü"])
	return o


func result_options() -> Array:
	if mode == "arcade" and results.get("arcade_next", false):
		return ["Weiter", "Charakterwahl", "Hauptmenü"]
	return ["Nochmal", "Charakterwahl", "Hauptmenü"]


func moves_fighter():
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
					if Rect2(Game.W * 0.5 - 600 + i * 410, 560, 380, 56).has_point(touch.last_tap):
						pick = i
			if m.accept and phase_t > 0.8:
				pick = pause_sel
			if pick >= 0:
				Game.play_sfx("confirm", -4.0)
				var o: String = opts[pick]
				if o == "Nochmal":
					_restart()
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
	if f.ring_out:
		fx.popup(Vector2(clampf(f.position.x, cam.position.x - 500, cam.position.x + 500), 400), "RING OUT!", Color(1, 0.4, 0.3), 60)
		Game.play_sfx("ko", -2.0)
	f.stats.falls += 1
	match mode:
		"arcade":
			_round_ko(f)
		"training":
			f.respawn(Vector2(aw * 0.5, 560))
		_:
			if time_left >= 0.0 and mode != "street":
				# Zeitmodus: sofort wieder rein
				f.respawn(_respawn_pos())
				return
			info.stocks -= 1
			if info.stocks > 0:
				f.respawn(_respawn_pos())
			else:
				info.out = true
				f.visible = false
				f.process_mode = Node.PROCESS_MODE_DISABLED
				_check_end()


func _respawn_pos() -> Vector2:
	if mode == "street":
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
	if mode == "street":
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


func _round_ko(loser) -> void:
	var li := fighters.find(loser)
	var wi := 1 - li
	round_wins[wi] += 1
	phase = "ko"
	phase_t = 0.0
	hud.message("K.O.!", "", 1.6)
	Game.play_sfx("ko", 0.0)


func _time_up() -> void:
	hud.message("ZEIT!", "", 1.4)
	Game.play_sfx("gong", -2.0)
	if mode == "arcade":
		var a = fighters[0]
		var b = fighters[1]
		var li := 0 if a.hp / a.max_hp < b.hp / b.max_hp else 1
		round_wins[1 - li] += 1
		phase = "ko"
		phase_t = 0.0
	elif mode != "street":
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
		f._set_state(S.IDLE)
		f.invuln = 0.0
		f.meter = minf(f.meter + 20.0, 100.0)
		f.facing = 1 if i == 0 else -1
	_start_intro()


func _finish(title: String, arcade_next := false) -> void:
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
	var winner = rank[0] if rank.size() > 0 else null
	var t := title
	if winner and title in ["SIEG!", "ZEIT!"] and mode != "arcade":
		t = str(winner.data.short).to_upper() + " GEWINNT!"
		if mode == "team":
			t = "TEAM %d GEWINNT!" % (winner.team + 1)
	results = {"title": t, "rank": rank, "arcade_next": arcade_next}
	for f in fighters:
		if is_instance_valid(f) and f == winner:
			f.victory()
	if mode == "street":
		Game.high_score = maxi(Game.high_score, score)
	overlay = "results"
	pause_sel = 0
	if bot:
		print("RESULT ", t)
	Game.play_sfx("confirm", -2.0)


# ------------------------------------------------------------------ Kamera

func _update_camera(real: float) -> void:
	var pts := []
	for f in fighters:
		if is_instance_valid(f) and f.visible and f.state != S.FALLING and not pinfo(f).get("out", false):
			pts.append(f.position + Vector2(0, -90.0 - f.z * 0.6))
	if pts.is_empty():
		return
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	var center := r.get_center()
	var zoom := 1.0
	if mode == "street":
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
			tx = minf(tx, waves[wave_idx].x)
		tx = clampf(tx, 640.0, level_len - 640.0)
		cam.position.x = lerpf(cam.position.x, tx, 1.0 - exp(-real * 6.0))
		cam.position.y = 360.0
		cam_min = maxf(cam_min, cam.position.x - 40.0)
		cam.zoom = Vector2.ONE
		var left := cam.position.x - 640.0
		bg_layers[0][0].position.x = left * 0.8
		bg_layers[1][0].position.x = left * 0.45
	else:
		var need := r.size + Vector2(560, 420)
		zoom = clampf(minf(Game.W / need.x, Game.H / need.y), 0.6, 1.15)
		if phase == "ko" or overlay == "results":
			zoom = minf(zoom * 1.25, 1.35)
		var z := lerpf(cam.zoom.x, zoom, 1.0 - exp(-real * 4.0))
		cam.zoom = Vector2(z, z)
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
	cam.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))


func world_to_screen(p: Vector2) -> Vector2:
	return (p - cam.get_screen_center_position()) * cam.zoom + Vector2(Game.W * 0.5, Game.H * 0.5)


func add_shake(a: float) -> void:
	shake = maxf(shake, a)


# ------------------------------------------------------------------ Schnittstelle für Kämpfer

func clamp_position(f, pos: Vector2) -> Vector2:
	pos.y = clampf(pos.y, Y_MIN, Y_MAX)
	if mode == "street":
		var cx: float = cam.position.x
		var lim := 610.0
		if pinfo(f).get("mob", false):
			if not f.get_meta("entered", false) and absf(pos.x - cx) < 580.0:
				f.set_meta("entered", true)
			lim = 610.0 if f.get_meta("entered", false) else 800.0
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
	pos.x = clampf(pos.x, 40.0, aw - 40.0)
	return pos


func clamp_item(pos: Vector2) -> Vector2:
	pos.y = clampf(pos.y, Y_MIN, Y_MAX)
	if mode == "street":
		pos.x = clampf(pos.x, cam.position.x - 620.0, cam.position.x + 620.0)
	else:
		pos.x = clampf(pos.x, edge_l if open_edges else 40.0, edge_r if open_edges else aw - 40.0)
	return pos


func _opponent(f, o) -> bool:
	if o == f or not is_instance_valid(o) or o.team == f.team:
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
		if o.state == S.ATTACK and o.st < o.attack.get("a0", 0.0) + 0.05 and absf(o.position.x - f.position.x) < r and absf(o.position.y - f.position.y) < 50.0:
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
			hitstop = maxf(hitstop, 0.04)
			fx.block_spark(p)
		"parried":
			hitstop = maxf(hitstop, 0.12)
			fx.ring(p, Color(0.5, 0.9, 1.0), 90.0)
			fx.popup(tgt.position + Vector2(0, -220), "PARIERT!", Color(0.5, 0.9, 1.0))
		_:
			var strong := heavy or res == "counter"
			hitstop = maxf(hitstop, 0.075 if strong else 0.04)
			if strong:
				add_shake(6.0)
			fx.spark(p, strong, att.col_accent.lightened(0.4) if att is Fighter else Color(1, 0.95, 0.4))
			if res == "counter":
				fx.popup(tgt.position + Vector2(0, -230), "KONTER!", Color(1, 0.35, 0.3), 40)
				Game.play_sfx("counter", -4.0)
			if tgt is Fighter and tgt.dying and slowmo_t <= 0.0 and not pinfo(tgt).get("mob", false):
				if mode == "arcade" or (pinfo(tgt).get("stocks", 1) <= 1 and _alive_sides().size() <= 2 and mode != "training"):
					Engine.time_scale = 0.3
					slowmo_t = 1.0
					screen_flash = 0.25
			if att is Fighter and tgt is Fighter:
				hud.add_combo(att, info.get("dmg", 0.0))
				if mode == "street" and not pinfo(att).get("mob", false):
					score += int(info.get("dmg", 0.0) * 10.0)
				if att.ctrl:
					Game.rumble(att.ctrl.device, 0.2, 0.3 if strong else 0.0, 0.08)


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
	world.add_child(p)
	traps[f] = p
	Game.play_sfx("item", -8.0, 0.6)


func explosion(pos: Vector2, owner, dmg: float) -> void:
	fx.explosion(pos)
	Game.play_sfx("explode", -2.0)
	add_shake(10.0)
	hitstop = maxf(hitstop, 0.08)
	for o in fighters:
		if not is_instance_valid(o) or not o.can_be_hit():
			continue
		if owner and is_instance_valid(owner) and (o == owner or o.team == owner.team):
			continue
		if Vector2(o.position.x - pos.x, (o.position.y - pos.y) * 1.6).length() < 150.0:
			var d := 1 if o.position.x >= pos.x else -1
			var info := {"dmg": dmg, "knock": 360.0, "launch": 640.0, "heavy": true, "unblockable": true}
			o.take_hit(info, d, owner if owner and is_instance_valid(owner) else o)


func super_start(f, name: String) -> void:
	hitstop = 0.9
	screen_flash = 0.15
	hud.cutin(f, name)
	Game.play_sfx("special", 0.0, 0.8)


func super_fire(f, t: String) -> void:
	screen_flash = 0.3
	add_shake(12.0)
	match t:
		"screen":
			var info := {"dmg": 30.0 * f.eff_power(), "knock": 400.0, "launch": 700.0, "heavy": true, "unblockable": true}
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
				f.ghost_t = 0.3
				sequences.append({"f": f, "tg": tg, "n": 0, "t": 0.0})
				tg._set_state(S.STUN)
				tg.stun_t = 2.0
		"rain":
			var k := 0
			for o in fighters:
				if _opponent(f, o) and o.alive():
					for j in 3:
						var p = ProjScript.new()
						p.world = self
						p.shooter = f
						p.kind = "rain"
						p.dmg = 10.0 * f.eff_power()
						p.col = f.col_accent
						p.shape = "clapper"
						p.position = clamp_item(o.position + Vector2(randf_range(-60, 60), randf_range(-20, 20)))
						p.z = 700.0 + (k * 3 + j) * 140.0
						p.life = 5.0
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
	if Game.settings.items and mode in ["brawl", "team", "arcade"]:
		item_timer -= delta
		if item_timer <= 0.0:
			item_timer = randf_range(6.0, 11.0) if mode != "arcade" else randf_range(12.0, 18.0)
			var ground := 0
			for it in items:
				if it.mode == "ground":
					ground += 1
			if ground < 3:
				var k: String = ItemScript.SPAWN_TABLE[randi() % ItemScript.SPAWN_TABLE.size()]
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
	for f in [d, p]:
		if f.state in [S.IDLE, S.WALK, S.BLOCK] and f.hp < f.max_hp:
			f.hp = minf(f.max_hp, f.hp + 60.0 * get_process_delta_time())
	p.meter = maxf(p.meter, 0.0)


# ------------------------------------------------------------------ Straßen-Modus

func _setup_street() -> void:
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


func _update_street(delta: float) -> void:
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
				_finish("STAGE CLEAR!")
				return
			score += 1000
			for f in fighters:
				if is_instance_valid(f) and not pinfo(f).get("out", false):
					f.heal(25.0)
			hud.message("GESCHAFFT!", "+1000 · +25 HP", 1.2)
	elif wave_idx < waves.size():
		var w: Dictionary = waves[wave_idx]
		if cam.position.x >= w.x - 30.0:
			wave_active = true
			lock_x = w.x
			spawn_queue.clear()
			var cnt: int = w.count + maxi(0, fighters.size() - 1)
			for k in cnt:
				spawn_queue.append({"boss": false, "side": 1 if k % 2 == 0 else -1})
			if w.get("boss", false):
				spawn_queue.push_front({"boss": true, "side": 1})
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
	var f = FighterScript.new()
	var lvl := clampi(Game.settings.cpu_level - 1 + int(wave_idx / 2), 1, 5)
	if info.boss:
		f.setup(idx, {"team": 9, "slot": 20, "hp": 320.0, "scale": 1.35, "boss": true})
		boss = f
		lvl = clampi(Game.settings.cpu_level + 1, 1, 5)
	else:
		f.setup(idx, {"team": 9, "slot": 20, "hp": 40.0 + wave_idx * 8.0})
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
	f.position = Vector2(cam.position.x + info.side * 720.0, randf_range(Y_MIN + 30.0, Y_MAX - 20.0))
	f.facing = -info.side
	f.died.connect(_on_died)
	world.add_child(f)
	fighters.append(f)
	pinfos[f] = {"slot": 20, "cpu": true, "stocks": 1, "out": false, "mob": true}
	if info.boss:
		hud.message("BOSS: " + str(f.data.name).to_upper(), "\"" + str(f.data.nickname) + "\"", 1.8)


# ------------------------------------------------------------------ Test-Ausgabe

var _log_t := 0.0

func _bot_log(delta: float) -> void:
	_log_t += delta
	if _log_t < 3.0:
		return
	_log_t = 0.0
	var s := "t mode=%s alive=%d " % [mode, _alive_sides().size()]
	for f in fighters:
		if is_instance_valid(f) and not pinfo(f).get("mob", false):
			s += "[%s hp=%d st=%d k=%d m=%d] " % [f.data.short, int(f.hp), pinfo(f).stocks, f.stats.kos, int(f.meter)]
	if mode == "street":
		s += "wave=%d mobs=%d cam=%d" % [wave_idx, fighters.size(), int(cam.position.x)]
	print(s)
