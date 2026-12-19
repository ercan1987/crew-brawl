extends Node2D
## Party-Modi: King of the Hill (koth), Heiße Kartoffel (potato), Münzjagd (coins), Chef-Kampf (boss).
## Liegt in Weltkoordinaten unter den Kämpfern (Zone, Münzen); ein Kind-Knoten zeichnet über ihnen (Bombe).

const S := Fighter.S
const KOTH_WIN := 45.0
const ZONE_R := Vector2(170.0, 52.0)

var arena = null
var mode := ""
var t := 0.0
var top: Node2D

# King of the Hill
var zone := Vector2(1000, 560)
var zone_to := Vector2(1000, 560)
var zone_t := 18.0
var contested := false
var points := {}          # fighter -> Punkte

# Münzjagd
var coins: Array = []     # {p, z, vz, v, big, life}
var purse := {}           # fighter -> Münzen

# Heiße Kartoffel
var holder = null
var bomb_t := 15.0
var bomb_wait := 2.5


func setup(a, m: String) -> void:
	arena = a
	mode = m
	zone = Vector2(a.aw * 0.5, 600.0 if a.smash else 565.0)
	zone_to = zone
	top = Node2D.new()
	top.z_index = 45
	top.draw.connect(_draw_top)
	add_child(top)


func score(f) -> float:
	match mode:
		"koth":
			return points.get(f, 0.0)
		"coins":
			return purse.get(f, 0)
	return 0.0


## Text für das Spieler-Panel im HUD ("" = Standardanzeige)
func panel_text(f) -> String:
	match mode:
		"koth":
			return "%d / %d" % [int(points.get(f, 0.0)), int(KOTH_WIN)]
		"coins":
			return "%d Münzen" % int(purse.get(f, 0))
	return ""


func uses_stocks() -> bool:
	return mode in ["potato", "boss"]


# ------------------------------------------------------------------ Ablauf (nur Host/offline)

func update(delta: float) -> void:
	match mode:
		"koth":
			_update_koth(delta)
		"coins":
			_update_coins(delta)
		"potato":
			_update_potato(delta)


func _alive(f) -> bool:
	return is_instance_valid(f) and f.visible and not f.dying and not arena.pinfo(f).get("out", false) and not arena.pinfo(f).get("mob", false)


func _update_koth(delta: float) -> void:
	zone_t -= delta
	if zone_t <= 0.0:
		zone_t = 18.0
		zone_to = Vector2(randf_range(320.0, arena.aw - 320.0), randf_range(500.0, 640.0))
		if arena.smash:
			zone_to = Vector2(randf_range(arena.stage.stage_l + 220.0, arena.stage.stage_r - 220.0), 600.0)
		if arena.open_edges:
			zone_to.x = clampf(zone_to.x, arena.edge_l + 260.0, arena.edge_r - 260.0)
		arena.hud.message("ZONE WANDERT!", "", 0.9)
		Game.play_sfx("whoosh", -4.0, 0.8)
	zone = zone.move_toward(zone_to, 160.0 * delta)
	var inside := []
	var teams := {}
	for f in arena.fighters:
		if not _alive(f) or f.z > 90.0:
			continue
		var d: Vector2 = (f.position - zone) / ZONE_R
		if d.length() < 1.0:
			inside.append(f)
			teams[f.team] = true
	contested = teams.size() > 1
	if teams.size() == 1:
		for f in inside:
			points[f] = points.get(f, 0.0) + delta
			if points[f] >= KOTH_WIN and arena.phase == "fight":
				arena._finish("SIEG!")
				return


func _update_coins(delta: float) -> void:
	for c in coins:
		c.life -= delta
		var gz := 0.0
		if arena.smash:
			gz = arena.stage.surface_under(c.p.x, c.z)
			if gz < -9000.0:
				gz = -2000.0
				if c.z < -700.0:
					c.life = -1.0
		if c.z > gz or c.vz > 0.0:
			c.vz -= 1800.0 * delta
			c.z += c.vz * delta
			c.p += c.v * delta
			if c.z <= gz:
				c.z = gz
				if absf(c.vz) > 180.0:
					c.vz = -c.vz * 0.4
				else:
					c.vz = 0.0
				c.v *= 0.6
		if arena.smash:
			c.p.y = 600.0
		else:
			c.p = arena.clamp_item(c.p)
		if c.z < 70.0 or arena.smash:
			for f in arena.fighters:
				if _alive(f) and absf(f.position.x - c.p.x) < 48.0 and absf(f.position.y - c.p.y) < 34.0 and (not arena.smash or absf(f.z + 40.0 - c.z) < 90.0):
					purse[f] = purse.get(f, 0) + (5 if c.big else 1)
					c.life = -1.0
					Game.play_sfx("coin", -9.0, 1.0 if not c.big else 0.8)
					break
	coins = coins.filter(func(c): return c.life > 0.0)


func spill(pos: Vector2, n: int, z0 := 0.0) -> void:
	for i in n:
		if coins.size() >= 60:
			return
		coins.append({"p": pos + Vector2(randf_range(-10, 10), 0.0 if arena.smash else randf_range(-6, 6)), "z": 60.0 + z0, "vz": randf_range(500.0, 800.0),
			"v": Vector2(randf_range(-260, 260), randf_range(-90, 90)), "big": randf() < 0.08, "life": 12.0})


func _update_potato(delta: float) -> void:
	if holder == null or not _alive(holder):
		holder = null
		bomb_wait -= delta
		if bomb_wait <= 0.0:
			var cand := []
			for f in arena.fighters:
				if _alive(f):
					cand.append(f)
			if cand.size() >= 2:
				holder = cand[randi() % cand.size()]
				bomb_t = randf_range(13.0, 18.0)
				arena.fx.popup(holder.position + Vector2(0, -260), "BOMBE!", Color(1, 0.45, 0.2), 44)
				Game.play_sfx("item", -2.0, 0.7)
		return
	bomb_t -= delta
	if bomb_t < 5.0 and bomb_t > 0.0 and int(bomb_t * 2.0) != int((bomb_t + delta) * 2.0):
		Game.play_sfx("tick", -5.0, 1.0 + (5.0 - bomb_t) * 0.08)
	if bomb_t <= 0.0:
		var p: Vector2 = holder.position
		var hz: float = holder.z if arena.smash else 0.0
		arena.fx.explosion(p + Vector2(0, -hz))
		arena.fx.impact(p + Vector2(0, -120 - hz), Color(1, 0.5, 0.1), true)
		arena.add_shake(16.0)
		arena.punch(0.08)
		Game.play_sfx("explode", 0.0)
		arena.fx.popup(p + Vector2(0, -260), "BUMM!", Color(1, 0.4, 0.15), 60)
		var h = holder
		holder = null
		bomb_wait = 2.5
		h.last_attacker = null
		h.blast_out()
		arena.explosion(p, h, 18.0, hz)


## Treffer-Ereignis aus der Arena
func on_hit(att, tgt, info: Dictionary, res: String) -> void:
	if not (tgt is Fighter) or res == "blocked" or res == "parried":
		return
	match mode:
		"coins":
			var n := clampi(int(float(info.get("dmg", 5.0)) / 5.0) + 1, 1, 4)
			spill(tgt.position, n, tgt.z if arena.smash else 0.0)
		"potato":
			if att == holder and att is Fighter and _alive(tgt) and tgt != holder:
				holder = tgt
				bomb_t = maxf(bomb_t, 3.0)
				arena.fx.popup(tgt.position + Vector2(0, -250), "WEITERGEGEBEN!", Color(1, 0.6, 0.2), 30)
				Game.play_sfx("whoosh", -2.0, 1.4)


## K.O.-Ereignis. true = erledigt (sofortiger Wiedereinstieg)
func on_died(f) -> bool:
	match mode:
		"koth":
			f.respawn(arena._respawn_pos())
			return true
		"coins":
			var have: int = purse.get(f, 0)
			if have > 0:
				purse[f] = have - int(ceil(have * 0.5))
				arena.fx.popup(Vector2(arena.cam.position.x, 300), "-%d MÜNZEN" % int(ceil(have * 0.5)), Color(1, 0.85, 0.2), 40)
			f.respawn(arena._respawn_pos())
			return true
	return false


## Ziel für CPU-Kämpfer (oder null)
func bot_goal(f):
	match mode:
		"koth":
			if randf() < 0.85:
				return zone + Vector2(sin(f.slot * 1.7) * 60.0, cos(f.slot * 2.3) * 20.0)
		"coins":
			var best = null
			var bd := 420.0
			for c in coins:
				var d: float = f.position.distance_to(c.p)
				if d < bd:
					bd = d
					best = c.p
			return best
		"potato":
			if holder and is_instance_valid(holder) and holder != f:
				var d: Vector2 = f.position - holder.position
				if d.length() < 330.0:
					return f.position + d.normalized() * 200.0
	return null


# ------------------------------------------------------------------ Zeichnen

func _process(delta: float) -> void:
	t += delta
	queue_redraw()
	top.queue_redraw()


func _draw() -> void:
	match mode:
		"koth":
			var col := Color(1, 0.3, 0.3) if contested else Color(1, 0.85, 0.2)
			var pulse := 0.5 + 0.5 * sin(t * 6.0)
			FD.ellipse(self, zone, ZONE_R, Color(col, 0.16 + 0.08 * pulse))
			FD.xf3(self, zone, 0.0, Vector2(1.0, ZONE_R.y / ZONE_R.x))
			FD.arc(self, Vector2.ZERO, ZONE_R.x, 0, TAU, 40, Color(col, 0.9), 7.0)
			FD.arc(self, Vector2.ZERO, ZONE_R.x * (0.5 + 0.5 * fmod(t, 1.0)), 0, TAU, 40, Color(col, 0.4 * (1.0 - fmod(t, 1.0))), 4.0)
			FD.xf3(self, Vector2.ZERO)
			Game.text(self, zone + Vector2(-200, 12), "UMKÄMPFT!" if contested else "ZONE", 32, Color(col, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 400, 6)
		"coins":
			for c in coins:
				var r := 15.0 if c.big else 10.0
				if c.life < 2.0 and int(t * 10.0) % 2 == 0:
					continue
				FD.ellipse(self, c.p, Vector2(r, r * 0.35), Color(0, 0, 0, 0.3))
				var sp: float = absf(sin(t * 6.0 + c.p.x))
				var cp: Vector2 = c.p - Vector2(0, c.z + r)
				FD.ellipse(self, cp, Vector2(r * (0.3 + 0.7 * sp) + 2.0, r + 2.0), Color(0.35, 0.22, 0.02))
				FD.ellipse(self, cp, Vector2(r * (0.3 + 0.7 * sp), r), Color(1, 0.8, 0.15) if not c.big else Color(1, 0.55, 0.9))
				FD.ellipse(self, cp - Vector2(r * 0.2 * sp, r * 0.3), Vector2(r * 0.25 * sp + 1.0, r * 0.3), Color(1, 1, 0.8, 0.8))


func _draw_top() -> void:
	if mode != "potato" or holder == null or not is_instance_valid(holder) or not holder.visible:
		return
	var p: Vector2 = holder.position + Vector2(0, -275.0 * holder.size_scale - holder.z)
	var shake := Vector2(sin(t * 50.0), cos(t * 43.0)) * (3.0 if bomb_t < 3.0 else 0.0)
	p += shake
	var blink := bomb_t < 3.0 and int(t * 10.0) % 2 == 0
	FD.circle(top, p, 27.0, Color(0.05, 0.04, 0.08))
	FD.circle(top, p, 24.0, Color(1, 0.2, 0.15) if blink else Color(0.18, 0.18, 0.22))
	FD.circle(top, p + Vector2(-8, -8), 7.0, Color(1, 1, 1, 0.35))
	FD.line(top, p + Vector2(10, -20), p + Vector2(20, -36), Color(0.6, 0.45, 0.25), 4.0)
	FD.circle(top, p + Vector2(20, -38), 6.0 + sin(t * 30.0) * 2.0, Color(1, 0.8, 0.2))
	Game.text(top, p + Vector2(-60, 12), "%d" % int(ceil(bomb_t)), 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 120, 6)


# ------------------------------------------------------------------ Online

func net_write(b: StreamPeerBuffer) -> void:
	match mode:
		"koth":
			b.put_16(int(zone.x * 2.0))
			b.put_16(int(zone.y * 2.0))
			b.put_u8(1 if contested else 0)
			for f in arena.fighters:
				b.put_u16(int(points.get(f, 0.0) * 10.0))
		"coins":
			b.put_u8(coins.size())
			for c in coins:
				b.put_16(int(c.p.x * 2.0))
				b.put_16(int(c.p.y * 2.0))
				b.put_16(int(c.z))
				b.put_u8((1 if c.big else 0) | (2 if c.life < 2.0 else 0))
			for f in arena.fighters:
				b.put_u16(int(purse.get(f, 0)))
		"potato":
			var hs := 255
			if holder and is_instance_valid(holder):
				hs = arena.fighters.find(holder)
			b.put_u8(hs)
			b.put_u16(int(maxf(bomb_t, 0.0) * 10.0))


func net_read(b: StreamPeerBuffer) -> void:
	match mode:
		"koth":
			zone = Vector2(b.get_16() / 2.0, b.get_16() / 2.0)
			contested = b.get_u8() == 1
			for f in arena.fighters:
				points[f] = b.get_u16() / 10.0
		"coins":
			var n := b.get_u8()
			coins = []
			for i in n:
				var p := Vector2(b.get_16() / 2.0, b.get_16() / 2.0)
				var zz := float(b.get_16())
				var fl := b.get_u8()
				coins.append({"p": p, "z": zz, "vz": 0.0, "v": Vector2.ZERO, "big": (fl & 1) != 0, "life": 1.0 if fl & 2 else 9.0})
			for f in arena.fighters:
				purse[f] = b.get_u16()
		"potato":
			var hs := b.get_u8()
			holder = arena.fighters[hs] if hs < arena.fighters.size() else null
			bomb_t = b.get_u16() / 10.0
