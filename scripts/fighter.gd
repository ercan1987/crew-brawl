class_name Fighter
extends Node2D
## Ein Kämpfer (Spieler oder Gegner). Körper wird prozedural als Puppe gezeichnet,
## der Kopf ist das Foto. Position = Bodenpunkt (x, Tiefe y), z = Höhe beim Springen.

signal died(fighter)

enum S { IDLE, WALK, ATTACK, HURT, AIR, KNOCKDOWN, LYING, GETUP, DEAD, VICTORY }

const GRAVITY := 1900.0
const OUTLINE := Color(0.07, 0.05, 0.1)
const BUFFER_TIME := 0.2
const SPIN_HP_COST := 8.0
const SPIN_METER_COST := 25.0
const WAVE_HP_COST := 5.0
const WAVE_METER_COST := 20.0

## dur = Gesamtdauer, a0..a1 = aktive Trefferzeit, lunge = Vorwärtsschwung
const ATTACKS := {
	"jab":        {"dur": 0.16, "a0": 0.03, "a1": 0.09, "dmg": 6.0,  "reach": 86.0,  "knock": 60.0,  "pose": "jab",   "lunge": 80.0},
	"cross":      {"dur": 0.18, "a0": 0.03, "a1": 0.10, "dmg": 7.0,  "reach": 90.0,  "knock": 80.0,  "pose": "cross", "lunge": 100.0},
	"hook":       {"dur": 0.22, "a0": 0.04, "a1": 0.12, "dmg": 8.0,  "reach": 90.0,  "knock": 100.0, "pose": "hook",  "lunge": 110.0},
	"upper":      {"dur": 0.34, "a0": 0.05, "a1": 0.15, "dmg": 13.0, "reach": 90.0,  "knock": 260.0, "pose": "upper", "launch": true, "heavy": true, "lunge": 140.0},
	"kick":       {"dur": 0.30, "a0": 0.06, "a1": 0.16, "dmg": 11.0, "reach": 114.0, "knock": 220.0, "pose": "kick",  "launch": true, "heavy": true, "lunge": 70.0},
	"roundhouse": {"dur": 0.38, "a0": 0.06, "a1": 0.18, "dmg": 15.0, "reach": 124.0, "knock": 360.0, "pose": "roundhouse", "launch": true, "heavy": true, "lunge": 130.0},
	"tackle":     {"dur": 0.40, "a0": 0.02, "a1": 0.30, "dmg": 12.0, "reach": 84.0,  "knock": 340.0, "pose": "tackle", "launch": true, "heavy": true, "lunge": 680.0, "slide": true},
	"slide":      {"dur": 0.44, "a0": 0.02, "a1": 0.32, "dmg": 10.0, "reach": 104.0, "knock": 260.0, "pose": "slide",  "launch": true, "heavy": true, "lunge": 640.0, "slide": true},
	"airpunch":   {"dur": 9.00, "a0": 0.02, "a1": 9.00, "dmg": 9.0,  "reach": 92.0,  "knock": 160.0, "pose": "airpunch", "air": true},
	"jumpkick":   {"dur": 9.00, "a0": 0.02, "a1": 9.00, "dmg": 12.0, "reach": 104.0, "knock": 260.0, "pose": "jumpkick", "launch": true, "heavy": true, "air": true},
	"divekick":   {"dur": 9.00, "a0": 0.02, "a1": 9.00, "dmg": 14.0, "reach": 100.0, "knock": 300.0, "pose": "divekick", "launch": true, "heavy": true, "air": true},
	"spin":       {"dur": 0.58, "a0": 0.07, "a1": 0.50, "dmg": 14.0, "reach": 140.0, "knock": 330.0, "pose": "spin",  "launch": true, "heavy": true, "both": true},
	"wave":       {"dur": 0.34, "a0": 0.10, "a1": 0.10, "dmg": 0.0,  "reach": 0.0,   "knock": 0.0,   "pose": "wave",  "lunge": -60.0},
	"super":      {"dur": 0.95, "a0": 0.30, "a1": 0.30, "dmg": 0.0,  "reach": 0.0,   "knock": 0.0,   "pose": "super"},
	"e_punch":    {"dur": 0.50, "a0": 0.26, "a1": 0.34, "dmg": 7.0,  "reach": 84.0,  "knock": 100.0, "pose": "cross", "lunge": 90.0},
	"e_kick":     {"dur": 0.58, "a0": 0.30, "a1": 0.42, "dmg": 9.0,  "reach": 106.0, "knock": 240.0, "pose": "kick",  "launch": true, "heavy": true, "lunge": 40.0},
	"b_smash":    {"dur": 0.85, "a0": 0.42, "a1": 0.58, "dmg": 15.0, "reach": 120.0, "knock": 340.0, "pose": "upper", "launch": true, "heavy": true, "lunge": 420.0},
}
const COMBO := ["jab", "cross", "hook", "upper"]
const NO_CANCEL := ["spin", "super", "wave", "tackle", "slide"]

var stage = null
var char_index := 0
var data := {}
var face: Texture2D
var is_player := false
var is_boss := false
var preview := false
var size_scale := 1.0
var power := 1.0
var speed := 1.0

var col_shirt := Color.GRAY
var col_pants := Color.DIM_GRAY
var col_shoes := Color.BLACK
var col_skin := Color.BISQUE
var long_sleeves := false

var z := 0.0
var vz := 0.0
var vel := Vector2.ZERO
var facing := 1
var max_hp := 100.0
var hp := 100.0
var meter := 0.0
var state: int = S.IDLE
var st := 0.0
var attack := {}
var attack_name := ""
var combo_step := 0
var combo_timer := 0.0
var hit_landed := false
var hit_list: Array = []
var invuln := 0.0
var flash := 0.0
var walk_phase := 0.0
var pose := {}
var hits_in_row := 0
var hit_decay := 0.0
var air_attack_used := false
var dying := false
var lying_time := 0.9
var juggle := 0
var wave_fired := false
var super_fired := false

# Spieler-Eingabe
var buf := {}
var running := false
var run_dir := 0
var hold_dir := 0
var hold_time := 0.0
var last_tap_dir := 0
var last_tap_time := -1.0
var aim_y := -1.0

# KI
var ai_cooldown := 1.0
var ai_think := 0.0
var ai_hover := Vector2.ZERO
var has_token := false
var entered := false
var ai_aggro := 1.0

# Vorschau (Auswahlbildschirm)
var preview_pose := ""
var preview_timer := 0.0


func setup(idx: int, opts := {}) -> void:
	char_index = idx
	data = Game.characters[idx]
	face = Game.faces[idx]
	is_player = opts.get("player", false)
	is_boss = opts.get("boss", false)
	preview = opts.get("preview", false)
	size_scale = opts.get("scale", 1.0)
	power = float(data.get("power", 1.0))
	speed = float(data.get("speed", 1.0))
	col_shirt = Game.color(data, "shirt")
	col_pants = Game.color(data, "pants")
	col_shoes = Game.color(data, "shoes")
	col_skin = Game.color(data, "skin")
	long_sleeves = data.get("sleeves", "short") == "long"
	max_hp = opts.get("hp", 100.0)
	hp = max_hp
	if is_player:
		lying_time = 0.45
	elif not preview:
		power *= 0.85
		speed *= 0.95
		ai_aggro = opts.get("aggro", 1.0)
	pose = _target_pose()


func get_size_scale() -> float:
	return size_scale


func can_be_hit() -> bool:
	if dying or invuln > 0.0:
		return false
	match state:
		S.LYING, S.GETUP, S.DEAD:
			return false
		S.KNOCKDOWN:
			# Gegner lassen sich in der Luft nachjonglieren
			return not is_player and juggle < 2 and z > 12.0
	return true


func is_down() -> bool:
	return dying or state == S.KNOCKDOWN or state == S.LYING or state == S.DEAD


func _set_state(s: int, keep_if_same := false) -> void:
	if keep_if_same and s == state:
		return
	state = s
	st = 0.0


# ------------------------------------------------------------------ Update

func _process(delta: float) -> void:
	delta = minf(delta, 1.0 / 30.0)
	if is_player and stage:
		_read_buffer(delta)  # auch im Hitstop, damit keine Taste verloren geht
	if stage and stage.hitstop > 0.0:
		return
	st += delta
	invuln = maxf(0.0, invuln - delta)
	flash = maxf(0.0, flash - delta)
	hit_decay -= delta
	if hit_decay <= 0.0:
		hits_in_row = 0
	if preview:
		_preview_logic(delta)
	elif stage:
		if is_player:
			_player_logic(delta)
		else:
			_ai_logic(delta)
		_state_timers()
		_physics(delta)
	if state == S.WALK:
		walk_phase += delta * (16.0 if running else 12.0) * speed
	_update_pose(delta)
	_update_modulate()
	queue_redraw()


func _physics(delta: float) -> void:
	position += vel * delta
	if z > 0.0 or vz != 0.0:
		vz -= GRAVITY * delta
		z += vz * delta
		if z <= 0.0:
			z = 0.0
			vz = 0.0
			_on_land()
	match state:
		S.HURT, S.LYING, S.GETUP, S.DEAD:
			vel = vel.move_toward(Vector2.ZERO, 1300.0 * delta)
		S.ATTACK:
			if not attack.get("air", false) and attack_name != "spin":
				var decel := 1100.0 if attack.get("slide", false) else 1600.0
				vel = vel.move_toward(Vector2.ZERO, decel * delta)
			if aim_y >= 0.0:
				position.y = move_toward(position.y, aim_y, 520.0 * delta)
	position = stage.clamp_position(self, position)


func _on_land() -> void:
	match state:
		S.AIR:
			_set_state(S.IDLE)
		S.ATTACK:
			if attack.get("air", false):
				_set_state(S.IDLE)
				vel = Vector2.ZERO
				if attack_name == "divekick" and stage:
					stage.add_dust(position)
					stage.add_shake(3.0)
		S.KNOCKDOWN:
			vel *= 0.4
			juggle = 0
			Game.play_sfx("fall", -4.0)
			if stage:
				stage.add_shake(4.0)
				stage.add_dust(position)
			_set_state(S.DEAD if dying else S.LYING)


func _state_timers() -> void:
	match state:
		S.HURT:
			if st > (0.2 if is_player else 0.3):
				_set_state(S.IDLE)
		S.LYING:
			if st > lying_time:
				_set_state(S.GETUP)
		S.GETUP:
			if st > (0.22 if is_player else 0.35):
				_set_state(S.IDLE)
				invuln = 1.0 if is_player else 0.35
		S.DEAD:
			if st > 1.2 and not is_queued_for_deletion():
				died.emit(self)
				if not is_player:
					queue_free()
				_set_state(S.DEAD)
				st = -999.0


# ------------------------------------------------------------------ Spieler

func _read_buffer(delta: float) -> void:
	for a in ["punch", "kick", "jump", "special", "super"]:
		if Input.is_action_just_pressed(a):
			buf[a] = BUFFER_TIME
		elif buf.has(a):
			buf[a] -= delta
	# Doppeltippen zum Rennen
	for d in [-1, 1]:
		var act := "move_right" if d > 0 else "move_left"
		if Input.is_action_just_pressed(act):
			var now := Time.get_ticks_msec() / 1000.0
			if last_tap_dir == d and now - last_tap_time < 0.3:
				running = true
				run_dir = d
			last_tap_dir = d
			last_tap_time = now


func _take(a: String) -> bool:
	if buf.get(a, 0.0) > 0.0:
		buf[a] = 0.0
		return true
	return false


func _update_run(inp: Vector2, delta: float) -> void:
	var d := 0
	if inp.x > 0.5:
		d = 1
	elif inp.x < -0.5:
		d = -1
	if d != hold_dir:
		hold_dir = d
		hold_time = 0.0
	else:
		hold_time += delta
	# Gedrückt halten startet ebenfalls das Rennen
	if d != 0 and hold_time > 0.4:
		running = true
		run_dir = d
	if d != run_dir:
		running = false


func _player_logic(delta: float) -> void:
	var inp := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_update_run(inp, delta)
	combo_timer -= delta
	match state:
		S.IDLE, S.WALK:
			var spd := 340.0 * speed * (1.6 if running else 1.0)
			vel = Vector2(inp.x * spd, inp.y * 240.0 * speed)
			if absf(inp.x) > 0.15:
				facing = 1 if inp.x > 0.0 else -1
			_set_state(S.WALK if inp.length() > 0.15 else S.IDLE, true)
			_try_actions(inp, true)
		S.AIR:
			var aspd := 340.0 * speed * (1.4 if running else 1.0)
			vel.x = move_toward(vel.x, inp.x * aspd, 1800.0 * delta)
			vel.y = move_toward(vel.y, inp.y * 160.0 * speed, 1200.0 * delta)
			if absf(inp.x) > 0.15:
				facing = 1 if inp.x > 0.0 else -1
			if not air_attack_used:
				if _take("kick"):
					air_attack_used = true
					if inp.y > 0.5:
						_start_attack("divekick")
						vz = minf(vz, -500.0)
						vel.x = facing * 420.0
					else:
						_start_attack("jumpkick")
				elif _take("punch"):
					air_attack_used = true
					_start_attack("airpunch")
		S.ATTACK:
			if attack_name == "spin":
				vel = Vector2(inp.x * 170.0, inp.y * 110.0)
			elif attack.get("air", false):
				vel.x = move_toward(vel.x, inp.x * 300.0 * speed, 900.0 * delta)
			_update_attack()
			if state == S.ATTACK and _can_cancel():
				_try_actions(inp, false)
				# Bewegung bricht die Ausholphase ab, sobald der Schlag durch ist
				if state == S.ATTACK and inp.length() > 0.3 and st >= attack.a1 + 0.05:
					_set_state(S.WALK)
		S.LYING:
			# Tasten hämmern = schneller aufstehen
			if _take("jump") or _take("punch") or _take("kick"):
				st += 0.12


func _can_cancel() -> bool:
	if attack_name in NO_CANCEL or attack.get("air", false):
		return false
	return st >= attack.a1 or (hit_landed and st >= attack.a0 + 0.03)


func _try_actions(inp: Vector2, from_idle: bool) -> void:
	if _take("super"):
		if meter >= 100.0:
			_start_super()
			return
	if _take("special"):
		if absf(inp.x) > 0.3:
			facing = 1 if inp.x > 0.0 else -1
			_try_wave()
		else:
			_try_spin()
		return
	if _take("jump"):
		_jump(inp)
		return
	if _take("punch"):
		if running and from_idle and absf(inp.x) > 0.3:
			running = false
			_start_attack("tackle")
		else:
			_combo_punch(inp)
		return
	if _take("kick"):
		if running and from_idle and absf(inp.x) > 0.3:
			running = false
			_start_attack("slide")
		elif combo_step >= 2 and (combo_timer > 0.0 or not from_idle):
			combo_step = 0
			_start_attack("roundhouse", inp)
		else:
			combo_step = 0
			_start_attack("kick", inp)


func _jump(inp: Vector2) -> void:
	_set_state(S.AIR)
	vz = 760.0
	z = 0.5
	vel.x = inp.x * 340.0 * speed * (1.4 if running else 1.0)
	air_attack_used = false
	Game.play_sfx("jump", -8.0)


func _combo_punch(inp: Vector2) -> void:
	if combo_timer <= 0.0 and state != S.ATTACK:
		combo_step = 0
	_start_attack(COMBO[combo_step], inp)
	combo_step = (combo_step + 1) % COMBO.size()


func _try_spin() -> void:
	if meter >= SPIN_METER_COST:
		meter -= SPIN_METER_COST
	elif hp > SPIN_HP_COST + 1.0:
		hp -= SPIN_HP_COST
	else:
		return
	_start_attack("spin")
	invuln = 0.65
	Game.play_sfx("special", -3.0)
	stage.add_shake(3.0)


func _try_wave() -> void:
	if meter >= WAVE_METER_COST:
		meter -= WAVE_METER_COST
	elif hp > WAVE_HP_COST + 1.0:
		hp -= WAVE_HP_COST
	else:
		return
	_start_attack("wave")
	wave_fired = false


func _start_super() -> void:
	meter = 0.0
	_start_attack("super")
	super_fired = false
	invuln = 1.4
	stage.begin_super(self)


func _start_attack(n: String, inp := Vector2.ZERO) -> void:
	attack = ATTACKS[n]
	attack_name = n
	_set_state(S.ATTACK)
	hit_list.clear()
	hit_landed = false
	aim_y = -1.0
	if is_player and not attack.get("air", false):
		if absf(inp.x) > 0.3:
			facing = 1 if inp.x > 0.0 else -1
		var t = stage.find_aim_target(self, absf(inp.x) <= 0.3)
		if t:
			if absf(inp.x) <= 0.3:
				facing = 1 if t.position.x >= position.x else -1
			aim_y = t.position.y
	if not attack.get("air", false):
		vel = Vector2(facing * attack.get("lunge", 0.0), 0.0)
	if n in ["spin", "super"]:
		return
	Game.play_sfx("whoosh", -10.0, 0.8 if attack.get("heavy", false) else 1.15)


func _update_attack() -> void:
	if attack_name == "wave":
		if not wave_fired and st >= attack.a0:
			wave_fired = true
			stage.spawn_projectile(self)
	elif attack_name == "super":
		if not super_fired and st >= attack.a0:
			super_fired = true
			stage.fire_super(self)
	elif st >= attack.a0 and st <= attack.a1:
		_check_hits()
	if st >= attack.dur and not attack.get("air", false):
		_set_state(S.IDLE)
		aim_y = -1.0
		if attack_name in ["jab", "cross", "hook"]:
			combo_timer = 0.4
		else:
			combo_step = 0
		if not is_player and has_token and randf() < 0.45:
			stage.release_token(self)
			has_token = false


func _check_hits() -> void:
	var reach: float = attack.reach * size_scale
	for t in stage.get_targets(self):
		if t in hit_list or not is_instance_valid(t) or not t.can_be_hit():
			continue
		var dx: float = t.position.x - position.x
		if attack.get("both", false):
			if absf(dx) > reach:
				continue
		elif dx * facing < -20.0 or dx * facing > reach:
			continue
		var depth := (38.0 if is_player else 28.0) * maxf(size_scale, t.get_size_scale())
		if absf(t.position.y - position.y) > depth:
			continue
		if absf(z - t.z) > 110.0:
			continue
		hit_list.append(t)
		var dir := facing
		if attack.get("both", false):
			dir = 1 if dx >= 0.0 else -1
		hit_landed = true
		t.take_hit(attack.dmg * power, dir, attack, self)
		stage.on_hit(self, t, attack)
		if is_player:
			add_meter(attack.dmg * 1.3)


func add_meter(v: float) -> void:
	meter = clampf(meter + v, 0.0, 100.0)


func take_hit(dmg: float, dir: int, a: Dictionary, _attacker) -> void:
	hp -= dmg
	flash = 0.12
	facing = -dir
	hits_in_row += 1
	hit_decay = 0.9
	if is_player:
		add_meter(dmg * 0.9)
		running = false
	if has_token and stage:
		stage.release_token(self)
		has_token = false
	var was_air := state == S.KNOCKDOWN
	var launch: bool = a.get("launch", false) or hits_in_row >= 5 or z > 1.0 or was_air
	if is_boss and hp > 0.0 and launch and not was_air and randf() < 0.45:
		launch = false
	if hp <= 0.0:
		hp = 0.0
		dying = true
		launch = true
	if launch:
		hits_in_row = 0
		if was_air:
			juggle += 1
		_set_state(S.KNOCKDOWN)
		vz = 380.0 if was_air else 480.0
		z = maxf(z, 1.0)
		vel = Vector2(dir * a.knock * (0.55 if is_boss else 1.0), 0.0)
		Game.play_sfx("hit_heavy", -2.0)
	else:
		_set_state(S.HURT)
		vel = Vector2(dir * a.knock * 0.6, 0.0)
		Game.play_sfx("hit", -3.0)
	ai_cooldown = maxf(ai_cooldown, 0.45)


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)


func revive() -> void:
	dying = false
	hp = max_hp
	z = 0.0
	vz = 0.0
	vel = Vector2.ZERO
	_set_state(S.IDLE)
	invuln = 2.5


func victory() -> void:
	vel = Vector2.ZERO
	_set_state(S.VICTORY)


# ------------------------------------------------------------------ KI

func _ai_logic(delta: float) -> void:
	ai_cooldown -= delta
	ai_think -= delta
	var p: Fighter = stage.player
	match state:
		S.IDLE, S.WALK:
			if p == null or p.is_down() or p.state == S.VICTORY:
				vel = vel.move_toward(Vector2.ZERO, 900.0 * delta)
				_set_state(S.IDLE, true)
				return
			var dx := p.position.x - position.x
			var dy := p.position.y - position.y
			facing = 1 if dx > 0.0 else -1
			if ai_think <= 0.0:
				ai_think = randf_range(0.3, 0.7)
				if not has_token:
					has_token = stage.request_token(self)
				ai_hover = Vector2(randf_range(190.0, 300.0), randf_range(-70.0, 70.0))
			var side := -1.0 if dx > 0.0 else 1.0
			var target: Vector2
			if has_token:
				target = p.position + Vector2(side * 72.0 * size_scale, 0.0)
			else:
				target = p.position + Vector2(side * ai_hover.x, ai_hover.y)
			var cx: float = stage.cam.position.x
			if not has_token:
				var tx := clampf(target.x, cx - 560.0, cx + 560.0)
				if absf(tx - p.position.x) < 150.0:
					tx = clampf(p.position.x - side * ai_hover.x, cx - 560.0, cx + 560.0)
				target.x = tx
			var to := target - position
			var spd := (185.0 if has_token else 130.0) * speed
			if to.length() > 14.0:
				var n := to.normalized()
				vel = Vector2(n.x * spd, n.y * spd * 0.75)
				_set_state(S.WALK, true)
			else:
				vel = Vector2.ZERO
				_set_state(S.IDLE, true)
			if has_token and ai_cooldown <= 0.0 and absf(dx) < 100.0 * size_scale and absf(dy) < 24.0:
				ai_cooldown = randf_range(0.7, 1.3) / ai_aggro
				vel = Vector2.ZERO
				_start_attack(_pick_attack())
		S.ATTACK:
			_update_attack()


func _pick_attack() -> String:
	if is_boss:
		return "b_smash" if randf() < 0.45 else "e_punch"
	return "e_kick" if randf() < 0.3 else "e_punch"


# ------------------------------------------------------------------ Vorschau

func _preview_logic(delta: float) -> void:
	preview_timer -= delta
	if preview_timer <= 0.0 and preview_pose != "":
		preview_pose = ""
		_set_state(S.IDLE)


func show_off() -> void:
	var options := ["jab", "kick", "upper", "roundhouse", "victory"]
	preview_pose = options[randi() % options.size()]
	preview_timer = 0.55
	if preview_pose == "victory":
		_set_state(S.VICTORY)
	else:
		attack = ATTACKS[preview_pose]
		attack_name = preview_pose
		_set_state(S.ATTACK)


# ------------------------------------------------------------------ Posen

func _base_pose() -> Dictionary:
	return {"lean": 6.0, "fs": 35.0, "fe": 105.0, "bs": 15.0, "be": 115.0,
		"fh": 12.0, "fk": 20.0, "bh": -14.0, "bk": 20.0, "bob": 0.0, "head": 0.0, "rot": 0.0}


func _target_pose() -> Dictionary:
	var p := _base_pose()
	var t := Time.get_ticks_msec() / 1000.0
	match state:
		S.IDLE:
			p.bob = 3.0 + sin(t * 4.0 + position.x * 0.01) * 2.5
			p.fk = 24.0 + sin(t * 4.0) * 4.0
			p.bk = 24.0 + sin(t * 4.0) * 4.0
		S.WALK:
			var s := sin(walk_phase)
			var c := cos(walk_phase)
			var amp := 40.0 if running else 26.0
			p.fh = 6.0 + amp * s
			p.bh = -6.0 - amp * s
			p.fk = 12.0 + (40.0 if running else 28.0) * maxf(0.0, -c)
			p.bk = 12.0 + (40.0 if running else 28.0) * maxf(0.0, c)
			p.fs = 35.0 - (30.0 if running else 10.0) * s
			p.bs = 15.0 + (30.0 if running else 10.0) * s
			p.bob = absf(c) * (6.0 if running else 4.0)
			p.lean = 22.0 if running else 10.0
		S.AIR:
			p.fh = 45.0; p.fk = 85.0; p.bh = 5.0; p.bk = 70.0
			p.fs = 120.0; p.fe = 40.0; p.bs = 100.0; p.be = 50.0
			p.lean = 5.0
		S.ATTACK:
			match attack.get("pose", ""):
				"jab":
					p.fs = 92.0; p.fe = 0.0; p.lean = 14.0; p.bs = 25.0; p.be = 120.0
					p.fh = 22.0; p.bh = -22.0
				"cross":
					p.bs = 95.0; p.be = 0.0; p.fs = 30.0; p.fe = 115.0; p.lean = 22.0
					p.fh = 24.0; p.bh = -26.0; p.bk = 10.0
				"hook":
					p.fs = 85.0; p.fe = 70.0; p.bs = 20.0; p.be = 120.0; p.lean = 26.0; p.head = 6.0
					p.fh = 26.0; p.bh = -28.0; p.bk = 12.0
				"upper":
					p.fs = 165.0; p.fe = 15.0; p.lean = -6.0; p.bs = 10.0; p.be = 90.0
					p.fh = 20.0; p.fk = 10.0; p.bh = -20.0; p.bk = 30.0; p.head = -10.0
				"kick":
					p.fh = 95.0; p.fk = 0.0; p.bh = -8.0; p.bk = 8.0; p.lean = -18.0
					p.fs = 60.0; p.fe = 70.0; p.bs = -30.0; p.be = 60.0
				"roundhouse":
					p.fh = 118.0; p.fk = 5.0; p.bh = -5.0; p.bk = 10.0; p.lean = -32.0; p.head = 10.0
					p.fs = 40.0; p.fe = 80.0; p.bs = -60.0; p.be = 30.0
				"tackle":
					p.lean = 42.0; p.fs = 70.0; p.fe = 60.0; p.bs = 60.0; p.be = 70.0
					p.fh = 30.0; p.fk = 30.0; p.bh = -40.0; p.bk = 20.0; p.head = -15.0
				"slide":
					p.rot = -38.0; p.fh = 90.0; p.fk = 0.0; p.bh = 30.0; p.bk = 80.0
					p.fs = -40.0; p.fe = 20.0; p.bs = -60.0; p.be = 10.0
				"airpunch":
					p.fs = 70.0; p.fe = 0.0; p.bs = 20.0; p.be = 110.0; p.lean = 25.0
					p.fh = 40.0; p.fk = 80.0; p.bh = 0.0; p.bk = 60.0
				"jumpkick":
					p.fh = 80.0; p.fk = 0.0; p.bh = -25.0; p.bk = 80.0; p.lean = -10.0
					p.fs = 130.0; p.fe = 30.0; p.bs = -50.0; p.be = 40.0
				"divekick":
					p.fh = 40.0; p.fk = 0.0; p.bh = -10.0; p.bk = 90.0; p.lean = 25.0; p.rot = 20.0
					p.fs = 150.0; p.fe = 20.0; p.bs = 130.0; p.be = 30.0
				"spin":
					p.fs = 90.0; p.fe = 0.0; p.bs = -90.0; p.be = 0.0; p.lean = 0.0
					p.fh = 20.0; p.bh = -20.0; p.fk = 30.0; p.bk = 30.0; p.head = 8.0
					if st > attack.a0 and st < attack.a1:
						p.bob = -10.0 * absf(sin(st * 20.0))
				"wave":
					p.fs = 90.0; p.fe = 0.0; p.bs = 85.0; p.be = 5.0; p.lean = 16.0
					p.fh = 30.0; p.bh = -32.0; p.bk = 10.0
					if st < attack.a0:
						p.fs = 30.0; p.fe = 120.0; p.bs = 20.0; p.be = 120.0; p.lean = -10.0
				"super":
					if st < attack.a0:
						p.fs = 175.0; p.fe = 5.0; p.bs = 170.0; p.be = 10.0; p.lean = -8.0; p.head = -15.0
						p.bob = -6.0 * absf(sin(st * 30.0))
					else:
						p.fs = 90.0; p.fe = 0.0; p.bs = 92.0; p.be = 0.0; p.lean = 18.0
						p.fh = 32.0; p.bh = -34.0
			if st < attack.get("a0", 0.0) and not is_player and not preview:
				# Ausholen (Warnsignal für den Spieler)
				p.lean = -12.0
				p.fs = 10.0; p.bs = -20.0; p.fe = 120.0
		S.HURT:
			p.lean = -22.0; p.head = -18.0; p.fs = -15.0; p.fe = 40.0; p.bs = -40.0; p.be = 30.0
			p.fh = 18.0; p.bh = -24.0
		S.KNOCKDOWN:
			p.rot = -60.0; p.fs = 140.0; p.fe = 30.0; p.bs = 120.0; p.be = 20.0
			p.fh = 40.0; p.fk = 50.0; p.bh = 20.0; p.bk = 30.0; p.head = -10.0
		S.LYING, S.DEAD:
			p.rot = -90.0; p.fs = 170.0; p.fe = 10.0; p.bs = 150.0; p.be = 10.0
			p.fh = 10.0; p.fk = 5.0; p.bh = -5.0; p.bk = 5.0; p.head = -15.0; p.lean = 0.0
		S.GETUP:
			p.rot = -90.0 * (1.0 - clampf(st / 0.3, 0.0, 1.0))
			p.fh = 70.0; p.fk = 100.0; p.bh = 20.0; p.bk = 90.0
		S.VICTORY:
			p.fs = 170.0; p.fe = 10.0; p.bs = 160.0; p.be = 20.0; p.lean = 0.0
			p.head = -8.0 + sin(t * 8.0) * 6.0
			p.bob = absf(sin(t * 8.0)) * -8.0
	return p


func _update_pose(delta: float) -> void:
	var target := _target_pose()
	var rate := 42.0 if state == S.ATTACK else 20.0
	var k := minf(1.0, delta * rate)
	for key in target:
		pose[key] = lerpf(pose.get(key, target[key]), target[key], k)


func _update_modulate() -> void:
	var m := Color.WHITE
	if flash > 0.0:
		m = Color(1.0, 0.55, 0.55)
	if is_player and invuln > 0.0 and state != S.ATTACK:
		m.a = 0.5 if int(Time.get_ticks_msec() / 70) % 2 == 0 else 1.0
	if state == S.DEAD and st > 0.4 and not is_player:
		m.a = 0.0 if int(Time.get_ticks_msec() / 60) % 2 == 0 else 1.0
	modulate = m


# ------------------------------------------------------------------ Zeichnen

static func _limb(a: Vector2, ang_deg: float, length: float) -> Vector2:
	var r := deg_to_rad(ang_deg)
	return a + Vector2(sin(r), cos(r)) * length


func _seg(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	draw_line(a, b, OUTLINE, w + 5.0)
	draw_circle(a, (w + 5.0) * 0.5, OUTLINE)
	draw_circle(b, (w + 5.0) * 0.5, OUTLINE)
	draw_line(a, b, col, w)
	draw_circle(a, w * 0.5, col)
	draw_circle(b, w * 0.5, col)


func _ellipse(c: Vector2, r: Vector2, col: Color, rot := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y).rotated(rot))
	draw_colored_polygon(pts, col)


func _leg(hip: Vector2, h: float, k: float, col: Color, shoe_col: Color) -> void:
	var knee := _limb(hip, h, 40.0)
	var foot := _limb(knee, h - k, 40.0)
	_seg(hip, knee, 21.0, col)
	_seg(knee, foot, 18.0, col.darkened(0.08))
	var shin_dir := (foot - knee).normalized()
	var fwd := Vector2(shin_dir.y, -shin_dir.x)
	if fwd.x < 0.0:
		fwd = -fwd
	var rot := fwd.angle()
	_ellipse(foot + fwd * 7.0, Vector2(16.0, 10.0), OUTLINE, rot)
	_ellipse(foot + fwd * 7.0, Vector2(13.0, 7.0), shoe_col, rot)


func _arm(sh: Vector2, s: float, e: float, near: bool) -> void:
	var elbow := _limb(sh, s, 31.0)
	var hand := _limb(elbow, s + e, 28.0)
	var shirt := col_shirt if near else col_shirt.darkened(0.15)
	var skin := col_skin if near else col_skin.darkened(0.12)
	_seg(sh, elbow, 16.0, shirt)
	_seg(elbow, hand, 14.0, shirt if long_sleeves else skin)
	draw_circle(hand, 12.0, OUTLINE)
	draw_circle(hand, 9.5, skin)


func _leg_height(h: float, k: float) -> float:
	return 40.0 * cos(deg_to_rad(h)) + 40.0 * cos(deg_to_rad(h - k))


func _draw() -> void:
	if pose.is_empty():
		return
	var p := pose
	var sh_scale := clampf(1.0 - z / 500.0, 0.4, 1.0)
	_ellipse(Vector2.ZERO, Vector2(46.0, 12.0) * size_scale * sh_scale, Color(0, 0, 0, 0.35))

	var tt := Time.get_ticks_msec() / 1000.0
	# Auren: Wirbelsturm, Super, volle Super-Leiste
	if state == S.ATTACK and attack_name == "spin":
		for i in 3:
			var r := (70.0 + i * 22.0 + sin(tt * 30.0 + i) * 8.0) * size_scale
			draw_arc(Vector2(0, -95.0 * size_scale - z), r, 0, TAU, 32, Color(1.0, 0.85, 0.2, 0.55 - i * 0.15), 6.0)
	elif state == S.ATTACK and attack_name == "super":
		for i in 4:
			var r := (60.0 + i * 30.0 + fmod(tt * 300.0, 30.0)) * size_scale
			draw_arc(Vector2(0, -95.0 * size_scale - z), r, 0, TAU, 32, Color(1.0, 0.95, 0.5, 0.7 - i * 0.15), 8.0)
	elif is_player and meter >= 100.0:
		var r := 80.0 + sin(tt * 8.0) * 6.0
		draw_arc(Vector2(0, -95.0 - z), r, 0, TAU, 32, Color(1.0, 0.85, 0.2, 0.35), 5.0)

	var flip := facing
	if state == S.ATTACK and attack_name == "spin" and st > attack.a0 and st < attack.a1:
		flip = 1 if int(st / 0.06) % 2 == 0 else -1

	var lift := 0.0
	var hip_h := 79.0
	if absf(p.rot) > 5.0:
		lift = 14.0 * absf(p.rot) / 90.0
	elif z <= 0.5:
		hip_h = maxf(_leg_height(p.fh, p.fk), _leg_height(p.bh, p.bk))
	var base := Transform2D(0.0, Vector2(0.0, -z)) \
		* Transform2D(0.0, Vector2(flip * size_scale, size_scale), 0.0, Vector2.ZERO) \
		* Transform2D(deg_to_rad(p.rot), Vector2(0.0, -lift))
	draw_set_transform_matrix(base)

	var hip := Vector2(0.0, -hip_h + p.bob)
	var lean := deg_to_rad(p.lean)
	var up := Vector2(sin(lean), -cos(lean))
	var side := Vector2(-up.y, up.x)
	var neck := hip + up * 62.0
	var sh_front := neck + side * 7.0 - up * 4.0
	var sh_back := neck - side * 7.0 - up * 4.0

	_arm(sh_back, p.bs, p.be, false)
	_leg(hip - side * 6.0, p.bh, p.bk, col_pants.darkened(0.15), col_shoes.darkened(0.1))
	_leg(hip + side * 6.0, p.fh, p.fk, col_pants, col_shoes)

	var torso := PackedVector2Array([
		hip - side * 17.0, hip + side * 17.0,
		neck + side * 22.0 - up * 2.0, neck - side * 22.0 - up * 2.0])
	var outline_pts := torso.duplicate()
	outline_pts.append(torso[0])
	draw_colored_polygon(torso, col_shirt)
	var belt := PackedVector2Array([
		hip - side * 18.0 - up * 2.0, hip + side * 18.0 - up * 2.0,
		hip + side * 18.0 + up * 12.0, hip - side * 18.0 + up * 12.0])
	draw_colored_polygon(belt, col_pants)
	draw_polyline(outline_pts, OUTLINE, 4.0, true)

	var head_ang := deg_to_rad(p.lean + p.head)
	var head_up := Vector2(sin(head_ang), -cos(head_ang))
	_seg(neck - up * 2.0, neck + up * 8.0, 14.0, col_skin)
	var head_c := neck + head_up * 44.0
	draw_set_transform_matrix(base * Transform2D(head_ang, head_c))
	var hs := Vector2(74.0, 98.0)
	_ellipse(Vector2.ZERO, hs * 0.5 + Vector2(4, 4), OUTLINE)
	if face:
		draw_texture_rect(face, Rect2(-hs * 0.5, hs), false)
	draw_set_transform_matrix(base)

	_arm(sh_front, p.fs, p.fe, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
