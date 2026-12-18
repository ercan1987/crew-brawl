extends Node2D
## Das Level: seitlich scrollende Straße mit Gegnerwellen und Endboss.

const LEVEL_LEN := 6400.0
const Y_MIN := 440.0
const Y_MAX := 690.0
const START_LIVES := 5
const PLAYER_HP := 150.0
const EXTRA_LIFE_EVERY := 20000

const FighterScript := preload("res://scripts/fighter.gd")
const CrateScript := preload("res://scripts/crate.gd")
const PickupScript := preload("res://scripts/pickup.gd")
const ProjectileScript := preload("res://scripts/projectile.gd")

## Wellen: x = Kameramitte, an der die Arena schließt
var waves := [
	{"x": 1000.0, "count": 3, "max_tokens": 2, "title": "RUNDE 1"},
	{"x": 2200.0, "count": 4, "max_tokens": 2, "title": "RUNDE 2"},
	{"x": 3400.0, "count": 5, "max_tokens": 3, "title": "RUNDE 3"},
	{"x": 4600.0, "count": 6, "max_tokens": 3, "title": "RUNDE 4"},
	{"x": 5760.0, "count": 3, "max_tokens": 2, "title": "BOSS", "boss": true},
]

var player: Fighter = null
var boss: Fighter = null
var enemies: Array = []
var crates: Array = []
var pickups: Array = []
var world: Node2D
var cam: Camera2D
var hud
var touch
var effects
var far_layer: Node2D
var mid_layer: Node2D

var hitstop := 0.0
var shake := 0.0
var screen_flash := 0.0
var wave_idx := 0
var wave_active := false
var lock_x := -1.0
var cam_min := 640.0
var look_ahead := 0.0
var tokens: Array = []
var max_tokens := 2
var score := 0
var next_extra := EXTRA_LIFE_EVERY
var lives := START_LIVES
var mode := "play"  # play, paused, over, clear
var mode_time := 0.0
var stage_time := 0.0
var spawn_queue: Array = []
var spawn_timer := 0.0
var enemy_pool: Array = []
var respawn_timer := -1.0
var bot := false
var _debug_wave := 0
var _bot_log := 0.0
var _tap := false


func setup(_args: Dictionary) -> void:
	bot = "--bot" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wave="):
			_debug_wave = int(a.substr(7))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	far_layer = _backdrop("far")
	mid_layer = _backdrop("mid")
	_backdrop("ground")
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	effects = load("res://scripts/effects.gd").new()
	effects.z_index = 50
	add_child(effects)
	cam = Camera2D.new()
	cam.position = Vector2(640, 360)
	add_child(cam)
	cam.make_current()
	hud = load("res://scripts/hud.gd").new()
	hud.stage = self
	add_child(hud)
	touch = load("res://scripts/touch_controls.gd").new()
	touch.stage = self
	add_child(touch)

	player = FighterScript.new()
	player.setup(Game.selected, {"player": true, "hp": PLAYER_HP})
	player.stage = self
	player.position = Vector2(260, 560)
	player.died.connect(_on_player_died)
	world.add_child(player)

	for i in Game.characters.size():
		if i != Game.selected:
			enemy_pool.append(i)
	enemy_pool.shuffle()

	# Mülltonnen mit Essen und Extraleben
	var drops := ["cola", "pizza", "doener", "1up", "pizza", "doener", "doener", "1up", "pizza"]
	var cx := [700.0, 1500.0, 1800.0, 2700.0, 3000.0, 3900.0, 4300.0, 5000.0, 5450.0]
	for k in cx.size():
		var c = CrateScript.new()
		c.stage = self
		c.drop = drops[k]
		c.position = Vector2(cx[k], 455.0 + (k % 3) * 25.0)
		world.add_child(c)
		crates.append(c)

	if "--weak" in OS.get_cmdline_user_args():
		player.max_hp = 10.0
		player.hp = 10.0
	if _debug_wave > 0:
		wave_idx = _debug_wave
		player.position.x = waves[_debug_wave - 1].x + 300.0
		cam.position.x = player.position.x
		cam_min = cam.position.x
	Game.play_music("stage")
	hud.flash_message("LOS GEHT'S!", "Räum die Straße auf!", 2.0)


func _backdrop(layer_name: String) -> Node2D:
	var b = load("res://scripts/backdrop.gd").new()
	b.layer = layer_name
	b.length = LEVEL_LEN
	add_child(b)
	return b


# ------------------------------------------------------------------ Schnittstelle für Kämpfer

func clamp_position(f, pos: Vector2) -> Vector2:
	pos.y = clampf(pos.y, Y_MIN, Y_MAX)
	var cx := cam.position.x
	if f == player:
		pos.x = clampf(pos.x, cx - 610.0, cx + 610.0)
	else:
		if not f.entered and absf(pos.x - cx) < 580.0:
			f.entered = true
		var lim := 610.0 if f.entered else 780.0
		pos.x = clampf(pos.x, cx - lim, cx + lim)
	pos.x = clampf(pos.x, 40.0, LEVEL_LEN - 40.0)
	return pos


func get_targets(f) -> Array:
	if f == player:
		var arr: Array = enemies.filter(func(e): return is_instance_valid(e))
		for c in crates:
			if is_instance_valid(c):
				arr.append(c)
		return arr
	if player and is_instance_valid(player):
		return [player]
	return []


## Zielhilfe: nächster Gegner in Reichweite (bevorzugt vorne)
func find_aim_target(f, allow_behind: bool):
	var best = null
	var best_d := 1e9
	for e in get_targets(f):
		if not is_instance_valid(e) or e.is_down():
			continue
		var dx: float = e.position.x - f.position.x
		var dy: float = absf(e.position.y - f.position.y)
		if absf(dx) > 170.0 or dy > 70.0:
			continue
		var behind: bool = dx * f.facing < -10.0
		if behind and not allow_behind:
			continue
		var d: float = absf(dx) + dy * 2.0 + (80.0 if behind else 0.0)
		if d < best_d:
			best_d = d
			best = e
	return best


func request_token(f) -> bool:
	tokens = tokens.filter(func(e): return is_instance_valid(e) and not e.is_down())
	if f in tokens:
		return true
	if tokens.size() < max_tokens:
		tokens.append(f)
		return true
	return false


func release_token(f) -> void:
	tokens.erase(f)


func on_hit(attacker, target, a: Dictionary) -> void:
	var heavy: bool = a.get("heavy", false)
	hitstop = maxf(hitstop, 0.06 if heavy else 0.035)
	if heavy:
		add_shake(5.0)
	var hit_pos: Vector2 = target.position + Vector2(-attacker.facing * 10.0, -110.0 * target.get_size_scale() - target.z)
	effects.spark(hit_pos, heavy)
	if attacker == player and target is Fighter:
		add_score(int(a.dmg * 10.0))
		hud.show_enemy(target)
		hud.add_combo()
		if target.dying:
			effects.popup(target.position + Vector2(0, -200), "K.O.!", Color(1, 0.8, 0.2))


func add_score(v: int) -> void:
	score += v
	while score >= next_extra:
		next_extra += EXTRA_LIFE_EVERY
		_extra_life()


func _extra_life() -> void:
	lives += 1
	Game.play_sfx("pickup", -2.0, 1.3)
	effects.popup(player.position + Vector2(0, -230), "1UP!", Color(0.5, 1, 0.5))


func add_shake(amount: float) -> void:
	shake = maxf(shake, amount)


func add_dust(pos: Vector2) -> void:
	effects.dust(pos)


func add_debris(pos: Vector2, col: Color) -> void:
	effects.debris(pos, col)


func spawn_pickup(pos: Vector2, kind: String) -> void:
	var p = PickupScript.new()
	p.kind = kind
	p.position = Vector2(pos.x, clampf(pos.y, Y_MIN, Y_MAX))
	world.add_child(p)
	pickups.append(p)


func spawn_projectile(f) -> void:
	var p = ProjectileScript.new()
	p.stage = self
	p.shooter = f
	p.dir = f.facing
	p.col = f.col_shirt.lightened(0.5)
	p.position = f.position + Vector2(f.facing * 60.0, 1.0)
	world.add_child(p)
	Game.play_sfx("special", -6.0, 1.5)


## Super-Move: Ankündigung
func begin_super(f) -> void:
	hitstop = 0.12
	screen_flash = 0.15
	Game.play_sfx("special", 0.0, 0.8)
	hud.flash_message(str(f.data.get("special", "SUPER")).to_upper() + "!", "SUPER-MOVE", 1.3)


## Super-Move: trifft alle Gegner auf dem Bildschirm
func fire_super(f) -> void:
	screen_flash = 0.35
	add_shake(14.0)
	hitstop = 0.15
	var a := {"dmg": 32.0 * f.power, "knock": 380.0, "launch": true, "heavy": true}
	for e in enemies:
		if is_instance_valid(e) and not e.dying and absf(e.position.x - cam.position.x) < 680.0:
			var dir := 1 if e.position.x >= f.position.x else -1
			e.invuln = 0.0
			e.take_hit(a.dmg, dir, a, f)
			effects.spark(e.position + Vector2(0, -110.0 * e.size_scale), true)
			add_score(int(a.dmg * 10.0))
			hud.add_combo()
	for c in crates:
		if is_instance_valid(c) and absf(c.position.x - cam.position.x) < 680.0:
			c.take_hit(1.0, 1, a, f)


# ------------------------------------------------------------------ Ablauf

func _process(delta: float) -> void:
	delta = minf(delta, 1.0 / 30.0)
	mode_time += delta
	screen_flash = maxf(0.0, screen_flash - delta)
	match mode:
		"paused":
			if Input.is_action_just_pressed("pause") or Input.is_action_just_pressed("confirm"):
				_set_paused(false)
			elif Input.is_key_pressed(KEY_Q) or Input.is_action_just_pressed("back") or (mode_time > 0.3 and _tapped()):
				touch.release_all()
				Game.goto("select")
			return
		"over":
			if mode_time > 1.0:
				if Input.is_action_just_pressed("confirm") or _tapped():
					touch.release_all()
					Game.goto("stage")
				elif Input.is_action_just_pressed("back"):
					touch.release_all()
					Game.goto("select")
			return
		"clear":
			if mode_time > 1.5 and (Input.is_action_just_pressed("confirm") or _tapped()):
				touch.release_all()
				Game.goto("select")
			_update_camera(delta)
			return

	if Input.is_action_just_pressed("pause"):
		_set_paused(true)
		return

	if hitstop > 0.0:
		hitstop -= delta
		_update_camera(delta)
		return

	stage_time += delta
	if bot:
		_bot_step()
	_update_waves(delta)
	_update_pickups()
	if respawn_timer > 0.0:
		respawn_timer -= delta
		if respawn_timer <= 0.0:
			player.revive()
			player.position = Vector2(cam.position.x - 300.0, 560)
			player.z = 300.0
			player.vz = 0.0
			player.state = Fighter.S.KNOCKDOWN
			player.dying = false
			player.meter = 50.0
			hud.flash_message("WEITER!", "", 1.0)
	_update_camera(delta)


func _unhandled_input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed):
		_tap = true


func _tapped() -> bool:
	var t := _tap
	_tap = false
	return t


func _set_paused(p: bool) -> void:
	mode = "paused" if p else "play"
	mode_time = 0.0
	_tap = false
	touch.release_all()
	for n in world.get_children():
		n.process_mode = Node.PROCESS_MODE_DISABLED if p else Node.PROCESS_MODE_INHERIT
	effects.process_mode = Node.PROCESS_MODE_DISABLED if p else Node.PROCESS_MODE_INHERIT


func _update_camera(delta: float) -> void:
	if player == null:
		return
	# Vorausschau ändert sich langsam, damit die Kamera beim Umdrehen nicht springt
	var want_ahead := 90.0 * player.facing if absf(player.vel.x) > 20.0 else look_ahead
	look_ahead = lerpf(look_ahead, want_ahead, 1.0 - exp(-delta * 1.5))
	var target_x := player.position.x + look_ahead
	target_x = maxf(target_x, cam_min)
	if lock_x >= 0.0:
		target_x = lock_x
	elif wave_idx < waves.size():
		target_x = minf(target_x, waves[wave_idx].x)
	target_x = clampf(target_x, 640.0, LEVEL_LEN - 640.0)
	cam.position.x = lerpf(cam.position.x, target_x, 1.0 - exp(-delta * 7.0))
	cam_min = maxf(cam_min, cam.position.x - 40.0)
	shake = maxf(0.0, shake - delta * 30.0)
	cam.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	var left := cam.position.x - 640.0
	far_layer.position.x = left * 0.8
	mid_layer.position.x = left * 0.45


func _update_waves(delta: float) -> void:
	enemies = enemies.filter(func(e): return is_instance_valid(e))
	hud.show_go = false
	if wave_active:
		spawn_timer -= delta
		if spawn_queue.size() > 0 and spawn_timer <= 0.0:
			_spawn_enemy(spawn_queue.pop_front())
			spawn_timer = 0.45
		if spawn_queue.is_empty() and enemies.is_empty():
			wave_active = false
			lock_x = -1.0
			var w: Dictionary = waves[wave_idx]
			wave_idx += 1
			if w.get("boss", false):
				_stage_clear()
			else:
				add_score(1000)
				player.heal(25.0)
				hud.flash_message("GESCHAFFT!", "+1000 · +25 HP", 1.2)
	elif wave_idx < waves.size():
		var w: Dictionary = waves[wave_idx]
		if cam.position.x >= w.x - 30.0:
			_start_wave(w)
		elif mode == "play" and stage_time > 2.0:
			hud.show_go = player.position.x > cam.position.x - 100.0 and wave_idx > 0


func _start_wave(w: Dictionary) -> void:
	wave_active = true
	lock_x = w.x
	max_tokens = w.max_tokens
	spawn_timer = 0.3
	spawn_queue.clear()
	for k in w.count:
		spawn_queue.append({"boss": false, "side": 1 if k % 2 == 0 else -1})
	if w.get("boss", false):
		spawn_queue.push_front({"boss": true, "side": 1})
		Game.play_sfx("special", -6.0, 0.7)
	hud.flash_message(w.title, "", 1.2)


func _next_enemy_index() -> int:
	if enemy_pool.is_empty():
		for i in Game.characters.size():
			if i != Game.selected:
				enemy_pool.append(i)
		enemy_pool.shuffle()
	return enemy_pool.pop_front()


func _spawn_enemy(info: Dictionary) -> void:
	var e = FighterScript.new()
	var idx := _next_enemy_index()
	var difficulty := 1.0 + wave_idx * 0.12
	if info.boss:
		e.setup(idx, {"boss": true, "scale": 1.35, "hp": 320.0, "aggro": 1.3})
		boss = e
		e.lying_time = 0.6
	else:
		e.setup(idx, {"hp": 40.0 + wave_idx * 8.0, "aggro": difficulty})
	e.stage = self
	var side: int = info.side
	e.position = Vector2(cam.position.x + side * 720.0, randf_range(Y_MIN + 30.0, Y_MAX - 20.0))
	e.facing = -side
	e.died.connect(_on_enemy_died)
	world.add_child(e)
	enemies.append(e)
	if info.boss:
		hud.flash_message("BOSS: " + str(e.data.name).to_upper(), "\"" + str(e.data.nickname) + "\"", 2.0)


func _on_enemy_died(e) -> void:
	tokens.erase(e)
	add_score(2500 if e == boss else 500)
	if e == boss:
		boss = null


func _on_player_died(_p) -> void:
	lives -= 1
	tokens.clear()
	if lives > 0:
		respawn_timer = 0.5
	else:
		if bot:
			print("GAME OVER score=", score)
		mode = "over"
		mode_time = 0.0
		_tap = false
		Game.high_score = maxi(Game.high_score, score)
		touch.release_all()


func _stage_clear() -> void:
	if bot:
		print("STAGE CLEAR score=", score)
	mode = "clear"
	mode_time = 0.0
	_tap = false
	score += lives * 2000
	Game.high_score = maxi(Game.high_score, score)
	player.victory()
	Game.play_sfx("confirm")
	touch.release_all()


func _update_pickups() -> void:
	for p in pickups:
		if not is_instance_valid(p):
			continue
		if player.is_down():
			continue
		if absf(p.position.x - player.position.x) < 50.0 and absf(p.position.y - player.position.y) < 34.0:
			var info: Dictionary = p.KINDS[p.kind]
			if p.kind == "1up":
				lives += 1
			else:
				player.heal(info.heal)
			effects.popup(p.position + Vector2(0, -80), info.label, Color(0.5, 1, 0.5))
			Game.play_sfx("pickup", -4.0)
			add_score(100)
			p.queue_free()
	pickups = pickups.filter(func(p): return is_instance_valid(p) and not p.is_queued_for_deletion())


# ------------------------------------------------------------------ Test-Bot (nur mit --bot)

func _bot_step() -> void:
	for a in ["move_left", "move_right", "move_up", "move_down", "punch", "kick", "jump", "special", "super"]:
		Input.action_release(a)
	_bot_log += get_process_delta_time()
	if _bot_log > 2.0:
		_bot_log = 0.0
		print("t=%.0f wave=%d active=%s enemies=%d hp=%.0f meter=%.0f lives=%d score=%d camx=%.0f px=%.0f" % [stage_time, wave_idx, wave_active, enemies.size(), player.hp, player.meter, lives, score, cam.position.x, player.position.x])
	var target = null
	var best := 1e9
	for e in get_targets(player):
		if is_instance_valid(e) and not e.is_down() and absf(e.position.x - cam.position.x) < 600.0:
			var d: float = e.position.distance_to(player.position)
			if d < best:
				best = d
				target = e
	if player.meter >= 100.0 and enemies.size() >= 2:
		Input.action_press("super")
		return
	if target == null:
		Input.action_press("move_right")
		return
	var dx: float = target.position.x - player.position.x
	var dy: float = target.position.y - player.position.y
	var want := dx - signf(dx) * 70.0
	if absf(want) > 20.0:
		Input.action_press("move_right" if want > 0 else "move_left")
	if absf(dy) > 12.0:
		Input.action_press("move_down" if dy > 0 else "move_up")
	if absf(dx) < 110.0 and absf(dy) < 30.0 and Engine.get_process_frames() % 7 == 0:
		var r := randf()
		Input.action_press("punch" if r < 0.7 else ("kick" if r < 0.9 else "special"))
