class_name Fighter
extends Node2D
## Ein Kämpfer (Spieler oder Gegner). Körper wird prozedural als Puppe gezeichnet,
## der Kopf ist das Foto. Position = Bodenpunkt (x, Tiefe y), z = Höhe beim Springen.

signal died(fighter)

enum S { IDLE, WALK, ATTACK, HURT, AIR, KNOCKDOWN, LYING, GETUP, DEAD, VICTORY }

const GRAVITY := 1600.0
const OUTLINE := Color(0.07, 0.05, 0.1)

const ATTACKS := {
	"jab":      {"dur": 0.20, "a0": 0.05, "a1": 0.12, "dmg": 6.0,  "reach": 82.0,  "knock": 70.0,  "pose": "jab",   "lunge": 60.0},
	"cross":    {"dur": 0.24, "a0": 0.06, "a1": 0.14, "dmg": 7.0,  "reach": 86.0,  "knock": 90.0,  "pose": "cross", "lunge": 80.0},
	"upper":    {"dur": 0.42, "a0": 0.09, "a1": 0.20, "dmg": 13.0, "reach": 86.0,  "knock": 260.0, "pose": "upper", "launch": true, "heavy": true, "lunge": 120.0},
	"kick":     {"dur": 0.40, "a0": 0.11, "a1": 0.22, "dmg": 12.0, "reach": 112.0, "knock": 230.0, "pose": "kick",  "launch": true, "heavy": true, "lunge": 40.0},
	"jumpkick": {"dur": 9.00, "a0": 0.02, "a1": 9.00, "dmg": 12.0, "reach": 100.0, "knock": 240.0, "pose": "jumpkick", "launch": true, "heavy": true, "air": true},
	"special":  {"dur": 0.75, "a0": 0.12, "a1": 0.62, "dmg": 16.0, "reach": 140.0, "knock": 320.0, "pose": "special", "launch": true, "heavy": true, "both": true},
	"e_punch":  {"dur": 0.56, "a0": 0.30, "a1": 0.38, "dmg": 7.0,  "reach": 84.0,  "knock": 100.0, "pose": "cross", "lunge": 90.0},
	"e_kick":   {"dur": 0.66, "a0": 0.34, "a1": 0.46, "dmg": 9.0,  "reach": 106.0, "knock": 240.0, "pose": "kick",  "launch": true, "heavy": true, "lunge": 40.0},
	"b_smash":  {"dur": 0.90, "a0": 0.45, "a1": 0.60, "dmg": 15.0, "reach": 120.0, "knock": 340.0, "pose": "upper", "launch": true, "heavy": true, "lunge": 420.0},
}
const SPECIAL_COST := 8.0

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
var state: int = S.IDLE
var st := 0.0
var attack := {}
var attack_name := ""
var combo_step := 0
var combo_timer := 0.0
var queued_punch := false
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
	if not is_player and not preview:
		power *= 0.85
		speed *= 0.9
		ai_aggro = opts.get("aggro", 1.0)
	pose = _target_pose()


func get_size_scale() -> float:
	return size_scale


func can_be_hit() -> bool:
	return not dying and invuln <= 0.0 and state != S.KNOCKDOWN and state != S.LYING \
		and state != S.GETUP and state != S.DEAD


func is_down() -> bool:
	return dying or state == S.KNOCKDOWN or state == S.LYING or state == S.DEAD


func _set_state(s: int, keep_if_same := false) -> void:
	if keep_if_same and s == state:
		return
	state = s
	st = 0.0


# ------------------------------------------------------------------ Update

func _process(delta: float) -> void:
	if stage and stage.hitstop > 0.0:
		queue_redraw()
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
		walk_phase += delta * 11.0 * speed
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
			vel = vel.move_toward(Vector2.ZERO, 1000.0 * delta)
		S.ATTACK:
			if not attack.get("air", false) and attack_name != "special":
				vel = vel.move_toward(Vector2.ZERO, 1300.0 * delta)
	position = stage.clamp_position(self, position)


func _on_land() -> void:
	match state:
		S.AIR:
			_set_state(S.IDLE)
		S.ATTACK:
			if attack.get("air", false):
				_set_state(S.IDLE)
				vel = Vector2.ZERO
		S.KNOCKDOWN:
			vel *= 0.4
			Game.play_sfx("fall", -4.0)
			if stage:
				stage.add_shake(5.0)
				stage.add_dust(position)
			_set_state(S.DEAD if dying else S.LYING)


func _state_timers() -> void:
	match state:
		S.HURT:
			if st > 0.3:
				_set_state(S.IDLE)
		S.LYING:
			if st > lying_time:
				_set_state(S.GETUP)
		S.GETUP:
			if st > 0.35:
				_set_state(S.IDLE)
				invuln = 1.2 if is_player else 0.35
		S.DEAD:
			if st > 1.4 and not is_queued_for_deletion():
				died.emit(self)
				if not is_player:
					queue_free()
				_set_state(S.DEAD)
				st = -999.0


func _player_logic(delta: float) -> void:
	var inp := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	combo_timer -= delta
	match state:
		S.IDLE, S.WALK:
			vel = Vector2(inp.x * 290.0 * speed, inp.y * 190.0 * speed)
			if absf(inp.x) > 0.15:
				facing = 1 if inp.x > 0.0 else -1
			_set_state(S.WALK if inp.length() > 0.15 else S.IDLE, true)
			if Input.is_action_just_pressed("special"):
				_try_special()
			elif Input.is_action_just_pressed("punch"):
				_combo_attack()
			elif Input.is_action_just_pressed("kick"):
				_start_attack("kick")
			elif Input.is_action_just_pressed("jump"):
				_set_state(S.AIR)
				vz = 680.0
				z = 0.5
				vel.x = inp.x * 290.0 * speed
				air_attack_used = false
				Game.play_sfx("jump", -8.0)
		S.AIR:
			vel.x = move_toward(vel.x, inp.x * 290.0 * speed, 1400.0 * delta)
			vel.y = move_toward(vel.y, inp.y * 120.0 * speed, 900.0 * delta)
			if absf(inp.x) > 0.15:
				facing = 1 if inp.x > 0.0 else -1
			if not air_attack_used and (Input.is_action_just_pressed("kick") or Input.is_action_just_pressed("punch")):
				air_attack_used = true
				_start_attack("jumpkick")
		S.ATTACK:
			if Input.is_action_just_pressed("punch"):
				queued_punch = true
			if attack_name == "special":
				vel = Vector2(inp.x * 140.0, inp.y * 90.0)
			_update_attack()


func _combo_attack() -> void:
	if combo_timer <= 0.0:
		combo_step = 0
	var names := ["jab", "cross", "upper"]
	_start_attack(names[combo_step])
	combo_step = (combo_step + 1) % 3


func _try_special() -> void:
	if hp <= SPECIAL_COST + 1.0:
		return
	hp -= SPECIAL_COST
	_start_attack("special")
	invuln = 0.8
	Game.play_sfx("special", -2.0)
	if stage:
		stage.add_shake(4.0)


func _start_attack(n: String) -> void:
	attack = ATTACKS[n]
	attack_name = n
	_set_state(S.ATTACK)
	hit_list.clear()
	queued_punch = false
	if not attack.get("air", false):
		vel = Vector2(facing * attack.get("lunge", 0.0), 0.0)
	if n != "special":
		Game.play_sfx("whoosh", -10.0, 0.8 if attack.get("heavy", false) else 1.1)


func _update_attack() -> void:
	if st >= attack.a0 and st <= attack.a1:
		_check_hits()
	if st >= attack.dur and not attack.get("air", false):
		if is_player and queued_punch and attack_name in ["jab", "cross"]:
			combo_timer = 0.3
			_combo_attack()
		else:
			_set_state(S.IDLE)
			combo_timer = 0.35 if attack_name in ["jab", "cross"] else 0.0
			if attack_name == "upper":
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
		elif dx * facing < -15.0 or dx * facing > reach:
			continue
		var depth := 30.0 * maxf(size_scale, t.get_size_scale())
		if absf(t.position.y - position.y) > depth:
			continue
		if absf(z - t.z) > 100.0:
			continue
		hit_list.append(t)
		var dir := facing
		if attack.get("both", false):
			dir = 1 if dx >= 0.0 else -1
		t.take_hit(attack.dmg * power, dir, attack, self)
		stage.on_hit(self, t, attack)


func take_hit(dmg: float, dir: int, a: Dictionary, _attacker) -> void:
	hp -= dmg
	flash = 0.14
	facing = -dir
	hits_in_row += 1
	hit_decay = 0.9
	if has_token and stage:
		stage.release_token(self)
		has_token = false
	var launch: bool = a.get("launch", false) or hits_in_row >= 4 or z > 1.0
	if is_boss and hp > 0.0 and launch and randf() < 0.45:
		launch = false
	if hp <= 0.0:
		hp = 0.0
		dying = true
		launch = true
	if launch:
		hits_in_row = 0
		_set_state(S.KNOCKDOWN)
		vz = 460.0
		z = maxf(z, 1.0)
		vel = Vector2(dir * a.knock * (0.55 if is_boss else 1.0), 0.0)
		Game.play_sfx("hit_heavy", -2.0)
	else:
		_set_state(S.HURT)
		vel = Vector2(dir * a.knock * 0.6, 0.0)
		Game.play_sfx("hit", -3.0)
	ai_cooldown = maxf(ai_cooldown, 0.5)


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
				ai_think = randf_range(0.35, 0.8)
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
			var spd := (165.0 if has_token else 120.0) * speed
			if to.length() > 14.0:
				var n := to.normalized()
				vel = Vector2(n.x * spd, n.y * spd * 0.75)
				_set_state(S.WALK, true)
			else:
				vel = Vector2.ZERO
				_set_state(S.IDLE, true)
			if has_token and ai_cooldown <= 0.0 and absf(dx) < 100.0 * size_scale and absf(dy) < 24.0:
				ai_cooldown = randf_range(0.8, 1.5) / ai_aggro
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
	var options := ["jab", "kick", "upper", "victory"]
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
			p.fh = 6.0 + 26.0 * s
			p.bh = -6.0 - 26.0 * s
			p.fk = 12.0 + 28.0 * maxf(0.0, -c)
			p.bk = 12.0 + 28.0 * maxf(0.0, c)
			p.fs = 35.0 - 10.0 * s
			p.bs = 15.0 + 10.0 * s
			p.bob = absf(c) * 4.0
			p.lean = 10.0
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
				"upper":
					p.fs = 165.0; p.fe = 15.0; p.lean = -6.0; p.bs = 10.0; p.be = 90.0
					p.fh = 20.0; p.fk = 10.0; p.bh = -20.0; p.bk = 30.0; p.head = -10.0
				"kick":
					p.fh = 95.0; p.fk = 0.0; p.bh = -8.0; p.bk = 8.0; p.lean = -18.0
					p.fs = 60.0; p.fe = 70.0; p.bs = -30.0; p.be = 60.0
				"jumpkick":
					p.fh = 80.0; p.fk = 0.0; p.bh = -25.0; p.bk = 80.0; p.lean = -10.0
					p.fs = 130.0; p.fe = 30.0; p.bs = -50.0; p.be = 40.0
				"special":
					p.fs = 90.0; p.fe = 0.0; p.bs = -90.0; p.be = 0.0; p.lean = 0.0
					p.fh = 20.0; p.bh = -20.0; p.fk = 30.0; p.bk = 30.0; p.head = 8.0
					if st > attack.a0 and st < attack.a1:
						p.bob = -10.0 * absf(sin(st * 20.0))
			if st < attack.get("a0", 0.0) and not is_player:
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
			p.rot = -90.0 * (1.0 - clampf(st / 0.35, 0.0, 1.0))
			p.fh = 70.0; p.fk = 100.0; p.bh = 20.0; p.bk = 90.0
		S.VICTORY:
			p.fs = 170.0; p.fe = 10.0; p.bs = 160.0; p.be = 20.0; p.lean = 0.0
			p.head = -8.0 + sin(t * 8.0) * 6.0
			p.bob = absf(sin(t * 8.0)) * -8.0
	return p


func _update_pose(delta: float) -> void:
	var target := _target_pose()
	var rate := 28.0 if state == S.ATTACK else 14.0
	var k := minf(1.0, delta * rate)
	for key in target:
		pose[key] = lerpf(pose.get(key, target[key]), target[key], k)


func _update_modulate() -> void:
	var m := Color.WHITE
	if flash > 0.0:
		m = Color(1.0, 0.55, 0.55)
	if is_player and invuln > 0.0 and state != S.ATTACK:
		m.a = 0.45 if int(Time.get_ticks_msec() / 70) % 2 == 0 else 1.0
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
	for i in 28:
		var a := TAU * i / 28.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y).rotated(rot))
	draw_colored_polygon(pts, col)


func _leg(hip: Vector2, h: float, k: float, col: Color, shoe_col: Color) -> void:
	var knee := _limb(hip, h, 40.0)
	var foot := _limb(knee, h - k, 40.0)
	_seg(hip, knee, 21.0, col)
	_seg(knee, foot, 18.0, col.darkened(0.08))
	var shin_dir := (foot - knee).normalized()
	var fwd := Vector2(shin_dir.y, -shin_dir.x)  # 90° vor dem Schienbein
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
	# Schatten
	var sh_scale := clampf(1.0 - z / 500.0, 0.4, 1.0)
	_ellipse(Vector2.ZERO, Vector2(46.0, 12.0) * size_scale * sh_scale, Color(0, 0, 0, 0.35))

	# Aura beim Spezialangriff
	if state == S.ATTACK and attack_name == "special":
		var tt := Time.get_ticks_msec() / 1000.0
		for i in 3:
			var r := (70.0 + i * 22.0 + sin(tt * 30.0 + i) * 8.0) * size_scale
			draw_arc(Vector2(0, -95.0 * size_scale - z), r, 0, TAU, 40, Color(1.0, 0.85, 0.2, 0.55 - i * 0.15), 6.0)

	var flip := facing
	if state == S.ATTACK and attack_name == "special" and st > attack.a0 and st < attack.a1:
		flip = 1 if int(st / 0.07) % 2 == 0 else -1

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
	var side := Vector2(-up.y, up.x)  # zeigt nach vorne
	var neck := hip + up * 62.0
	var sh_front := neck + side * 7.0 - up * 4.0
	var sh_back := neck - side * 7.0 - up * 4.0

	_arm(sh_back, p.bs, p.be, false)
	_leg(hip - side * 6.0, p.bh, p.bk, col_pants.darkened(0.15), col_shoes.darkened(0.1))
	_leg(hip + side * 6.0, p.fh, p.fk, col_pants, col_shoes)

	# Torso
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

	# Kopf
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
