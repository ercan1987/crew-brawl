extends RefCounted
## Smash-CPU: drückt dieselben Tasten wie ein Mensch.
## Kann zurück auf die Bühne (Doppelsprung, Rückkehr-Attacke, Kante), Kanten-Optionen, Abstand halten,
## passende Angriffe je nach Position (Tilts, Smashes, Luftangriffe, Würfe), Schild/Ausweichen, DI und Tech.

const S := Fighter.S

var level := 3
var react := 0.22
var shield_chance := 0.35
var tech_chance := 0.5
var di_quality := 0.6
var aggression := 1.0
var recover_skill := 0.9
var dummy := ""              # Training: "", "stand", "block"
var target = null
var retarget := 0.0
var decide := 0.0
var plan: Array = []         # [{"move": Vector2, "press": String, "hold": Array, "dur": float}]
var plan_t := 0.0
var hold_shield := 0.0
var ledge_wait := -1.0
var getup_wait := -1.0
var recover_fail := false
var mob := false
var stage = null


func setup(lvl: int) -> void:
	level = clampi(lvl, 1, 5)
	react = [0.42, 0.3, 0.2, 0.13, 0.08][level - 1]
	shield_chance = [0.05, 0.18, 0.38, 0.55, 0.7][level - 1]
	tech_chance = [0.0, 0.2, 0.45, 0.7, 0.9][level - 1]
	di_quality = [0.0, 0.3, 0.6, 0.85, 1.0][level - 1]
	aggression = [0.55, 0.75, 1.0, 1.2, 1.4][level - 1]
	recover_skill = [0.6, 0.8, 0.92, 0.98, 1.0][level - 1]


## Überlebens-DI: nach oben und zur Bühnenmitte
func di_for(f) -> Vector2:
	if randf() > di_quality:
		return Vector2.ZERO
	var st = f.world.stage
	var toward := signf(st.cx - f.position.x)
	var v: Vector2 = f.kbv
	if absf(v.x) > absf(v.y):
		return Vector2(toward * 0.5, -0.85)
	return Vector2(toward, 0.0)


func think(f, delta: float) -> void:
	var c = f.ctrl
	c.cpu_held.clear()
	c.cpu_move = Vector2.ZERO
	stage = f.world.stage
	if dummy == "stand":
		return
	if dummy == "block":
		if f.shield_hp > 14.0:
			c.cpu_held["B"] = true
		return
	decide -= delta
	retarget -= delta
	hold_shield -= delta
	var w = f.world
	if retarget <= 0.0 or target == null or not is_instance_valid(target) or not target.alive() or not target.visible:
		target = w.pick_target(f)
		retarget = randf_range(1.0, 2.5)
	match f.state:
		S.LEDGE:
			_ledge(f, c, delta)
			return
		S.LYING:
			if getup_wait < 0.0:
				getup_wait = randf_range(0.05, 0.5)
			getup_wait -= delta
			if getup_wait <= 0.0:
				getup_wait = -1.0
				var r := randf()
				if r < 0.35:
					c.cpu_press("J")
				elif r < 0.75:
					c.cpu_move = Vector2(1 if randf() < 0.5 else -1, 0)
				else:
					c.cpu_press("P")
			return
		S.GRABBED:
			if randf() < 0.12 * level:
				c.cpu_press(["P", "J", "S"][randi() % 3])
			return
		S.GRABBING:
			_choose_throw(f)
			return
		S.KNOCKDOWN:
			# Tech kurz vor dem Aufprall
			if f.hitstun < 0.5 and f.z - stage.surface_under(f.position.x, f.z) < 120.0 and (f.vz + f.kbv.y) < 0.0 and randf() < tech_chance:
				c.cpu_held["B"] = true
				if randf() < 0.5:
					c.cpu_move = Vector2(randf_range(-1, 1), 0)
			if f.hitstun <= 0.0 and f.offstage():
				_recover(f, c)
			return
		S.HURT, S.STUN, S.DODGE, S.LAND, S.JSQUAT, S.GETUP, S.BLOCKSTUN:
			if f.state == S.BLOCKSTUN:
				c.cpu_held["B"] = true
			return
	if f.revive_t > 0.0:
		if randf() < 0.02 + level * 0.01:
			c.cpu_move = Vector2(signf(randf() - 0.5), 0)
		return
	# Rückkehr auf die Bühne hat Vorrang
	if f.offstage():
		plan.clear()
		_recover(f, c)
		return
	# geplante Folge (Short Hop + Luftangriff usw.)
	if plan.size() > 0:
		_run_plan(f, c, delta)
		return
	if hold_shield > 0.0 and f.state in [S.BLOCK, S.IDLE, S.WALK, S.CROUCH]:
		c.cpu_held["B"] = true
		if hold_shield < 0.06:
			_oos(f, c)
		return
	if target == null or not is_instance_valid(target):
		_wander(f, c)
		return
	var dx: float = target.position.x - f.position.x
	var dz: float = target.z - f.z
	var dist := absf(dx)
	var s: float = f.size_scale
	# Party-Ziel
	var goal = w.party_goal(f)
	if f.state == S.AIR:
		_air_brain(f, c, dx, dz)
		return
	if decide > 0.0:
		_move_toward(f, c, target.position.x - signf(dx) * 90.0 * s, dx)
		if goal != null:
			_move_toward(f, c, goal.x, goal.x - f.position.x)
		return
	decide = react * randf_range(0.7, 1.3)
	# Gefahr: Angriff des Gegners oder Projektil
	var threat = w.threat_near(f, 190.0)
	if threat and f.on_floor and randf() < shield_chance:
		var r := randf()
		if r < 0.6:
			hold_shield = randf_range(0.2, 0.45)
			c.cpu_held["B"] = true
		elif r < 0.8:
			c.cpu_held["B"] = true
			c.cpu_move = Vector2(0, 1)
		else:
			plan = [{"move": Vector2(-signf(dx), 0), "press": "J", "hold": ["J"], "dur": 0.12}]
		return
	# Final Smash
	if f.meter >= 100.0 and dist < 500.0 and randf() < 0.5:
		c.cpu_held["B"] = true
		c.cpu_press("S")
		return
	# Gegner ist neben der Bühne: Kante bewachen
	if target.offstage() and level >= 2:
		_edgeguard(f, c, dx, dz)
		return
	if goal != null and randf() < 0.65:
		_move_toward(f, c, goal.x, goal.x - f.position.x)
		if absf(goal.x - f.position.x) < 30.0 and dist < 140.0:
			_ground_attack(f, c, dx, dz, dist)
		return
	# Gegner auf einer Plattform darüber: hochspringen
	if dz > 200.0 and dist < 260.0 and f.on_floor and randf() < 0.6:
		var ax := signf(dx)
		plan = [{"move": Vector2(ax * 0.5, 0), "press": "J", "hold": ["J"], "dur": 0.12}, {"move": Vector2(ax * 0.6, 0), "press": "", "hold": [], "dur": 0.25}]
		return
	# Gegner darunter auf tieferer Ebene: durchfallen
	if dz < -150.0 and f.plat >= 0 and dist < 300.0 and randf() < 0.5:
		plan = [{"move": Vector2(0, 1), "press": "", "hold": [], "dur": 0.05}, {"move": Vector2(0, 0), "press": "", "hold": [], "dur": 0.08}]
		return
	if dist < 135.0 * s and absf(dz) < 260.0:
		if randf() < 0.85 * aggression:
			_ground_attack(f, c, dx, dz, dist)
		return
	if dist < 280.0 * s and absf(dz) < 120.0 and randf() < 0.45 * aggression:
		var r2 := randf()
		if r2 < 0.45:
			# Short Hop + Luftangriff
			var ax := signf(dx)
			plan = [{"move": Vector2(ax, 0), "press": "J", "hold": [], "dur": 0.08}, {"move": Vector2(ax, 0), "press": "", "hold": [], "dur": 0.1},
				{"move": Vector2(ax * 0.6, 0), "press": "P", "hold": [], "dur": 0.4}]
			return
		elif r2 < 0.7 and f.running:
			c.cpu_move = Vector2(signf(dx), 0)
			c.cpu_press("P")
			return
	if dist > 260.0 and dist < 700.0 and randf() < 0.25 * aggression:
		var sp: Dictionary = f.data.get("specials", {})
		var nt: String = sp.get("n", {}).get("type", "")
		if nt in ["projectile", "wave", "beam"] and absf(dz) < 100.0:
			f.facing = 1 if dx > 0.0 else -1
			c.cpu_press("S")
			return
	_move_toward(f, c, target.position.x - signf(dx) * 95.0 * s, dx)


func _move_toward(f, c, x: float, dx_target: float) -> void:
	var to: float = x - f.position.x
	if absf(to) < 14.0:
		c.cpu_move.x = 0.0
		return
	var dirx := signf(to)
	# nicht von der Bühne laufen
	if f.on_floor and f.plat == -1:
		var edge: float = stage.stage_r if dirx > 0.0 else stage.stage_l
		if absf(edge - f.position.x) < 70.0 and (edge - f.position.x) * dirx > 0.0:
			c.cpu_move.x = 0.0
			return
	c.cpu_move.x = dirx


func _ground_attack(f, c, dx: float, dz: float, dist: float) -> void:
	var tp = target
	var face := 1 if dx > 0.0 else -1
	var kill: bool = tp.pct > 95.0 + tp.wgt * 0.2
	var vulnerable: bool = tp.state in [S.LAND, S.LYING, S.GETUP, S.STUN] or (tp.state == S.ATTACK and tp.st > float(tp.attack.get("a1", 0.0)))
	var r := randf()
	# Gegner schwebt darüber
	if dz > 110.0:
		if dz < 260.0 and dist < 110.0:
			c.cpu_move = Vector2(0, -1)
			if kill and r < 0.5:
				c.cpu_press("K")
			else:
				c.cpu_press("P")
		elif dist < 160.0:
			plan = [{"move": Vector2(face * 0.3, 0), "press": "J", "hold": ["J"], "dur": 0.12}, {"move": Vector2(face * 0.3, -1), "press": "P", "hold": [], "dur": 0.4}]
		return
	f.facing = face
	if tp.state == S.BLOCK and r < 0.7:
		c.cpu_press("G")
		return
	if (kill or vulnerable) and r < 0.6:
		var rr := randf()
		if rr < 0.55:
			c.cpu_move = Vector2(face, 0)
		elif rr < 0.8:
			c.cpu_move = Vector2(0, 1)
		else:
			c.cpu_move = Vector2(0, -1)
		c.cpu_press("K")
		return
	if r < 0.3:
		c.cpu_press("P")
		plan = [{"move": Vector2.ZERO, "press": "", "hold": [], "dur": 0.12}, {"move": Vector2.ZERO, "press": "P", "hold": [], "dur": 0.12}, {"move": Vector2.ZERO, "press": "P", "hold": [], "dur": 0.3}]
	elif r < 0.52:
		c.cpu_move = Vector2(face, 0)
		c.cpu_press("P")
	elif r < 0.68:
		c.cpu_move = Vector2(0, 1)
		c.cpu_press("P")
	elif r < 0.82:
		c.cpu_press("G")
	elif r < 0.9:
		c.cpu_move = Vector2(0, -1)
		c.cpu_press("P")
	else:
		var sp: Dictionary = f.data.get("specials", {})
		c.cpu_move = Vector2(face, 0) if randf() < 0.5 else Vector2(0, 1)
		if sp.has("f") or sp.has("b"):
			c.cpu_press("S")


func _air_brain(f, c, dx: float, dz: float) -> void:
	var face := signf(dx)
	c.cpu_move.x = face * 0.7
	if f.state != S.AIR:
		return
	var dist := absf(dx)
	if dist < 150.0 and absf(dz) < 170.0 and randf() < 0.25 * aggression:
		var rel: float = dx * f.facing
		if dz > 80.0:
			c.cpu_move = Vector2(0, -1)
		elif dz < -80.0:
			c.cpu_move = Vector2(0, 1)
		elif rel < -20.0:
			c.cpu_move = Vector2(-f.facing, 0)
		elif rel > 40.0:
			c.cpu_move = Vector2(f.facing, 0)
		else:
			c.cpu_move = Vector2.ZERO
		c.cpu_press("P")
		return
	# schneller runter, wenn der Gegner unten wartet
	if f.vz < 100.0 and dz < -150.0 and level >= 3 and randf() < 0.08:
		c.cpu_move = Vector2(face * 0.5, 1)


func _edgeguard(f, c, dx: float, dz: float) -> void:
	var side := -1.0 if target.position.x < stage.cx else 1.0
	var edge: float = stage.stage_l if side < 0.0 else stage.stage_r
	var spot := edge - side * 120.0
	var dist := absf(dx)
	if dist < 170.0 and dz > -180.0 and dz < 160.0:
		f.facing = 1 if dx > 0.0 else -1
		var r := randf()
		if r < 0.4:
			c.cpu_move = Vector2(0, 1)
			c.cpu_press("K")
		elif r < 0.7:
			c.cpu_move = Vector2(f.facing, 0)
			c.cpu_press("P")
		else:
			c.cpu_move = Vector2(f.facing, 0)
			c.cpu_press("K")
		return
	# mutig hinterherspringen (nur starke CPUs)
	if level >= 4 and target.z > -120.0 and dist < 380.0 and f.jumps_left > 0 and randf() < 0.04:
		var ax := signf(dx)
		plan = [{"move": Vector2(ax, 0), "press": "J", "hold": ["J"], "dur": 0.12}, {"move": Vector2(ax, 0), "press": "", "hold": [], "dur": 0.15},
			{"move": Vector2(-f.facing if ax == f.facing else f.facing, 0), "press": "P", "hold": [], "dur": 0.3}]
		return
	_move_toward(f, c, spot, dx)


func _recover(f, c) -> void:
	var st = stage
	var toward := signf(st.cx - f.position.x)
	var edge: float = st.stage_l if f.position.x < st.cx else st.stage_r
	var far: float = absf(f.position.x - edge)
	var inside: bool = f.position.x > st.stage_l and f.position.x < st.stage_r
	c.cpu_move = Vector2(toward, 0)
	if f.helpless or f.state != S.AIR and f.state != S.KNOCKDOWN:
		return
	if randf() > recover_skill * 0.98 + 0.02 and randf() < 0.05:
		return
	if f.jumps_left > 0 and f.vz < 150.0 and (f.z < -40.0 or far > 420.0):
		c.cpu_press("J")
		return
	if f.jumps_left == 0 and f.vz < 250.0:
		if inside and f.z < -40.0:
			# unter der Bühne: erst zur Seite
			return
		if far < 560.0 and f.z > -760.0 and (f.z < -80.0 or far > 260.0):
			c.cpu_move = Vector2(toward * 0.5, -1)
			c.cpu_press("S")
			return
		if far >= 560.0 and not f.side_b_used and f.z > -260.0:
			var sp: Dictionary = f.data.get("specials", {})
			if sp.get("f", {}).get("type", "") in ["rush", "teleport", "spin"]:
				f.facing = int(toward)
				c.cpu_move = Vector2(toward, 0)
				c.cpu_press("S")
				return
		if not f.airdodge_used and far > 300.0 and f.z > -300.0 and randf() < 0.2:
			c.cpu_move = Vector2(toward, -0.6)
			c.cpu_press("B")
			return
		if f.z < -500.0:
			c.cpu_move = Vector2(toward * 0.5, -1)
			c.cpu_press("S")


func _ledge(f, c, delta: float) -> void:
	if ledge_wait < 0.0:
		ledge_wait = randf_range(0.15, 0.2 + react * 3.0)
	ledge_wait -= delta
	if ledge_wait > 0.0:
		return
	ledge_wait = -1.0
	var toward := -float(f.ledge_side)
	var r := randf()
	if r < 0.5:
		c.cpu_move = Vector2(toward, 0)
	elif r < 0.72:
		c.cpu_press("J")
	elif r < 0.87:
		c.cpu_press("B")
	else:
		c.cpu_press("P")


func _choose_throw(f) -> void:
	if f.attack.has("throw_dir"):
		return
	var tp = f.grab_target
	if tp == null or not is_instance_valid(tp):
		return
	var st = stage
	var to_edge_r: float = st.stage_r - f.position.x
	var to_edge_l: float = f.position.x - st.stage_l
	var td := "d"
	if tp.pct > 90.0:
		var closer_r := to_edge_r < to_edge_l
		if (closer_r and f.facing > 0) or (not closer_r and f.facing < 0):
			td = "f"
		else:
			td = "b"
		if randf() < 0.25:
			td = "u"
	else:
		td = ["d", "u", "f", "b"][randi() % 4] if randf() < 0.5 else "d"
	f.attack["throw_dir"] = td


func _oos(f, c) -> void:
	if target == null or not is_instance_valid(target):
		return
	var dist := absf(target.position.x - f.position.x)
	var r := randf()
	if dist < 110.0 and r < 0.5:
		c.cpu_press("G")
	elif dist < 130.0 and r < 0.75:
		c.cpu_move = Vector2(0, -1)
		c.cpu_press("S")
	elif r < 0.9:
		c.cpu_move = Vector2(-signf(target.position.x - f.position.x), 0)


func _run_plan(f, c, delta: float) -> void:
	var step: Dictionary = plan[0]
	if not step.get("started", false):
		step["started"] = true
		plan_t = float(step.dur)
		if step.press != "":
			c.cpu_press(step.press)
	c.cpu_move = step.move
	for h in step.hold:
		c.cpu_held[h] = true
	plan_t -= delta
	if plan_t <= 0.0:
		plan.pop_front()


func _wander(f, c) -> void:
	_move_toward(f, c, stage.cx + sin(Time.get_ticks_msec() / 1500.0 + f.slot) * 300.0, 0.0)
