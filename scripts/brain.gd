extends RefCounted
## CPU-Gegner: drückt dieselben "Tasten" wie ein Mensch (über das Controls-Objekt).

var level := 3
var react := 0.25
var block_chance := 0.35
var aggression := 1.0
var target = null
var retarget := 0.0
var decide := 0.0
var queue: Array = []        # [{"b": Taste, "dir": -1/0/1 relativ, "wait": s}]
var queue_wait := 0.0
var hold_block := 0.0
var spacing := 75.0
var dummy := ""              # Training: "", "stand", "block"
var wander := Vector2.ZERO
var wander_t := 0.0
var mob := false             # Straßen-Modus: einfachere Gegner


func setup(lvl: int) -> void:
	level = clampi(lvl, 1, 5)
	react = [0.5, 0.36, 0.25, 0.16, 0.1][level - 1]
	block_chance = [0.04, 0.15, 0.32, 0.5, 0.7][level - 1]
	aggression = [0.55, 0.75, 1.0, 1.2, 1.4][level - 1]
	spacing = randf_range(68.0, 82.0)


func think(f, delta: float) -> void:
	var c = f.ctrl
	c.cpu_held.clear()
	c.cpu_move = Vector2.ZERO
	if dummy == "stand":
		return
	if dummy == "block":
		c.cpu_held["B"] = true
		return
	decide -= delta
	retarget -= delta
	hold_block -= delta
	var w = f.world
	if retarget <= 0.0 or target == null or not is_instance_valid(target) or not target.alive():
		target = w.pick_target(f)
		retarget = randf_range(0.8, 2.0)
	match f.state:
		Fighter.S.LYING:
			if randf() < 0.3: c.cpu_press("P")
			return
		Fighter.S.GRABBED:
			if randf() < 0.05 * level: c.cpu_press("G")
			return
	if hold_block > 0.0:
		c.cpu_held["B"] = true
		return
	# Abarbeiten einer geplanten Tastenfolge (Combos)
	if queue.size() > 0:
		queue_wait -= delta
		if queue_wait <= 0.0:
			var step: Dictionary = queue.pop_front()
			var dy: int = step.get("dy", 0)
			if step.dir != 0 or dy != 0:
				c.cpu_move = Vector2(f.facing * step.dir, dy)
			else:
				c.cpu_move = Vector2.ZERO
			c.cpu_press(step.b)
			queue_wait = step.wait
		return
	if target == null or not is_instance_valid(target):
		if w.scroller:
			c.cpu_move = Vector2(1, 0)
		else:
			_wander(f, delta)
		return
	var dx: float = target.position.x - f.position.x
	var dy: float = target.position.y - f.position.y
	var dist := absf(dx)
	# Gefahr erkennen: Gegner holt aus / Projektil
	if decide <= 0.0:
		decide = react * randf_range(0.7, 1.3)
		var threat = w.threat_near(f, 170.0)
		if threat and f.state in [Fighter.S.IDLE, Fighter.S.WALK] and randf() < block_chance:
			if level >= 4 and randf() < 0.35:
				c.cpu_held["B"] = true
				c.cpu_move = Vector2(0, -1 if randf() < 0.5 else 1)
				hold_block = 0.05
			else:
				hold_block = randf_range(0.25, 0.5)
			return
		# Item aufheben, wenn in der Nähe und frei
		if f.held_item == null and randf() < 0.4:
			var it = w.item_near(f, 260.0)
			if it:
				_go(f, it.position, 0.0)
				if f.position.distance_to(it.position) < 50.0:
					c.cpu_press("P")
				return
		if f.meter >= 100.0 and w.count_opponents_near(f, 450.0) >= 1 and randf() < 0.5:
			c.cpu_held["B"] = true
			c.cpu_press("S")
			return
		# Jonglieren
		if target.state == Fighter.S.KNOCKDOWN and target.z > 40.0 and dist < 130.0 and absf(dy) < 40.0 and level >= 3:
			queue = [{"b": "P", "dir": 0, "dy": -1, "wait": 0.3}, {"b": "J", "dir": 0, "wait": 0.12}, {"b": "P", "dir": 0, "dy": -1, "wait": 0.35}]
			return
		if dist < 115.0 * f.size_scale and absf(dy) < 30.0:
			if randf() < 0.75 * aggression:
				_pick_combo(f)
			return
		if dist < 520.0 and randf() < 0.22 * aggression and not mob:
			if _try_ranged_special(f, dist):
				return
	# Party-Ziel (Zone, Münzen, vor der Bombe fliehen)
	var goal = w.party_goal(f)
	if goal != null:
		_go(f, goal, 14.0)
		return
	# Bewegen
	if target.is_down() and dist < 200.0:
		# Abstand halten, bis der Gegner aufsteht
		_go(f, target.position + Vector2(-signf(dx) * 160.0, 0), 20.0)
	else:
		var want: Vector2 = target.position + Vector2(-signf(dx) * spacing * f.size_scale, 0)
		_go(f, want, 10.0)
		if dist > 380.0 and level >= 2:
			c.cpu_move.x = signf(dx)
			if randf() < 0.02:
				c.cpu_press("J")


func _go(f, p: Vector2, tol: float) -> void:
	var to: Vector2 = p - f.position
	var m := Vector2.ZERO
	if absf(to.x) > tol:
		m.x = signf(to.x) * clampf(absf(to.x) / 60.0, 0.3, 1.0)
	if absf(to.y) > 8.0:
		m.y = signf(to.y) * clampf(absf(to.y) / 40.0, 0.3, 1.0)
	f.ctrl.cpu_move = m


func _wander(f, delta: float) -> void:
	wander_t -= delta
	if wander_t <= 0.0:
		wander_t = randf_range(0.6, 1.5)
		wander = Vector2(randf_range(-1, 1), randf_range(-0.6, 0.6))
	f.ctrl.cpu_move = wander * 0.5


func _pick_combo(f) -> void:
	## Abwechslungsreiche Smash-Angriffe: Jabs, Tilts, Smashes, Luftangriffe, Specials, Würfe
	var r := randf()
	var sp: Dictionary = f.data.get("specials", {})
	var above: bool = target.z > 50.0
	var crowd: bool = f.world.count_opponents_near(f, 140.0) >= 2
	if target.state == Fighter.S.BLOCK and randf() < 0.5 + level * 0.08:
		var tdy: int = [-1, 0, 0, 1][randi() % 4]
		queue = [{"b": "G", "dir": 0, "wait": 0.3}, {"b": "P", "dir": 0 if tdy != 0 else 1, "dy": tdy, "wait": 0.3}]
	elif above:
		queue = [{"b": "P" if randf() < 0.6 else "K", "dir": 0, "dy": -1, "wait": 0.4}]
	elif crowd and randf() < 0.5:
		queue = [{"b": "K", "dir": 0, "dy": 1, "wait": 0.5}]
	elif r < 0.22:
		queue = [{"b": "P", "dir": 0, "wait": 0.1}, {"b": "P", "dir": 0, "wait": 0.1}, {"b": "P", "dir": 0, "wait": 0.32}]
	elif r < 0.36:
		queue = [{"b": "P", "dir": 0, "wait": 0.1}, {"b": "P", "dir": 1, "wait": 0.32}]
	elif r < 0.46:
		queue = [{"b": "P", "dir": 0, "dy": 1, "wait": 0.25}, {"b": "P", "dir": 1, "wait": 0.32}]
	elif r < 0.56:
		queue = [{"b": "P", "dir": 0, "dy": -1, "wait": 0.3}, {"b": "J", "dir": 0, "wait": 0.15}, {"b": "P", "dir": 0, "dy": -1, "wait": 0.4}]
	elif r < 0.68:
		queue = [{"b": "K", "dir": 0, "wait": 0.55}]
	elif r < 0.74:
		queue = [{"b": "K", "dir": 0, "dy": -1, "wait": 0.55}]
	elif r < 0.82:
		queue = [{"b": "J", "dir": 1, "wait": 0.18}, {"b": "P", "dir": 1, "wait": 0.45}]
	else:
		var slots := ["n", "f", "u", "b"]
		var sl: String = slots[randi() % 4]
		if sp.has(sl) or sl == "u":
			queue = [{"b": "S", "dir": 1 if sl == "f" else 0, "dy": -1 if sl == "u" else (1 if sl == "b" else 0), "wait": 0.6}]
		else:
			queue = [{"b": "P", "dir": 0, "wait": 0.2}]
	if level <= 2 and queue.size() > 2:
		queue.resize(2)


func _try_ranged_special(f, dist: float) -> bool:
	var sp: Dictionary = f.data.get("specials", {})
	for s in ["n", "f", "b"]:
		if not sp.has(s):
			continue
		var t: String = sp[s].get("type", "")
		var ok := false
		if t in ["projectile", "wave", "beam", "pull"] and dist > 160.0:
			ok = true
		elif t in ["rush", "teleport", "cmdgrab"] and dist > 140.0 and dist < 420.0:
			ok = true
		if ok and f.cooldowns.get(s, 0.0) <= 0.0:
			queue = [{"b": "S", "dir": 1 if s == "f" else 0, "dy": 1 if s == "b" else 0, "wait": 0.5}]
			return true
	return false
