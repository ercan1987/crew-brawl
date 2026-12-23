extends CanvasLayer
## Anzeige im Kampf: Tekken-Balken (1 gegen 1) oder Smash-Panels (3-8 Spieler), Meldungen, Super-Einblendung,
## Spieler-Markierungen, Pause-Menü mit Befehlsliste, Ergebnisse, Trainingsanzeige.

const PCOL := [Color(1, 0.3, 0.25), Color(0.25, 0.6, 1), Color(0.3, 0.9, 0.35), Color(1, 0.85, 0.2),
	Color(1, 0.55, 0.15), Color(0.2, 0.95, 0.95), Color(1, 0.45, 0.85), Color(0.65, 0.45, 1)]

const AchList := preload("res://scripts/achievements.gd")
var arena = null
var canvas: Node2D
var t := 0.0
var msg := ""
var msg_sub := ""
var msg_t := 0.0
var msg_dur := 1.0
var cutin_t := 0.0
var cutin_f = null
var cutin_name := ""
var combos := {}   # fighter -> {n, t, dmg}
var res_views: Array = []   # 3D-Siegerfiguren auf dem Ergebnisbildschirm


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	canvas = Node2D.new()
	add_child(canvas)
	canvas.draw.connect(_on_draw)


func message(m: String, sub := "", dur := 1.4) -> void:
	if arena and arena.net_role == "host":
		arena.net_event(["msg", m, sub, dur])
	Game.announce_for_message(m)
	msg = m
	msg_sub = sub
	msg_t = dur
	msg_dur = dur


func cutin(f, n: String) -> void:
	if arena and arena.net_role == "host":
		arena.net_event(["cutin", f.slot, n])
	cutin_f = f
	cutin_name = n
	cutin_t = 1.0


func add_combo(f, dmg: float) -> void:
	if arena and arena.net_role == "host":
		arena.net_event(["combo", f.slot, dmg])
	var c: Dictionary = combos.get(f, {"n": 0, "t": 0.0, "dmg": 0.0})
	if c.t <= 0.0:
		c.n = 0
		c.dmg = 0.0
	c.n += 1
	c.dmg += dmg
	c.t = 1.4
	combos[f] = c


func _process(delta: float) -> void:
	var d := delta / maxf(Engine.time_scale, 0.05)
	t += d
	msg_t -= d
	cutin_t -= d
	for k in combos.keys():
		combos[k].t -= d
		if not is_instance_valid(k):
			combos.erase(k)
	canvas.queue_redraw()


func _bar(pos: Vector2, size: Vector2, frac: float, shown: float, col: Color, right_anchor := false) -> void:
	var c := canvas
	Game.rrect(c, Rect2(pos - Vector2(5, 5), size + Vector2(10, 10)), Color(0.05, 0.04, 0.12, 0.9), 8)
	FD.rect(c, Rect2(pos, size), Color(0.25, 0.05, 0.08))
	var fs := clampf(shown, 0.0, 1.0)
	var f := clampf(frac, 0.0, 1.0)
	if right_anchor:
		FD.rect(c, Rect2(pos + Vector2(size.x * (1.0 - fs), 0), Vector2(size.x * fs, size.y)), Color(1, 0.25, 0.2))
		FD.rect(c, Rect2(pos + Vector2(size.x * (1.0 - f), 0), Vector2(size.x * f, size.y)), col)
		FD.rect(c, Rect2(pos + Vector2(size.x * (1.0 - f), 0), Vector2(size.x * f, size.y * 0.35)), Color(1, 1, 1, 0.3))
	else:
		FD.rect(c, Rect2(pos, Vector2(size.x * fs, size.y)), Color(1, 0.25, 0.2))
		FD.rect(c, Rect2(pos, Vector2(size.x * f, size.y)), col)
		FD.rect(c, Rect2(pos, Vector2(size.x * f, size.y * 0.35)), Color(1, 1, 1, 0.3))


func _hp_col(f) -> Color:
	var r: float = f.hp / f.max_hp
	if r < 0.25:
		return Color(1, 0.35, 0.2) if int(t * 6.0) % 2 == 0 else Color(1, 0.6, 0.2)
	return Color(1, 0.85, 0.2).lerp(Color(0.3, 0.95, 0.4), clampf((r - 0.25) / 0.5, 0.0, 1.0))


func _on_draw() -> void:
	if arena == null:
		return
	var c := canvas
	_draw_tags()
	if arena.smash:
		_draw_offscreen()
	if arena.layout_1v1():
		_draw_1v1()
	else:
		_draw_panels()
	# Timer
	if arena.time_left >= 0.0 and arena.mode != "training":
		var tl := int(ceil(arena.time_left))
		var y := 70.0 if arena.layout_1v1() else 52.0
		Game.text(c, Vector2(Game.W * 0.5 - 60, y), str(tl) if tl < 999 else "∞", 56, Color(1, 1, 1) if tl > 10 else Color(1, 0.3, 0.3), HORIZONTAL_ALIGNMENT_CENTER, 120, 9)
	# Online: Verbindung und Ping
	if arena.net_role != "offline":
		var lbl: String = Online.link_label()
		var txt := ""
		if arena.net_role == "client":
			txt = ("PING %d ms · " % Online.ping_ms if Online.ping_ms >= 0 else "") + lbl.to_upper()
		elif lbl != "":
			txt = lbl.to_upper()
		if txt != "":
			var bad: bool = Online.ping_ms > 140 or lbl.contains("Server")
			Game.text(c, Vector2(0, 26), txt, 18, Color(1, 0.6, 0.3) if bad else Color(0.6, 1, 0.7), HORIZONTAL_ALIGNMENT_RIGHT, Game.W - 18, 4)
	# Combos
	_draw_combos()
	# Training
	if arena.mode == "training":
		_draw_training()
	else:
		_draw_hints()
	# Super-Einblendung
	if cutin_t > 0.0 and cutin_f and is_instance_valid(cutin_f):
		_draw_cutin()
	# Meldung
	if msg_t > 0.0:
		var age := msg_dur - msg_t
		var s := 1.0 + maxf(0.0, 0.25 - age) * 3.0
		var a := clampf(msg_t * 4.0, 0.0, 1.0)
		var W := Game.W
		var sl := clampf(age * 6.0, 0.0, 1.0)
		var bh := 120.0
		var y0 := 290.0
		var xo := (1.0 - (1.0 - pow(1.0 - sl, 3.0))) * -W
		c.draw_colored_polygon(PackedVector2Array([Vector2(xo, y0 + 20), Vector2(xo + W, y0 - 6), Vector2(xo + W, y0 + bh - 6), Vector2(xo, y0 + bh + 20)]), Color(0.02, 0.01, 0.08, 0.72 * a))
		c.draw_colored_polygon(PackedVector2Array([Vector2(xo, y0 + 16), Vector2(xo + W, y0 - 10), Vector2(xo + W, y0 - 4), Vector2(xo, y0 + 22)]), Color(1, 0.55, 0.15, a))
		c.draw_colored_polygon(PackedVector2Array([Vector2(xo, y0 + bh + 18), Vector2(xo + W, y0 + bh - 8), Vector2(xo + W, y0 + bh - 2), Vector2(xo, y0 + bh + 24)]), Color(1, 0.55, 0.15, a))
		FD.glow_e(c, Vector2(W * 0.5, 330), Vector2(420, 90), Color(1, 0.7, 0.3, 0.3 * a))
		c.draw_set_transform(Vector2(W * 0.5, 330), 0.0, Vector2(s, s))
		var col := Color(1, 0.8, 0.2, a)
		var f: Font = Game.font
		c.draw_string_outline(f, Vector2(-W * 0.5 + 5, 40), msg, HORIZONTAL_ALIGNMENT_CENTER, W, 96, 26, Color(0, 0, 0.05, 0.5 * a))
		c.draw_string_outline(f, Vector2(-W * 0.5, 34), msg, HORIZONTAL_ALIGNMENT_CENTER, W, 96, 24, Color(UI.INK, a))
		c.draw_string_outline(f, Vector2(-W * 0.5, 34), msg, HORIZONTAL_ALIGNMENT_CENTER, W, 96, 11, Color(1, 1, 1, a))
		c.draw_string(f, Vector2(-W * 0.5, 34), msg, HORIZONTAL_ALIGNMENT_CENTER, W, 96, col)
		c.draw_set_transform(Vector2.ZERO)
		if msg_sub != "":
			Game.text(c, Vector2(0, 398), msg_sub, 34, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, W, 7, Color(0.05, 0.03, 0.1, a))
	if arena.screen_flash > 0.0:
		FD.rect(c, Rect2(0, 0, Game.W, Game.H), Color(1, 1, 0.92, minf(arena.screen_flash * 1.8, 0.85)))
	match arena.overlay:
		"pause":
			_draw_pause()
		"moves":
			_draw_moves()
		"results":
			_draw_results()


# ------------------------------------------------------------------ Markierungen über Köpfen

func _draw_tags() -> void:
	if arena.fighters.size() <= 2 and not arena.scroller:
		return
	for f in arena.fighters:
		if not is_instance_valid(f) or f.dying or f.vanished:
			continue
		var info: Dictionary = arena.pinfo(f)
		if info.is_empty() or info.get("mob", false):
			continue
		var p: Vector2 = arena.world_to_screen(f.position + Vector2(0, -(235.0 * f.size_scale) - f.z))
		var col: Color = PCOL[info.slot % PCOL.size()] if not info.cpu else Color(0.75, 0.75, 0.8)
		if arena.mode == "team":
			col = PCOL[f.team % PCOL.size()]
		var label: String = ("P%d" % (info.slot + 1)) if not info.cpu else "CPU"
		canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-9, 0), p + Vector2(9, 0), p + Vector2(0, 12)]), col)
		Game.text(canvas, p + Vector2(-40, -4), label, 24, col, HORIZONTAL_ALIGNMENT_CENTER, 80, 5)


# ------------------------------------------------------------------ 1 gegen 1 (Tekken-Stil)

func _draw_1v1() -> void:
	var c := canvas
	var fs: Array = arena.fighters
	if fs.size() < 2:
		return
	for side in 2:
		var f = fs[side]
		if not is_instance_valid(f):
			continue
		var right := side == 1
		var bx := 130.0 if not right else Game.W - 130.0 - 470.0
		_bar(Vector2(bx, 26), Vector2(470, 26), f.hp / f.max_hp, f.hp_shown / f.max_hp, _hp_col(f), right)
		# Porträt
		var px := 20.0 if not right else Game.W - 120.0
		Game.rrect(c, Rect2(px - 4, 10, 108, 108), Color(0.05, 0.04, 0.12), 14)
		c.draw_texture_rect(Game.cportrait(f.idx), Rect2(px, 14, 100, 100), false)
		var nm := str(f.data.get("short", f.data.name)).to_upper()
		Game.text(c, Vector2(bx, 88), nm, 30, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT, 470, 6)
		# Rundensiege
		var wins: int = arena.round_wins[side] if arena.round_wins.size() > side else 0
		for i in arena.rounds_to_win:
			var cx: float = bx + (470 - 20 - i * 28 if not right else 20 + i * 28)
			FD.circle(c, Vector2(cx, 100), 10, Color(0.05, 0.04, 0.12))
			FD.circle(c, Vector2(cx, 100), 7, Color(1, 0.8, 0.2) if i < wins else Color(0.3, 0.3, 0.4))
		# Super-Leiste unten
		var mx := 30.0 if not right else Game.W - 30.0 - 300.0
		_meter(Vector2(mx, Game.H - 40 if not arena.touch.active else 150.0), 300.0, f.meter, right)
		if f.raging():
			Game.text(c, Vector2(bx, 128), "RAGE", 26, Color(1, 0.3, 0.2), HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT, 470, 6)


func _meter(pos: Vector2, w: float, m: float, right := false) -> void:
	var c := canvas
	var full := m >= 100.0
	var col := Color(1, 0.85, 0.2) if not full else (Color(1, 1, 0.6) if int(t * 8.0) % 2 == 0 else Color(1, 0.55, 0.1))
	_bar(pos, Vector2(w, 12), m / 100.0, m / 100.0, col, right)
	Game.text(c, pos + Vector2(0, -6), "SUPER BEREIT!" if full else "SUPER", 20, col, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT, w, 5)


# ------------------------------------------------------------------ Panels (3-8 Spieler)

## Smash: Lupen-Blasen für Kämpfer außerhalb des Bildes
## Tasten-Hinweise: in den ersten Kämpfen eine Leiste, und immer ein Rettungs-Tipp, wenn man neben die Bühne fällt
func _draw_hints() -> void:
	var c := canvas
	var hs: Array = arena.hint_humans()
	if hs.is_empty() or not arena.smash:
		return
	if int(Game.settings.hint_fights) < 3 and arena.phase == "fight":
		var dev: String = hs[0].ctrl.device if hs[0].ctrl else (arena.client_ctrl.device if arena.client_ctrl else "kb_solo")
		if dev == "local":
			dev = "pad:0" if Game.last_device == "pad" and Input.get_connected_joypads().size() > 0 else "kb_solo"
		var k: Dictionary = Game.keys(dev)
		var a := clampf(1.0 - maxf(0.0, arena.phase_t - 25.0) / 3.0, 0.35, 1.0)
		var y := 118.0 if arena.layout_1v1() else 100.0
		var txt := "%s Laufen · %s Springen · %s Angriff (halten = Smash) · %s Spezial · %s Schild · %s Super" % [k.move, k.jump, k.attack, k.special, k.shield, k.super]
		var r := Rect2(Game.W * 0.5 - 560, y - 22, 1120, 44)
		FD.rect(c, r, Color(0.02, 0.02, 0.1, 0.55 * a))
		UI.prompt(c, Game.W * 0.5, y, txt, 20, Color(1, 1, 1, a))
	for f in hs:
		if not is_instance_valid(f) or f.blasted or f.state == Fighter.S.DEAD:
			continue
		if arena.stage.is_offstage(f.position.x, f.z) and not f.on_floor and f.state != Fighter.S.LEDGE:
			var dev2: String = f.ctrl.device if f.ctrl else "kb_solo"
			if dev2 == "local":
				dev2 = "kb_solo"
			var k2: Dictionary = Game.keys(dev2)
			var sp: Vector2 = arena.world_to_screen(Vector2(f.position.x, 600.0 - f.z - 230.0 * f.size_scale))
			sp.x = clampf(sp.x, 300.0, Game.W - 300.0)
			sp.y = clampf(sp.y, 150.0, Game.H - 170.0)
			var pulse := 0.75 + 0.25 * sin(t * 10.0)
			FD.glow_e(c, sp, Vector2(160, 34), Color(1, 0.5, 0.1, 0.35 * pulse))
			UI.prompt(c, sp.x, sp.y, ("%s Doppelsprung · " % k2.jump if f.jumps_left > 0 else "") + "%s + %s Zurück!" % [k2.up, k2.special], 26, Color(1, 0.9, 0.4))


func _draw_offscreen() -> void:
	var c := canvas
	for f in arena.fighters:
		if not is_instance_valid(f) or not f.visible or f.blasted or arena.pinfo(f).get("out", false):
			continue
		var wp := Vector2(f.position.x, 600.0 - f.z - 100.0 * f.size_scale)
		var sp: Vector2 = arena.world_to_screen(wp)
		var m := 46.0
		if sp.x > -20.0 and sp.x < Game.W + 20.0 and sp.y > -40.0 and sp.y < Game.H + 20.0:
			continue
		var cp := Vector2(clampf(sp.x, m + 10.0, Game.W - m - 10.0), clampf(sp.y, m + 10.0, Game.H - 130.0))
		var info: Dictionary = arena.pinfo(f)
		var col: Color = PCOL[info.get("slot", 0) % PCOL.size()] if not info.get("cpu", true) else Color(0.7, 0.7, 0.76)
		var d := (sp - cp)
		var far := clampf(d.length() / 900.0, 0.0, 1.0)
		var r := lerpf(40.0, 26.0, far)
		var ang := d.angle()
		var tip := cp + Vector2(cos(ang), sin(ang)) * (r + 16.0)
		c.draw_colored_polygon(PackedVector2Array([tip, cp + Vector2(cos(ang + 0.5), sin(ang + 0.5)) * r, cp + Vector2(cos(ang - 0.5), sin(ang - 0.5)) * r]), col)
		FD.circle(c, cp, r + 5.0, Color(0.03, 0.02, 0.08, 0.9))
		FD.circle(c, cp, r + 2.0, col)
		FD.circle(c, cp, r - 2.0, Color(0.12, 0.12, 0.2))
		var tex: Texture2D = Game.cportrait(f.idx)
		if tex:
			c.draw_texture_rect(tex, Rect2(cp - Vector2(r - 5.0, r - 5.0), Vector2(r - 5.0, r - 5.0) * 2.0), false)
		if arena.pct_mode:
			Game.text(c, Vector2(cp.x - 50, cp.y + r + 24), "%d%%" % int(f.pct), 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 100, 5)


func _draw_panels() -> void:
	var c := canvas
	var list: Array = []
	for f in arena.fighters:
		if is_instance_valid(f) and not arena.pinfo(f).get("mob", false):
			list.append(f)
	var n := list.size()
	if n == 0:
		return
	var pw := minf(230.0, (Game.W - 20.0) / n - 8.0)
	var total := n * (pw + 8.0) - 8.0
	var x0 := (Game.W - total) * 0.5
	# Mit Touch-Steuerung wandern die Panels nach oben
	var oy := 0.0 if not arena.touch.active else -(Game.H - 104.0)
	FD.xf3(c, Vector2(0, oy))
	for i in n:
		var f = list[i]
		var info: Dictionary = arena.pinfo(f)
		var x := x0 + i * (pw + 8.0)
		var r := Rect2(x, Game.H - 96, pw, 88)
		var col: Color = PCOL[info.slot % PCOL.size()] if not info.cpu else Color(0.6, 0.6, 0.66)
		if arena.mode == "team":
			col = PCOL[f.team % PCOL.size()]
		var out: bool = info.get("out", false)
		# Spielerplakette: schräge Platte mit Verlauf in der Spielerfarbe
		var sk := 10.0
		var pl := PackedVector2Array([r.position + Vector2(sk, 0), Vector2(r.end.x + sk, r.position.y), Vector2(r.end.x - sk, r.end.y), Vector2(r.position.x - sk, r.end.y)])
		var plo := PackedVector2Array([pl[0] + Vector2(-1, -3), pl[1] + Vector2(3, -3), pl[2] + Vector2(1, 3), pl[3] + Vector2(-3, 3)])
		c.draw_colored_polygon(plo, Color(UI.INK, 0.9))
		c.draw_polygon(pl, PackedColorArray([Color(col.darkened(0.35), 0.92), Color(0.05, 0.04, 0.14, 0.9), Color(0.02, 0.02, 0.08, 0.92), Color(col.darkened(0.6), 0.92)]))
		c.draw_colored_polygon(PackedVector2Array([pl[0], pl[1], pl[1] + Vector2(-2, 5), pl[0] + Vector2(-2, 5)]), col)
		var bs := 62.0 if pw > 150 else 46.0
		var pc0 := Vector2(x + 6 + bs * 0.5, Game.H - 86 + bs * 0.5)
		FD.circle(c, pc0, bs * 0.5 + 3.0, UI.INK)
		FD.sdisc(c, pc0, bs * 0.5, col.darkened(0.25))
		c.draw_texture_rect(Game.cportrait(f.idx), Rect2(x + 6, Game.H - 86, bs, bs), false, Color(1, 1, 1, 0.35 if out else 1.0))
		var tx := x + bs + 12
		var tw := pw - bs - 18
		var label := ("P%d " % (info.slot + 1)) if not info.cpu else "CPU "
		Game.text(c, Vector2(tx, Game.H - 70), label + str(f.data.get("short", "")).to_upper(), 20 if pw > 150 else 16, col, HORIZONTAL_ALIGNMENT_LEFT, tw, 5)
		if out:
			Game.text(c, Vector2(tx, Game.H - 36), "RAUS", 30, Color(1, 0.3, 0.3), HORIZONTAL_ALIGNMENT_LEFT, tw, 6)
			continue
		if arena.pct_mode:
			# Smash-Prozent: groß, färbt sich von weiß über gelb nach rot
			var pc: float = f.pct
			var pcol := Color(1, 1, 1).lerp(Color(1, 0.85, 0.2), clampf(pc / 60.0, 0.0, 1.0)).lerp(Color(1, 0.2, 0.15), clampf((pc - 60.0) / 90.0, 0.0, 1.0))
			var shk := 0.0
			if f.flash_t > 0.0:
				shk = sin(t * 80.0) * 3.0
			var fs := 44 if pw > 150 else 32
			c.draw_set_transform(Vector2(tx + shk, Game.H - 28 + oy))
			c.draw_string_outline(Game.font, Vector2(3, 3), "%d%%" % int(pc), HORIZONTAL_ALIGNMENT_RIGHT, tw - 2, fs, 12, Color(0, 0, 0.05, 0.6))
			c.draw_string_outline(Game.font, Vector2.ZERO, "%d%%" % int(pc), HORIZONTAL_ALIGNMENT_RIGHT, tw - 2, fs, 10, UI.INK)
			c.draw_string(Game.font, Vector2.ZERO, "%d%%" % int(pc), HORIZONTAL_ALIGNMENT_RIGHT, tw - 2, fs, pcol)
			c.draw_set_transform(Vector2.ZERO)
			FD.xf3(c, Vector2(0, oy))
		else:
			_bar(Vector2(tx, Game.H - 60), Vector2(tw, 12), f.hp / f.max_hp, f.hp_shown / f.max_hp, _hp_col(f))
		# Leben
		var stocks: int = info.get("stocks", 0)
		var ptxt: String = arena.party.panel_text(f) if arena.party else ""
		if arena.mode == "arcade" and arena.fighters.find(f) in [0, 1]:
			var rw: int = arena.round_wins[arena.fighters.find(f)]
			ptxt = "RUNDEN " + "●".repeat(rw) + "○".repeat(maxi(arena.rounds_to_win - rw, 0))
		if ptxt != "":
			Game.text(c, Vector2(tx, Game.H - 26), ptxt, 18, Color(1, 0.9, 0.4), HORIZONTAL_ALIGNMENT_LEFT, tw, 4)
		elif stocks > 0 and arena.uses_stocks():
			for k in mini(stocks, 6):
				FD.circle(c, Vector2(tx + 7 + k * 16, Game.H - 33), 6.5, col)
			if stocks > 6:
				Game.text(c, Vector2(tx + 100, Game.H - 26), "+%d" % (stocks - 6), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		elif not arena.uses_stocks():
			Game.text(c, Vector2(tx, Game.H - 24), "K.O.s: %d" % f.stats.kos, 18, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		var mfull: bool = f.meter >= 100.0
		var mc := Color(1, 0.85, 0.2) if not mfull else (Color(1, 1, 0.6) if int(t * 8.0) % 2 == 0 else Color(1, 0.55, 0.1))
		FD.rect(c, Rect2(tx, Game.H - 20, tw, 6), Color(0.2, 0.2, 0.3))
		FD.rect(c, Rect2(tx, Game.H - 20, tw * f.meter / 100.0, 6), mc)
	FD.xf3(c, Vector2.ZERO)
	if arena.mode == "boss" and arena.boss and is_instance_valid(arena.boss):
		var bb = arena.boss
		Game.text(c, Vector2(340, 40), "CHEF: " + str(bb.data.name).to_upper(), 28, Color(1, 0.4, 0.3), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
		_bar(Vector2(340, 52), Vector2(600, 18), bb.hp / bb.max_hp, bb.hp_shown / bb.max_hp, Color(1, 0.3, 0.25))
	if arena.scroller:
		Game.text(c, Vector2(Game.W - 420, 46), "PUNKTE %07d" % arena.score, 34, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 400, 7)
		if arena.boss and is_instance_valid(arena.boss):
			var b = arena.boss
			Game.text(c, Vector2(340, 40), "BOSS: " + str(b.data.name).to_upper(), 28, Color(1, 0.4, 0.3), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
			_bar(Vector2(340, 52), Vector2(600, 18), b.hp / b.max_hp, b.hp_shown / b.max_hp, Color(1, 0.3, 0.25))
		if arena.show_go and int(t * 3.0) % 2 == 0:
			Game.text(c, Vector2(Game.W - 250, 330), "GO!", 72, Color(1, 0.8, 0.2), HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
			var ax := Game.W - 120.0
			c.draw_colored_polygon(PackedVector2Array([Vector2(ax - 40, 280), Vector2(ax + 30, 310), Vector2(ax - 40, 340)]), Color(1, 0.8, 0.2))


func _draw_combos() -> void:
	var y := 170.0
	for f in combos.keys():
		var cb: Dictionary = combos[f]
		if cb.t <= 0.0 or cb.n < 2 or not is_instance_valid(f):
			continue
		var info: Dictionary = arena.pinfo(f)
		if info.is_empty() or info.cpu:
			continue
		var left := true
		if arena.layout_1v1():
			left = arena.fighters.find(f) == 0
		var x := 30.0 if left else Game.W - 330.0
		var s := 1.0 + maxf(0.0, cb.t - 1.25) * 3.0
		var al := HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT
		Game.text(canvas, Vector2(x, y), "%d HITS" % cb.n, int(54 * s), Color(1, 0.8, 0.2), al, 300, 9)
		Game.text(canvas, Vector2(x, y + 34), "%d SCHADEN" % int(cb.dmg), 24, Color.WHITE, al, 300, 5)
		y += 90.0


# ------------------------------------------------------------------ Super-Einblendung

func _draw_cutin() -> void:
	var c := canvas
	var f = cutin_f
	var k := clampf((1.0 - cutin_t) * 5.0, 0.0, 1.0)
	var out := clampf(cutin_t * 5.0, 0.0, 1.0)
	var a := minf(k, out)
	var y := 210.0
	var col: Color = f.col_accent
	c.draw_colored_polygon(PackedVector2Array([Vector2(0, y + 20), Vector2(Game.W, y - 30), Vector2(Game.W, y + 190), Vector2(0, y + 240)]), Color(0.03, 0.02, 0.08, 0.85 * a))
	c.draw_colored_polygon(PackedVector2Array([Vector2(0, y + 26), Vector2(Game.W, y - 24), Vector2(Game.W, y - 14), Vector2(0, y + 36)]), Color(col, a))
	c.draw_colored_polygon(PackedVector2Array([Vector2(0, y + 224), Vector2(Game.W, y + 174), Vector2(Game.W, y + 184), Vector2(0, y + 234)]), Color(col, a))
	for i in 10:
		var ly := y + 40 + i * 18.0
		var lx := fmod(t * 2200.0 + i * 377.0, Game.W + 400.0) - 200.0
		FD.line(c, Vector2(lx, ly), Vector2(lx + 260, ly - 10), Color(1, 1, 1, 0.25 * a), 3.0)
	var bust: Texture2D = Game.cportrait(f.idx)
	var bh := 260.0
	var bw := bh * bust.get_width() / bust.get_height()
	var bx := lerpf(-bw, 120.0, k)
	c.draw_texture_rect(bust, Rect2(bx, y - 40, bw, bh), false, Color(1, 1, 1, a))
	var tx := lerpf(Game.W, 480.0, k)
	Game.text(c, Vector2(tx, y + 120), cutin_name.to_upper() + "!", 76, Color(1, 0.85, 0.25, a), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.05, 0.03, 0.1, a))
	Game.text(c, Vector2(tx + 6, y + 166), str(f.data.name).to_upper(), 32, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color(0.05, 0.03, 0.1, a))


# ------------------------------------------------------------------ Training

func _draw_training() -> void:
	var c := canvas
	if arena.tut:
		arena.tut.draw(c, t)
		return
	var p = arena.fighters[0] if arena.fighters.size() > 0 else null
	if p == null or not is_instance_valid(p) or p.ctrl == null:
		return
	Game.rrect(c, Rect2(20, 150, 260, 200), Color(0.03, 0.02, 0.08, 0.7), 12)
	Game.text(c, Vector2(34, 182), "TRAINING", 30, Color(1, 0.8, 0.2), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
	Game.text(c, Vector2(34, 214), "Dummy: " + arena.dummy_label(), 20, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
	Game.text(c, Vector2(34, 240), "Pause: Dummy umstellen", 16, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
	# Eingabeanzeige
	var m: Vector2 = p.ctrl.move
	var cc := Vector2(70, 300)
	FD.circle(c, cc, 30, Color(1, 1, 1, 0.15))
	FD.circle(c, cc + m * 22.0, 11, Color(1, 0.8, 0.2))
	var bx := 120.0
	for b in ["P", "K", "S", "J", "B", "G"]:
		var on: bool = p.ctrl.is_held(b)
		FD.circle(c, Vector2(bx, 300), 14, Color(1, 0.6, 0.2) if on else Color(1, 1, 1, 0.15))
		Game.text(c, Vector2(bx - 14, 307), b, 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 28, 3)
		bx += 30.0


# ------------------------------------------------------------------ Pause / Befehlsliste / Ergebnisse

func _draw_pause() -> void:
	var c := canvas
	FD.rect(c, Rect2(0, 0, Game.W, Game.H), Color(0, 0, 0.08, 0.6))
	c.draw_colored_polygon(PackedVector2Array([Vector2(Game.W * 0.5 - 330, 0), Vector2(Game.W * 0.5 + 330, 0), Vector2(Game.W * 0.5 + 250, Game.H), Vector2(Game.W * 0.5 - 410, Game.H)]), Color(0.04, 0.04, 0.18, 0.75))
	UI.logo(c, Vector2(0, 172), "PAUSE", 96, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, Game.W)
	var opts: Array = arena.pause_options()
	for i in opts.size():
		var sel: bool = i == arena.pause_sel
		var r := Rect2(Game.W * 0.5 - 220 + (14.0 if sel else 0.0), 222 + i * 62, 440, 52)
		UI.bar(c, r, sel, t)
		Game.text(c, Vector2(r.position.x, r.position.y + 38), opts[i], 34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 6)


func _draw_moves() -> void:
	var c := canvas
	FD.rect(c, Rect2(0, 0, Game.W, Game.H), Color(0, 0, 0.08, 0.85))
	var f = arena.moves_fighter()
	if f == null:
		return
	var d: Dictionary = f.data
	Game.text(c, Vector2(60, 66), "BEFEHLSLISTE: " + str(d.name).to_upper(), 44, Color(1, 0.78, 0.2), HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
	var ms = load("res://scripts/moveset.gd")
	var ml: Array = ms.move_list_smash(d, f.moves) if arena.smash else ms.move_list(d, f.moves)
	# zwei Spalten
	for i in ml.size():
		var col := 0 if i < 10 else 1
		var row := i if i < 10 else i - 10
		var x := 50.0 + col * 610.0
		var y := 116.0 + row * 46.0
		var cat: String = ml[i][0]
		var cc := Color(1, 0.55, 0.3) if cat in ["SPEZIAL", "SUPER", "FINAL"] else (Color(0.5, 0.9, 1.0) if cat == "SMASH" else Color(0.75, 0.75, 0.9))
		Game.rrect(c, Rect2(x, y, 590, 40), Color(0.06, 0.06, 0.2, 0.85), 8)
		Game.text(c, Vector2(x + 10, y + 28), cat, 15, cc, HORIZONTAL_ALIGNMENT_LEFT, -1, 3)
		Game.text(c, Vector2(x + 95, y + 29), str(ml[i][1]), 22, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 280, 4)
		Game.text(c, Vector2(x + 380, y + 29), str(ml[i][2]), 18, Color(1, 0.82, 0.35), HORIZONTAL_ALIGNMENT_LEFT, 205, 4)
	if arena.smash and Game.settings.controls == "simple":
		var k: Dictionary = Game.keys("pad:0" if Game.last_device == "pad" else "kb_solo")
		UI.prompt(c, Game.W * 0.5, Game.H - 62, "%s Angriff · Richtung + %s halten = Smash · %s Spezial · %s Springen · %s Schild · %s Super" % [k.attack, k.attack, k.special, k.jump, k.shield, k.super], 19)
		UI.prompt(c, Game.W * 0.5, Game.H - 24, "%s + %s = Greifen · %s + Richtung = Ausweichen · in der Luft nochmal %s = Doppelsprung · Zurück mit %s" % [k.shield, k.attack, k.shield, k.jump, k.pause], 19)
	elif arena.smash:
		Game.text(c, Vector2(0, Game.H - 66), "Tastatur: J Angriff · K Smash · L/Leertaste Sprung · U Spezial · I Schild · O Greifen   |   Gamepad: rechte Taste Angriff · untere Spezial · linke/obere Sprung · R Schild · L Greifen · rechter Stick Smash", 17, Color(1, 0.9, 0.6, 0.9), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 4)
		Game.text(c, Vector2(0, Game.H - 42), "Sprung kurz tippen = kleiner Sprung (oder Sprung + Angriff zusammen) · in der Luft nochmal = Doppelsprung · runter tippen = Fast-Fall · Plattform: runter tippen = durchfallen", 17, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 4)
		Game.text(c, Vector2(0, Game.H - 18), "Schild + Seite = Rolle · Schild + runter = Ausweichen · Schild in der Luft = Luftausweichen · Kante: hoch = hochziehen, Sprung, Schild = Rolle, Angriff · Zurück mit Esc", 17, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 4)
	else:
		Game.text(c, Vector2(0, Game.H - 44), "Sprung: J (in der Luft nochmal = Doppelsprung, kurz tippen = kleiner Sprung) · Luft + runter tippen = Fast-Fall", 19, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 4)
		Game.text(c, Vector2(0, Game.H - 18), "B halten = Block · B + Richtung = Ausweichen · P am Item = aufheben · Zurück mit Esc / B", 19, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 4)


## 3D-Figur in Siegerpose (Platz 1) bzw. Haltung für die Ergebnis-Karten
func _res_view(i: int, f) -> Texture2D:
	if not Game.use_3d() or i > 7:
		return null
	while res_views.size() <= i:
		var v := ModelView.new(Vector2i(300, 360))
		v.frame_h = 2.7
		v.look_y = 1.25
		add_child(v)
		res_views.append(v)
	var v: ModelView = res_views[i]
	v.show_char(f.idx)
	v.victory = i == 0
	if v.cur == f.idx:
		return v.get_texture()
	return null


func _draw_results() -> void:
	var c := canvas
	FD.rect(c, Rect2(0, 0, Game.W, Game.H), Color(0.02, 0.02, 0.1, 0.55))
	UI.bg(c, t, Vector2(0.5, 0.42), 0.7)
	var res: Dictionary = arena.results
	UI.header(c, "", t)
	UI.logo(c, Vector2(0, 150), res.get("title", "ERGEBNIS"), 88, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, Game.W)
	var rank: Array = res.get("rank", [])
	var n := rank.size()
	var w := minf(200.0, (Game.W - 80.0) / maxf(n, 1))
	var x0 := (Game.W - n * w) * 0.5
	for i in n:
		var f = rank[i]
		if not is_instance_valid(f):
			continue
		var x := x0 + i * w
		var hgt := 220.0 if i == 0 else 160.0
		var bust: Texture2D = Game.cbust(f.idx)
		if i == 0:
			FD.glow(c, Vector2(x + w * 0.5, 380 - hgt * 0.5), 200.0, Color(1, 0.75, 0.3, 0.6))
			FD.ring(c, Vector2(x + w * 0.5, 380 - hgt * 0.5), 150.0 + sin(t * 3.0) * 8.0, Color(1, 0.9, 0.5, 0.6))
		var br := Rect2(x + (w - hgt) * 0.5, 380 - hgt, hgt, hgt)
		var vt := _res_view(i, f)
		if vt:
			var vr := Rect2(x + (w - hgt * 0.9) * 0.5, 384 - hgt * 1.08, hgt * 0.9, hgt * 1.08)
			c.draw_texture_rect(vt, vr, false)
		else:
			Game.draw_fit(c, bust, Rect2(br.position + Vector2(8, 8), br.size), false, Color(0, 0, 0.1, 0.45))
			Game.draw_fit(c, bust, br, false)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x + 6, 388), Vector2(x + w - 6, 380), Vector2(x + w - 6, 500), Vector2(x + 6, 508)]), Color(0.02, 0.02, 0.1, 0.75))
		Game.text(c, Vector2(x, 420), "#%d" % (i + 1), 40 if i == 0 else 30, Color(1, 0.8, 0.2) if i == 0 else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, w, 6)
		Game.text(c, Vector2(x, 452), str(f.data.get("short", "")).to_upper(), 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, w, 5)
		Game.text(c, Vector2(x, 482), "K.O.s %d · Schaden %d" % [f.stats.kos, int(f.stats.dmg)], 17, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, w, 4)
	# Siegerspruch
	if n > 0 and is_instance_valid(rank[0]) and str(rank[0].data.get("quote", "")) != "":
		var q := "„" + str(rank[0].data.quote) + "“"
		var qa := clampf((t - 0.6) * 3.0, 0.0, 1.0)
		if qa > 0.0:
			UI.panel(c, Rect2(Game.W * 0.5 - 420, 512, 840, 40), Color(0.03, 0.03, 0.14, 0.8 * qa), 12)
			Game.text(c, Vector2(0, 540), q, 24, Color(1, 0.92, 0.6, qa), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 5)
	# neu freigeschaltete Erfolge
	var ach: Array = res.get("ach", [])
	for k in ach.size():
		var a: Dictionary = AchList.info(str(ach[k]))
		var yy := 178.0 + k * 40.0
		var sl := clampf((t - 0.6 - k * 0.25) * 3.0, 0.0, 1.0)
		var bx := Game.W - 470.0 * sl
		UI.panel(c, Rect2(bx, yy, 460, 34), Color(0.25, 0.12, 0.02, 0.92), 10)
		Game.text(c, Vector2(bx + 12, yy + 25), "ERFOLG: " + str(a.get("name", "")).to_upper() + "  ·  neues Outfit!", 19, UI.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 440.0, 4)
	if res.get("daily", false):
		Game.text(c, Vector2(0, 205), "TAGESAUFGABE GESCHAFFT!", 30, Color(0.4, 1, 0.5), HORIZONTAL_ALIGNMENT_CENTER, Game.W, 6)
	var opts: Array = arena.result_options()
	for i in opts.size():
		var sel: bool = i == arena.pause_sel
		var r: Rect2 = arena.result_rect(i, opts.size())
		UI.bar(c, r, sel, t)
		Game.text(c, Vector2(r.position.x, r.position.y + 40), opts[i], 32, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 6)
