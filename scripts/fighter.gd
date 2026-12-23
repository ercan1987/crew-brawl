class_name Fighter
extends Node2D
## Ein Kämpfer. Körper als Comic-Puppe (Cel-Shading), Kopf = stilisiertes Foto.
## Position = Bodenpunkt (x, Tiefe y), z = Höhe. Gesteuert über ein Controls-Objekt (Mensch oder CPU).

signal died(fighter)

enum S { IDLE, WALK, ATTACK, BLOCK, BLOCKSTUN, HURT, AIR, KNOCKDOWN, LYING, GETUP, DEAD, DODGE,
	GRABBING, GRABBED, WALLSPLAT, FALLING, STUN, VICTORY, CROUCH, LEDGE, LAND, JSQUAT }

const GRAVITY := 2400.0
const MovesetScript := preload("res://scripts/moveset.gd")
const INK := Color(0.07, 0.05, 0.1)
const RUN_MULT := 1.65

## Normale Angriffe. dur/a0/a1 = Dauer/aktiv von-bis, launch = Hochschleudern (vz), knock = Rückstoß
const N := {
	"jab":      {"dur": 0.15, "a0": 0.03, "a1": 0.08, "dmg": 5.0,  "reach": 86.0,  "knock": 50.0,  "stun": 0.24, "pose": "jab", "lunge": 80.0},
	"cross":    {"dur": 0.17, "a0": 0.03, "a1": 0.09, "dmg": 6.0,  "reach": 90.0,  "knock": 70.0,  "stun": 0.26, "pose": "cross", "lunge": 100.0},
	"hook":     {"dur": 0.21, "a0": 0.04, "a1": 0.11, "dmg": 7.0,  "reach": 90.0,  "knock": 90.0,  "stun": 0.3, "pose": "hook", "lunge": 110.0},
	"upper":    {"dur": 0.34, "a0": 0.05, "a1": 0.14, "dmg": 10.0, "reach": 90.0,  "knock": 110.0, "launch": 700.0, "pose": "upper", "heavy": true, "lunge": 130.0},
	"f_punch":  {"dur": 0.34, "a0": 0.08, "a1": 0.16, "dmg": 10.0, "reach": 108.0, "knock": 330.0, "launch": 260.0, "pose": "cross", "heavy": true, "lunge": 300.0},
	"b_punch":  {"dur": 0.2,  "a0": 0.04, "a1": 0.1,  "dmg": 8.0,  "reach": 74.0,  "knock": 140.0, "stun": 0.4, "pose": "elbow", "lunge": -40.0},
	"kick":     {"dur": 0.27, "a0": 0.06, "a1": 0.14, "dmg": 8.0,  "reach": 114.0, "knock": 150.0, "stun": 0.32, "pose": "kick", "lunge": 70.0},
	"kick2":    {"dur": 0.38, "a0": 0.07, "a1": 0.17, "dmg": 12.0, "reach": 124.0, "knock": 360.0, "launch": 380.0, "pose": "roundhouse", "heavy": true, "lunge": 120.0},
	"f_kick":   {"dur": 0.36, "a0": 0.07, "a1": 0.16, "dmg": 11.0, "reach": 90.0,  "knock": 90.0,  "launch": 760.0, "pose": "knee", "heavy": true, "lunge": 240.0},
	"b_kick":   {"dur": 0.34, "a0": 0.08, "a1": 0.18, "dmg": 8.0,  "reach": 118.0, "knock": 120.0, "launch": 240.0, "pose": "sweep", "heavy": true, "lunge": 40.0},
	"tackle":   {"dur": 0.4,  "a0": 0.02, "a1": 0.3,  "dmg": 11.0, "reach": 86.0,  "knock": 380.0, "launch": 380.0, "pose": "tackle", "heavy": true, "lunge": 700.0, "slide": true},
	"slide":    {"dur": 0.44, "a0": 0.02, "a1": 0.32, "dmg": 9.0,  "reach": 106.0, "knock": 260.0, "launch": 420.0, "pose": "slide", "heavy": true, "lunge": 660.0, "slide": true},
	"airpunch": {"dur": 9.0,  "a0": 0.02, "a1": 9.0,  "dmg": 8.0,  "reach": 94.0,  "knock": 160.0, "stun": 0.3, "pose": "airpunch", "air": true},
	"jumpkick": {"dur": 9.0,  "a0": 0.02, "a1": 9.0,  "dmg": 11.0, "reach": 106.0, "knock": 280.0, "launch": 420.0, "pose": "jumpkick", "heavy": true, "air": true},
	"divekick": {"dur": 9.0,  "a0": 0.02, "a1": 9.0,  "dmg": 12.0, "reach": 100.0, "knock": 300.0, "launch": 360.0, "pose": "divekick", "heavy": true, "air": true},
	"weapon":   {"dur": 0.32, "a0": 0.08, "a1": 0.18, "dmg": 14.0, "reach": 140.0, "knock": 300.0, "launch": 360.0, "pose": "swing", "heavy": true, "lunge": 120.0},
}
const COMBO := ["jab", "cross", "hook", "upper"]
## Abklingzeit pro Spezial-Typ
const COOLDOWN := {"projectile": 0.9, "rush": 1.4, "rising": 1.2, "slam": 1.8, "spin": 1.6, "counter": 1.5, "teleport": 1.8,
	"beam": 2.4, "trap": 4.0, "buff": 12.0, "cmdgrab": 2.0, "flurry": 1.5, "flash": 2.5, "pull": 2.0, "reflect": 1.6, "wave": 1.5, "dive": 0.6}

const AchScript := preload("res://scripts/achievements.gd")
var world = null
var ctrl = null
var brain = null
var idx := 0
var data := {}
var head_tex: Texture2D
var head_meta := {}
var team := 0
var slot := 0
var tag := ""
var tag_col := Color.WHITE
var is_boss := false
var preview := false
var size_scale := 1.0
var base_scale := 1.0
var power := 1.0
var speed := 1.0
var weight := 1.0

var col_shirt := Color.GRAY
var col_pants := Color.DIM_GRAY
var col_shoes := Color.BLACK
var col_skin := Color.BISQUE
var col_accent := Color.ORANGE
var long_sleeves := false
var stripes := false

var z := 0.0
var vz := 0.0
var vel := Vector2.ZERO
var facing := 1
var max_hp := 120.0
var hp := 120.0
var meter := 0.0
var state: int = S.IDLE
var st := 0.0
var attack := {}
var attack_name := ""
var combo_step := 0
var combo_timer := 0.0
var string_kick := false
var hit_landed := false
var hit_list: Array = []
var rehit := 0.0
var invuln := 0.0
var flash_t := 0.0
var walk_phase := 0.0
var pose := {}
var dying := false
var juggle := 0
var combo_taken := 0
var stun_t := 0.0
var running := false
var block_t := -9.0
var dodge_dir := Vector2.ZERO
var grab_target = null
var grabbed_by = null
var held_item = null
var cooldowns := {}
var buff_t := 0.0
var giant_t := 0.0
var countering := false
var reflecting := false
var vanished := false
var special_phase := 0
var special_target = null
var ghosts: Array = []
var ghost_t := 0.0
var wall_hit := false
var ring_out := false
var last_attacker = null
var air_used := false
var stats := {"dmg": 0.0, "kos": 0, "falls": 0}
var hp_shown := 120.0
var pending_super := false
var sq := Vector2.ONE        # Squash & Stretch
const THIGH := 34.0
const SHIN := 32.0
const TORSO := 50.0
const UPPER := 27.0
const FORE := 24.0
var b_h := 1.0
var b_w := 1.0
var b_belly := 0.0
var b_sh := 1.0
var b_head := 1.0
var top_type := "tee"
var pattern := ""
var print_icon := ""
var col_inner := Color.WHITE
var pants_type := "jeans"
var shoe_type := "sneaker"
var acc: Array = []
var prop := ""
var stance := "casual"
var victory_pose := "fistpump"
var pct_mode := false     # Smash-Regeln: Schaden in Prozent, K.O. durch Rausfliegen
var pct := 0.0
var blasted := false
var moves := {}             # Smash-Angriffsset (moveset.gd)
var charge := 0.0           # Aufladung Smash-Angriff 0..1
var jumps_left := 1         # Doppelsprung
var jump_t := 0.0
var short_hop_done := false
var fastfall := false
var hold_x_t := 0.0
var hitlag := 0.0           # Treffer-Stopp nur für diesen Kämpfer (wie Smash)
var face_target = null
var on_floor := false        # Smash: steht auf Bühne/Plattform (z ist dann Flächenhöhe)
var shadow_z := 0.0          # Höhe der Fläche unter dem Kämpfer (für den Schatten)
var body3d := false         # Körper wird als 3D-Modell gezeichnet (Arena3D)
var hand3d := Vector2.ZERO  # Weltposition der vorderen Hand (aus dem 3D-Modell)
var head3d := Vector2.ZERO
var head3d_roll := 0.0
var shadow_on := true

# Online: auf dem Client ist der Kämpfer eine "Puppe", die nur Zustände vom Host anzeigt
var puppet := false
var net_pos := Vector2.ZERO
var net_z := 0.0
var net_pose := {}
var net_ghost := false
var _held_dummies := {}
const POSE_KEYS := ["lean", "fs", "fe", "bs", "be", "fh", "fk", "bh", "bk", "bob", "head", "rot"]
const AURAS := ["", "spin", "counter", "reflect", "super", "beam"]


func setup(char_index: int, opts := {}) -> void:
	idx = char_index
	data = Game.cdata(idx)
	var oi := int(opts.get("outfit", 0))
	if oi > 0 and oi < AchScript.OUTFITS.size():
		var o: Dictionary = AchScript.OUTFITS[oi]
		data = data.duplicate(true)
		data.outfit = oi
		data.shirt = "#" + (o.shirt as Color).to_html(false)
		data.pants = "#" + (o.pants as Color).to_html(false)
		data.accent = "#" + (o.accent as Color).to_html(false)
	head_tex = Game.chead(idx)
	head_meta = data.get("head_meta", {})
	preview = opts.get("preview", false)
	is_boss = opts.get("boss", false)
	base_scale = opts.get("scale", 1.0)
	size_scale = base_scale
	team = opts.get("team", 0)
	slot = opts.get("slot", 0)
	power = float(data.get("power", 1.0))
	speed = float(data.get("speed", 1.0))
	weight = float(data.get("weight", 1.0))
	col_shirt = Game.color(data, "shirt")
	col_pants = Game.color(data, "pants")
	col_shoes = Game.color(data, "shoes")
	col_skin = Game.color(data, "skin", "#e0b090")
	col_accent = Game.color(data, "accent", "#ffaa33")
	long_sleeves = data.get("sleeves", "short") == "long"
	stripes = data.get("id", "") == "UR"
	if col_shirt.get_luminance() < 0.12:
		col_shirt = col_shirt.lerp(col_accent, 0.16).lightened(0.05)
	if col_pants.get_luminance() < 0.1:
		col_pants = col_pants.lightened(0.08)
	var lk: Dictionary = data.get("look", {})
	b_h = float(lk.get("h", 1.0))
	b_w = float(lk.get("w", 1.0)) * 1.28   # Chibi: kräftigere Körper
	b_belly = float(lk.get("belly", 0.0))
	b_sh = float(lk.get("sh", 1.0))
	b_head = float(lk.get("head", 1.0))
	top_type = lk.get("top", "tee")
	pattern = lk.get("pattern", "")
	print_icon = lk.get("print", "")
	col_inner = Color.html(lk.get("inner", "")) if str(lk.get("inner", "")) != "" else col_shirt.lightened(0.3)
	pants_type = lk.get("pants_type", "jeans")
	shoe_type = lk.get("shoe_type", "sneaker")
	acc = lk.get("acc", [])
	prop = lk.get("prop", "")
	stance = lk.get("stance", "casual")
	victory_pose = lk.get("victory", "fistpump")
	moves = MovesetScript.build(data, power, speed)
	if not data.get("specials", {}).has("u"):
		data = data.duplicate(true)
		data.specials["u"] = {"type": "rising", "name": MovesetScript.up_special_name(data), "dmg": 9.0}
	pct_mode = opts.get("pct", false)
	max_hp = opts.get("hp", 120.0)
	hp = max_hp
	hp_shown = hp
	pose = _target_pose()


# ------------------------------------------------------------------ Abfragen

func get_size_scale() -> float:
	return size_scale


func alive() -> bool:
	return not dying and state != S.DEAD and state != S.FALLING


func is_down() -> bool:
	return dying or state in [S.KNOCKDOWN, S.LYING, S.DEAD, S.FALLING, S.GETUP]


func can_be_hit() -> bool:
	if dying or invuln > 0.0 or vanished:
		return false
	match state:
		S.LYING, S.GETUP, S.DEAD, S.FALLING, S.DODGE, S.GRABBED:
			return false
		S.KNOCKDOWN:
			return juggle < 4 and z > 10.0
	return true


func raging() -> bool:
	return hp > 0.0 and hp < max_hp * 0.25


func eff_power() -> float:
	var p := power
	if raging(): p *= 1.15
	if buff_t > 0.0: p *= 1.25
	if giant_t > 0.0: p *= 1.4
	return p


func eff_speed() -> float:
	var s := speed
	if buff_t > 0.0: s *= 1.15
	if giant_t > 0.0: s *= 0.9
	return s


func _set_state(s: int, keep := false) -> void:
	if keep and s == state:
		return
	state = s
	st = 0.0


# ------------------------------------------------------------------ Update

func _airborne() -> bool:
	return z > 1.0

func _process(delta: float) -> void:
	delta = minf(delta, 1.0 / 30.0)
	if puppet:
		_puppet_update(delta)
		return
	if brain and world and world.hitstop <= 0.0 and hitlag <= 0.0 and world.accepts_input(self):
		brain.think(self, delta)
	if ctrl and not preview:
		ctrl.airborne = _airborne()
		ctrl.poll(delta)
	if world and world.hitstop > 0.0:
		return
	if hitlag > 0.0:
		hitlag -= delta
		queue_redraw()
		return
	st += delta
	invuln = maxf(0.0, invuln - delta)
	flash_t = maxf(0.0, flash_t - delta)
	buff_t = maxf(0.0, buff_t - delta)
	hp_shown = move_toward(hp_shown, hp, delta * 60.0)
	sq = sq.lerp(Vector2.ONE, 1.0 - exp(-delta * 11.0))
	if giant_t > 0.0:
		giant_t -= delta
		size_scale = lerpf(size_scale, base_scale * 1.6, delta * 6.0)
		if giant_t <= 0.0:
			Game.play_sfx("special", -6.0, 1.4)
	else:
		size_scale = lerpf(size_scale, base_scale, delta * 6.0)
	for k in cooldowns.keys():
		cooldowns[k] -= delta
	if preview:
		_preview_logic()
	elif world:
		if world.accepts_input(self):
			_control(delta)
		_timers()
		_physics(delta)
	if state == S.WALK:
		walk_phase += delta * (17.0 if running else 12.0) * eff_speed() * clampf(vel.length() / (330.0 * eff_speed() * (RUN_MULT if running else 1.0)), 0.35, 1.1)
	_update_ghosts(delta)
	_update_pose(delta)
	_update_modulate()
	queue_redraw()


func _physics(delta: float) -> void:
	if state == S.GRABBED:
		return
	position += vel * delta
	if state == S.FALLING:
		vz -= GRAVITY * delta
		z += vz * delta
		return
	if z > 0.0 or vz != 0.0:
		var g := GRAVITY
		if state == S.KNOCKDOWN:
			g *= 1.0 + juggle * 0.12
		vz -= g * delta
		z += vz * delta
		if z <= 0.0:
			z = 0.0
			vz = 0.0
			_on_land()
	match state:
		S.HURT, S.LYING, S.GETUP, S.DEAD, S.BLOCKSTUN, S.STUN:
			vel = vel.move_toward(Vector2.ZERO, 1500.0 * delta)
		S.BLOCK:
			vel = vel.move_toward(Vector2.ZERO, 2500.0 * delta)
		S.ATTACK:
			if not attack.get("air", false) and not attack.get("keepvel", false):
				var decel := 1100.0 if attack.get("slide", false) else 1700.0
				vel = vel.move_toward(Vector2.ZERO, decel * delta)
	var before := position
	position = world.clamp_position(self, position)
	if pct_mode and not blasted:
		world.check_blast(self)
	wall_hit = absf(position.x - before.x) > 0.5
	if wall_hit and state == S.KNOCKDOWN and absf(vel.x) > 280.0 and not dying:
		_wall_splat()


func _on_land() -> void:
	sq = Vector2(1.2, 0.82) if state != S.KNOCKDOWN else Vector2(1.3, 0.72)
	jumps_left = 1
	fastfall = false
	match state:
		S.AIR:
			_set_state(S.IDLE)
			world.fx.dust(position, 3)
			Game.play_sfx("land", -13.0)
		S.ATTACK:
			if attack.get("air", false) or attack.get("airborne", false):
				var t: String = attack.get("type", "")
				_set_state(S.IDLE)
				vel = Vector2.ZERO
				if t == "slam" or attack_name == "divekick" or t == "dive":
					world.fx.dust(position, 8)
					world.add_shake(5.0 if t == "slam" else 3.0)
					if t == "slam" or t == "dive":
						_shockwave(170.0 if t == "slam" else 110.0, attack.get("dmg", 12.0))
		S.KNOCKDOWN:
			if pct_mode and absf(vel.x) > 520.0 and not dying:
				# Abprallen und weiterrollen
				vz = absf(vel.x) * 0.22
				z = 1.0
				vel *= 0.62
				world.fx.dust(position, 4)
				Game.play_sfx("fall", -8.0, 1.3)
				return
			vel *= 0.35 if not pct_mode else 0.55
			juggle = 0
			Game.play_sfx("fall", -5.0)
			world.add_shake(4.0)
			world.fx.dust(position, 6)
			_set_state(S.DEAD if dying else S.LYING)


func _timers() -> void:
	if dying and not (state in [S.KNOCKDOWN, S.DEAD, S.FALLING, S.LYING, S.WALLSPLAT]):
		_set_state(S.KNOCKDOWN)
		vz = 300.0
		z = maxf(z, 2.0)
	match state:
		S.HURT:
			if st > stun_t:
				_set_state(S.IDLE)
				combo_taken = 0
		S.BLOCKSTUN:
			if st > stun_t:
				_set_state(S.BLOCK if ctrl and ctrl.is_held("B") else S.IDLE)
		S.STUN:
			if st > stun_t:
				_set_state(S.IDLE)
				combo_taken = 0
		S.LYING:
			if st > 0.55:
				_set_state(S.GETUP)
		S.GETUP:
			if st > 0.25:
				_set_state(S.IDLE)
				invuln = 0.5
				combo_taken = 0
		S.WALLSPLAT:
			if st > 0.55:
				_set_state(S.KNOCKDOWN)
				vz = 0.0
				z = maxf(z, 20.0)
		S.DODGE:
			if st > 0.3:
				_set_state(S.IDLE)
				vel = Vector2.ZERO
		S.GRABBING:
			if grab_target == null or not is_instance_valid(grab_target):
				_set_state(S.IDLE)
			elif st > attack.get("hold", 0.35) and (ctrl == null or ctrl.device == "cpu" or st > 1.0):
				_do_throw()
		S.GRABBED:
			if grabbed_by == null or not is_instance_valid(grabbed_by) or grabbed_by.state != S.GRABBING:
				grabbed_by = null
				_set_state(S.IDLE)
			else:
				position = grabbed_by.position + Vector2(grabbed_by.facing * 62.0 * grabbed_by.size_scale, 2.0)
				z = 10.0
				facing = -grabbed_by.facing
				# Griff lösen: Schlag oder Griff schnell drücken
				if ctrl and st < 0.3 and not grabbed_by.attack.get("unbreakable", false) and (ctrl.take("G") or ctrl.take("P")):
					grabbed_by.break_grab()
		S.DEAD:
			if st > 1.0 and not is_queued_for_deletion():
				st = -999.0
				died.emit(self)
		S.FALLING:
			if st > 0.9:
				st = -999.0
				_set_state(S.DEAD)
				st = -999.0
				died.emit(self)


# ------------------------------------------------------------------ Steuerung

func _rel(v: Vector2) -> Vector2:
	## Eingabe relativ zur Blickrichtung (x > 0 = nach vorn)
	return Vector2(v.x * facing, v.y)


func _control(delta: float) -> void:
	var c = ctrl
	if c == null:
		return
	var inp: Vector2 = c.move
	combo_timer -= delta
	if c.double_x != 0 and state in [S.IDLE, S.WALK]:
		running = true
	# Automatisch rennen, wenn die Richtung gehalten wird (wie Stick ganz durchdrücken)
	if absf(inp.x) > 0.6 and state in [S.IDLE, S.WALK]:
		hold_x_t += delta
		if hold_x_t > 0.18 and not running:
			running = true
			Game.play_sfx("dash", -13.0)
			if world and not preview:
				world.fx.dust(position, 2)
	else:
		hold_x_t = 0.0
	if absf(inp.x) < 0.4 or (running and signf(inp.x) != signf(vel.x) and absf(vel.x) > 10.0):
		running = false
	if state in [S.IDLE, S.WALK] and z > 2.0:
		_set_state(S.AIR)
		jumps_left = maxi(jumps_left, 0)
	match state:
		S.IDLE, S.WALK:
			_auto_face(inp)
			var spd := 330.0 * eff_speed() * (RUN_MULT if running else 1.0)
			var tv := Vector2(inp.x * spd, inp.y * 240.0 * eff_speed())
			if c.double_x != 0 and running:
				# Antritt wie der Dash in Smash: sofort fast volle Geschwindigkeit
				vel.x = signf(inp.x) * spd * 0.9
				if world and not preview:
					world.fx.speed_ring(position, col_accent)
					world.fx.dust(position, 3)
			var acc := 3600.0 if tv.length() > 1.0 else 4200.0
			if signf(tv.x) != signf(vel.x) and absf(vel.x) > 150.0:
				acc *= 1.5
			vel = vel.move_toward(tv, acc * eff_speed() * delta)
			_set_state(S.WALK if inp.length() > 0.15 or vel.length() > 70.0 else S.IDLE, true)
			if c.is_held("B") and not running:
				_set_state(S.BLOCK)
				block_t = c.t
				vel = Vector2.ZERO
				return
			_actions(inp, true)
		S.BLOCK:
			_auto_face(inp)
			if not c.is_held("B"):
				_set_state(S.IDLE)
			elif c.dir_just != Vector2i.ZERO:
				_dodge(Vector2(c.dir_just))
			elif c.peek("X") or c.peek("G"):
				_actions(inp, true)
		S.AIR:
			_air_move(inp, delta)
			_air_actions(inp)
		S.ATTACK:
			if attack.get("air", false) and not attack.has("type"):
				_air_move(inp, delta, 0.75)
			_update_attack(delta)
			if state == S.ATTACK and _can_cancel():
				if attack.get("air", false):
					_air_actions(inp)
				else:
					_actions(inp, false)
				if state == S.ATTACK and inp.length() > 0.3 and st >= attack.get("dur", 0.3) * 0.82 and not attack.has("type") and not attack.get("air", false):
					_set_state(S.WALK)
		S.GRABBING:
			if grab_target and is_instance_valid(grab_target) and st > 0.1:
				var r := _rel(inp)
				var td := ""
				if c.dir_just != Vector2i.ZERO or c.peek("P") or c.peek("K") or c.peek("G"):
					if r.y < -0.5:
						td = "u"
					elif r.y > 0.5:
						td = "d"
					elif r.x < -0.4:
						td = "b"
					else:
						td = "f"
					c.take("P")
					c.take("K")
					c.take("G")
					_do_throw(td)
		S.LYING:
			if c.take("J") or c.take("P") or c.take("K"):
				st += 0.12
			if c.dir_just != Vector2i.ZERO and st > 0.15:
				# Wegrollen beim Aufstehen
				_set_state(S.GETUP)
				vel = Vector2(c.dir_just) * 380.0


func _auto_face(inp: Vector2) -> void:
	## 1 gegen 1 wie Tekken: immer zum Gegner schauen.
	## Im Getümmel wie Smash: Richtungstaste bestimmt den Blick, im Stand zum gemerkten Gegner –
	## so dreht sich niemand ständig hin und her, wenn mehrere Gegner nah sind.
	if running and absf(inp.x) > 0.3:
		facing = 1 if inp.x > 0.0 else -1
		return
	# Menschen: Blick folgt der Richtungstaste wie in Smash (nur Arcade/Training bleibt Tekken-artig)
	if brain == null and world and not (world.mode in ["arcade", "training"]):
		if absf(inp.x) > 0.2:
			facing = 1 if inp.x > 0.0 else -1
		return
	var o = null
	if brain and brain.target != null and is_instance_valid(brain.target) and brain.target.alive():
		o = brain.target
	elif world.count_opponents_near(self, 100000.0) <= 1:
		o = world.nearest_opponent(self, 520.0)
	else:
		if absf(inp.x) > 0.3:
			facing = 1 if inp.x > 0.0 else -1
			face_target = null
			return
		if face_target == null or not is_instance_valid(face_target) or not face_target.alive() or face_target.position.distance_to(position) > 420.0:
			face_target = world.nearest_opponent(self, 360.0)
		o = face_target
	if o:
		var dx: float = o.position.x - position.x
		if absf(dx) > 18.0 * size_scale:
			facing = 1 if dx > 0.0 else -1
	elif absf(inp.x) > 0.2:
		facing = 1 if inp.x > 0.0 else -1


func _can_cancel() -> bool:
	if attack.has("type") or attack_name in ["tackle", "slide", "weapon", "dash"]:
		return false
	if attack.get("air", false):
		return st >= attack.get("dur", 0.3) * 0.85
	if attack_name in ["jab1", "jab2"]:
		return st >= attack.get("a1", 0.0) or (hit_landed and st >= attack.get("a0", 0.0) + 0.02)
	return st >= attack.get("dur", 0.3) * 0.8 or (hit_landed and st >= attack.get("a1", 0.0) + 0.05)


## Richtung relativ zur Blickrichtung: up / down / fwd / back / neutral
func _dir_of(inp: Vector2) -> String:
	var r := _rel(inp)
	if r.y < -0.6 and absf(r.x) < 0.55:
		return "up"
	if r.y > 0.6 and absf(r.x) < 0.55:
		return "down"
	if r.x > 0.4:
		return "fwd"
	if r.x < -0.4:
		return "back"
	return "neutral"


func _start_move(k: String) -> void:
	charge = 0.0
	_begin(moves[k], k)


## Luftsteuerung wie Smash: Drift, Fast-Fall, Short-Hop
func _air_move(inp: Vector2, delta: float, mult := 1.0) -> void:
	var aspd := 340.0 * eff_speed() * (1.3 if running else 1.0)
	vel.x = move_toward(vel.x, inp.x * aspd, 2200.0 * mult * delta)
	vel.y = move_toward(vel.y, inp.y * 170.0, 1300.0 * delta)
	if ctrl == null:
		return
	jump_t += delta
	if not short_hop_done and jump_t < 0.1 and not ctrl.is_held("J") and vz > 0.0:
		short_hop_done = true
		vz *= 0.62
	if ctrl.dir_just.y > 0 and vz < 260.0 and not fastfall:
		fastfall = true
		vz = -1300.0
		Game.play_sfx("fastfall", -13.0)
		if world:
			world.fx.speed_ring(position + Vector2(0, -z), col_accent)


func _air_actions(inp: Vector2) -> void:
	var c = ctrl
	var d := _dir_of(inp)
	if c.take("J") and jumps_left > 0:
		jumps_left -= 1
		_set_state(S.AIR)
		vz = 860.0
		fastfall = false
		short_hop_done = true
		sq = Vector2(0.82, 1.2)
		if absf(inp.x) > 0.2:
			facing = 1 if inp.x > 0.0 else -1
			vel.x = inp.x * 360.0 * eff_speed()
		world.fx.speed_ring(position + Vector2(0, -z), col_accent)
		Game.play_sfx("djump", -8.0)
		return
	if c.take("S"):
		match d:
			"up":
				jumps_left = 0
				_special("u")
			"down":
				_special("a")
			"fwd", "back":
				if d == "back":
					facing = -facing
				_special("f")
			_:
				_special("n")
		return
	if c.take("X"):
		if meter >= 100.0:
			_super()
			return
	if c.take("P") or c.take("K"):
		match d:
			"up":
				_start_move("uair")
			"down":
				_start_move("dair")
			"fwd":
				_start_move("fair")
			"back":
				_start_move("bair")
			_:
				_start_move("nair")


func _actions(inp: Vector2, from_idle: bool) -> void:
	var c = ctrl
	var d := _dir_of(inp)
	if c.take("X"):
		if meter >= 100.0:
			_super()
			return
		if c.simple:
			c.cpu_press("S")
	if c.take("S"):
		match d:
			"up":
				_special("u")
			"down":
				_special("b")
			"fwd", "back":
				if d == "back":
					facing = -facing
				_special("f")
			_:
				_special("n")
		return
	if c.take("G"):
		if held_item and is_instance_valid(held_item):
			world.throw_item(self, held_item)
			held_item = null
			_start_move("jab2")
		else:
			_try_grab()
		return
	if c.take("J"):
		_jump(inp)
		return
	if c.take("P"):
		if from_idle and held_item == null:
			var it = world.item_near(self)
			if it:
				world.pick_item(self, it)
				return
		if held_item and is_instance_valid(held_item):
			if held_item.kind_info().get("throw_only", false):
				world.throw_item(self, held_item)
				held_item = null
				_start_move("jab2")
			else:
				_start_weapon()
			return
		if running and from_idle:
			running = false
			_start_move("dash")
			return
		match d:
			"up":
				_start_move("utilt")
			"down":
				_start_move("dtilt")
			"fwd", "back":
				if d == "back":
					facing = -facing
				_start_move("ftilt")
			_:
				# Jab-Kombo
				if attack_name == "jab1" and state == S.ATTACK:
					_start_move("jab2")
				elif attack_name == "jab2" and state == S.ATTACK:
					_start_move("jab3")
				elif combo_timer > 0.0 and combo_step == 1:
					_start_move("jab2")
				elif combo_timer > 0.0 and combo_step == 2:
					_start_move("jab3")
				else:
					_start_move("jab1")
		return
	if c.take("K"):
		running = false
		match d:
			"up":
				_start_move("usmash")
			"down":
				_start_move("dsmash")
			"back":
				facing = -facing
				_start_move("fsmash")
			_:
				_start_move("fsmash")


func _jump(inp: Vector2) -> void:
	_set_state(S.AIR)
	vz = 940.0
	z = 0.5
	sq = Vector2(0.84, 1.18)
	vel.x = inp.x * 340.0 * eff_speed() * (1.3 if running else 1.0)
	air_used = false
	jumps_left = 1
	jump_t = 0.0
	short_hop_done = false
	fastfall = false
	Game.play_sfx("jump", -9.0)


func _dodge(d: Vector2) -> void:
	_set_state(S.DODGE)
	dodge_dir = d
	invuln = 0.28
	if d.y != 0.0 and d.x == 0.0:
		vel = Vector2(0, d.y * 520.0)   # Seitschritt (Tiefe)
	else:
		vel = Vector2(d.x * 560.0, d.y * 200.0)  # Rolle
	Game.play_sfx("whoosh", -12.0, 1.4)
	ghost_t = 0.3


# ------------------------------------------------------------------ Angriffe

func _start(n: String) -> void:
	_begin(N[n], n)


func _begin(a: Dictionary, n: String) -> void:
	attack = a
	attack_name = n
	_set_state(S.ATTACK)
	hit_list.clear()
	hit_landed = false
	rehit = 0.0
	special_phase = 0
	countering = false
	reflecting = false
	if not a.get("air", false):
		var lunge: float = a.get("lunge", 0.0)
		# Zielhilfe in der Tiefe
		var t = world.nearest_opponent(self, 200.0) if world else null
		var dy := 0.0
		if t and absf(t.position.y - position.y) < 70.0:
			dy = clampf(t.position.y - position.y, -60.0, 60.0) * 4.0
		vel = Vector2(facing * lunge, dy)
	if not a.has("type") and n != "weapon":
		if a.get("heavy", false) or a.get("smash", false):
			Game.play_sfx("whoosh_heavy", -10.0)
		else:
			Game.play_sfx("whoosh", -12.0, randf_range(1.0, 1.12))


func _start_weapon() -> void:
	var info: Dictionary = held_item.kind_info()
	var a := N["weapon"].duplicate()
	a.dmg = info.get("dmg", 14.0)
	a.reach = info.get("reach", 140.0)
	a.dur = info.get("dur", 0.32)
	_begin(a, "weapon")
	Game.play_sfx("whoosh", -6.0, 0.7)


func _update_attack(delta: float) -> void:
	if attack.has("type"):
		_update_special(delta)
		return
	if st >= attack.a0 and st <= attack.a1:
		_check_hits(attack)
	# Smash-Angriff aufladen, solange K gehalten wird
	if attack.get("smash", false) and ctrl and ctrl.is_held("K") and charge < 1.0 and st >= attack.a0 - 0.02 and st < attack.a0:
		if charge == 0.0:
			Game.play_sfx("charge", -9.0)
		charge = minf(1.0, charge + delta)
		st -= delta
		if int(charge * 20.0) % 4 == 0:
			flash_t = 0.03
	if st >= attack.dur:
		if attack.get("air", false):
			if attack.has("dur") and attack.dur < 5.0:
				_set_state(S.AIR if z > 0.5 else S.IDLE)
				return
		else:
			_end_attack()


func _end_attack() -> void:
	if attack_name == "weapon" and held_item and is_instance_valid(held_item) and hit_landed:
		held_item.uses -= 1
		if held_item.uses <= 0:
			world.break_item(held_item)
			held_item = null
	_set_state(S.IDLE)
	countering = false
	reflecting = false
	vanished = false
	if attack_name == "jab1":
		combo_timer = 0.32
		combo_step = 1
	elif attack_name == "jab2":
		combo_timer = 0.32
		combo_step = 2
	else:
		combo_step = 0
		combo_timer = 0.0


func _check_hits(a: Dictionary, both := false, radius := -1.0) -> int:
	var reach: float = a.get("reach", 90.0) * size_scale
	var n := 0
	for t in world.get_hittables(self):
		if t in hit_list or not is_instance_valid(t) or not t.can_be_hit():
			continue
		var dx: float = t.position.x - position.x
		if radius > 0.0:
			if Vector2(dx, (t.position.y - position.y) * 1.6).length() > radius * size_scale:
				continue
		elif both or a.get("both", false):
			if absf(dx) > reach:
				continue
		elif dx * (-facing if a.get("back", false) else facing) < -24.0 or dx * (-facing if a.get("back", false) else facing) > reach:
			continue
		if radius <= 0.0 and absf(t.position.y - position.y) > 36.0 * maxf(size_scale, t.get_size_scale()):
			continue
		if absf(z - t.z) > 120.0 * size_scale:
			continue
		hit_list.append(t)
		var dir := -facing if a.get("back", false) else facing
		if both or radius > 0.0 or a.get("both", false):
			dir = 1 if dx >= 0.0 else -1
		_deal(t, a, dir)
		n += 1
	return n


func _deal(t, a: Dictionary, dir: int) -> void:
	var info := a.duplicate()
	info.dmg = a.get("dmg", 5.0) * eff_power()
	if a.get("smash", false) and charge > 0.0:
		info.dmg *= 1.0 + 0.5 * charge
		info.knock = float(a.get("knock", 60.0)) * (1.0 + 0.35 * charge)
		info.launch = float(a.get("launch", 0.0)) * (1.0 + 0.35 * charge)
	var res: String = t.take_hit(info, dir, self)
	if res == "hit" or res == "counter":
		hit_landed = true
		add_meter(info.dmg * 1.2)
	elif res == "blocked":
		hit_landed = true
		add_meter(info.dmg * 0.4)
	world.on_hit(self, t, info, res)


func add_meter(v: float) -> void:
	meter = clampf(meter + v, 0.0, 100.0)


func take_hit(info: Dictionary, dir: int, attacker) -> String:
	var dmg: float = info.get("dmg", 5.0)
	# Konter-Haltung
	if countering and attacker and is_instance_valid(attacker) and attacker is Fighter:
		_counter_strike(attacker)
		return "parried"
	# Reflektor blockt alles von vorn
	if reflecting and dir == -facing:
		Game.play_sfx("parry", -4.0)
		return "blocked"
	# Blocken / Parieren
	if (state == S.BLOCK or state == S.BLOCKSTUN) and dir == -facing and not info.get("unblockable", false):
		if ctrl and ctrl.t - block_t < 0.12 and attacker and attacker is Fighter:
			attacker.parried()
			add_meter(15.0)
			Game.play_sfx("parry", -2.0)
			return "parried"
		if pct_mode:
			pct += dmg * 0.1
		else:
			hp -= dmg * 0.08
		_set_state(S.BLOCKSTUN)
		stun_t = 0.12 + minf(dmg, 20.0) * 0.008
		vel = Vector2(dir * (120.0 + info.get("knock", 50.0) * 0.35), 0.0)
		if hp <= 0.0:
			hp = 1.0
		Game.play_sfx("block", -4.0)
		return "blocked"
	var counter: bool = state == S.ATTACK and st < attack.get("a0", 0.0)
	if counter:
		dmg *= 1.3
	# Combo-Skalierung
	dmg *= maxf(0.35, 1.0 - combo_taken * 0.07)
	combo_taken += 1
	if giant_t > 0.0:
		dmg *= 0.7
	if pct_mode:
		pct = minf(pct + dmg, 999.0)
	else:
		hp -= dmg
	last_attacker = attacker
	if attacker and attacker is Fighter:
		attacker.stats.dmg += dmg
	flash_t = 0.12
	sq = Vector2(1.16, 0.86) if info.get("heavy", false) or counter else Vector2(1.09, 0.92)
	facing = -dir
	if held_item and is_instance_valid(held_item) and info.get("heavy", false):
		world.drop_item(self, held_item)
		held_item = null
	if state == S.GRABBING and grab_target and is_instance_valid(grab_target):
		grab_target._set_state(S.IDLE)
		grab_target.grabbed_by = null
		grab_target = null
	if ctrl:
		Game.rumble(ctrl.device, 0.4, 0.6 if info.get("heavy", false) else 0.2, 0.15)
	var launch: float = info.get("launch", 0.0)
	var was_air := state == S.KNOCKDOWN or state == S.WALLSPLAT or z > 5.0
	var armor := giant_t > 0.0 and launch <= 0.0 and dmg < 14.0 and hp > 0.0
	if hp <= 0.0:
		hp = 0.0
		dying = true
		launch = maxf(launch, 520.0)
		if attacker and attacker is Fighter:
			attacker.stats.kos += 1
	if armor:
		return "counter" if counter else "hit"
	if info.get("stun_all", 0.0) > 0.0 and launch <= 0.0:
		_set_state(S.STUN)
		stun_t = info.stun_all
		vel = Vector2(dir * 60.0, 0)
		return "hit"
	var kb: float = info.get("knock", 60.0) / weight
	if pct_mode:
		# Smash: Rückstoß wächst mit dem Schaden
		var ks := 1.0 + pct / 55.0
		kb = info.get("knock", 60.0) * ks / weight
		if launch > 0.0:
			launch = launch * (0.55 + pct / 85.0)
		elif pct > 70.0 and (dmg >= 7.0 or info.get("heavy", false)):
			launch = 160.0 + pct * 2.2
			kb *= 1.6
		elif info.get("heavy", false):
			launch = 260.0 + pct * 1.5
		kb = minf(kb, 2400.0)
		launch = minf(launch, 2400.0)
	if launch > 0.0 or was_air:
		if was_air:
			juggle += 1
			launch = maxf(launch, 300.0) * maxf(0.4, 1.0 - juggle * 0.15)
		_set_state(S.KNOCKDOWN)
		vz = launch / sqrt(weight)
		if pct_mode and was_air:
			vz = maxf(vz, 250.0)
		if info.get("spike", false) and z > 40.0:
			# Meteor: nach unten in den Boden schmettern
			vz = -1200.0
			world.fx.popup(position + Vector2(0, -200.0 - z), "METEOR!", Color(1, 0.5, 0.2), 30)
			Game.announce("meteor")
		z = maxf(z, 2.0)
		vel = Vector2(dir * kb * (0.6 if is_boss else 1.0), info.get("pull_y", 0.0))
		_hit_sfx(dmg, info, true)
	else:
		_set_state(S.HURT)
		stun_t = info.get("stun", 0.28) * (1.5 if counter else 1.0)
		vel = Vector2(dir * kb * 0.7, 0.0)
		_hit_sfx(dmg, info, false)
	if info.has("pull"):
		vel = info.pull
	return "counter" if counter else "hit"


const KICK_POSES := ["kick", "sweep", "roundhouse", "jumpkick", "spinkick", "crescent", "split", "bair", "divekick", "slide", "knee", "tackle"]


## Treffer-Klang nach Wucht: leicht / mittel / schwer / Tritt / K.O.
func _hit_sfx(dmg: float, info: Dictionary, launched: bool) -> void:
	var heavy: bool = info.get("heavy", false) or info.get("smash", false)
	var nm := "hit_light"
	var vol := -4.0
	if dying:
		nm = "hit_ko"
		vol = 1.0
	elif dmg >= 13.0 or (heavy and dmg >= 9.0):
		nm = "hit_heavy"
		vol = 0.0
	elif dmg >= 6.5 or heavy:
		nm = "hit_med"
		vol = -2.0
	if nm in ["hit_light", "hit_med"] and str(info.get("pose", "")) in KICK_POSES:
		nm = "hit_kick"
	Game.play_sfx(nm, vol, 1.0 + clampf((8.0 - dmg) * 0.012, -0.08, 0.08))
	if launched and (dmg >= 12.0 or dying):
		Game.play_sfx("whoosh_heavy", -9.0, 0.9)


func parried() -> void:
	_set_state(S.STUN)
	stun_t = 0.55
	vel = Vector2(-facing * 160.0, 0)


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)


func _wall_splat() -> void:
	_set_state(S.WALLSPLAT)
	vel = Vector2.ZERO
	vz = 0.0
	z = maxf(z, 40.0)
	juggle = 0
	world.add_shake(7.0)
	world.fx.popup(position + Vector2(0, -200), "WANDTREFFER!", Color(1, 0.6, 0.2))
	Game.play_sfx("hit_heavy", 0.0, 0.7)


# ------------------------------------------------------------------ Griffe

func _try_grab() -> void:
	var t = world.nearest_opponent(self, 95.0 * size_scale)
	var a := {"dur": 0.32, "a0": 9.0, "a1": 9.0, "pose": "grab", "dmg": 0.0, "hold": 0.35}
	grab_dmg = 13.0
	_begin(a, "grab")
	if t and t.alive() and t.z < 20.0 and absf(t.position.y - position.y) < 34.0 and t.state != S.DODGE and t.invuln <= 0.0 and not t.is_down():
		_catch(t, a)
	else:
		Game.play_sfx("whoosh", -10.0, 0.6)


func _catch(t, a: Dictionary) -> void:
	grab_target = t
	attack = a
	_set_state(S.GRABBING)
	t._set_state(S.GRABBED)
	t.grabbed_by = self
	t.vel = Vector2.ZERO
	facing = 1 if t.position.x >= position.x else -1
	Game.play_sfx("grab", -2.0)


func break_grab() -> void:
	if grab_target and is_instance_valid(grab_target):
		grab_target._set_state(S.IDLE)
		grab_target.vel = Vector2(grab_target.facing * -260.0, 0)
		grab_target.grabbed_by = null
		world.fx.popup(grab_target.position + Vector2(0, -190), "BEFREIT!", Color(0.6, 1, 1))
	grab_target = null
	_set_state(S.IDLE)
	vel = Vector2(-facing * 260.0, 0)
	Game.play_sfx("parry", -6.0, 0.8)


func _do_throw(td := "") -> void:
	var t = grab_target
	grab_target = null
	_set_state(S.ATTACK)
	attack = {"dur": 0.28, "a0": 0.0, "a1": 0.0, "pose": "throw"}
	attack_name = "throw_done"
	if t == null or not is_instance_valid(t):
		return
	t.grabbed_by = null
	if td == "":
		td = "b" if ctrl != null and _rel(ctrl.move).x < -0.5 else "f"
	var tw: Dictionary = MovesetScript.THROWS[td]
	var back: bool = tw.get("back", false)
	var dir := -facing if back else facing
	if back:
		t.position.x = position.x - facing * 50.0
	var info := {"dmg": tw.dmg * eff_power() * (grab_dmg / 13.0), "knock": tw.knock, "launch": tw.launch, "heavy": true, "unblockable": true}
	if tw.get("slam", false):
		world.fx.dust(t.position, 8)
		world.add_shake(5.0)
	world.fx.popup(position + Vector2(0, -250), str(tw.name).to_upper(), col_accent, 26)
	t._set_state(S.IDLE)
	var res: String = t.take_hit(info, dir, self)
	world.on_hit(self, t, info, res)
	world.add_shake(6.0)
	Game.play_sfx("throw", 0.0)
	if back:
		facing = -facing


var grab_dmg := 13.0


# ------------------------------------------------------------------ Specials

func _special(slot_key: String) -> void:
	var sp: Dictionary = data.get("specials", {})
	if not sp.has(slot_key):
		return
	var mv: Dictionary = sp[slot_key]
	var t: String = mv.get("type", "projectile")
	if cooldowns.get(slot_key, 0.0) > 0.0:
		return
	cooldowns[slot_key] = COOLDOWN.get(t, 1.2)
	var a := mv.duplicate()
	a.dmg = float(mv.get("dmg", 10.0))
	match t:
		"projectile": a.merge({"dur": 0.38, "a0": 0.13, "pose": "throwproj"})
		"rush": a.merge({"dur": 0.55, "a0": 0.08, "a1": 0.45, "pose": "tackle", "keepvel": true})
		"rising": a.merge({"dur": 0.6, "a0": 0.04, "a1": 0.3, "pose": "upper", "airborne": true})
		"slam": a.merge({"dur": 9.0, "a0": 0.0, "a1": 0.0, "pose": "slam", "airborne": true})
		"spin": a.merge({"dur": 0.7, "a0": 0.08, "a1": 0.62, "pose": "spin"})
		"counter": a.merge({"dur": 0.7, "a0": 0.05, "a1": 0.5, "pose": "counter"})
		"teleport": a.merge({"dur": 0.55, "a0": 0.26, "a1": 0.36, "pose": "hook"})
		"beam": a.merge({"dur": 0.95, "a0": 0.22, "a1": 0.75, "pose": "beam"})
		"trap": a.merge({"dur": 0.4, "a0": 0.16, "pose": "plant"})
		"buff": a.merge({"dur": 0.5, "a0": 0.2, "pose": "victory"})
		"cmdgrab": a.merge({"dur": 0.6, "a0": 0.1, "a1": 0.32, "pose": "grab", "keepvel": true})
		"flurry": a.merge({"dur": 0.62, "a0": 0.08, "a1": 0.52, "pose": "flurry"})
		"flash": a.merge({"dur": 0.4, "a0": 0.14, "pose": "flash"})
		"pull": a.merge({"dur": 0.45, "a0": 0.14, "pose": "throwproj"})
		"reflect": a.merge({"dur": 0.6, "a0": 0.04, "a1": 0.5, "pose": "counter"})
		"wave": a.merge({"dur": 0.45, "a0": 0.15, "pose": "slam_hit"})
		"dive": a.merge({"dur": 9.0, "a0": 0.0, "a1": 9.0, "pose": "divekick", "air": true, "airborne": true, "launch": 420.0, "knock": 300.0, "heavy": true, "reach": 104.0})
	_begin(a, "sp_" + slot_key)
	world.fx.popup(position + Vector2(0, -300 * size_scale - z), str(mv.get("name", "")).to_upper(), col_accent.lightened(0.2), 38)
	match t:
		"rising":
			invuln = 0.18
		"slam":
			vz = 900.0
			z = 1.0
		"dive":
			vz = minf(vz, -900.0)
			vel = Vector2(facing * 520.0, 0)
		"counter", "reflect":
			Game.play_sfx("flash", -8.0, 1.6)


func _update_special(delta: float) -> void:
	var a := attack
	var t: String = a.type
	var in_active: bool = st >= a.get("a0", 0.0) and st <= a.get("a1", 0.0)
	match t:
		"projectile", "pull", "wave", "trap":
			if special_phase == 0 and st >= a.a0:
				special_phase = 1
				if t == "trap":
					world.spawn_trap(self, a)
				else:
					world.spawn_projectile(self, a)
		"rush":
			if in_active:
				vel = Vector2(facing * 820.0 * eff_speed(), vel.y * 0.9)
				ghost_t = 0.1
				_multi_hit(a, int(a.get("hits", 4)), 0.09, {"knock": 80.0, "stun": 0.3}, {"knock": 340.0, "launch": 420.0, "heavy": true})
			elif st > a.a1:
				vel = vel.move_toward(Vector2.ZERO, 3000.0 * delta)
		"rising":
			if special_phase == 0 and st >= a.a0:
				special_phase = 1
				vz = 820.0
				z = maxf(z, 1.0)
				vel.x = facing * 120.0
			if in_active:
				_check_hits({"dmg": a.dmg, "reach": 96.0, "knock": 120.0, "launch": 820.0, "heavy": true})
		"slam":
			if special_phase == 0 and vz < 0.0:
				special_phase = 1
				vz = -1500.0
		"spin":
			if in_active:
				var inp: Vector2 = ctrl.move if ctrl else Vector2.ZERO
				vel = Vector2(inp.x * 180.0, inp.y * 120.0)
				_multi_hit(a, int(a.get("hits", 5)), 0.1, {"knock": 90.0, "stun": 0.3, "both": true, "reach": 130.0}, {"knock": 330.0, "launch": 460.0, "heavy": true, "both": true, "reach": 130.0})
		"counter":
			countering = in_active
		"reflect":
			reflecting = in_active
		"teleport":
			if special_phase == 0 and st >= 0.1:
				special_phase = 1
				vanished = true
				invuln = 0.3
				ghost_t = 0.2
				var tg = world.nearest_opponent(self, 700.0)
				if tg:
					position = tg.position + Vector2(-tg.facing * 70.0, 0.0)
					position = world.clamp_position(self, position)
					facing = 1 if tg.position.x >= position.x else -1
				Game.play_sfx("zap", -6.0, 0.8)
			if special_phase == 1 and st >= a.a0:
				special_phase = 2
				vanished = false
			if in_active:
				_check_hits({"dmg": a.dmg, "reach": 100.0, "knock": 300.0, "launch": 520.0, "heavy": true})
		"beam":
			if in_active:
				if special_phase == 0:
					special_phase = 1
					Game.play_sfx("beam", -3.0)
				_multi_hit(a, int(a.get("hits", 6)), 0.08, {"knock": 60.0, "stun": 0.3, "reach": 720.0}, {"knock": 380.0, "launch": 420.0, "heavy": true, "reach": 720.0})
		"buff":
			if special_phase == 0 and st >= a.a0:
				special_phase = 1
				buff_t = 7.0
				Game.play_sfx("item", -2.0, 0.8)
				world.fx.ring(position + Vector2(0, -90), col_accent)
		"cmdgrab":
			if in_active:
				vel = Vector2(facing * 700.0, 0)
				var tg = world.nearest_opponent(self, 80.0 * size_scale)
				if tg and tg.alive() and tg.z < 30.0 and absf(tg.position.y - position.y) < 40.0 and tg.state != S.DODGE and tg.invuln <= 0.0 and not tg.is_down():
					grab_dmg = a.dmg
					_catch(tg, {"hold": 0.45, "pose": "grab", "unbreakable": true})
					return
			elif st > a.a1:
				vel = vel.move_toward(Vector2.ZERO, 3000.0 * delta)
		"flurry":
			if in_active:
				_multi_hit(a, int(a.get("hits", 6)), 0.07, {"knock": 40.0, "stun": 0.3, "reach": 100.0}, {"knock": 300.0, "launch": 360.0, "heavy": true, "reach": 100.0})
		"flash":
			if special_phase == 0 and st >= a.a0:
				special_phase = 1
				Game.play_sfx("flash", 0.0)
				world.fx.flash(position + Vector2(facing * 60.0, -110.0), 1.0)
				_check_hits({"dmg": a.dmg, "stun_all": 1.0}, false, 190.0)
		"dive":
			_check_hits(a)
		"super":
			if special_phase == 0 and st >= a.a0:
				special_phase = 1
				super_fire()
	if st >= a.get("dur", 0.5) and not a.get("airborne", false) and not a.get("air", false):
		_end_attack()


func _multi_hit(a: Dictionary, hits: int, interval: float, small: Dictionary, final: Dictionary) -> void:
	rehit -= get_process_delta_time()
	if rehit > 0.0:
		return
	rehit = interval
	var last: bool = st >= a.a1 - interval * 1.1 or int((st - a.a0) / interval) >= hits - 1
	hit_list.clear()
	var info := (final if last else small).duplicate()
	info.dmg = a.dmg if last else a.dmg * 0.6
	if info.has("reach") == false:
		info.reach = 100.0
	_check_hits(info, info.get("both", false))


func _counter_strike(attacker) -> void:
	countering = false
	world.fx.popup(position + Vector2(0, -200), "KONTER!", Color(1, 0.3, 0.3))
	Game.play_sfx("counter", 0.0)
	invuln = 0.4
	position = attacker.position + Vector2(-attacker.facing * 60.0, 0)
	position = world.clamp_position(self, position)
	facing = 1 if attacker.position.x >= position.x else -1
	ghost_t = 0.2
	var info := {"dmg": attack.get("dmg", 16.0) * eff_power(), "knock": 360.0, "launch": 620.0, "heavy": true, "unblockable": true}
	var res: String = attacker.take_hit(info, facing, self)
	world.on_hit(self, attacker, info, res)
	attack = {"dur": 0.3, "a0": 0.0, "a1": 0.0, "pose": "upper"}
	attack_name = "counter_done"
	_set_state(S.ATTACK)


func _shockwave(radius: float, dmg: float) -> void:
	hit_list.clear()
	world.fx.ring(position, col_accent, radius)
	_check_hits({"dmg": dmg, "knock": 300.0, "launch": 520.0, "heavy": true}, true, radius)


# ------------------------------------------------------------------ Super

func _super() -> void:
	meter = 0.0
	var sup: Dictionary = data.get("super", {"type": "screen", "name": "Super"})
	var a := {"type": "super", "dur": 1.1, "a0": 0.35, "a1": 0.35, "pose": "super", "stype": sup.get("type", "screen")}
	_begin(a, "super")
	invuln = 1.5
	world.super_start(self, str(sup.get("name", "Super")))


func super_fire() -> void:
	var t: String = attack.get("stype", "screen")
	match t:
		"giant":
			giant_t = 10.0
			invuln = 0.6
			Game.play_sfx("special", 0.0, 0.6)
		_:
			world.super_fire(self, t)


# ------------------------------------------------------------------ Sonstiges

func respawn(pos: Vector2) -> void:
	dying = false
	ring_out = false
	blasted = false
	pct = 0.0
	visible = true
	hp = max_hp
	hp_shown = hp
	position = pos
	z = 500.0
	vz = 0.0
	vel = Vector2.ZERO
	juggle = 0
	combo_taken = 0
	giant_t = 0.0
	_set_state(S.AIR)
	air_used = true
	invuln = 2.0
	if held_item and is_instance_valid(held_item):
		held_item.queue_free()
	held_item = null


## Aus der Blast-Zone geflogen (Smash-K.O.)
func blast_out() -> void:
	if blasted or dying:
		return
	blasted = true
	dying = true
	visible = false
	vel = Vector2.ZERO
	vz = 0.0
	_set_state(S.DEAD)
	st = 0.35
	if last_attacker and is_instance_valid(last_attacker) and last_attacker != self:
		last_attacker.stats.kos += 1


func start_fall() -> void:
	## Von der Plattform gefallen (Ring-out)
	if state == S.FALLING or dying:
		return
	ring_out = true
	dying = true
	hp = 0.0
	_set_state(S.FALLING)
	vz = minf(vz, 0.0)
	if last_attacker and is_instance_valid(last_attacker) and last_attacker != self:
		last_attacker.stats.kos += 1


func victory() -> void:
	vel = Vector2.ZERO
	if not dying:
		_set_state(S.VICTORY)


func _preview_logic() -> void:
	if state == S.ATTACK and st > attack.get("dur", 0.5):
		_set_state(S.IDLE)
	if state == S.VICTORY and st > 1.2:
		_set_state(S.IDLE)


func show_off() -> void:
	var opts := ["upper", "kick2", "f_kick", "hook", "victory"]
	var n: String = opts[randi() % opts.size()]
	if n == "victory":
		_set_state(S.VICTORY)
	else:
		attack = N[n]
		attack_name = n
		_set_state(S.ATTACK)


func _update_ghosts(delta: float) -> void:
	ghost_t -= delta
	if ghost_t > 0.0 and Engine.get_process_frames() % 2 == 0:
		ghosts.push_front({"p": position, "z": z, "pose": pose.duplicate(), "f": facing, "a": 0.5})
	for g in ghosts:
		g.a -= delta * 2.2
	while ghosts.size() > 0 and ghosts[ghosts.size() - 1].a <= 0.0:
		ghosts.pop_back()
	if ghosts.size() > 6:
		ghosts.resize(6)


# ------------------------------------------------------------------ Posen

func _base_pose() -> Dictionary:
	return {"lean": 6.0, "fs": 35.0, "fe": 105.0, "bs": 15.0, "be": 115.0,
		"fh": 12.0, "fk": 20.0, "bh": -14.0, "bk": 20.0, "bob": 0.0, "head": 0.0, "rot": 0.0}


func _target_pose() -> Dictionary:
	var p := _base_pose()
	var tt := Time.get_ticks_msec() / 1000.0
	match state:
		S.IDLE:
			p.bob = 3.0 + sin(tt * 4.5 + slot) * 2.5
			p.fk = 24.0 + sin(tt * 4.5) * 4.0
			p.bk = 24.0 + sin(tt * 4.5) * 4.0
			_stance_idle(p, tt + slot * 0.37)
		S.WALK:
			var s := sin(walk_phase)
			var c := cos(walk_phase)
			var back := vel.x * facing < -10.0
			var amp := 42.0 if running else 26.0
			if back: amp *= 0.7
			p.fh = 6.0 + amp * s
			p.bh = -6.0 - amp * s
			p.fk = 12.0 + (42.0 if running else 28.0) * maxf(0.0, -c)
			p.bk = 12.0 + (42.0 if running else 28.0) * maxf(0.0, c)
			p.fs = 35.0 - (34.0 if running else 8.0) * s
			p.bs = 15.0 + (34.0 if running else 8.0) * s
			p.bob = absf(c) * (6.0 if running else 4.0)
			p.lean = 24.0 if running else (0.0 if back else 10.0)
			if not running:
				_stance_walk(p, s)
		S.BLOCK, S.BLOCKSTUN:
			p.fs = 60.0; p.fe = 140.0; p.bs = 50.0; p.be = 140.0; p.lean = -2.0; p.head = 6.0
			p.fh = 18.0; p.fk = 30.0; p.bh = -20.0; p.bk = 30.0; p.bob = 6.0
			if state == S.BLOCKSTUN: p.lean = -10.0
		S.DODGE:
			if dodge_dir.y != 0.0 and dodge_dir.x == 0.0:
				p.lean = 0.0; p.fh = 25.0; p.bh = -25.0; p.bob = 10.0
			else:
				p.rot = -360.0 * clampf(st / 0.3, 0.0, 1.0) * signf(dodge_dir.x * facing if dodge_dir.x != 0.0 else 1.0)
				p.fh = 80.0; p.fk = 120.0; p.bh = 70.0; p.bk = 120.0; p.fs = 100.0; p.fe = 100.0; p.bs = 90.0; p.be = 100.0
		S.AIR:
			p.fh = 45.0; p.fk = 85.0; p.bh = 5.0; p.bk = 70.0
			p.fs = 120.0; p.fe = 40.0; p.bs = 100.0; p.be = 50.0
		S.ATTACK, S.GRABBING:
			_attack_pose(p)
		S.HURT, S.STUN:
			p.lean = -22.0; p.head = -18.0; p.fs = -15.0; p.fe = 40.0; p.bs = -40.0; p.be = 30.0
			p.fh = 18.0; p.bh = -24.0
			if state == S.STUN:
				p.head = sin(tt * 10.0) * 14.0
				p.lean = sin(tt * 5.0) * 10.0
		S.GRABBED:
			p.lean = -15.0; p.head = -20.0; p.fs = 120.0; p.fe = 40.0; p.bs = 140.0; p.be = 30.0; p.fh = 30.0; p.bh = -10.0
		S.WALLSPLAT:
			p.rot = 0.0; p.lean = -30.0; p.head = -25.0; p.fs = 150.0; p.fe = 10.0; p.bs = 160.0; p.be = 10.0
			p.fh = 20.0; p.fk = 10.0; p.bh = -10.0; p.bk = 10.0
		S.KNOCKDOWN, S.FALLING:
			p.rot = -60.0; p.fs = 140.0; p.fe = 30.0; p.bs = 120.0; p.be = 20.0
			p.fh = 40.0; p.fk = 50.0; p.bh = 20.0; p.bk = 30.0; p.head = -10.0
			if state == S.FALLING: p.rot = -60.0 + st * 600.0
		S.LYING, S.DEAD:
			p.rot = -90.0; p.fs = 170.0; p.fe = 10.0; p.bs = 150.0; p.be = 10.0
			p.fh = 10.0; p.fk = 5.0; p.bh = -5.0; p.bk = 5.0; p.head = -15.0; p.lean = 0.0
		S.GETUP:
			p.rot = -90.0 * (1.0 - clampf(st / 0.25, 0.0, 1.0))
			p.fh = 70.0; p.fk = 100.0; p.bh = 20.0; p.bk = 90.0
		S.VICTORY:
			_victory_pose(p, tt)
	return p


## Eigene Grundhaltung je Kämpfer
func _stance_idle(p: Dictionary, tt: float) -> void:
	match stance:
		"boxer":
			var b := absf(sin(tt * 7.0))
			p.fs = 62.0; p.fe = 128.0; p.bs = 52.0; p.be = 132.0; p.lean = 9.0
			p.bob = 2.0 + b * 7.0; p.fh = 16.0; p.bh = -18.0; p.fk = 26.0 + b * 10.0; p.bk = 26.0 + b * 10.0
		"brawler":
			p.fs = 38.0; p.fe = 60.0; p.bs = 26.0; p.be = 70.0; p.lean = 13.0
			p.fh = 24.0; p.bh = -24.0; p.fk = 30.0; p.bk = 30.0; p.bob = 7.0 + sin(tt * 3.5) * 2.0
			p.head = 6.0
		"karate":
			p.fs = 78.0; p.fe = 25.0; p.bs = 12.0; p.be = 118.0; p.lean = 4.0
			p.fh = 34.0; p.fk = 34.0; p.bh = -34.0; p.bk = 34.0; p.bob = 12.0 + sin(tt * 3.0) * 1.5
		"casual":
			p.fs = 12.0 + sin(tt * 1.7) * 4.0; p.fe = 14.0; p.bs = 6.0; p.be = 12.0; p.lean = 2.0
			p.head = -4.0 + sin(tt * 1.3) * 5.0; p.fh = 8.0; p.bh = -8.0; p.fk = 8.0; p.bk = 10.0; p.bob = 1.0 + sin(tt * 2.2) * 1.5
		"nerd":
			var k := fmod(tt, 4.0) < 1.2
			p.fs = 48.0 if k else 30.0; p.fe = 125.0 if k else 90.0; p.bs = 10.0; p.be = 40.0
			p.lean = 4.0; p.head = 8.0 if k else 0.0; p.fh = 8.0; p.bh = -8.0; p.fk = 12.0; p.bk = 12.0; p.bob = 1.0
		"boss":
			p.fs = -22.0; p.fe = 42.0; p.bs = -28.0; p.be = 40.0; p.lean = -5.0; p.head = -6.0
			p.fh = 6.0; p.bh = -6.0; p.fk = 6.0; p.bk = 6.0; p.bob = 0.5 + sin(tt * 1.8) * 1.0
		"dancer":
			var w := sin(tt * 6.0)
			p.lean = w * 9.0; p.head = -w * 8.0; p.fs = 40.0 + w * 40.0; p.fe = 70.0; p.bs = 40.0 - w * 40.0; p.be = 70.0
			p.fh = 12.0 + w * 8.0; p.bh = -12.0 + w * 8.0; p.bob = 3.0 + absf(w) * 6.0
		"tank":
			p.fs = 32.0; p.fe = 30.0; p.bs = 28.0; p.be = 34.0; p.lean = 5.0
			p.fh = 22.0; p.bh = -22.0; p.fk = 22.0; p.bk = 22.0; p.bob = 5.0 + sin(tt * 2.5) * 3.0


func _stance_walk(p: Dictionary, s: float) -> void:
	match stance:
		"boxer":
			p.fs = 60.0 + s * 6.0; p.fe = 125.0; p.bs = 50.0 - s * 6.0; p.be = 130.0
		"boss":
			p.fs = -22.0; p.fe = 42.0; p.bs = -28.0; p.be = 40.0; p.lean = 2.0
		"casual":
			p.fs = 10.0 - s * 16.0; p.fe = 20.0; p.bs = 10.0 + s * 16.0; p.be = 20.0; p.lean = 4.0
		"karate":
			p.fs = 70.0; p.fe = 30.0; p.bs = 15.0; p.be = 110.0
		"tank":
			p.fs = 34.0 - s * 18.0; p.fe = 30.0; p.bs = 30.0 + s * 18.0; p.be = 34.0; p.lean = 8.0


func _victory_pose(p: Dictionary, tt: float) -> void:
	var b := absf(sin(tt * 8.0))
	match victory_pose:
		"fistpump":
			p.fs = 100.0; p.fe = 55.0 + b * 25.0; p.bs = 30.0; p.be = 120.0; p.lean = -4.0; p.bob = -b * 10.0
		"flex":
			p.fs = 100.0; p.fe = 120.0 + b * 10.0; p.bs = 100.0; p.be = 120.0 + b * 10.0; p.lean = -6.0; p.fh = 22.0; p.bh = -22.0; p.fk = 22.0; p.bk = 22.0; p.bob = 6.0
		"crossarms":
			p.fs = 58.0; p.fe = 150.0; p.bs = 62.0; p.be = 150.0; p.lean = -7.0; p.head = -10.0 + sin(tt * 2.0) * 3.0; p.fh = 8.0; p.bh = -8.0
		"wave":
			p.fs = 110.0; p.fe = 45.0 + sin(tt * 10.0) * 25.0; p.bs = 6.0; p.be = 20.0; p.lean = -2.0; p.head = sin(tt * 3.0) * 6.0
		"dance":
			var w := sin(tt * 7.0)
			p.lean = w * 14.0; p.head = -w * 12.0; p.fs = 112.0 + w * 18.0; p.fe = 35.0; p.bs = 112.0 - w * 18.0; p.be = 35.0
			p.fh = 18.0 + w * 14.0; p.bh = -18.0 + w * 14.0; p.bob = absf(w) * -10.0
		"point":
			p.fs = 122.0; p.fe = 0.0; p.bs = 20.0; p.be = 90.0; p.lean = 4.0; p.head = -6.0; p.fh = 20.0; p.bh = -20.0; p.bob = -b * 4.0
		"bow":
			var k := clampf(sin(tt * 2.0) * 1.4, 0.0, 1.0)
			p.lean = 6.0 + k * 38.0; p.head = k * 18.0; p.fs = 10.0; p.fe = 10.0; p.bs = -10.0; p.be = 10.0
		"peace":
			p.fs = 105.0; p.fe = 60.0; p.bs = -20.0; p.be = 40.0; p.lean = -3.0; p.head = 8.0 + sin(tt * 3.0) * 4.0; p.bob = -b * 5.0
		"thumbs":
			p.fs = 90.0; p.fe = 80.0; p.bs = 15.0; p.be = 30.0; p.lean = -3.0; p.head = sin(tt * 4.0) * 6.0
		_:
			p.fs = 118.0; p.fe = 40.0; p.bs = 118.0; p.be = 40.0; p.lean = 0.0
			p.head = -8.0 + sin(tt * 8.0) * 6.0
			p.bob = -b * 8.0


func _attack_pose(p: Dictionary) -> void:
	var a := attack
	var ps: String = a.get("pose", "")
	var wind: bool = st < a.get("a0", 0.0)
	match ps:
		"jab":
			p.fs = 92.0; p.fe = 0.0; p.lean = 14.0; p.bs = 25.0; p.be = 120.0; p.fh = 22.0; p.bh = -22.0
		"cross":
			p.bs = 95.0; p.be = 0.0; p.fs = 30.0; p.fe = 115.0; p.lean = 22.0; p.fh = 24.0; p.bh = -26.0; p.bk = 10.0
		"hook":
			p.fs = 85.0; p.fe = 70.0; p.bs = 20.0; p.be = 120.0; p.lean = 26.0; p.head = 6.0; p.fh = 26.0; p.bh = -28.0; p.bk = 12.0
		"elbow":
			p.fs = 70.0; p.fe = 140.0; p.bs = 20.0; p.be = 120.0; p.lean = 18.0; p.fh = 20.0; p.bh = -20.0
		"upper":
			p.fs = 165.0; p.fe = 15.0; p.lean = -6.0; p.bs = 10.0; p.be = 90.0; p.fh = 20.0; p.fk = 10.0; p.bh = -20.0; p.bk = 30.0; p.head = -10.0
		"kick":
			p.fh = 95.0; p.fk = 0.0; p.bh = -8.0; p.bk = 8.0; p.lean = -18.0; p.fs = 60.0; p.fe = 70.0; p.bs = -30.0; p.be = 60.0
		"roundhouse":
			p.fh = 118.0; p.fk = 5.0; p.bh = -5.0; p.bk = 10.0; p.lean = -32.0; p.head = 10.0; p.fs = 40.0; p.fe = 80.0; p.bs = -60.0; p.be = 30.0
		"knee":
			p.fh = 100.0; p.fk = 120.0; p.bh = -10.0; p.bk = 10.0; p.lean = 8.0; p.fs = 120.0; p.fe = 60.0; p.bs = 110.0; p.be = 60.0; p.bob = -14.0
		"sweep":
			p.fh = 85.0; p.fk = 0.0; p.bh = -40.0; p.bk = 120.0; p.lean = 30.0; p.bob = 34.0; p.fs = -20.0; p.fe = 20.0; p.bs = 40.0; p.be = 40.0
		"tackle":
			p.lean = 42.0; p.fs = 70.0; p.fe = 60.0; p.bs = 60.0; p.be = 70.0; p.fh = 30.0; p.fk = 30.0; p.bh = -40.0; p.bk = 20.0; p.head = -15.0
		"slide":
			p.rot = -38.0; p.fh = 90.0; p.fk = 0.0; p.bh = 30.0; p.bk = 80.0; p.fs = -40.0; p.fe = 20.0; p.bs = -60.0; p.be = 10.0
		"airpunch":
			p.fs = 70.0; p.fe = 0.0; p.bs = 20.0; p.be = 110.0; p.lean = 25.0; p.fh = 40.0; p.fk = 80.0; p.bh = 0.0; p.bk = 60.0
		"jumpkick":
			p.fh = 80.0; p.fk = 0.0; p.bh = -25.0; p.bk = 80.0; p.lean = -10.0; p.fs = 130.0; p.fe = 30.0; p.bs = -50.0; p.be = 40.0
		"divekick":
			p.fh = 40.0; p.fk = 0.0; p.bh = -10.0; p.bk = 90.0; p.lean = 25.0; p.rot = 20.0; p.fs = 150.0; p.fe = 20.0; p.bs = 130.0; p.be = 30.0
		"swing":
			if wind:
				p.fs = 160.0; p.fe = 40.0; p.lean = -14.0; p.bs = 150.0; p.be = 40.0
			else:
				p.fs = 70.0; p.fe = 0.0; p.bs = 60.0; p.be = 10.0; p.lean = 26.0; p.fh = 26.0; p.bh = -30.0
		"grab":
			p.fs = 85.0; p.fe = 20.0; p.bs = 80.0; p.be = 25.0; p.lean = 14.0; p.fh = 20.0; p.bh = -20.0
		"throw":
			p.fs = 150.0; p.fe = 10.0; p.bs = 140.0; p.be = 20.0; p.lean = -20.0; p.fh = 30.0; p.bh = -30.0
		"throwproj":
			if wind:
				p.fs = -40.0; p.fe = 60.0; p.lean = -10.0
			else:
				p.fs = 95.0; p.fe = 0.0; p.bs = -20.0; p.lean = 20.0; p.fh = 26.0; p.bh = -28.0
		"spin":
			p.fs = 90.0; p.fe = 0.0; p.bs = -90.0; p.be = 0.0; p.lean = 0.0; p.fh = 20.0; p.bh = -20.0; p.fk = 30.0; p.bk = 30.0
			if not wind: p.bob = -10.0 * absf(sin(st * 20.0))
		"counter":
			p.fs = 40.0; p.fe = 150.0; p.bs = 120.0; p.be = 60.0; p.lean = -6.0; p.fh = 30.0; p.fk = 40.0; p.bh = -30.0; p.bk = 40.0; p.bob = 10.0
		"beam":
			p.fs = 90.0; p.fe = 0.0; p.bs = 88.0; p.be = 4.0; p.lean = 12.0; p.fh = 30.0; p.bh = -34.0; p.bk = 10.0
			if wind: p.fs = 20.0; p.fe = 140.0; p.bs = 10.0; p.be = 140.0; p.lean = -12.0
		"plant":
			p.lean = 40.0; p.fs = 60.0; p.fe = 10.0; p.bob = 24.0; p.fh = 60.0; p.fk = 90.0; p.bh = -20.0; p.bk = 60.0
		"flurry":
			var k := int(st / 0.035) % 2
			p.fs = 92.0 if k == 0 else 40.0; p.fe = 0.0 if k == 0 else 110.0
			p.bs = 40.0 if k == 0 else 95.0; p.be = 110.0 if k == 0 else 0.0
			p.lean = 20.0; p.fh = 24.0; p.bh = -24.0
		"flash":
			p.fs = 120.0; p.fe = 20.0; p.bs = 110.0; p.be = 30.0; p.lean = 8.0; p.head = -8.0
		"slam", "slam_hit":
			p.fs = 170.0; p.fe = 10.0; p.bs = 165.0; p.be = 10.0; p.lean = 10.0; p.fh = 50.0; p.fk = 90.0; p.bh = 10.0; p.bk = 70.0
			if ps == "slam_hit" and not wind:
				p.fs = 60.0; p.bs = 50.0; p.lean = 30.0; p.bob = 20.0
		"haymaker":
			if wind:
				p.fs = -35.0; p.fe = 95.0; p.bs = 60.0; p.be = 120.0; p.lean = -16.0; p.fh = 18.0; p.bh = -26.0; p.bob = 8.0
			else:
				p.fs = 96.0; p.fe = 0.0; p.bs = -20.0; p.be = 60.0; p.lean = 32.0; p.fh = 34.0; p.bh = -36.0; p.bk = 14.0; p.head = 8.0
		"uppercut_big":
			if wind:
				p.fs = 20.0; p.fe = 125.0; p.bs = 30.0; p.be = 110.0; p.lean = 18.0; p.bob = 26.0; p.fk = 50.0; p.bk = 50.0; p.fh = 30.0; p.bh = -10.0
			else:
				p.fs = 172.0; p.fe = 8.0; p.bs = 20.0; p.be = 80.0; p.lean = -10.0; p.bob = -18.0; p.head = -14.0; p.fh = 10.0; p.bh = -20.0; p.bk = 40.0
		"crescent":
			if wind:
				p.fh = -30.0; p.fk = 40.0; p.lean = 10.0; p.fs = 70.0; p.fe = 100.0; p.bs = 60.0; p.be = 110.0
			else:
				p.fh = 150.0; p.fk = 10.0; p.bh = -10.0; p.bk = 10.0; p.lean = -34.0; p.fs = 30.0; p.fe = 60.0; p.bs = -40.0; p.be = 40.0; p.head = 10.0
		"split":
			if wind:
				p.fs = 120.0; p.fe = 60.0; p.bs = 120.0; p.be = 60.0; p.bob = -8.0; p.fh = 10.0; p.bh = -10.0; p.fk = 20.0; p.bk = 20.0
			else:
				p.fh = 88.0; p.fk = 0.0; p.bh = -88.0; p.bk = 0.0; p.bob = 44.0; p.fs = 95.0; p.fe = 0.0; p.bs = 95.0; p.be = 0.0; p.lean = 0.0
		"pound":
			if wind:
				p.fs = 170.0; p.fe = 10.0; p.bs = 165.0; p.be = 10.0; p.lean = -10.0; p.bob = -10.0
			else:
				p.fs = 45.0; p.fe = 0.0; p.bs = 40.0; p.be = 0.0; p.lean = 48.0; p.bob = 30.0; p.fh = 40.0; p.fk = 70.0; p.bh = -30.0; p.bk = 60.0; p.head = 12.0
		"pound_air":
			p.fs = 10.0; p.fe = 0.0; p.bs = 5.0; p.be = 0.0; p.lean = 20.0; p.fh = 50.0; p.fk = 90.0; p.bh = 20.0; p.bk = 90.0
			if wind: p.fs = 170.0; p.bs = 165.0
		"spinkick":
			var k := sin(st * 40.0)
			p.fh = 90.0; p.fk = 5.0; p.bh = -70.0; p.bk = 20.0; p.lean = k * 12.0; p.fs = 90.0; p.fe = 20.0; p.bs = 90.0; p.be = 20.0
			if wind: p.fh = 40.0; p.fk = 90.0; p.bh = 10.0; p.bk = 90.0
		"bair":
			p.fh = 40.0; p.fk = 90.0; p.bh = -115.0; p.bk = 5.0; p.lean = 34.0; p.fs = 120.0; p.fe = 40.0; p.bs = 100.0; p.be = 50.0; p.head = 15.0
			if wind: p.bh = -20.0; p.bk = 100.0
		"uair":
			p.rot = -clampf(st / maxf(attack.get("a1", 0.15), 0.01), 0.0, 1.0) * 300.0
			p.fh = 150.0; p.fk = 10.0; p.bh = 60.0; p.bk = 100.0; p.fs = 150.0; p.fe = 30.0; p.bs = 140.0; p.be = 30.0
		"utilt":
			if wind:
				p.fs = 20.0; p.fe = 60.0; p.lean = 10.0
			else:
				p.fs = 165.0; p.fe = 35.0; p.bs = 30.0; p.be = 80.0; p.lean = -12.0; p.head = -12.0; p.fh = 14.0; p.bh = -14.0
		"headbutt":
			if wind:
				p.lean = -22.0; p.head = -22.0; p.fs = -20.0; p.bs = -30.0
			else:
				p.lean = 40.0; p.head = 26.0; p.fs = -40.0; p.fe = 40.0; p.bs = -50.0; p.be = 40.0; p.fh = 30.0; p.bh = -36.0
		"headbutt_up":
			if wind:
				p.lean = 24.0; p.head = 20.0; p.bob = 20.0; p.fk = 50.0; p.bk = 50.0
			else:
				p.lean = -20.0; p.head = -30.0; p.bob = -16.0; p.fs = -30.0; p.fe = 30.0; p.bs = -40.0; p.be = 30.0
		"overhead":
			if wind:
				p.fs = 175.0; p.fe = 15.0; p.bs = 170.0; p.be = 15.0; p.lean = -14.0; p.bob = -6.0
			else:
				p.fs = 75.0; p.fe = 5.0; p.bs = 68.0; p.be = 5.0; p.lean = 38.0; p.bob = 18.0; p.fh = 34.0; p.fk = 40.0; p.bh = -34.0; p.bk = 30.0
		"bellyflop":
			p.rot = 70.0; p.fs = 90.0; p.fe = 0.0; p.bs = 95.0; p.be = 0.0; p.fh = 20.0; p.fk = 10.0; p.bh = -10.0; p.bk = 10.0
			if wind: p.rot = 20.0
		"swing_s":
			if wind:
				p.fs = 140.0; p.fe = 60.0; p.lean = -8.0
			else:
				p.fs = 80.0; p.fe = 10.0; p.bs = 20.0; p.be = 90.0; p.lean = 22.0; p.fh = 22.0; p.bh = -24.0
		"swing_big":
			if wind:
				p.fs = 175.0; p.fe = 40.0; p.bs = 160.0; p.be = 50.0; p.lean = -20.0; p.bob = 4.0
			else:
				p.fs = 70.0; p.fe = 0.0; p.bs = 55.0; p.be = 10.0; p.lean = 36.0; p.fh = 34.0; p.bh = -38.0; p.bk = 16.0
		"victory":
			p.fs = 170.0; p.fe = 10.0; p.bs = 160.0; p.be = 20.0
		"super":
			if wind:
				p.fs = 175.0; p.fe = 5.0; p.bs = 170.0; p.be = 10.0; p.lean = -8.0; p.head = -15.0; p.bob = -6.0 * absf(sin(st * 30.0))
			else:
				p.fs = 90.0; p.fe = 0.0; p.bs = 92.0; p.be = 0.0; p.lean = 18.0; p.fh = 32.0; p.bh = -34.0
	if wind and ps in ["jab", "cross", "hook", "kick", "upper", "roundhouse", "f_punch"] and not preview:
		p.lean -= 8.0
	# Aufladen: Zittern
	if charge > 0.0 and wind and a.get("smash", false):
		var tt2 := Time.get_ticks_msec() / 1000.0
		p.bob += sin(tt2 * 70.0) * 2.5 * charge
		p.lean += sin(tt2 * 55.0) * 2.0 * charge


var pose_v := {}


## Posen folgen dem Ziel über eine Feder (leichtes Nachschwingen wie in Nintendo-Animationen)
func _update_pose(delta: float) -> void:
	var target := _target_pose()
	var atk := state in [S.ATTACK, S.DODGE]
	var w := 34.0 if atk else 19.0          # Eigenfrequenz
	var zeta := 0.58 if atk else 0.72        # Dämpfung (< 1 = federt nach)
	if state in [S.HURT, S.KNOCKDOWN, S.STUN]:
		w = 26.0
		zeta = 0.45
	var n := clampi(int(ceil(delta / (1.0 / 60.0))), 1, 6)
	var dt := delta / n
	for key in target:
		var x: float = pose.get(key, target[key])
		var v: float = pose_v.get(key, 0.0)
		var tg: float = target[key]
		for i in n:
			v += ((tg - x) * w * w - v * 2.0 * zeta * w) * dt
			x += v * dt
		pose[key] = x
		pose_v[key] = v


func _update_modulate() -> void:
	var m := Color.WHITE
	if flash_t > 0.0:
		m = Color(1.0, 0.6, 0.6)
	if invuln > 0.0 and state in [S.IDLE, S.WALK, S.AIR, S.BLOCK]:
		m.a = 0.55 if int(Time.get_ticks_msec() / 70) % 2 == 0 else 1.0
	if state == S.DEAD and st > 0.3 and st < 10.0:
		m.a = 0.0 if int(Time.get_ticks_msec() / 60) % 2 == 0 else 1.0
	if vanished:
		m.a = 0.0
	modulate = m


# ------------------------------------------------------------------ Zeichnen
## Chibi-Comic-Figur: großer Foto-Kopf, Körperform, Outfit, Accessoires und Requisit aus data.look

var _tint := Color.WHITE
var _detail := true
const HEAD_FACE := 84.0


static func _limb(a: Vector2, ang_deg: float, length: float) -> Vector2:
	var r := deg_to_rad(ang_deg)
	return a + Vector2(sin(r), cos(r)) * length


func _c(c: Color) -> Color:
	return c * _tint


func _seg(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var o := _c(INK)
	FD.capsule(self, a, b, o, w + 5.0)
	if not _detail:
		FD.capsule(self, a, b, _c(col), w)
		return
	# Volumen: Zylinder-Schattierung, weiche Schattenkante, Glanzlicht und Randlicht
	FD.scapsule(self, a, b, _c(col.lightened(0.06)), w)
	var d := (b - a)
	if d.length() > 1.0:
		var n := Vector2(-d.y, d.x).normalized() * (w * 0.24)
		FD.line(self, a + n * 1.1, b + n * 1.1, _c(Color(col.darkened(0.35), 0.55)), w * 0.3)
		FD.line(self, a - n * 0.55, b - n * 0.55, _c(Color(col.lightened(0.35), 0.35)), w * 0.14)
		# Randlicht in der Signaturfarbe
		FD.line(self, a - n * 1.3, b - n * 1.3, _c(Color(col.lerp(col_accent, 0.55).lightened(0.3), 0.8)), w * 0.13)


func _ellipse(c: Vector2, r: Vector2, col: Color, rot := 0.0, _seg_n := 18) -> void:
	FD.ellipse(self, c, r, _c(col), rot)


func _leg(hip: Vector2, h: float, k: float, col: Color, shoe_col: Color, near: bool) -> void:
	var knee := _limb(hip, h, THIGH * b_h)
	var foot := _limb(knee, h - k, SHIN * b_h)
	var tw := 21.0 * b_w
	_seg(hip, knee, tw, col)
	var shin_col := col.darkened(0.06)
	if pants_type == "shorts":
		shin_col = col_skin if near else col_skin.darkened(0.12)
	_seg(knee, foot, 17.0 * b_w, shin_col)
	var shin_dir := (foot - knee).normalized()
	if _detail:
		match pants_type:
			"jeans":
				FD.line(self, hip.lerp(knee, 0.15), foot - shin_dir * 6.0, _c(Color(col.lightened(0.35), 0.5)), 1.6)
			"suit":
				FD.line(self, hip.lerp(knee, 0.1), foot - shin_dir * 6.0, _c(Color(col.lightened(0.25), 0.6)), 1.4)
			"cargo":
				var mid := hip.lerp(knee, 0.55)
				FD.ellipse(self, mid + Vector2(0, 2), Vector2(7.0 * b_w, 6.0), _c(col.darkened(0.25)))
			"jogger":
				FD.circle(self, foot - shin_dir * 7.0, 9.5 * b_w, _c(col.darkened(0.3)))
	var fwd := Vector2(shin_dir.y, -shin_dir.x)
	if fwd.x < 0.0:
		fwd = -fwd
	var rot := fwd.angle()
	match shoe_type:
		"boot":
			_ellipse(foot + fwd * 7.0, Vector2(18.0, 12.0), INK, rot)
			_ellipse(foot + fwd * 7.0, Vector2(15.0, 9.0), shoe_col, rot)
			FD.circle(self, foot - shin_dir * 3.0, 10.0 * b_w, _c(shoe_col))
			_ellipse(foot + fwd * 10.0 + Vector2(0, -3), Vector2(6.0, 2.5), shoe_col.lightened(0.25), rot)
		"dress":
			_ellipse(foot + fwd * 8.0, Vector2(17.0, 9.0), INK, rot)
			_ellipse(foot + fwd * 8.0, Vector2(14.5, 6.5), shoe_col, rot)
			_ellipse(foot + fwd * 12.0 + Vector2(0, -2), Vector2(5.0, 2.0), Color(1, 1, 1, 0.45), rot)
		_:
			_ellipse(foot + fwd * 8.0, Vector2(18.5, 11.5), INK, rot)
			_ellipse(foot + fwd * 8.0, Vector2(15.5, 8.5), shoe_col, rot)
			_ellipse(foot + fwd * 8.0 + shin_dir * 5.0, Vector2(15.0, 3.0), Color(0.97, 0.97, 0.97), rot)
			if _detail:
				_ellipse(foot + fwd * 6.0 - shin_dir * 1.0, Vector2(7.0, 2.2), col_accent, rot)


func _arm(sh: Vector2, s: float, e: float, near: bool) -> Vector2:
	var elbow := _limb(sh, s, UPPER * b_h)
	var hand := _limb(elbow, s + e, FORE * b_h)
	var shirt := col_shirt if near else col_shirt.darkened(0.18)
	if top_type in ["jacket", "blazer", "cardigan"] or top_type == "vest":
		shirt = (col_shirt if top_type != "vest" else col_inner) if near else (col_shirt if top_type != "vest" else col_inner).darkened(0.18)
	var skin := col_skin if near else col_skin.darkened(0.14)
	_seg(sh, elbow, 16.0 * b_w, shirt)
	_seg(elbow, hand, 14.0 * b_w, shirt if long_sleeves else skin)
	if long_sleeves:
		FD.circle(self, hand - (hand - elbow).normalized() * 5.0, 8.5 * b_w, _c(shirt.darkened(0.3)))
	var hr := 11.5 * sqrt(b_w)
	FD.circle(self, hand, hr + 2.5, _c(INK))
	if _detail:
		FD.sdisc(self, hand, hr, _c(skin.lightened(0.06)))
		FD.circle(self, hand + Vector2(-3, -3.5), hr * 0.34, _c(Color(1, 1, 1, 0.35)))
	else:
		FD.circle(self, hand, hr, _c(skin))
	if near and _detail and "watch" in acc:
		var wp := hand - (hand - elbow).normalized() * 11.0
		FD.circle(self, wp, 6.0, _c(INK))
		FD.circle(self, wp, 4.2, _c(Color(0.85, 0.87, 0.9)))
	return hand


func _leg_height(h: float, k: float) -> float:
	return THIGH * b_h * cos(deg_to_rad(h)) + SHIN * b_h * cos(deg_to_rad(h - k))


func _draw() -> void:
	if pose.is_empty():
		return
	var tt := Time.get_ticks_msec() / 1000.0
	# Schatten + Ring in der Signaturfarbe (wie die Spielerfarbe in Smash)
	if state != S.FALLING and shadow_on and not body3d:
		var sh_scale := clampf(1.0 - (z - shadow_z) / 500.0, 0.4, 1.0)
		var sp0 := Vector2(0.0, -shadow_z)
		_tint = Color.WHITE
		_ellipse(sp0, Vector2(50.0, 14.0) * size_scale * sh_scale * b_w, Color(0, 0, 0, 0.38))
		if not preview:
			FD.xf3(self, sp0, 0.0, Vector2(1.0, 0.27))
			FD.arc(self, Vector2.ZERO, 46.0 * size_scale * sh_scale * b_w, 0, TAU, 26, Color(col_accent, 0.55), 4.0)
			FD.xf(self, Transform2D.IDENTITY)
	# Speedlines bei hoher Geschwindigkeit
	var spd := vel.length()
	if (spd > 470.0 and state in [S.WALK, S.KNOCKDOWN, S.ATTACK, S.DODGE]) or state == S.FALLING:
		var back := -vel.normalized() if spd > 1.0 else Vector2(-facing, 0)
		for i in 5:
			var oy := -40.0 - i * 34.0 * size_scale - z
			var l := 40.0 + fmod(tt * 900.0 + i * 37.0, 70.0)
			var p0 := Vector2(back.x * 30.0, oy) + Vector2(0, sin(i * 2.1) * 8.0)
			FD.line(self, p0, p0 + back * l, Color(1, 1, 1, 0.45), 3.0)
	# Smash-Angriff aufladen
	if charge > 0.0 and state == S.ATTACK and attack.get("smash", false) and st < attack.get("a0", 0.0):
		for i in 3:
			var r := (40.0 + i * 22.0) * size_scale * (1.0 - fmod(tt * 3.0 + i * 0.33, 1.0))
			FD.arc(self, Vector2(0, -110.0 * size_scale - z), r + 20.0, 0, TAU, 20, Color(1, 0.9, 0.3, 0.6 * charge), 4.0)
	# Hypnotisierter Boss (Abenteuer)
	if has_meta("hypno") and not dying:
		for i in 2:
			var r := (70.0 + i * 26.0 + sin(tt * 3.0 + i) * 6.0) * size_scale
			FD.arc(self, Vector2(0, -250.0 * size_scale - z), r * 0.5, tt * (2.0 + i), tt * (2.0 + i) + PI * 1.4, 18, Color(0.75, 0.3, 1.0, 0.7), 5.0)
	# Auren
	if raging() and not dying:
		FD.arc(self, Vector2(0, -110.0 * size_scale - z), 92.0 * size_scale + sin(tt * 12.0) * 4.0, 0, TAU, 28, Color(1, 0.2, 0.15, 0.35), 6.0)
	if buff_t > 0.0:
		FD.arc(self, Vector2(0, -110.0 * size_scale - z), 100.0 * size_scale + sin(tt * 9.0) * 5.0, 0, TAU, 28, Color(col_accent, 0.5), 5.0)
	if meter >= 100.0 and not preview:
		FD.arc(self, Vector2(0, -110.0 * size_scale - z), 84.0 * size_scale + sin(tt * 8.0) * 5.0, 0, TAU, 28, Color(1, 0.85, 0.2, 0.45), 4.0)
	if state == S.ATTACK and attack.get("type", "") == "spin" and st > attack.a0:
		for i in 3:
			var r := (72.0 + i * 22.0 + sin(tt * 30.0 + i) * 8.0) * size_scale
			FD.arc(self, Vector2(0, -95.0 * size_scale - z), r, 0, TAU, 28, Color(col_accent, 0.55 - i * 0.15), 6.0)
	if state == S.ATTACK and attack.get("type", "") in ["counter", "reflect"] and (countering or reflecting):
		var rc := Color(0.5, 0.9, 1.0, 0.6) if reflecting else Color(1, 1, 1, 0.5)
		FD.arc(self, Vector2(facing * 30.0, -100.0 * size_scale - z), 70.0 * size_scale, -PI * 0.5, PI * 0.5, 16, rc, 8.0)
	if state == S.ATTACK and attack.get("type", "") == "super" and st < attack.a0:
		for i in 4:
			var r := (60.0 + i * 30.0 + fmod(tt * 300.0, 30.0)) * size_scale
			FD.arc(self, Vector2(0, -95.0 * size_scale - z), r, 0, TAU, 28, Color(1, 0.95, 0.5, 0.7 - i * 0.15), 8.0)
	if state == S.ATTACK and attack.get("type", "") == "beam" and st >= attack.a0 and st <= attack.a1:
		var y0 := -118.0 * size_scale - z
		var x0 := facing * 70.0 * size_scale
		var w := 26.0 + sin(tt * 60.0) * 6.0
		FD.line(self, Vector2(x0, y0), Vector2(x0 + facing * 720.0 * size_scale, y0), Color(col_accent, 0.5), w + 18.0)
		FD.line(self, Vector2(x0, y0), Vector2(x0 + facing * 720.0 * size_scale, y0), Color(col_accent.lightened(0.5), 0.9), w)
		FD.line(self, Vector2(x0, y0), Vector2(x0 + facing * 720.0 * size_scale, y0), Color(1, 1, 1), w * 0.35)
	if body3d:
		_draw_3d_overlay()
		return
	# Nachbilder (vereinfacht gezeichnet)
	_detail = false
	for g in ghosts:
		_tint = Color(col_accent.r, col_accent.g, col_accent.b, g.a * 0.6)
		_draw_body(g.pose, g.p - position, g.z, g.f)
	_tint = Color.WHITE
	_detail = Game.gfx_level > 0
	_draw_body(pose, _lag_offset(), z, facing)
	_detail = true
	FD.xf(self, Transform2D.IDENTITY)


## Überlagerungen für 3D-Körper: gehaltene Waffe, KO-Augen, Sterne
func _draw_3d_overlay() -> void:
	if held_item and is_instance_valid(held_item):
		var hl := hand3d - position
		var ang := PI - deg_to_rad(float(pose.get("fs", 0.0)) + float(pose.get("fe", 0.0)))
		FD.xf(self, Transform2D(0.0, Vector2(facing * size_scale, size_scale), 0.0, hl) * Transform2D(ang, Vector2.ZERO))
		held_item.draw_held(self)
		FD.xf(self, Transform2D.IDENTITY)
	if not (head_tex and Game.gfx_level > 0):
		return
	var hm := head_meta
	var th := float(head_tex.get_height())
	var tw := float(head_tex.get_width())
	var fw: float = float(hm.get("face_w", 0.6)) * tw
	var sc := HEAD_FACE * b_head / maxf(fw, 1.0) * size_scale
	var cy: float = float(hm.get("chin", 0.85)) * th * sc
	var hp := head3d - position
	FD.xf(self, Transform2D(-head3d_roll, hp))
	if _ko_face():
		var ey: float = -cy + float(hm.get("eye", 0.45)) * th * sc
		for ex in [-0.2, 0.2]:
			var c: Vector2 = Vector2(ex * HEAD_FACE * b_head * size_scale, ey)
			FD.circle(self, c, 10.0, Color(1, 1, 1, 0.9))
			FD.line(self, c + Vector2(-7, -7), c + Vector2(7, 7), INK, 4.0)
			FD.line(self, c + Vector2(-7, 7), c + Vector2(7, -7), INK, 4.0)
	var fwh := HEAD_FACE * b_head * size_scale
	var ey2: float = -cy + float(hm.get("eye", 0.45)) * th * sc
	if _hurt_face() and not _ko_face():
		# Comic-Augen ">  <" und Schweißtropfen
		for sx: float in [-1.0, 1.0]:
			var c2 := Vector2(sx * 0.2 * fwh, ey2)
			FD.circle(self, c2, 11.0, Color(1, 1, 1, 0.92))
			FD.line(self, c2 + Vector2(-sx * 7.0, -7), c2 + Vector2(sx * 6.0, 0), INK, 4.0)
			FD.line(self, c2 + Vector2(sx * 6.0, 0), c2 + Vector2(-sx * 7.0, 7), INK, 4.0)
		var dp := Vector2(0.55 * fwh, -cy + 0.25 * th * sc)
		FD.circle(self, dp + Vector2(0, 6), 8.0, Color(0.55, 0.8, 1.0, 0.95))
		draw_colored_polygon(PackedVector2Array([dp + Vector2(-7, 5), dp + Vector2(0, -10), dp + Vector2(7, 5)]), Color(0.55, 0.8, 1.0, 0.95))
		FD.circle(self, dp + Vector2(-2, 4), 2.5, Color(1, 1, 1, 0.9))
	elif _joy_face():
		# rote Wangen und Funkeln
		for sx: float in [-1.0, 1.0]:
			FD.ellipse(self, Vector2(sx * 0.3 * fwh, ey2 + 0.13 * th * sc), Vector2(13, 7), Color(1, 0.35, 0.4, 0.45))
		var tt2 := Time.get_ticks_msec() / 1000.0
		for i in 3:
			var a2 := tt2 * 2.0 + i * TAU / 3.0
			var sp := Vector2(cos(a2) * 0.75 * fwh, -cy + 0.1 * th * sc + sin(a2) * 18.0)
			_star(sp, 7.0 + 3.0 * absf(sin(tt2 * 6.0 + i)), Color(1, 0.95, 0.5))
	if state == S.STUN:
		var top := -cy + 0.08 * th * sc
		for i in 3:
			var a := Time.get_ticks_msec() / 1000.0 * 5.0 + i * TAU / 3.0
			_star(Vector2(cos(a) * 46.0, top + sin(a) * 12.0), 9.0, Color(1, 0.9, 0.25))
	FD.xf(self, Transform2D.IDENTITY)


func _lag_offset() -> Vector2:
	if hitlag <= 0.0 or not (state in [S.HURT, S.KNOCKDOWN, S.BLOCKSTUN, S.STUN, S.WALLSPLAT]):
		return Vector2.ZERO
	var tt := Time.get_ticks_msec() / 1000.0
	return Vector2(sin(tt * 95.0) * 4.0, cos(tt * 77.0) * 1.5) * minf(1.0, hitlag / 0.04)


func _hurt_face() -> bool:
	return state in [S.HURT, S.STUN, S.WALLSPLAT, S.GRABBED, S.BLOCKSTUN] or (state == S.KNOCKDOWN and st < 0.4) or hitlag > 0.0 and state != S.ATTACK


## Jubel-Mimik: Siegerpose oder Spott
func _joy_face() -> bool:
	return state == S.VICTORY or (state == S.ATTACK and attack_name in ["victory", "buff", "taunt"])


## Kopf-Verformung für die 3D-Mimik
func face_squash() -> Vector2:
	var tt := Time.get_ticks_msec() / 1000.0
	if _ko_face():
		return Vector2(1.06, 0.94)
	if _hurt_face():
		var j := sin(tt * 60.0) * 0.03 * minf(1.0, hitlag / 0.04 + 0.3)
		return Vector2(1.12 + j, 0.88 - j)
	if _joy_face():
		var b := sin(tt * 11.0) * 0.06
		return Vector2(1.0 - b, 1.0 + b)
	return Vector2.ONE


func _ko_face() -> bool:
	return dying and state in [S.KNOCKDOWN, S.LYING, S.DEAD, S.FALLING, S.WALLSPLAT]


func _draw_body(p: Dictionary, off: Vector2, zz: float, fc: int) -> void:
	var flip := fc
	if state == S.ATTACK and attack.get("type", "") == "spin" and st > attack.get("a0", 0.0) and st < attack.get("a1", 0.0):
		flip = 1 if int(st / 0.06) % 2 == 0 else -1
	var lift := 0.0
	var hip_h := (THIGH + SHIN) * b_h
	if absf(p.rot) > 5.0 and absf(p.rot) < 300.0:
		lift = 14.0 * minf(absf(p.rot), 90.0) / 90.0
	elif zz <= 0.5 or on_floor:
		hip_h = maxf(_leg_height(p.fh, p.fk), _leg_height(p.bh, p.bk))
	var scl := Vector2(flip * size_scale * sq.x, size_scale * sq.y)
	var base := Transform2D(0.0, off + Vector2(0.0, -zz)) \
		* Transform2D(0.0, scl, 0.0, Vector2.ZERO) \
		* Transform2D(deg_to_rad(p.rot), Vector2(0.0, -lift))
	FD.xf(self, base)

	var hip := Vector2(0.0, -hip_h + p.bob)
	var lean := deg_to_rad(p.lean)
	var up := Vector2(sin(lean), -cos(lean))
	var side := Vector2(-up.y, up.x)
	var neck := hip + up * (TORSO * b_h)
	var shw := 11.0 * b_sh * b_w
	var sh_front := neck + side * shw - up * 6.0
	var sh_back := neck - side * shw - up * 6.0

	# Rucksack hinter dem Körper
	if _detail and "backpack" in acc:
		var bp := neck - side * (20.0 * b_w) - up * 22.0
		_ellipse(bp, Vector2(17.0 * b_w, 24.0), INK, lean)
		_ellipse(bp, Vector2(14.0 * b_w, 21.0), col_accent.darkened(0.35), lean)
		_ellipse(bp - up * 8.0 - side * 2.0, Vector2(9.0 * b_w, 7.0), col_accent.darkened(0.15), lean)

	var hand_b := _arm(sh_back, p.bs, p.be, false)
	if _detail and prop != "" and held_item == null and state in [S.IDLE, S.WALK, S.VICTORY, S.BLOCK]:
		_draw_prop(hand_b)
	_leg(hip - side * 7.0, p.bh, p.bk, col_pants.darkened(0.18), col_shoes.darkened(0.1), false)
	_leg(hip + side * 7.0, p.fh, p.fk, col_pants, col_shoes, true)

	_draw_torso(hip, neck, up, side)

	# Hals
	if top_type == "turtleneck":
		_seg(neck - up * 4.0, neck + up * 10.0, 20.0 * b_w, col_shirt.darkened(0.05))
	else:
		_seg(neck - up * 2.0, neck + up * 10.0, 14.0 * b_w, col_skin)
	if _detail:
		_draw_neck_acc(neck, up, side)

	# Kopf (stilisiertes Foto, groß wie bei Chibi-Figuren)
	var head_ang := deg_to_rad(p.lean * 0.6 + p.head)
	var chin := neck + up * 10.0
	if _detail and head_tex:
		# weicher Schatten, den der Kopf auf Hals und Brust wirft
		FD.glow_e(self, neck - up * 6.0, Vector2(30.0 * b_w, 16.0), _c(Color(0.05, 0.02, 0.1, 0.55)))
	if head_tex:
		var tw := float(head_tex.get_width())
		var th := float(head_tex.get_height())
		var fw: float = float(head_meta.get("face_w", 0.6)) * tw
		var sc := HEAD_FACE * b_head / maxf(fw, 1.0)
		var cx: float = float(head_meta.get("face_cx", 0.5)) * tw * sc
		var cy: float = float(head_meta.get("chin", 0.85)) * th * sc
		var hs := Vector2.ONE
		var hmod := _tint
		var hurt := _hurt_face()
		var ko := _ko_face()
		if _detail:
			if hurt:
				hs = Vector2(1.1, 0.9)
				hmod = Color(1.0, 0.78, 0.74)
			elif ko:
				hmod = Color(0.78, 0.82, 0.95)
			elif raging():
				hmod = Color(1.0, 0.86, 0.82)
		FD.xf(self, base * Transform2D(head_ang, chin) * Transform2D(0.0, hs, 0.0, Vector2.ZERO))
		draw_texture_rect(head_tex, Rect2(-cx, -cy, tw * sc, th * sc), false, hmod)
		if _detail and ko:
			var ey: float = -cy + float(head_meta.get("eye", 0.45)) * th * sc
			for ex in [-0.2, 0.2]:
				var c: Vector2 = Vector2(ex * HEAD_FACE * b_head, ey)
				FD.circle(self, c, 10.0, Color(1, 1, 1, 0.9))
				FD.line(self, c + Vector2(-7, -7), c + Vector2(7, 7), INK, 4.0)
				FD.line(self, c + Vector2(-7, 7), c + Vector2(7, -7), INK, 4.0)
		if _detail and state == S.STUN:
			var top := -cy + 0.08 * th * sc
			for i in 3:
				var a := Time.get_ticks_msec() / 1000.0 * 5.0 + i * TAU / 3.0
				var sp := Vector2(cos(a) * 46.0, top + sin(a) * 12.0)
				_star(sp, 9.0, Color(1, 0.9, 0.25))
		FD.xf(self, base)

	var hand := _arm(sh_front, p.fs, p.fe, true)
	if _detail and prop != "" and state == S.ATTACK and attack.get("prop_hit", false):
		_draw_prop(hand)
	# gehaltene Waffe
	if held_item and is_instance_valid(held_item) and _tint == Color.WHITE:
		var ang := PI - deg_to_rad(p.fs + p.fe)
		FD.xf(self, base * Transform2D(ang, hand))
		held_item.draw_held(self)
		FD.xf(self, base)
	FD.xf(self, Transform2D.IDENTITY)


func _draw_torso(hip: Vector2, neck: Vector2, up: Vector2, side: Vector2) -> void:
	var hw := 17.0 * b_w
	var bel := b_belly * 13.0
	var cw := 20.0 * b_w * sqrt(b_sh)
	var sw := 24.0 * b_w * b_sh
	var tl := TORSO * b_h
	var torso := PackedVector2Array([
		hip - side * hw, hip + side * hw,
		hip + side * (hw + 1.0 + bel) + up * (tl * 0.34),
		hip + side * (cw + bel * 0.5) + up * (tl * 0.68),
		neck + side * sw + up * 1.0, neck + side * 13.0 + up * 6.0,
		neck - side * 13.0 + up * 6.0, neck - side * sw + up * 1.0,
		hip - side * cw + up * (tl * 0.68),
		hip - side * (hw + 1.0) + up * (tl * 0.34)])
	var base_col := col_inner if top_type == "vest" else col_shirt
	var shade := PackedVector2Array([hip - side * hw, hip, neck + up * 6.0, neck - side * 13.0 + up * 6.0,
		neck - side * sw + up * 1.0, hip - side * cw + up * (tl * 0.68), hip - side * (hw + 1.0) + up * (tl * 0.34)])
	var tcols := PackedColorArray()
	var tc := hip + up * (tl * 0.5)
	var light := (up * 0.75 + side * 0.65).normalized()
	for v in torso:
		var k := (v - tc).normalized().dot(light)
		var cc := base_col.lightened(0.14 * k) if k > 0.0 else base_col.darkened(-0.16 * k)
		tcols.append(_c(Color(cc, 1.0)))
	var shapes := [[torso, tcols] if _detail else [torso, _c(base_col)], [shade, _c(Color(base_col.darkened(0.24), 0.85 if _detail else 1.0))]]
	var mid_lo := hip + up * 2.0
	var mid_hi := neck + up * 4.0
	if _detail:
		match top_type:
			"jacket", "cardigan", "blazer":
				var iw := 6.5 * b_w if top_type != "blazer" else 8.0 * b_w
				shapes.append([PackedVector2Array([mid_lo - side * iw * 0.6, mid_lo + side * iw * 0.6, mid_hi + side * iw, mid_hi - side * iw]), _c(col_inner)])
				if top_type == "blazer":
					var lap := neck + up * 4.0
					shapes.append([PackedVector2Array([lap - side * 12.0, lap - side * 4.0, hip + up * (tl * 0.45) - side * 2.0]), _c(col_shirt.darkened(0.3))])
					shapes.append([PackedVector2Array([lap + side * 4.0, lap + side * 12.0, hip + up * (tl * 0.45) + side * 2.0]), _c(col_shirt.darkened(0.3))])
			"hoodie":
				var pk := hip + up * 6.0
				shapes.append([PackedVector2Array([pk - side * 12.0 * b_w, pk + side * 12.0 * b_w, pk + side * 9.0 * b_w + up * 14.0, pk - side * 9.0 * b_w + up * 14.0]), _c(col_shirt.darkened(0.2))])
			"vest":
				var vw := hw + 2.0
				shapes.append([PackedVector2Array([hip - side * vw, hip - side * 4.0, neck - side * 7.0 + up * 4.0, neck - side * sw + up * 1.0, hip - side * cw + up * (tl * 0.68)]), _c(col_shirt)])
				shapes.append([PackedVector2Array([hip + side * 4.0, hip + side * (vw + bel), hip + side * (cw + bel * 0.5) + up * (tl * 0.68), neck + side * sw + up * 1.0, neck + side * 7.0 + up * 4.0]), _c(col_shirt)])
			"shirt", "polo":
				var cl := neck + up * 5.0
				shapes.append([PackedVector2Array([cl - side * 12.0, cl - side * 1.0, cl - up * 9.0 - side * 6.0]), _c(col_shirt.lightened(0.18))])
				shapes.append([PackedVector2Array([cl + side * 1.0, cl + side * 12.0, cl - up * 9.0 + side * 6.0]), _c(col_shirt.lightened(0.18))])
		if "tie" in acc:
			var tn := neck + up * 2.0
			shapes.append([PackedVector2Array([tn - side * 3.5, tn + side * 3.5, hip + up * (tl * 0.3) + side * 4.0, hip + up * (tl * 0.22), hip + up * (tl * 0.3) - side * 4.0]), _c(col_accent)])
		if print_icon != "":
			_icon_shapes(shapes, hip + up * (tl * 0.55), up, side)
		if pattern == "stars":
			for sp in [Vector2(-9, 0.3), Vector2(8, 0.45), Vector2(-4, 0.75), Vector2(11, 0.82), Vector2(1, 0.15)]:
				_star_shape(shapes, hip + side * sp.x * b_w + up * (tl * sp.y), 4.5, _c(col_accent))
	FD.polys(self, shapes)
	if not _detail:
		return
	if pattern == "stripes":
		for i in 6:
			var y := tl * (0.1 + i * 0.14)
			var wd := lerpf(hw, cw, y / tl) + 1.0
			FD.line(self, hip - side * wd + up * y, hip + side * wd + up * y, _c(Color(0.12, 0.16, 0.38) if i % 3 != 1 else Color(0.75, 0.15, 0.15)), 3.5)
	match top_type:
		"shirt", "polo":
			for i in (4 if top_type == "shirt" else 2):
				FD.circle(self, neck - up * (8.0 + i * 9.0), 1.8, _c(col_shirt.lightened(0.4)))
		"sweater":
			FD.line(self, hip - side * (hw + 1.0) + up * 3.0, hip + side * (hw + 1.0 + b_belly * 4.0) + up * 3.0, _c(col_shirt.darkened(0.25)), 6.0)
		"hoodie":
			FD.line(self, neck + up * 4.0 + side * 4.0, neck - up * 12.0 + side * 5.0, _c(col_accent), 2.2)
			FD.line(self, neck + up * 4.0 - side * 4.0, neck - up * 12.0 - side * 3.0, _c(col_accent), 2.2)
		"vest":
			for y in [0.28, 0.52]:
				var p0: Vector2 = hip + up * (tl * y)
				FD.line(self, p0 - side * (hw + 1.0), p0 - side * 4.0, _c(Color(0.92, 0.92, 0.9)), 4.0)
				FD.line(self, p0 + side * 4.0, p0 + side * (hw + 1.0 + b_belly * 8.0), _c(Color(0.92, 0.92, 0.9)), 4.0)
	# Gürtel
	if not (top_type in ["hoodie", "sweater", "cardigan", "blazer", "jacket"]):
		FD.line(self, hip - side * (hw + 1.0) + up * 1.0, hip + side * (hw + 1.0) + up * 1.0, _c(col_pants.darkened(0.35)), 5.0)
		FD.rect(self, Rect2(hip + side * 2.0 - Vector2(3, 3), Vector2(6, 6)), _c(Color(0.8, 0.75, 0.5)))
	if "tools" in acc:
		FD.rect(self, Rect2(hip + side * 9.0 - Vector2(5, -1), Vector2(10, 12)), _c(Color(0.45, 0.3, 0.15)))
		FD.line(self, hip - side * 10.0, hip - side * 12.0 - up * -16.0, _c(Color(0.55, 0.35, 0.2)), 4.0)
	# Umriss + Randlicht
	var ol := torso.duplicate()
	ol.append(torso[0])
	FD.polyline(self, ol, _c(INK), 4.5)
	FD.line(self, hip - side * (hw + 1.0) + up * (tl * 0.34) - side * 0.5, neck - side * (sw - 2.0) + up * 1.0, _c(Color(col_accent.lightened(0.3), 0.7)), 2.2)
	if top_type == "hoodie":
		# Kapuze im Nacken
		_ellipse(neck + up * 3.0 - side * 4.0, Vector2(19.0 * b_w, 9.0), INK, deg_to_rad(0))
		_ellipse(neck + up * 3.0 - side * 4.0, Vector2(16.5 * b_w, 6.5), col_shirt.darkened(0.12))


func _draw_neck_acc(neck: Vector2, up: Vector2, side: Vector2) -> void:
	if "bowtie" in acc:
		var bt := neck + up * 4.0
		var bc := Color(0.72, 0.74, 0.8)
		FD.polys(self, [[PackedVector2Array([bt, bt - side * 11.0 + up * 6.0, bt - side * 11.0 - up * 6.0]), _c(bc)],
			[PackedVector2Array([bt, bt + side * 11.0 + up * 6.0, bt + side * 11.0 - up * 6.0]), _c(bc)]])
		FD.circle(self, bt, 3.5, _c(bc.darkened(0.3)))
	if "scarf" in acc:
		FD.capsule(self, neck - side * 13.0 + up * 2.0, neck + side * 13.0 + up * 2.0, _c(INK), 15.0)
		FD.capsule(self, neck - side * 12.0 + up * 2.0, neck + side * 12.0 + up * 2.0, _c(col_accent), 11.0)
		FD.capsule(self, neck + side * 6.0, neck + side * 9.0 - up * 24.0, _c(col_accent.darkened(0.15)), 8.0)
	if "chain" in acc:
		for i in 7:
			var a := PI * (0.15 + 0.7 * i / 6.0)
			FD.circle(self, neck + side * cos(a) * 11.0 - up * (sin(a) * 9.0 - 2.0), 2.0, _c(Color(1.0, 0.82, 0.3)))
	if "lanyard" in acc:
		var badge := neck - up * 26.0 + side * 3.0
		FD.line(self, neck - side * 8.0, badge, _c(col_accent), 2.5)
		FD.line(self, neck + side * 8.0, badge, _c(col_accent), 2.5)
		FD.rect(self, Rect2(badge - Vector2(6, 0), Vector2(12, 15)), _c(Color(0.96, 0.96, 0.96)))
		FD.rect(self, Rect2(badge - Vector2(6, 0), Vector2(12, 4)), _c(col_accent))
	if "camera" in acc:
		FD.line(self, neck + side * 12.0, neck - up * (TORSO * b_h * 0.85) - side * 14.0, _c(INK), 3.0)
	if "cable" in acc:
		var c := neck - side * 14.0 - up * 2.0
		for i in 3:
			FD.ellipse(self, c + Vector2(i * 2.0, i * 1.5), Vector2(11.0, 7.0), _c(Color(1.0, 0.55, 0.1) if i % 2 == 0 else Color(0.15, 0.15, 0.17)), 0.4)
	if "headphones" in acc:
		FD.line(self, neck - side * 15.0 + up * 6.0, neck + side * 15.0 + up * 6.0, _c(INK), 5.0)
		for sx in [-1.0, 1.0]:
			var cp: Vector2 = neck + side * (16.0 * sx) + up * 5.0
			FD.circle(self, cp, 9.0, _c(INK))
			FD.circle(self, cp, 6.0, _c(col_accent))
	if "camera" in acc:
		var cam := neck - up * (TORSO * b_h * 0.8) - side * 16.0
		FD.rect(self, Rect2(cam - Vector2(11, 8), Vector2(22, 16)), _c(INK))
		FD.rect(self, Rect2(cam - Vector2(9, 6), Vector2(18, 12)), _c(Color(0.22, 0.22, 0.25)))
		FD.circle(self, cam + Vector2(2, 0), 6.0, _c(INK))
		FD.circle(self, cam + Vector2(2, 0), 3.5, _c(Color(0.35, 0.55, 0.9)))


func _draw_prop(hand: Vector2) -> void:
	match prop:
		"coffee":
			FD.rect(self, Rect2(hand + Vector2(-9, -20), Vector2(18, 22)), _c(INK))
			FD.rect(self, Rect2(hand + Vector2(-7, -18), Vector2(14, 18)), _c(Color(0.97, 0.97, 0.95)))
			FD.rect(self, Rect2(hand + Vector2(-7, -14), Vector2(14, 5)), _c(col_accent))
			var tt := Time.get_ticks_msec() / 1000.0
			FD.line(self, hand + Vector2(-2, -24), hand + Vector2(-2 + sin(tt * 4.0) * 3.0, -34), Color(1, 1, 1, 0.5), 2.5)
		"clipboard":
			FD.rect(self, Rect2(hand + Vector2(-13, -30), Vector2(26, 34)), _c(INK))
			FD.rect(self, Rect2(hand + Vector2(-11, -28), Vector2(22, 30)), _c(Color(0.6, 0.42, 0.22)))
			FD.rect(self, Rect2(hand + Vector2(-8, -24), Vector2(16, 22)), _c(Color(0.97, 0.97, 0.97)))
			for i in 3:
				FD.line(self, hand + Vector2(-6, -19 + i * 6), hand + Vector2(6, -19 + i * 6), _c(Color(0.5, 0.5, 0.6)), 1.5)
		"tablet":
			FD.rect(self, Rect2(hand + Vector2(-15, -32), Vector2(30, 38)), _c(INK))
			FD.rect(self, Rect2(hand + Vector2(-12, -29), Vector2(24, 32)), _c(col_accent.darkened(0.2)))
			FD.rect(self, Rect2(hand + Vector2(-12, -29), Vector2(24, 10)), _c(Color(col_accent.lightened(0.5), 0.8)))
		"clapper":
			FD.rect(self, Rect2(hand + Vector2(-15, -26), Vector2(30, 24)), _c(INK))
			FD.rect(self, Rect2(hand + Vector2(-13, -16), Vector2(26, 13)), _c(Color(0.2, 0.2, 0.22)))
			for i in 4:
				FD.line(self, hand + Vector2(-13 + i * 7, -25), hand + Vector2(-9 + i * 7, -18), _c(Color(0.95, 0.95, 0.95)), 3.0)
		"mic":
			FD.capsule(self, hand + Vector2(0, 2), hand + Vector2(0, -22), _c(INK), 7.0)
			FD.circle(self, hand + Vector2(0, -26), 8.5, _c(INK))
			FD.circle(self, hand + Vector2(0, -26), 6.5, _c(Color(0.7, 0.72, 0.76)))
			FD.rect(self, Rect2(hand + Vector2(-3.5, -14), Vector2(7, 4)), _c(col_accent))


func _star(c: Vector2, r: float, col: Color) -> void:
	var shapes := []
	_star_shape(shapes, c, r, col)
	FD.polys(self, shapes)


func _star_shape(shapes: Array, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + i * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	shapes.append([pts, col])


func _icon_shapes(shapes: Array, c: Vector2, up: Vector2, side: Vector2) -> void:
	var col := _c(col_accent)
	var s := 1.0 * b_w
	match print_icon:
		"bolt":
			shapes.append([PackedVector2Array([c + up * 13.0 * s + side * 3.0, c - side * 6.0 * s, c + side * 1.0, c - up * 13.0 * s - side * 3.0, c + side * 6.0 * s + up * 1.0, c - side * 1.0 + up * 2.0]), col])
		"play":
			shapes.append([PackedVector2Array([c + up * 9.0 * s - side * 6.0 * s, c + side * 9.0 * s, c - up * 9.0 * s - side * 6.0 * s]), col])
		"heart":
			shapes.append([PackedVector2Array([c - side * 10.0 * s + up * 3.0, c - side * 5.0 * s + up * 8.0, c + up * 4.0, c + side * 5.0 * s + up * 8.0, c + side * 10.0 * s + up * 3.0, c - up * 9.0 * s]), col])
		"flame":
			shapes.append([PackedVector2Array([c + up * 14.0 * s + side * 2.0, c + side * 8.0 * s, c + side * 6.0 * s - up * 8.0, c - up * 10.0 * s, c - side * 6.0 * s - up * 8.0, c - side * 8.0 * s + up * 2.0, c - side * 2.0 + up * 6.0]), col])
			shapes.append([PackedVector2Array([c + up * 4.0 + side * 1.0, c + side * 4.0 - up * 3.0, c - up * 7.0, c - side * 4.0 - up * 3.0]), _c(Color(1, 0.9, 0.4))])
		"camera":
			shapes.append([PackedVector2Array([c - side * 11.0 * s - up * 7.0, c + side * 11.0 * s - up * 7.0, c + side * 11.0 * s + up * 7.0, c - side * 11.0 * s + up * 7.0]), col])
			shapes.append([PackedVector2Array([c - side * 4.0 + up * 7.0, c + side * 4.0 + up * 7.0, c + side * 3.0 + up * 11.0, c - side * 3.0 + up * 11.0]), col])
		"code", "film", "star":
			if print_icon == "star":
				_star_shape(shapes, c, 12.0 * s, col)
			elif print_icon == "film":
				shapes.append([PackedVector2Array([c - side * 12.0 * s - up * 8.0, c + side * 12.0 * s - up * 8.0, c + side * 12.0 * s + up * 8.0, c - side * 12.0 * s + up * 8.0]), col])
			else:
				shapes.append([PackedVector2Array([c - side * 3.0 + up * 7.0, c - side * 11.0 * s, c - side * 3.0 - up * 7.0, c - side * 6.0]), col])
				shapes.append([PackedVector2Array([c + side * 3.0 + up * 7.0, c + side * 6.0, c + side * 3.0 - up * 7.0, c + side * 11.0 * s]), col])



# ------------------------------------------------------------------ Online (Host schreibt, Client liest)

func net_write(b: StreamPeerBuffer) -> void:
	b.put_u8(slot)
	b.put_16(clampi(int(position.x * 2.0), -32000, 32000))
	b.put_16(clampi(int(position.y * 2.0), -32000, 32000))
	b.put_16(clampi(int(z * 2.0), -32000, 32000))
	var fl := 0
	if facing > 0: fl |= 1
	if vanished: fl |= 2
	if invuln > 0.0: fl |= 4
	if flash_t > 0.0: fl |= 8
	if buff_t > 0.0: fl |= 16
	if ghost_t > 0.0: fl |= 32
	if dying: fl |= 64
	if visible: fl |= 128
	b.put_u8(fl)
	b.put_u8(state)
	var aura := 0
	if state == S.ATTACK:
		var tp: String = attack.get("type", "")
		if tp == "spin" and st > attack.get("a0", 0.0) and st < attack.get("a1", 0.0): aura = 1
		elif tp == "counter" and countering: aura = 2
		elif tp == "reflect" and reflecting: aura = 3
		elif tp == "super" and st < attack.get("a0", 0.0): aura = 4
		elif tp == "beam" and st >= attack.get("a0", 0.0) and st <= attack.get("a1", 0.0): aura = 5
	b.put_u8(aura)
	b.put_u16(clampi(int(st * 1000.0), 0, 65535))
	b.put_u8(clampi(int(size_scale * 50.0), 0, 255))
	b.put_u16(clampi(int(maxf(hp, 0.0) * 10.0), 0, 65535))
	b.put_u16(clampi(int(max_hp * 10.0), 0, 65535))
	b.put_u8(clampi(int(meter), 0, 100))
	b.put_u16(clampi(int(pct * 10.0), 0, 65535))
	for k in POSE_KEYS:
		b.put_16(clampi(int(float(pose.get(k, 0.0)) * 8.0), -32000, 32000))
	var hk := 0
	if held_item and is_instance_valid(held_item):
		hk = 1 + held_item.KINDS.keys().find(held_item.kind)
	b.put_u8(hk)
	b.put_u8(clampi(stats.kos, 0, 255))
	b.put_u8(clampi(stats.falls, 0, 255))
	b.put_u16(clampi(int(stats.dmg), 0, 65535))


func net_read(b: StreamPeerBuffer) -> void:
	var nx := b.get_16() / 2.0
	var ny := b.get_16() / 2.0
	net_z = b.get_16() / 2.0
	net_pos = Vector2(nx, ny)
	var fl := b.get_u8()
	facing = 1 if fl & 1 else -1
	vanished = (fl & 2) != 0
	invuln = 0.2 if fl & 4 else 0.0
	if fl & 8: flash_t = 0.1
	buff_t = 0.2 if fl & 16 else 0.0
	net_ghost = (fl & 32) != 0
	dying = (fl & 64) != 0
	visible = (fl & 128) != 0
	var ns := b.get_u8()
	var aura := b.get_u8()
	var nst := b.get_u16() / 1000.0
	if ns != state or absf(nst - st) > 0.15:
		state = ns
		st = nst
	size_scale = b.get_u8() / 50.0
	hp = b.get_u16() / 10.0
	max_hp = maxf(b.get_u16() / 10.0, 1.0)
	meter = b.get_u8()
	pct = b.get_u16() / 10.0
	for k in POSE_KEYS:
		net_pose[k] = b.get_16() / 8.0
	countering = aura == 2
	reflecting = aura == 3
	match aura:
		1: attack = {"type": "spin", "a0": -1.0, "a1": 999.0}
		2: attack = {"type": "counter", "a0": -1.0, "a1": 999.0}
		3: attack = {"type": "reflect", "a0": -1.0, "a1": 999.0}
		4: attack = {"type": "super", "a0": 999.0, "a1": 999.0}
		5: attack = {"type": "beam", "a0": -1.0, "a1": 999.0}
		_: attack = {}
	var hk := b.get_u8()
	if hk == 0:
		held_item = null
	else:
		var kind: String = load("res://scripts/item.gd").KINDS.keys()[hk - 1]
		if not _held_dummies.has(kind):
			var it = load("res://scripts/item.gd").new()
			it.setup(kind)
			_held_dummies[kind] = it
		held_item = _held_dummies[kind]
	stats.kos = b.get_u8()
	stats.falls = b.get_u8()
	stats.dmg = b.get_u16()
	if pose.is_empty():
		pose = net_pose.duplicate()


func _puppet_update(delta: float) -> void:
	if net_pos.distance_to(position) > 260.0:
		position = net_pos
	else:
		position = position.lerp(net_pos, 1.0 - exp(-delta * 24.0))
	z = lerpf(z, net_z, 1.0 - exp(-delta * 24.0)) if absf(net_z - z) < 260.0 else net_z
	var k := 1.0 - exp(-delta * 30.0)
	for key in net_pose:
		pose[key] = lerpf(pose.get(key, net_pose[key]), net_pose[key], k)
	st += delta
	flash_t = maxf(0.0, flash_t - delta)
	hp_shown = move_toward(hp_shown, hp, delta * 60.0)
	if net_ghost:
		ghost_t = 0.1
	_update_ghosts(delta)
	_update_modulate()
	queue_redraw()


func _exit_tree() -> void:
	for k in _held_dummies:
		_held_dummies[k].free()
	_held_dummies.clear()
