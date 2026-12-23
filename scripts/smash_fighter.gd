extends "res://scripts/fighter.gd"
## Smash-Kämpfer: echte 2D-Physik wie Super Smash Bros.
## Bühne mit Kanten und Plattformen, Jumpsquat, Short/Full Hop, Doppelsprung, Fast-Fall, Dash/Run,
## Trefferzonen an Händen/Füßen (aus der Animation), Smash-Rückstoßformel mit DI, Tumble und Tech,
## Schildblase, Rolle, Spotdodge, Airdodge, Kante greifen, Helpless nach der Rückkehr-Attacke.
## x = Weltposition, z = Höhe über dem Bühnenboden (darf unter 0 sein: unter der Bühne).

const SMASH_G := 3800.0
const KB_SPEED := 15.3        # Rückstoß-Einheit -> px/s
const KB_DECAY := 1560.0      # Abbremsen des Rückstoßes (px/s²)
const JSQUAT_T := 0.05        # 3 Frames
const SHIELD_MAX := 50.0
const LEDGE_HANG := 5.0
const FLOOR := 600.0

## Trefferzonen je Pose: [Glied, Radius]. Glieder: hf/hb Hand vorn/hinten, ef/eb Ellbogen, ff/fb Fuß, kf/kb Knie,
## head, body, prop (verlängerte Hand für Requisiten/Waffen)
const POSE_HB := {
	"jab": [["hf", 30.0], ["ef", 22.0]],
	"cross": [["hb", 32.0], ["eb", 22.0]],
	"hook": [["hf", 34.0], ["ef", 24.0]],
	"elbow": [["ef", 34.0]],
	"upper": [["hf", 36.0], ["ef", 26.0]],
	"kick": [["ff", 36.0], ["kf", 26.0]],
	"roundhouse": [["ff", 40.0], ["kf", 30.0]],
	"knee": [["kf", 40.0], ["ff", 24.0]],
	"sweep": [["ff", 38.0], ["kf", 28.0]],
	"tackle": [["body", 62.0], ["head", 44.0]],
	"slide": [["ff", 42.0], ["kf", 32.0]],
	"airpunch": [["hf", 36.0], ["ef", 24.0]],
	"jumpkick": [["ff", 40.0], ["kf", 30.0]],
	"divekick": [["ff", 42.0], ["kf", 30.0]],
	"swing": [["hf", 36.0], ["prop", 46.0]],
	"swing_s": [["hf", 36.0], ["prop", 44.0]],
	"swing_big": [["hf", 40.0], ["prop", 52.0]],
	"haymaker": [["hf", 42.0], ["ef", 30.0]],
	"uppercut_big": [["hf", 44.0], ["ef", 32.0]],
	"crescent": [["ff", 42.0], ["kf", 30.0]],
	"split": [["ff", 38.0], ["fb", 38.0], ["kf", 24.0], ["kb", 24.0]],
	"pound": [["hf", 42.0], ["hb", 42.0]],
	"pound_air": [["hf", 40.0], ["hb", 40.0], ["body", 36.0]],
	"spinkick": [["ff", 38.0], ["fb", 38.0], ["body", 46.0]],
	"bair": [["fb", 42.0], ["kb", 30.0]],
	"uair": [["ff", 40.0], ["fb", 34.0], ["kf", 26.0]],
	"utilt": [["hf", 38.0], ["ef", 28.0]],
	"headbutt": [["head", 50.0]],
	"headbutt_up": [["head", 52.0]],
	"overhead": [["hf", 44.0], ["hb", 40.0]],
	"bellyflop": [["body", 66.0], ["head", 40.0]],
	"flurry": [["hf", 36.0], ["hb", 36.0]],
}

var stage = null              # SmashStage
var plat := -2                # Fläche: -1 Hauptbühne, >= 0 Plattform, -2 in der Luft
var kbv := Vector2.ZERO       # Rückstoß (x, hoch)
var hitstun := 0.0
var tumble := false
var shield_hp := SHIELD_MAX
var helpless := false
var airdodge_used := false
var side_b_used := false
var land_t := 0.0
var dash_t := 0.0
var hold_t := 0.0
var turn_t := 0.0
var ledge_side := 0
var ledge_act := ""
var ledge_cool := 0.0
var ledge_grabs := 0
var through_t := 0.0
var tech_t := -9.0
var prev_shield := false
var down_t := 0.0
var revive_t := 0.0
var charge_btn := "K"
var di_pending := false
var dodge_kind := ""
var mash := 0
var getup_kind := ""
var pummel_cd := 0.0
var wgt := 100.0
var walk_spd := 330.0
var run_spd := 620.0
var dash_spd := 700.0
var air_spd := 400.0
var air_acc := 2100.0
var grav := SMASH_G
var fall_max := 1400.0
var ff_spd := 2100.0
var jump_v := 1600.0
var coyote_t := 0.0
var hop_v := 1080.0
var djump_v := 1500.0
var rise_v := 2050.0
var body_h := 215.0
var show_hb := false


func setup(char_index: int, opts := {}) -> void:
	super.setup(char_index, opts)
	moves = MovesetScript.build_smash(data, power, speed)
	_stats()
	on_floor = true
	plat = -1


func _stats() -> void:
	var s := clampf(speed, 0.75, 1.3)
	var w := clampf(weight, 0.8, 1.4)
	walk_spd = 320.0 * s
	run_spd = 640.0 * s
	dash_spd = 720.0 * s
	air_spd = 430.0 * (0.8 + 0.2 * s)
	air_acc = 2200.0
	grav = SMASH_G * (0.9 + 0.1 * w)
	fall_max = 1380.0 * (0.92 + 0.1 * w)
	ff_spd = fall_max * 1.5
	jump_v = sqrt(2.0 * grav * 345.0 * (0.94 + 0.06 * s))
	hop_v = sqrt(2.0 * grav * 150.0)
	djump_v = sqrt(2.0 * grav * 310.0)
	rise_v = sqrt(2.0 * grav * 560.0)
	wgt = 100.0 * w
	if is_boss:
		wgt = 260.0
	body_h = 215.0 * b_h


func _ss() -> float:
	return size_scale


# ------------------------------------------------------------------ Abfragen

func can_be_hit() -> bool:
	if dying or invuln > 0.0 or vanished or revive_t > 0.0:
		return false
	match state:
		S.DODGE:
			return not _dodge_intangible()
		S.LEDGE:
			return ledge_act == "" and st > 0.05
		S.LYING, S.GETUP, S.DEAD, S.FALLING, S.GRABBED:
			return false
	return true


func _dodge_intangible() -> bool:
	match dodge_kind:
		"roll":
			return st > 0.06 and st < 0.32
		"spot":
			return st > 0.04 and st < 0.27
		"air":
			return st > 0.05 and st < (0.32 if dodge_dir != Vector2.ZERO else 0.45)
		"tech":
			return st < 0.35
	return true


func is_down() -> bool:
	return dying or state in [S.KNOCKDOWN, S.LYING, S.DEAD, S.FALLING, S.GETUP]


func offstage() -> bool:
	return stage != null and not on_floor and stage.is_offstage(position.x, z)


## Trefferfläche (Bildschirmkoordinaten)
func hurt_rect() -> Rect2:
	var s := size_scale
	var w := 72.0 * b_w * s
	var h := body_h * s
	var by := position.y - z
	match state:
		S.CROUCH:
			h *= 0.6
		S.LYING:
			return Rect2(position.x - 95.0 * s, by - 72.0 * s, 190.0 * s, 72.0 * s)
		S.KNOCKDOWN:
			return Rect2(position.x - 80.0 * s, by - 170.0 * s, 160.0 * s, 160.0 * s)
		S.DODGE:
			if dodge_kind == "air":
				h *= 0.8
	return Rect2(position.x - w * 0.5, by - h, w, h)


func body_center() -> Vector2:
	return Vector2(position.x, position.y - z - body_h * size_scale * 0.48)


# ------------------------------------------------------------------ Gliedmaßen (Vorwärtskinematik wie _draw_body)

func limb_pts() -> Dictionary:
	var p := pose
	if p.is_empty():
		p = _base_pose()
	var lift := 0.0
	var hip_h := (THIGH + SHIN) * b_h
	if absf(p.rot) > 5.0 and absf(p.rot) < 300.0:
		lift = 14.0 * minf(absf(p.rot), 90.0) / 90.0
	elif on_floor:
		hip_h = maxf(_leg_height(p.fh, p.fk), _leg_height(p.bh, p.bk))
	var scl := Vector2(facing * size_scale * sq.x, size_scale * sq.y)
	var xf := Transform2D(0.0, position + Vector2(0.0, -z)) * Transform2D(0.0, scl, 0.0, Vector2.ZERO) * Transform2D(deg_to_rad(p.rot), Vector2(0.0, -lift))
	var hip := Vector2(0.0, -hip_h + p.bob)
	var lean := deg_to_rad(p.lean)
	var up := Vector2(sin(lean), -cos(lean))
	var side := Vector2(-up.y, up.x)
	var neck := hip + up * (TORSO * b_h)
	var shw := 11.0 * b_sh * b_w
	var shf := neck + side * shw - up * 6.0
	var shb := neck - side * shw - up * 6.0
	var ef := _limb(shf, p.fs, UPPER * b_h)
	var hf := _limb(ef, p.fs + p.fe, FORE * b_h)
	var eb := _limb(shb, p.bs, UPPER * b_h)
	var hb := _limb(eb, p.bs + p.be, FORE * b_h)
	var kf := _limb(hip + side * 7.0, p.fh, THIGH * b_h)
	var ff := _limb(kf, p.fh - p.fk, SHIN * b_h)
	var kb := _limb(hip - side * 7.0, p.bh, THIGH * b_h)
	var fb := _limb(kb, p.bh - p.bk, SHIN * b_h)
	var ha := deg_to_rad(p.lean * 0.6 + p.head)
	var head := neck + up * 10.0 + Vector2(sin(ha), -cos(ha)) * 48.0 * b_head
	var prop_p := hf + (hf - ef).normalized() * 46.0
	return {"hf": xf * hf, "hb": xf * hb, "ef": xf * ef, "eb": xf * eb, "ff": xf * ff, "fb": xf * fb,
		"kf": xf * kf, "kb": xf * kb, "head": xf * head, "body": xf * (hip + up * 26.0), "prop": xf * prop_p}


# ------------------------------------------------------------------ Update

func _timers() -> void:
	var dt := get_process_delta_time()
	through_t -= dt
	ledge_cool -= dt
	pummel_cd -= dt
	if di_pending:
		di_pending = false
		_apply_di()
	if state in [S.BLOCK, S.BLOCKSTUN]:
		shield_hp -= 8.5 * dt
		if shield_hp <= 0.0 and state == S.BLOCK:
			_shield_break()
	else:
		shield_hp = minf(SHIELD_MAX, shield_hp + 6.0 * dt)
	if hitstun > 0.0:
		hitstun -= dt
	if revive_t > 0.0:
		revive_t -= dt
		if revive_t <= 0.0:
			_leave_revive()
	if dying and not (state in [S.KNOCKDOWN, S.DEAD, S.FALLING]):
		_set_state(S.KNOCKDOWN)
		if on_floor:
			vz = 500.0
			on_floor = false
			plat = -2
			z += 2.0
	elif dying and state == S.KNOCKDOWN and on_floor and kbv.length() < 50.0:
		_set_state(S.DEAD)
	match state:
		S.HURT:
			if st > stun_t:
				_set_state(S.IDLE if on_floor else S.AIR)
				combo_taken = 0
		S.BLOCKSTUN:
			if st > stun_t:
				_set_state(S.BLOCK if ctrl and ctrl.is_held("B") else S.IDLE)
		S.STUN:
			if st > stun_t:
				_set_state(S.IDLE if on_floor else S.AIR)
				shield_hp = SHIELD_MAX * 0.6
		S.LAND:
			if st > land_t:
				_set_state(S.CROUCH if ctrl and ctrl.move.y > 0.6 else S.IDLE)
		S.JSQUAT:
			if st >= JSQUAT_T:
				_jump_now()
		S.LYING:
			if st > 1.1:
				_getup("")
		S.GETUP:
			_update_getup()
		S.DODGE:
			_update_dodge()
		S.GRABBING:
			if grab_target == null or not is_instance_valid(grab_target) or grab_target.state != S.GRABBED:
				grab_target = null
				_set_state(S.IDLE)
			elif brain != null and st > attack.get("hold", 0.35):
				_do_throw(attack.get("throw_dir", ""))
			elif st > 1.6:
				_do_throw("f")
		S.GRABBED:
			if grabbed_by == null or not is_instance_valid(grabbed_by) or grabbed_by.state != S.GRABBING:
				grabbed_by = null
				_set_state(S.AIR if not on_floor else S.IDLE)
			else:
				position.x = grabbed_by.position.x + grabbed_by.facing * 64.0 * grabbed_by.size_scale
				z = grabbed_by.z + 6.0
				on_floor = grabbed_by.on_floor
				plat = grabbed_by.plat
				facing = -grabbed_by.facing
				if ctrl:
					for b in ["P", "K", "J", "S", "G"]:
						if ctrl.take(b):
							mash += 1
					if ctrl.dir_just != Vector2i.ZERO:
						mash += 1
				if mash >= 5 + int(pct / 22.0) and not grabbed_by.attack.get("unbreakable", false):
					mash = 0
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
		S.LEDGE:
			if ledge_act == "" and st > LEDGE_HANG:
				_ledge_drop()


func _physics(delta: float) -> void:
	if stage == null:
		stage = world.stage
	if state == S.GRABBED or state == S.DEAD and blasted:
		return
	if state == S.LEDGE:
		_ledge_physics()
		_finish_physics()
		return
	if revive_t > 0.0:
		vel = Vector2.ZERO
		vz = 0.0
		_finish_physics()
		return
	var z_old := z
	if on_floor:
		position.x += stage.plat_dx(plat)
		position.x += (vel.x + kbv.x) * delta
		kbv.y = 0.0
		if kbv.x != 0.0:
			kbv.x = move_toward(kbv.x, 0.0, KB_DECAY * 2.2 * delta)
		_ground_friction(delta)
		if not stage.supports(plat, position.x):
			if state in [S.BLOCK, S.BLOCKSTUN, S.CROUCH, S.LAND, S.JSQUAT, S.GRABBING] or (state == S.ATTACK and not attack.get("slide", false) and attack_name != "dash" and not attack.has("type")):
				_clamp_to_surface()
			else:
				_leave_ground()
		if on_floor:
			z = stage.surface_h(plat)
	else:
		coyote_t = maxf(0.0, coyote_t - delta)
		var g := grav
		if state == S.DODGE and dodge_kind == "air" and dodge_dir != Vector2.ZERO and st < 0.32:
			g = 0.0
		elif state == S.STUN:
			g *= 0.8
		vz -= g * delta
		var cap := ff_spd if fastfall and state in [S.AIR, S.ATTACK] else fall_max
		vz = maxf(vz, -cap)
		if kbv != Vector2.ZERO:
			var m := kbv.length()
			kbv *= maxf(0.0, m - KB_DECAY * delta) / m
		if state == S.DODGE and dodge_kind == "air" and dodge_dir != Vector2.ZERO:
			var k := clampf(1.0 - st / 0.3, 0.0, 1.0)
			vel.x = dodge_dir.x * 1250.0 * k
			vz = -dodge_dir.y * 1250.0 * k if st < 0.32 else vz
		position.x += (vel.x + kbv.x) * delta
		z += (vz + kbv.y) * delta
		if vz + kbv.y <= 0.0:
			var through: bool = through_t > 0.0 or (ctrl != null and ctrl.move.y > 0.65 and state in [S.AIR, S.ATTACK, S.DODGE])
			var ld: Array = stage.landing(position.x, z_old, z, through)
			if not ld.is_empty():
				z = ld[1]
				plat = ld[0]
				_smash_land()
		if not on_floor:
			_try_ledge()
	_stage_collide(z_old)
	_finish_physics()


var _smoke_t := 0.0
var _prev_p := Vector2.ZERO


func _trail(speed: float) -> void:
	_smoke_t -= get_process_delta_time()
	if speed > 700.0 and _smoke_t <= 0.0 and visible:
		_smoke_t = 0.035
		world.fx.smoke(body_center(), 12.0 + minf(speed / 250.0, 14.0), speed > 2300.0)


func _finish_physics() -> void:
	position.y = FLOOR
	if state == S.KNOCKDOWN and hitstun > 0.0:
		_trail(kbv.length())
	if not blasted and not dying or dying and state != S.DEAD:
		world.check_blast(self)
	var sh: float = stage.surface_under(position.x, z)
	shadow_on = sh > -9000.0 and state != S.LEDGE
	shadow_z = sh if shadow_on else 0.0


func _ground_friction(delta: float) -> void:
	match state:
		S.IDLE, S.WALK, S.VICTORY:
			if not world.accepts_input(self) or ctrl == null:
				vel.x = move_toward(vel.x, 0.0, 3000.0 * delta)
		S.ATTACK:
			var decel := 1100.0 if (attack.get("slide", false) or attack_name == "dash") else 2600.0
			vel.x = move_toward(vel.x, 0.0, decel * delta)
		S.LAND:
			vel.x = move_toward(vel.x, 0.0, 2400.0 * delta)
		S.DODGE:
			pass
		_:
			vel.x = move_toward(vel.x, 0.0, 3200.0 * delta)


func _clamp_to_surface() -> void:
	if plat == -1:
		position.x = clampf(position.x, stage.stage_l, stage.stage_r)
	elif plat >= 0:
		var p: Dictionary = stage.plats[plat]
		position.x = clampf(position.x, p.x0, p.x1)
	vel.x = 0.0
	kbv.x = 0.0


func _leave_ground() -> void:
	# Kanten-Gnade: kurz nach dem Runterlaufen zählt ein Sprung noch als Boden-Sprung
	coyote_t = 0.11 if state in [S.IDLE, S.WALK] else 0.0
	on_floor = false
	plat = -2
	vz = 0.0
	if state in [S.IDLE, S.WALK]:
		_set_state(S.AIR)
	running = false
	jumps_left = maxi(jumps_left, 1)


func _stage_collide(z_old: float) -> void:
	if on_floor:
		return
	var hw := 26.0 * size_scale
	var h := body_h * size_scale * 0.85
	var l: float = stage.stage_l
	var r: float = stage.stage_r
	var bottom: float = -stage.thick
	if position.x + hw <= l or position.x - hw >= r or z >= 0.0 or z + h <= bottom:
		return
	if z_old >= -1.0 and position.x >= l and position.x <= r:
		z = 0.0
		plat = -1
		_smash_land()
		return
	var pen_l := position.x + hw - l
	var pen_r := r - (position.x - hw)
	var pen_d := z + h - bottom
	if pen_d < minf(pen_l, pen_r) and z_old + h <= bottom + 8.0:
		z = bottom - h
		vz = minf(vz, 0.0)
		if kbv.y > 0.0:
			kbv.y = -kbv.y * 0.3
		return
	var bounce := state == S.KNOCKDOWN and hitstun > 0.0
	if pen_l < pen_r:
		position.x = l - hw
		vel.x = minf(vel.x, 0.0)
		if kbv.x > 0.0:
			kbv.x = -kbv.x * (0.45 if bounce else 0.0)
	else:
		position.x = r + hw
		vel.x = maxf(vel.x, 0.0)
		if kbv.x < 0.0:
			kbv.x = -kbv.x * (0.45 if bounce else 0.0)


func _smash_land() -> void:
	var was_help := helpless
	var impact := vz + kbv.y
	on_floor = true
	vz = 0.0
	fastfall = false
	jumps_left = 1
	airdodge_used = false
	side_b_used = false
	helpless = false
	ledge_grabs = 0
	kbv.y = 0.0
	var fp := Vector2(position.x, FLOOR - z)
	match state:
		S.AIR:
			kbv = Vector2.ZERO
			_land(0.22 if was_help else 0.05)
			world.fx.dust(fp, 3 if not was_help else 6)
			Game.play_sfx("land", -13.0)
		S.ATTACK:
			if attack.get("type", "") in ["slam", "dive"]:
				_shockwave(170.0 if attack.type == "slam" else 120.0, float(attack.get("dmg", 12.0)))
				world.fx.dust(fp, 8)
				world.add_shake(5.0)
				_land(0.22)
			elif attack.get("type", "") == "rising" or attack_name == "sp_u":
				_land(0.25)
			elif attack.get("air", false) and not attack.has("type"):
				var auto: bool = st < float(attack.get("a0", 0.0)) - 0.02 or st > float(attack.get("dur", 0.5)) * 0.8
				_land(0.067 if auto else float(attack.get("ll", 0.15)))
				world.fx.dust(fp, 3)
				Game.play_sfx("land", -12.0)
			elif attack.get("airborne", false):
				_land(0.15)
		S.DODGE:
			if dodge_kind == "air":
				_land(0.18 if dodge_dir != Vector2.ZERO else 0.1)
		S.KNOCKDOWN:
			_tumble_land(impact)
		S.HURT, S.STUN:
			world.fx.dust(fp, 3)
		S.FALLING:
			pass


func _land(t: float) -> void:
	_set_state(S.LAND)
	land_t = t
	running = false


func _tumble_land(impact: float) -> void:
	var fp := Vector2(position.x, FLOOR - z)
	if ctrl and ctrl.t - tech_t < 0.34 and not dying:
		# Tech!
		kbv = Vector2.ZERO
		vel = Vector2.ZERO
		hitstun = 0.0
		var ix: float = ctrl.move.x
		_set_state(S.DODGE)
		dodge_kind = "tech"
		dodge_dir = Vector2(signf(ix) if absf(ix) > 0.5 else 0.0, 0.0)
		world.fx.ring(fp + Vector2(0, -60), Color(1, 1, 1), 70.0)
		Game.play_sfx("block", -8.0, 1.3)
		return
	if impact < -1700.0 and hitstun > 0.15 and not dying:
		# Aufprall: einmal abprallen
		vz = minf(-impact * 0.35, 700.0)
		on_floor = false
		plat = -2
		z += 2.0
		hitstun = minf(hitstun, 0.3)
		world.fx.dust(fp, 6)
		Game.play_sfx("fall", -6.0)
		world.add_shake(4.0)
		return
	kbv = Vector2.ZERO
	vel.x *= 0.3
	hitstun = 0.0
	tumble = false
	world.fx.dust(fp, 6)
	Game.play_sfx("fall", -5.0)
	world.add_shake(3.0)
	_set_state(S.DEAD if dying else S.LYING)


# ------------------------------------------------------------------ Steuerung

func _control(delta: float) -> void:
	var c = ctrl
	if c == null:
		return
	var inp: Vector2 = c.move
	var sh: bool = c.is_held("B")
	if sh and not prev_shield:
		tech_t = c.t
	prev_shield = sh
	if revive_t > 0.0:
		if inp.length() > 0.4 or c.peek("J") or c.peek("P") or c.peek("S") or c.peek("K") or c.peek("B"):
			_leave_revive()
		return
	combo_timer -= delta
	match state:
		S.IDLE, S.WALK:
			_ground_control(inp, delta)
		S.CROUCH:
			_crouch_control(inp, delta)
		S.JSQUAT:
			if c.peek("S") and (inp.y < -0.5):
				c.take("S")
				_special("u")
			elif c.peek("K") and (c.k_dir.y < 0 or inp.y < -0.5):
				c.take("K")
				charge_btn = "K"
				_start_move("usmash")
			elif c.peek("P") and c.flicked(0.12) and c.flick_dir.y < 0:
				c.take("P")
				charge_btn = "P"
				_start_move("usmash")
			elif c.peek("P") or c.peek("K"):
				# Sprung + Angriff gleichzeitig = Short Hop mit Luftangriff (wie in Ultimate)
				sh_macro = true
		S.LAND:
			pass
		S.BLOCK:
			_shield_control(inp)
		S.AIR:
			_air_move(inp, delta)
			_air_actions(inp)
		S.KNOCKDOWN:
			if hitstun <= 0.0 and not dying:
				_air_move(inp, delta, 0.6)
				if c.peek("J") or c.peek("P") or c.peek("S") or c.peek("K") or c.peek("B"):
					_set_state(S.AIR)
					tumble = false
					_air_actions(inp)
		S.ATTACK:
			if not on_floor:
				if attack.get("air", false) and not attack.has("type"):
					_air_move(inp, delta)
				elif attack.get("type", "") in ["rising"]:
					vel.x = move_toward(vel.x, inp.x * 380.0, 2600.0 * delta)
				elif attack.has("type"):
					_air_move(inp, delta, 0.45)
			_update_attack(delta)
			if state == S.ATTACK and _can_cancel():
				if on_floor:
					_actions(inp, false)
				else:
					_air_actions(inp)
		S.GRABBING:
			_grab_control(inp)
		S.LEDGE:
			_ledge_control(inp)
		S.LYING:
			if st > 0.2:
				if c.take("P") or c.take("K"):
					_getup("attack")
				elif absf(inp.x) > 0.5:
					_getup("roll", signf(inp.x))
				elif inp.y < -0.5 or c.take("J") or c.take("B"):
					_getup("")
		S.STUN:
			if c.dir_just != Vector2i.ZERO or c.take("P") or c.take("J") or c.take("S") or c.take("K"):
				st += 0.06


func _ground_control(inp: Vector2, delta: float) -> void:
	var c = ctrl
	turn_t -= delta
	# Ducken / durch die Plattform fallen
	if inp.y > 0.6 and absf(inp.x) < 0.6:
		if plat >= 0 and c.dir_just.y > 0 and c.flicked(0.08):
			_drop_through()
			return
		_set_state(S.CROUCH)
		down_t = 0.0
		running = false
		dash_t = 0.0
		vel.x *= 0.5
		_actions(inp, true)
		return
	var ix := inp.x
	var dirx := signf(ix) if absf(ix) > 0.25 else 0.0
	# Dash starten: Stick schnippen (Gamepad) oder Doppeltippen / gedrückt halten (Tastatur)
	if dirx != 0.0:
		hold_t += delta
		var start_dash := false
		if c.analog:
			start_dash = c.flicked(0.06) and c.flick_dir.x == int(dirx) and not running
		else:
			start_dash = (c.double_x != 0 and not running) or (hold_t > 0.13 and not running)
		if start_dash:
			running = true
			dash_t = 0.2
			facing = int(dirx)
			vel.x = dirx * dash_spd
			world.fx.dust(Vector2(position.x, FLOOR - z), 2)
			world.fx.speed_ring(Vector2(position.x, FLOOR - z), col_accent)
			Game.play_sfx("dash", -13.0)
		elif running and int(dirx) != facing:
			if dash_t > 0.0:
				# Dash-Dance: im ersten Antritt sofort in die andere Richtung
				facing = int(dirx)
				dash_t = 0.2
				vel.x = dirx * dash_spd
				world.fx.dust(Vector2(position.x, FLOOR - z), 2)
			else:
				# Wende im Lauf
				facing = int(dirx)
				turn_t = 0.12
				vel.x *= 0.25
		elif not running:
			facing = int(dirx)
	else:
		hold_t = 0.0
		if running:
			running = false
	dash_t -= delta
	var tx := 0.0
	var acc := 3200.0
	if running and dirx != 0.0:
		tx = dirx * (dash_spd if dash_t > 0.0 else run_spd)
		acc = 5200.0 if turn_t <= 0.0 else 2400.0
	elif dirx != 0.0:
		tx = ix * walk_spd if c.analog else dirx * walk_spd
		acc = 3600.0
	else:
		acc = 2800.0
	vel.x = move_toward(vel.x, tx, acc * delta)
	_set_state(S.WALK if absf(vel.x) > 40.0 or dirx != 0.0 else S.IDLE, true)
	if c.is_held("B") and dash_t <= 0.0:
		_shield_on()
		return
	_actions(inp, true)


func _crouch_control(inp: Vector2, delta: float) -> void:
	var c = ctrl
	down_t += delta
	vel.x = move_toward(vel.x, 0.0, 3000.0 * delta)
	if inp.y < 0.5:
		# kurzes Antippen auf einer Plattform = durchfallen
		if plat >= 0 and down_t < 0.16 and not c.analog:
			_drop_through()
			return
		_set_state(S.IDLE)
		return
	if plat >= 0 and c.flicked(0.08) and c.flick_dir.y > 0 and down_t < 0.1:
		_drop_through()
		return
	if c.is_held("B"):
		_shield_on()
		return
	_actions(inp, true)


func _drop_through() -> void:
	on_floor = false
	plat = -2
	through_t = 0.22
	z -= 3.0
	vz = -200.0
	_set_state(S.AIR)
	jumps_left = 1


func _shield_on() -> void:
	_set_state(S.BLOCK)
	block_t = ctrl.t if ctrl else 0.0
	running = false
	vel.x *= 0.2


func _shield_control(inp: Vector2) -> void:
	var c = ctrl
	if not c.is_held("B"):
		_land(0.1)
		return
	if c.take("J"):
		_start_jsquat()
		return
	if c.take("P") or c.take("G"):
		_try_grab()
		return
	if c.peek("S") and inp.y < -0.5:
		c.take("S")
		_special("u")
		return
	if c.peek("K") and (c.k_dir.y < 0 or inp.y < -0.5):
		c.take("K")
		charge_btn = "K"
		_start_move("usmash")
		return
	if c.peek("X") and meter >= 100.0:
		c.take("X")
		_super()
		return
	if c.dir_just.y > 0:
		_dodge_start("spot", Vector2.ZERO)
	elif c.dir_just.x != 0:
		_dodge_start("roll", Vector2(c.dir_just.x, 0))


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
			"up": _special("u")
			"down": _special("b")
			"fwd", "back":
				if d == "back": facing = -facing
				_special("f")
			_: _special("n")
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
		_start_jsquat()
		return
	if c.take("K"):
		var kd: Vector2i = c.k_dir if c.k_dir != Vector2i.ZERO else Vector2i(int(signf(inp.x)) if absf(inp.x) > 0.4 else 0, int(signf(inp.y)) if absf(inp.y) > 0.5 else 0)
		charge_btn = "K"
		running = false
		if kd.y < 0:
			_start_move("usmash")
		elif kd.y > 0:
			_start_move("dsmash")
		else:
			if kd.x != 0:
				facing = kd.x
			_start_move("fsmash")
		return
	if c.take("P"):
		if from_idle and held_item == null:
			var it = world.item_near(self)
			if it and on_floor:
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
		# Smash per Schnippen + Angriff (Gamepad)
		if c.flicked(0.1):
			charge_btn = "P"
			running = false
			if c.flick_dir.y < 0:
				_start_move("usmash")
				return
			if c.flick_dir.y > 0:
				_start_move("dsmash")
				return
			if c.flick_dir.x != 0 and dash_t < 0.15:
				facing = c.flick_dir.x
				_start_move("fsmash")
				return
		if running and from_idle and absf(vel.x) > walk_spd * 1.05:
			running = false
			_start_move("dash")
			return
		match d:
			"up": _start_move("utilt")
			"down": _start_move("dtilt")
			"fwd", "back":
				if d == "back":
					facing = -facing
				_start_move("ftilt")
			_:
				if attack_name == "jab1" and state == S.ATTACK:
					_start_move("jab2")
				elif attack_name == "jab2" and state == S.ATTACK:
					_start_move("jab3")
				else:
					_start_move("jab1")


func _airborne() -> bool:
	return not on_floor


func _start_jsquat() -> void:
	_set_state(S.JSQUAT)
	running = false
	dash_t = 0.0


var sh_macro := false


func _jump_now() -> void:
	var full: bool = ctrl == null or ctrl.is_held("J") or (ctrl.analog and ctrl.move.y < -0.5)
	if sh_macro:
		full = false
	sh_macro = false
	var ix: float = ctrl.move.x if ctrl else 0.0
	_set_state(S.AIR)
	on_floor = false
	plat = -2
	vz = jump_v if full else hop_v
	z += 1.0
	vel.x = clampf(vel.x * 0.85 + ix * air_spd * 0.35, -air_spd * 1.15, air_spd * 1.15)
	jumps_left = 1
	fastfall = false
	sq = Vector2(0.84, 1.18)
	Game.play_sfx("jump", -9.0)


## Luftsteuerung wie Smash: Drift, Fast-Fall
func _air_move(inp: Vector2, delta: float, mult := 1.0) -> void:
	var spd := air_spd * (0.65 if helpless else 1.0)
	if absf(inp.x) > 0.15:
		vel.x = move_toward(vel.x, inp.x * spd, air_acc * mult * delta)
	else:
		vel.x = move_toward(vel.x, 0.0, 500.0 * delta)
	if ctrl and not fastfall and vz <= 150.0 and ctrl.dir_just.y > 0 and state in [S.AIR, S.ATTACK]:
		fastfall = true
		vz = -ff_spd
		Game.play_sfx("fastfall", -14.0)
		world.fx.speed_ring(Vector2(position.x, FLOOR - z), col_accent)


func _air_actions(inp: Vector2) -> void:
	var c = ctrl
	if helpless:
		return
	var d := _dir_of(inp)
	if coyote_t > 0.0 and c.take("J"):
		coyote_t = 0.0
		_jump_now()
		return
	if c.take("J") and jumps_left > 0:
		jumps_left -= 1
		_set_state(S.AIR)
		vz = djump_v
		kbv = Vector2.ZERO
		vel.x = inp.x * air_spd
		fastfall = false
		sq = Vector2(0.82, 1.2)
		world.fx.speed_ring(Vector2(position.x, FLOOR - z), col_accent)
		Game.play_sfx("djump", -8.0)
		return
	if c.take("B"):
		if not airdodge_used:
			_dodge_start("air", inp)
		return
	if c.take("S"):
		match d:
			"up": _special("u")
			"down": _special("a")
			"fwd", "back":
				if d == "back":
					facing = -facing
				_special("f")
			_: _special("n")
		return
	if c.take("X"):
		if meter >= 100.0:
			_super()
			return
	if c.take("G"):
		if held_item and is_instance_valid(held_item):
			world.throw_item(self, held_item)
			held_item = null
		return
	var aer := ""
	if c.take("K"):
		var kd: Vector2i = c.k_dir if c.k_dir != Vector2i.ZERO else Vector2i(int(signf(inp.x)) if absf(inp.x) > 0.4 else 0, int(signf(inp.y)) if absf(inp.y) > 0.5 else 0)
		if kd.y < 0: aer = "uair"
		elif kd.y > 0: aer = "dair"
		elif kd.x == facing: aer = "fair"
		elif kd.x != 0: aer = "bair"
		else: aer = "nair"
	elif c.take("P"):
		match d:
			"up": aer = "uair"
			"down": aer = "dair"
			"fwd": aer = "fair"
			"back": aer = "bair"
			_: aer = "nair"
	if aer != "":
		_start_move(aer)


## Richtung relativ zur Blickrichtung (Smash: Diagonalen zählen eher als hoch/runter)
func _dir_of(inp: Vector2) -> String:
	var r := _rel(inp)
	if r.y < -0.5 and absf(r.y) >= absf(r.x) * 0.8:
		return "up"
	if r.y > 0.5 and absf(r.y) >= absf(r.x) * 0.8:
		return "down"
	if r.x > 0.35:
		return "fwd"
	if r.x < -0.35:
		return "back"
	return "neutral"


func _start_move(k: String) -> void:
	charge = 0.0
	_begin(moves[k], k)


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
	if on_floor and not a.get("air", false):
		if n == "dash" or a.get("slide", false):
			vel.x = facing * maxf(absf(vel.x), dash_spd * 0.95)
		elif not a.has("type"):
			vel.x = vel.x * 0.25 + facing * float(a.get("lunge", 0.0)) * 0.6
	if not a.has("type") and n != "weapon" and n != "grab":
		if a.get("heavy", false) or a.get("smash", false):
			Game.play_sfx("whoosh_heavy", -10.0)
		else:
			Game.play_sfx("whoosh", -12.0, randf_range(1.0, 1.12))


func _can_cancel() -> bool:
	if attack.has("type") or attack_name in ["dash", "grab", "weapon", "throw_done", "getup_atk"]:
		return false
	if attack_name in ["jab1", "jab2"]:
		return st >= float(attack.get("a1", 0.0)) + 0.02
	return st >= float(attack.get("dur", 0.3)) * 0.88


func _update_attack(delta: float) -> void:
	if attack.has("type"):
		_update_special(delta)
		return
	if attack_name == "grab":
		if st >= attack.a0 and st <= attack.a1:
			_grab_check()
		if state == S.ATTACK and st >= attack.dur:
			_end_attack()
		return
	if st >= attack.a0 and st <= attack.a1:
		_check_hits(attack)
	if attack.get("smash", false) and ctrl and ctrl.is_held(charge_btn) and charge < 1.0 and st >= attack.a0 - 0.03 and st < attack.a0:
		if charge == 0.0:
			Game.play_sfx("charge", -9.0)
		charge = minf(1.0, charge + delta)
		st -= delta
		if int(charge * 20.0) % 4 == 0:
			flash_t = 0.03
	if st >= attack.dur:
		if attack.get("air", false) or not on_floor:
			_set_state(S.AIR if not on_floor else S.IDLE)
		else:
			_end_attack()


func _end_attack() -> void:
	super._end_attack()
	if not on_floor:
		_set_state(S.AIR)
		if attack_name == "sp_u":
			helpless = true


# ------------------------------------------------------------------ Ausweichen, Aufstehen

func _dodge_start(kind: String, d: Vector2) -> void:
	_set_state(S.DODGE)
	dodge_kind = kind
	running = false
	match kind:
		"roll":
			dodge_dir = Vector2(signf(d.x), 0.0)
			Game.play_sfx("whoosh", -12.0, 1.3)
		"spot":
			dodge_dir = Vector2.ZERO
			vel.x = 0.0
			Game.play_sfx("whoosh", -14.0, 1.5)
		"air":
			airdodge_used = true
			fastfall = false
			dodge_dir = d.normalized() if d.length() > 0.35 else Vector2.ZERO
			if dodge_dir == Vector2.ZERO:
				vel.x *= 0.6
				vz = maxf(vz * 0.3, -200.0)
			kbv = Vector2.ZERO
			Game.play_sfx("whoosh", -12.0, 1.6)
	ghost_t = 0.25


func _update_dodge() -> void:
	match dodge_kind:
		"roll", "tech":
			var dur := 0.45 if dodge_kind == "roll" else 0.42
			var k := clampf(st / dur, 0.0, 1.0)
			if dodge_dir.x != 0.0:
				vel.x = dodge_dir.x * (680.0 if dodge_kind == "roll" else 560.0) * (1.0 - k * k)
			if st > dur:
				if dodge_kind == "roll" and dodge_dir.x != 0.0:
					facing = -int(dodge_dir.x)
				vel.x = 0.0
				_set_state(S.IDLE if on_floor else S.AIR)
		"spot":
			if st > 0.35:
				_set_state(S.IDLE if on_floor else S.AIR)
		"air":
			var total := 0.55 if dodge_dir != Vector2.ZERO else 0.6
			if st > total:
				_set_state(S.AIR)
		_:
			if st > 0.4:
				_set_state(S.IDLE if on_floor else S.AIR)


func _getup(kind: String, dirx := 0.0) -> void:
	_set_state(S.GETUP)
	getup_kind = kind
	dodge_dir = Vector2(dirx, 0.0)
	hit_list.clear()


func _update_getup() -> void:
	match getup_kind:
		"roll":
			var k := clampf(st / 0.5, 0.0, 1.0)
			vel.x = dodge_dir.x * 600.0 * (1.0 - k * k)
			if st > 0.5:
				vel.x = 0.0
				_set_state(S.IDLE)
				invuln = 0.1
		"attack":
			if st > 0.22 and st < 0.32:
				_check_hits({"dmg": 7.0, "bkb": 55.0, "kbg": 30.0, "ang": 35.0, "pose": "split", "both": true, "reach": 120.0})
			if st > 0.55:
				_set_state(S.IDLE)
		_:
			if st > 0.38:
				_set_state(S.IDLE)
				invuln = 0.1


func _target_pose() -> Dictionary:
	var p := _base_pose()
	var tt := Time.get_ticks_msec() / 1000.0
	match state:
		S.CROUCH:
			p.bob = 2.0; p.fh = 72.0; p.fk = 125.0; p.bh = 28.0; p.bk = 112.0; p.lean = 24.0
			p.fs = 45.0; p.fe = 95.0; p.bs = 30.0; p.be = 100.0; p.head = 12.0
			return p
		S.JSQUAT, S.LAND:
			p.bob = 2.0; p.fh = 56.0; p.fk = 100.0; p.bh = 18.0; p.bk = 88.0; p.lean = 16.0
			p.fs = 20.0; p.fe = 60.0; p.bs = 10.0; p.be = 70.0
			return p
		S.LEDGE:
			match ledge_act:
				"climb", "roll", "attack":
					var k := clampf(st / 0.3, 0.0, 1.0)
					p.fs = 160.0 - k * 100.0; p.fe = 20.0; p.bs = 150.0 - k * 100.0; p.be = 30.0
					p.fh = 90.0 * (1.0 - k) + 20.0; p.fk = 110.0 * (1.0 - k) + 20.0; p.lean = 30.0 * (1.0 - k)
					if ledge_act == "roll" and st > 0.2:
						p.rot = -360.0 * clampf((st - 0.2) / 0.3, 0.0, 1.0)
					if ledge_act == "attack" and st > 0.2:
						p.fh = 95.0; p.fk = 0.0; p.lean = -18.0
				_:
					p.fs = 176.0; p.fe = 4.0; p.bs = 170.0; p.be = 8.0; p.lean = 4.0; p.head = -8.0
					p.fh = 14.0 + sin(tt * 3.0) * 6.0; p.fk = 30.0; p.bh = -8.0 - sin(tt * 3.0) * 6.0; p.bk = 24.0
			return p
		S.BLOCK, S.BLOCKSTUN:
			p.fs = 70.0; p.fe = 130.0; p.bs = 60.0; p.be = 130.0; p.lean = 6.0; p.head = 8.0
			p.fh = 24.0; p.fk = 44.0; p.bh = -20.0; p.bk = 40.0; p.bob = 0.0
			if state == S.BLOCKSTUN: p.lean = -8.0
			return p
		S.DODGE:
			match dodge_kind:
				"spot":
					p.lean = -18.0; p.head = -12.0; p.fh = 20.0; p.bh = -26.0; p.fs = -20.0; p.bs = -30.0; p.bob = 6.0
				"air":
					p.fh = 90.0; p.fk = 120.0; p.bh = 70.0; p.bk = 120.0; p.fs = 110.0; p.fe = 100.0; p.bs = 100.0; p.be = 100.0; p.lean = 20.0
					if dodge_dir != Vector2.ZERO:
						p.rot = -300.0 * clampf(st / 0.32, 0.0, 1.0) * signf(dodge_dir.x * facing if dodge_dir.x != 0.0 else 1.0)
				_:
					p.rot = -360.0 * clampf(st / 0.42, 0.0, 1.0) * signf(dodge_dir.x * facing if dodge_dir.x != 0.0 else 1.0)
					p.fh = 80.0; p.fk = 120.0; p.bh = 70.0; p.bk = 120.0; p.fs = 100.0; p.fe = 100.0; p.bs = 90.0; p.be = 100.0; p.bob = 30.0
			return p
		S.GETUP:
			if getup_kind == "attack" and st > 0.15:
				p.fh = 88.0; p.fk = 0.0; p.bh = -88.0; p.bk = 0.0; p.bob = 44.0; p.fs = 95.0; p.fe = 0.0; p.bs = 95.0; p.be = 0.0
				return p
			if getup_kind == "roll":
				p.rot = -360.0 * clampf(st / 0.5, 0.0, 1.0) * signf(dodge_dir.x * facing if dodge_dir.x != 0.0 else 1.0)
				p.fh = 80.0; p.fk = 120.0; p.bh = 70.0; p.bk = 120.0; p.bob = 30.0
				return p
			p.rot = -90.0 * (1.0 - clampf(st / 0.3, 0.0, 1.0))
			p.fh = 70.0; p.fk = 100.0; p.bh = 20.0; p.bk = 90.0
			return p
		S.AIR:
			if helpless:
				var w := sin(tt * 14.0)
				p.fs = 150.0 + w * 25.0; p.fe = 40.0; p.bs = 140.0 - w * 25.0; p.be = 40.0
				p.fh = 30.0; p.fk = 60.0; p.bh = -10.0; p.bk = 50.0; p.lean = -8.0; p.head = -14.0
				return p
			if vz > 300.0:
				p.fh = 50.0; p.fk = 90.0; p.bh = 0.0; p.bk = 60.0; p.fs = 130.0; p.fe = 30.0; p.bs = 110.0; p.be = 40.0
			elif fastfall:
				p.fh = 10.0; p.fk = 20.0; p.bh = -10.0; p.bk = 20.0; p.fs = 160.0; p.fe = 10.0; p.bs = 150.0; p.be = 10.0
			else:
				p.fh = 30.0; p.fk = 50.0; p.bh = -12.0; p.bk = 40.0; p.fs = 90.0; p.fe = 50.0; p.bs = 70.0; p.be = 60.0
			return p
		S.KNOCKDOWN:
			if hitstun > 0.0 and tumble:
				p.rot = fmod(st * 720.0, 360.0) * -signf(float(facing))
				p.fs = 140.0; p.fe = 30.0; p.bs = 120.0; p.be = 20.0; p.fh = 60.0; p.fk = 90.0; p.bh = 30.0; p.bk = 80.0
				return p
			p.rot = -40.0; p.fs = 140.0; p.fe = 40.0; p.bs = 120.0; p.be = 30.0; p.fh = 40.0; p.fk = 60.0; p.bh = 20.0; p.bk = 50.0
			return p
	return super._target_pose()


# ------------------------------------------------------------------ Kante

func _try_ledge() -> void:
	if ledge_cool > 0.0 or dying or not (state in [S.AIR, S.KNOCKDOWN, S.DODGE, S.ATTACK]):
		return
	if state == S.KNOCKDOWN and hitstun > 0.0:
		return
	if state == S.DODGE and dodge_kind != "air":
		return
	if state == S.ATTACK and not (attack.get("type", "") == "rising" or attack_name == "sp_u" or helpless):
		return
	if vz + kbv.y > 100.0 and not (state == S.ATTACK and st > 0.25):
		return
	if ctrl and ctrl.move.y > 0.65:
		return
	var s := size_scale
	for side in [-1, 1]:
		var ex: float = stage.stage_l if side == -1 else stage.stage_r
		var dx: float = (position.x - ex) * side
		if dx > -40.0 * s and dx < 150.0 * s and z < -50.0 * s and z > -260.0 * s:
			for o in world.fighters:
				if o != self and is_instance_valid(o) and o.get("state") == S.LEDGE and o.get("ledge_side") == side:
					o.ledge_trumped()
			_grab_ledge(side)
			return


func _grab_ledge(side: int) -> void:
	_set_state(S.LEDGE)
	ledge_side = side
	ledge_act = ""
	facing = -side
	vel = Vector2.ZERO
	vz = 0.0
	kbv = Vector2.ZERO
	hitstun = 0.0
	tumble = false
	helpless = false
	fastfall = false
	jumps_left = 1
	airdodge_used = false
	side_b_used = false
	if ledge_grabs == 0:
		invuln = maxf(invuln, 0.6)
	ledge_grabs += 1
	_ledge_physics()
	Game.play_sfx("grab", -10.0, 1.3)


func ledge_trumped() -> void:
	_set_state(S.AIR)
	ledge_cool = 0.6
	vz = 400.0
	vel.x = ledge_side * 200.0
	invuln = 0.0


func _ledge_hang_pos() -> Vector2:
	var ex: float = stage.stage_l if ledge_side == -1 else stage.stage_r
	return Vector2(ex + ledge_side * 40.0 * size_scale, -168.0 * size_scale * b_h)


func _ledge_physics() -> void:
	var hp0 := _ledge_hang_pos()
	var ex: float = stage.stage_l if ledge_side == -1 else stage.stage_r
	match ledge_act:
		"":
			position.x = hp0.x
			z = hp0.y
		"climb", "roll", "attack":
			var k := clampf(st / 0.3, 0.0, 1.0)
			var top := Vector2(ex - ledge_side * 55.0 * size_scale, 0.0)
			position.x = lerpf(hp0.x, top.x, k)
			z = lerpf(hp0.y, top.y, sqrt(k))
			if ledge_act == "climb" and st >= 0.33:
				_ledge_finish()
			elif ledge_act == "roll":
				if st > 0.3:
					position.x = top.x - ledge_side * 280.0 * clampf((st - 0.3) / 0.3, 0.0, 1.0)
				if st >= 0.62:
					_ledge_finish()
			elif ledge_act == "attack":
				if st > 0.32 and st < 0.42:
					_check_hits({"dmg": 8.0, "bkb": 60.0, "kbg": 25.0, "ang": 35.0, "pose": "kick"})
				if st >= 0.65:
					_ledge_finish()


func _ledge_finish() -> void:
	z = 0.0
	on_floor = true
	plat = -1
	_set_state(S.IDLE)
	ledge_act = ""
	vel = Vector2.ZERO


func _ledge_control(inp: Vector2) -> void:
	var c = ctrl
	if ledge_act != "" or st < 0.14:
		return
	# nur frische Eingaben zählen: wer beim Zurückkommen die Richtung hält, fällt nicht gleich wieder runter
	var dj: Vector2i = c.dir_just
	var toward: bool = dj.x != 0 and dj.x == -ledge_side
	var away: bool = dj.x != 0 and dj.x == ledge_side
	if dj.y > 0 or away:
		_ledge_drop()
		return
	if c.take("J"):
		_set_state(S.AIR)
		on_floor = false
		z = 10.0
		position.x = (stage.stage_l if ledge_side == -1 else stage.stage_r) + ledge_side * 10.0
		vz = jump_v * 0.95
		vel.x = -ledge_side * 160.0
		jumps_left = 1
		invuln = maxf(invuln, 0.15)
		Game.play_sfx("jump", -9.0)
		return
	if c.take("B"):
		_ledge_start("roll")
	elif c.take("P") or c.take("K"):
		_ledge_start("attack")
	elif toward or dj.y < 0:
		_ledge_start("climb")


func _ledge_start(act: String) -> void:
	ledge_act = act
	st = 0.0
	hit_list.clear()
	invuln = maxf(invuln, 0.3 if act != "attack" else 0.25)


func _ledge_drop() -> void:
	_set_state(S.AIR)
	ledge_act = ""
	ledge_cool = 0.35
	position.x += ledge_side * 12.0
	vz = 0.0
	on_floor = false
	plat = -2


# ------------------------------------------------------------------ Wiederbelebung

func respawn(pos: Vector2) -> void:
	super.respawn(pos)
	z = 560.0
	on_floor = false
	plat = -2
	revive_t = 3.0
	invuln = 0.0
	kbv = Vector2.ZERO
	hitstun = 0.0
	tumble = false
	helpless = false
	shield_hp = SHIELD_MAX
	jumps_left = 1
	airdodge_used = false
	side_b_used = false
	_set_state(S.AIR)


func _leave_revive() -> void:
	revive_t = 0.0
	invuln = 1.6
	_set_state(S.AIR)
	vz = 0.0


# ------------------------------------------------------------------ Treffer

func _hitboxes(a: Dictionary, both: bool, radius: float) -> Array:
	var s := size_scale
	var out := []
	if radius > 0.0:
		out.append([body_center(), radius * s])
		return out
	var pz: String = a.get("pose", "")
	var hb: Array = a.get("hb", POSE_HB.get(pz, []))
	if a.get("up_hit", false):
		var c := body_center()
		out.append([c + Vector2(facing * 20.0 * s, -70.0 * s), 70.0 * s])
		out.append([c + Vector2(0, -150.0 * s), 60.0 * s])
		return out
	if hb.is_empty() or a.has("type"):
		var reach: float = float(a.get("reach", 90.0)) * s
		var c2 := body_center()
		var x := 20.0 * s
		var dirs := [1, -1] if (both or a.get("both", false)) else [1]
		while x <= reach:
			for dd in dirs:
				out.append([c2 + Vector2(facing * dd * x, 0.0), 62.0 * s])
			x += 50.0 * s
		return out
	var lp := limb_pts()
	for e in hb:
		var p: Vector2 = lp.get(e[0], body_center())
		out.append([p, float(e[1]) * s])
		if both or a.get("both", false):
			out.append([Vector2(2.0 * position.x - p.x, p.y), float(e[1]) * s])
	return out


static func _circle_rect(c: Vector2, r: float, rr: Rect2) -> bool:
	var q := Vector2(clampf(c.x, rr.position.x, rr.end.x), clampf(c.y, rr.position.y, rr.end.y))
	return q.distance_squared_to(c) <= r * r


func _check_hits(a: Dictionary, both := false, radius := -1.0) -> int:
	var circles := _hitboxes(a, both, radius)
	if show_hb:
		_dbg_hb = circles
		_dbg_t = 0.15
	var n := 0
	for t in world.get_hittables(self):
		if t in hit_list or not is_instance_valid(t) or not t.can_be_hit():
			continue
		var hr: Rect2
		if t.has_method("hurt_rect"):
			hr = t.hurt_rect()
		else:
			hr = Rect2(t.position.x - 45.0, t.position.y - float(t.get("z") if t.get("z") != null else 0.0) - 130.0, 90.0, 130.0)
		var hit := false
		for c in circles:
			if _circle_rect(c[0], c[1], hr):
				hit = true
				break
		if not hit:
			continue
		hit_list.append(t)
		var dx: float = t.position.x - position.x
		var dir := -facing if a.get("back", false) else facing
		if both or radius > 0.0 or a.get("both", false):
			dir = 1 if dx >= 0.0 else -1
		_deal(t, a, dir)
		n += 1
	return n


var _dbg_hb: Array = []
var _dbg_t := 0.0


func _deal(t, a: Dictionary, dir: int) -> void:
	var info := a.duplicate()
	info.dmg = float(a.get("dmg", 5.0)) * eff_power()
	if a.get("smash", false) and charge > 0.0:
		info.dmg *= 1.0 + 0.4 * charge
	info["att_pct"] = pct
	var res: String = t.take_hit(info, dir, self)
	if res == "hit" or res == "counter":
		hit_landed = true
		add_meter(info.dmg * 1.2)
	elif res == "blocked":
		hit_landed = true
		add_meter(info.dmg * 0.4)
	world.on_hit(self, t, info, res)


static func legacy_kb(info: Dictionary) -> Array:
	## Alte Werte (knock/launch) in Smash-Werte (bkb, kbg, Winkel) umrechnen
	var kn: float = float(info.get("knock", 60.0))
	var la: float = float(info.get("launch", 0.0))
	if la <= 0.0 and kn <= 130.0:
		return [8.0 + kn * 0.12, 18.0, 35.0]
	var spd := sqrt(kn * kn + la * la)
	var ang := clampf(rad_to_deg(atan2(la, maxf(kn, 1.0))), 20.0, 85.0)
	var bkb := 18.0 + spd * 0.04
	var kbg := 70.0 + clampf(spd, 0.0, 1000.0) * 0.03
	if float(info.get("dmg", 0.0)) >= 24.0:
		kbg += 25.0
	return [bkb, kbg, ang]


func take_hit(info: Dictionary, dir: int, attacker) -> String:
	var dmg: float = info.get("dmg", 5.0)
	if countering and attacker and is_instance_valid(attacker) and attacker is Fighter:
		_counter_strike(attacker)
		return "parried"
	if reflecting and dir == -facing:
		Game.play_sfx("parry", -4.0)
		return "blocked"
	# Schild
	if state in [S.BLOCK, S.BLOCKSTUN] and not info.get("unblockable", false):
		if ctrl and ctrl.t - block_t < 0.1 and attacker and attacker is Fighter and state == S.BLOCK:
			attacker.parried()
			add_meter(15.0)
			Game.play_sfx("parry", -2.0)
			return "parried"
		shield_hp -= dmg * 1.2 + 1.0
		_set_state(S.BLOCKSTUN)
		stun_t = 0.05 + dmg * 0.8 / 60.0
		vel.x = dir * (110.0 + dmg * 16.0)
		Game.play_sfx("block", -4.0)
		if shield_hp <= 0.0:
			_shield_break()
		return "blocked"
	last_attacker = attacker
	if attacker and attacker is Fighter:
		attacker.stats.dmg += dmg
	if state == S.LEDGE:
		ledge_act = ""
	if held_item and is_instance_valid(held_item) and (info.get("heavy", false) or dmg >= 10.0):
		world.drop_item(self, held_item)
		held_item = null
	if state == S.GRABBING and grab_target and is_instance_valid(grab_target):
		grab_target._set_state(S.IDLE if grab_target.on_floor else S.AIR)
		grab_target.grabbed_by = null
		grab_target = null
	var perc := pct
	if pct_mode:
		pct = minf(pct + dmg, 999.0)
		perc = pct
	else:
		hp -= dmg
		perc = (max_hp - hp) * 0.9
		if hp <= 0.0:
			hp = 0.0
			dying = true
			if attacker and attacker is Fighter and attacker != self:
				attacker.stats.kos += 1
	flash_t = 0.12
	facing = -dir
	if ctrl:
		Game.rumble(ctrl.device, 0.4, 0.6 if dmg >= 10.0 else 0.2, 0.15)
	# Rückstoß (Smash-Formel)
	var kp: Array
	if info.has("bkb"):
		kp = [float(info.bkb), float(info.get("kbg", 100.0)), float(info.get("ang", 361.0))]
	else:
		kp = legacy_kb(info)
	var w := wgt * (1.7 if giant_t > 0.0 else 1.0)   # Riese: schwerer wegzuschleudern
	var kb: float = ((perc / 10.0 + perc * dmg / 20.0) * 200.0 / (w + 100.0) * 1.4 + 18.0) * kp[1] / 100.0 + kp[0]
	if state == S.CROUCH:
		kb *= 0.85
	var apct: float = float(info.get("att_pct", 0.0))
	if apct > 35.0:
		kb *= 1.0 + clampf((apct - 35.0) / 115.0, 0.0, 1.0) * 0.1
	if is_boss:
		kb *= 0.3
	if dying:
		kb = maxf(kb, 170.0)
	var ang: float = kp[2]
	if ang >= 360.0:
		ang = 0.0 if (on_floor and kb < 60.0) else 38.0
	elif ang == 270.0 or (info.get("spike", false) and not info.has("bkb")):
		if on_floor:
			ang = 80.0
		else:
			ang = -80.0
			world.fx.popup(Vector2(position.x, FLOOR - z - 200.0), "METEOR!", Color(1, 0.5, 0.2), 30)
			Game.announce("meteor")
	var vdir := Vector2(cos(deg_to_rad(ang)) * dir, sin(deg_to_rad(ang)))
	if info.has("pull"):
		# Haken: zum Werfer ziehen
		var pv: Vector2 = info.pull
		_set_state(S.HURT)
		stun_t = 0.5
		hitstun = 0.5
		kbv = Vector2(pv.x, 120.0 if not on_floor else 0.0)
		_hit_sfx(dmg, info, false)
		return "hit"
	_apply_kb(kb, vdir)
	combo_taken += 1
	_hit_sfx(dmg, info, kb >= 80.0)
	return "hit"


func _apply_kb(kb: float, vdir: Vector2) -> void:
	hitstun = kb * 0.4 / 60.0
	var spd := kb * KB_SPEED
	vel = Vector2.ZERO
	vz = 0.0
	fastfall = false
	helpless = false
	running = false
	if is_boss:
		_set_state(S.HURT)
		stun_t = minf(hitstun, 0.25)
		kbv = Vector2(vdir.x * spd * 0.3, 0.0)
		return
	if on_floor and kb < 32.0:
		_set_state(S.HURT)
		stun_t = maxf(hitstun, 0.14)
		kbv = Vector2(vdir.x * spd, 0.0)
		return
	kbv = vdir * spd
	if on_floor and kbv.y > 30.0:
		on_floor = false
		plat = -2
		z += 2.0
	elif on_floor:
		kbv.y = 0.0
	if kb >= 80.0 or dying:
		_set_state(S.KNOCKDOWN)
		tumble = true
	else:
		_set_state(S.HURT)
		tumble = false
	stun_t = hitstun
	di_pending = true


func _apply_di() -> void:
	## DI: Stick senkrecht zur Flugbahn dreht sie um bis zu 15°
	if kbv.length() < 200.0:
		return
	var di := Vector2.ZERO
	if brain and brain.has_method("di_for"):
		di = brain.di_for(self)
	elif ctrl:
		di = ctrl.move
	if di.length() < 0.3:
		return
	var u := Vector2(di.x, -di.y).normalized()
	var v := kbv.normalized()
	var cross := v.x * u.y - v.y * u.x
	kbv = kbv.rotated(deg_to_rad(15.0) * clampf(cross, -1.0, 1.0))


func _shield_break() -> void:
	shield_hp = 0.0
	_set_state(S.STUN)
	stun_t = 2.4
	on_floor = false
	plat = -2
	z += 2.0
	vz = 1300.0
	kbv = Vector2.ZERO
	world.fx.popup(Vector2(position.x, FLOOR - z - 240.0), "SCHILD ZERBROCHEN!", Color(1, 0.6, 0.3), 34)
	world.fx.ring(body_center(), col_accent, 120.0)
	Game.play_sfx("wallbreak", -2.0)
	world.add_shake(8.0)


## Voraussage: fliegt der Kämpfer gerade aus der Blast-Zone? (für Zeitlupe beim K.O.-Treffer)
func predict_blast() -> bool:
	if stage == null:
		return false
	var p := Vector2(position.x, z)
	var k := kbv
	var v := vz
	var dt := 1.0 / 30.0
	for i in 120:
		var m := k.length()
		if m > 0.0:
			k *= maxf(0.0, m - KB_DECAY * dt) / m
		v = maxf(v - grav * dt, -fall_max)
		p += Vector2(k.x, k.y + v) * dt
		if p.x < stage.blast.l or p.x > stage.blast.r or p.y > stage.blast.top or p.y < stage.blast.bottom:
			return true
		if k.length() < 50.0 and p.y > -50.0:
			return false
	return false


# ------------------------------------------------------------------ Griffe und Würfe

func _try_grab() -> void:
	var a := {"dur": 0.5 if not running else 0.6, "a0": 0.1, "a1": 0.15, "pose": "grab", "dmg": 0.0, "hold": randf_range(0.2, 0.55)}
	if running:
		a.a1 = 0.18
	running = false
	grab_dmg = 13.0
	_begin(a, "grab")
	vel.x *= 0.3


func _grab_check() -> void:
	var s := size_scale
	var reach := 120.0 * s
	for t in world.get_hittables(self):
		if not (t is Fighter) or not is_instance_valid(t) or not t.can_be_hit() or t.state == S.GRABBED:
			continue
		var dx: float = (t.position.x - position.x) * facing
		if dx < -10.0 or dx > reach:
			continue
		if absf(t.z - z) > 90.0 * s:
			continue
		if t.get("is_boss"):
			continue
		_catch(t, attack)
		t.mash = 0
		t.kbv = Vector2.ZERO
		Game.play_sfx("grab", -2.0)
		return


func _grab_control(inp: Vector2) -> void:
	var c = ctrl
	if grab_target == null or not is_instance_valid(grab_target) or st < 0.08:
		return
	var td := ""
	var kd: Vector2i = c.k_dir if c.peek("K") else Vector2i.ZERO
	if c.peek("K"):
		c.take("K")
		if kd == Vector2i.ZERO:
			kd = Vector2i(facing, 0)
	if kd == Vector2i.ZERO and (c.dir_just != Vector2i.ZERO or inp.length() > 0.7):
		var r := _rel(inp)
		kd = Vector2i(int(signf(r.x * facing)) if absf(r.x) > 0.4 else 0, int(signf(r.y)) if absf(r.y) > 0.5 else 0)
	if kd != Vector2i.ZERO:
		var rx := kd.x * facing
		if kd.y < 0: td = "u"
		elif kd.y > 0: td = "d"
		elif rx < 0: td = "b"
		else: td = "f"
		_do_throw(td)
		return
	if (c.take("P") or c.take("G")) and pummel_cd <= 0.0:
		pummel_cd = 0.28
		var t = grab_target
		if t.pct_mode:
			t.pct = minf(t.pct + 1.6, 999.0)
		else:
			t.hp = maxf(1.0, t.hp - 1.6)
		t.flash_t = 0.1
		t.hitlag = 0.06
		hitlag = 0.06
		attack["pose"] = "jab"
		st = maxf(st, 0.1)
		Game.play_sfx("hit_light", -6.0)
		world.fx.spark(t.body_center(), false, col_accent.lightened(0.4))


func _do_throw(td := "") -> void:
	var t = grab_target
	grab_target = null
	_set_state(S.ATTACK)
	attack = {"dur": 0.32, "a0": 0.0, "a1": 0.0, "pose": "throw"}
	attack_name = "throw_done"
	if t == null or not is_instance_valid(t):
		return
	t.grabbed_by = null
	if td == "":
		td = "f"
	var tw: Dictionary = MovesetScript.THROWS[td]
	var sk: Dictionary = MovesetScript.SMASH_THROWS[td]
	var back: bool = tw.get("back", false)
	var dir := -facing if back else facing
	if back:
		t.position.x = position.x - facing * 50.0
	var info := {"dmg": float(tw.dmg) * eff_power() * (grab_dmg / 13.0), "bkb": sk.bkb, "kbg": sk.kbg, "ang": sk.ang, "heavy": true, "unblockable": true}
	world.fx.popup(Vector2(position.x, FLOOR - z - 250.0), str(tw.name).to_upper(), col_accent, 26)
	t._set_state(S.IDLE if t.on_floor else S.AIR)
	var res: String = t.take_hit(info, dir, self)
	world.on_hit(self, t, info, res)
	world.add_shake(5.0)
	Game.play_sfx("throw", 0.0)
	if back:
		facing = -facing


func break_grab() -> void:
	if grab_target and is_instance_valid(grab_target):
		var g = grab_target
		g._set_state(S.AIR if not g.on_floor else S.IDLE)
		g.vel = Vector2(-facing * 300.0, 0)
		g.grabbed_by = null
		world.fx.popup(Vector2(g.position.x, FLOOR - g.z - 190.0), "BEFREIT!", Color(0.6, 1, 1))
	grab_target = null
	_set_state(S.IDLE if on_floor else S.AIR)
	vel = Vector2(-facing * 260.0, 0)
	Game.play_sfx("parry", -6.0, 0.8)


# ------------------------------------------------------------------ Spezialangriffe

func _special(slot_key: String) -> void:
	if slot_key == "f" and not on_floor:
		if side_b_used:
			return
	if slot_key == "u":
		cooldowns["u"] = 0.0
	var before := state
	var z0 := z
	var fl0 := on_floor
	super._special(slot_key)
	z = z0
	on_floor = fl0
	if state != S.ATTACK or not attack_name.begins_with("sp_"):
		return
	if slot_key == "f" and not on_floor:
		side_b_used = true
	var t: String = attack.get("type", "")
	if slot_key == "u":
		cooldowns["u"] = 0.0
		attack = attack.duplicate()
		attack["type"] = "rising"
		attack["dur"] = 0.62
		attack["a0"] = 0.05
		attack["a1"] = 0.32
		attack["airborne"] = true
		invuln = maxf(invuln, 0.12)
		running = false
		return
	match t:
		"slam":
			vz = 1500.0
			on_floor = false
			plat = -2
			z += 2.0
			kbv = Vector2.ZERO
		"dive":
			vz = minf(vz, -1250.0)
			vel.x = facing * 560.0
		"spin":
			if not on_floor:
				vz = maxf(vz, 450.0)
		"rush":
			if not on_floor:
				vz = maxf(vz, 250.0)
		"teleport":
			pass
	if before == S.BLOCK:
		pass


func _update_special(delta: float) -> void:
	var a := attack
	var t: String = a.get("type", "")
	var in_active: bool = st >= float(a.get("a0", 0.0)) and st <= float(a.get("a1", 0.0))
	match t:
		"rising":
			if special_phase == 0 and st >= a.a0:
				special_phase = 1
				vz = rise_v
				on_floor = false
				plat = -2
				z += 2.0
				kbv = Vector2.ZERO
				fastfall = false
				var ix: float = ctrl.move.x if ctrl else 0.0
				if absf(ix) > 0.3:
					facing = 1 if ix > 0.0 else -1
				vel.x = facing * 140.0 + ix * 200.0
				world.fx.speed_ring(Vector2(position.x, FLOOR - z), col_accent)
				Game.play_sfx("whoosh_heavy", -8.0, 1.2)
			if in_active:
				_multi_hit_smash(a, 3, 0.09)
			if st >= a.dur:
				_set_state(S.AIR if not on_floor else S.IDLE)
				if not on_floor:
					helpless = true
			return
		"teleport":
			if special_phase == 0 and st >= 0.1:
				special_phase = 1
				vanished = true
				invuln = 0.3
				ghost_t = 0.2
				var inp: Vector2 = ctrl.move if ctrl else Vector2.ZERO
				var tg = world.nearest_opponent(self, 700.0)
				if not on_floor or tg == null:
					var d := Vector2(inp.x, -inp.y)
					if d.length() < 0.3:
						d = Vector2(signf(stage.cx - position.x), 0.6)
					d = d.normalized()
					position.x += d.x * 460.0
					z += d.y * 460.0
					on_floor = false
					plat = -2
					vz = 0.0
					kbv = Vector2.ZERO
				else:
					position.x = tg.position.x - tg.facing * 70.0
					z = tg.z
					on_floor = tg.on_floor
					plat = tg.plat
					facing = 1 if tg.position.x >= position.x else -1
				Game.play_sfx("zap", -6.0, 0.8)
			if special_phase == 1 and st >= a.a0:
				special_phase = 2
				vanished = false
			if in_active:
				_check_hits({"dmg": a.dmg, "reach": 100.0, "knock": 300.0, "launch": 520.0, "heavy": true})
			if st >= a.get("dur", 0.5):
				_end_attack()
			return
		"cmdgrab":
			if in_active:
				vel.x = facing * 700.0
				for tg in world.get_hittables(self):
					if not (tg is Fighter) or not tg.can_be_hit() or tg.state == S.GRABBED or tg.get("is_boss"):
						continue
					var dx: float = (tg.position.x - position.x) * facing
					if dx > -10.0 and dx < 90.0 * size_scale and absf(tg.z - z) < 90.0:
						grab_dmg = a.dmg
						_catch(tg, {"hold": 0.45, "pose": "grab", "unbreakable": true})
						return
			elif st > a.a1:
				vel.x = move_toward(vel.x, 0.0, 3000.0 * delta)
			if st >= a.get("dur", 0.5):
				_end_attack()
			return
		"spin":
			if in_active and not on_floor:
				vz = maxf(vz, -150.0)
		"rush":
			if in_active and not on_floor:
				vz = maxf(vz, 0.0)
	super._update_special(delta)
	if state == S.ATTACK and not on_floor and st >= float(a.get("dur", 0.5)) and not a.get("airborne", false) and not a.get("air", false):
		_set_state(S.AIR)


func _multi_hit_smash(a: Dictionary, hits: int, interval: float) -> void:
	rehit -= get_process_delta_time()
	if rehit > 0.0:
		return
	rehit = interval
	var last: bool = st >= float(a.a1) - interval * 1.1
	hit_list.clear()
	var info := {"dmg": float(a.dmg) * (0.55 if last else 0.25), "up_hit": true, "pose": "upper"}
	if last:
		info.merge({"bkb": 55.0, "kbg": 85.0, "ang": 80.0, "heavy": true})
	else:
		info.merge({"bkb": 30.0, "kbg": 10.0, "ang": 88.0})
	_check_hits(info)


func _counter_strike(attacker) -> void:
	super._counter_strike(attacker)
	if attacker and is_instance_valid(attacker):
		z = attacker.z
		on_floor = attacker.get("on_floor") == true
		plat = attacker.get("plat") if attacker.get("plat") != null else -1


func _shockwave(radius: float, dmg: float) -> void:
	hit_list.clear()
	world.fx.ring(Vector2(position.x, FLOOR - z), col_accent, radius)
	_check_hits({"dmg": dmg, "bkb": 45.0, "kbg": 70.0, "ang": 70.0, "heavy": true}, true, radius)


func parried() -> void:
	_set_state(S.STUN)
	stun_t = 0.55
	vel = Vector2(-facing * 160.0, 0)


func victory() -> void:
	vel = Vector2.ZERO
	kbv = Vector2.ZERO
	if not dying and on_floor:
		_set_state(S.VICTORY)


# ------------------------------------------------------------------ Zeichnen

func _update_modulate() -> void:
	super._update_modulate()
	if helpless and state == S.AIR:
		modulate = modulate * Color(0.62, 0.62, 0.78)
	if revive_t > 0.0:
		modulate.a = 0.75 + 0.25 * sin(Time.get_ticks_msec() / 90.0)


func _draw() -> void:
	super._draw()
	var s := size_scale
	if revive_t > 0.0:
		var y := -z + 6.0
		var w := 150.0 * s
		FD.ellipse(self, Vector2(0, y + 10), Vector2(w * 0.55, 16), Color(col_accent, 0.35))
		FD.rect(self, Rect2(-w * 0.5, y, w, 14), Color(0.05, 0.05, 0.1))
		FD.rect(self, Rect2(-w * 0.5 + 4, y + 3, w - 8, 8), col_accent.lightened(0.3))
	if state in [S.BLOCK, S.BLOCKSTUN] and not vanished:
		var k := clampf(shield_hp / SHIELD_MAX, 0.0, 1.0)
		var r := (38.0 + 86.0 * k) * s
		var c := Vector2(0.0, -z - body_h * s * 0.45)
		FD.circle(self, c, r, Color(col_accent.r, col_accent.g, col_accent.b, 0.26 + (0.2 if state == S.BLOCKSTUN else 0.0)))
		FD.arc(self, c, r, 0, TAU, 32, Color(col_accent.lightened(0.4), 0.8), 4.0)
		FD.circle(self, c + Vector2(-r * 0.35, -r * 0.4), r * 0.18, Color(1, 1, 1, 0.35))
	if show_hb:
		var hr := hurt_rect()
		FD.rect(self, Rect2(hr.position - position, hr.size), Color(1, 1, 0, 0.18))
		if _dbg_t > 0.0:
			_dbg_t -= get_process_delta_time()
			for c in _dbg_hb:
				FD.circle(self, c[0] - position, c[1], Color(1, 0, 0, 0.4))


# ------------------------------------------------------------------ Online

func net_write(b: StreamPeerBuffer) -> void:
	super.net_write(b)
	var fl := 0
	if on_floor: fl |= 1
	if helpless: fl |= 2
	if revive_t > 0.0: fl |= 4
	if tumble: fl |= 8
	b.put_u8(fl)
	b.put_u8(clampi(int(shield_hp * 5.0), 0, 255))
	b.put_u8(clampi(int(ledge_side + 1), 0, 2))


func net_read(b: StreamPeerBuffer) -> void:
	super.net_read(b)
	var fl := b.get_u8()
	on_floor = (fl & 1) != 0
	helpless = (fl & 2) != 0
	revive_t = 1.0 if (fl & 4) != 0 else 0.0
	tumble = (fl & 8) != 0
	shield_hp = b.get_u8() / 5.0
	ledge_side = b.get_u8() - 1


func _puppet_update(delta: float) -> void:
	super._puppet_update(delta)
	var np := Vector2(position.x, z)
	if tumble and state == S.KNOCKDOWN and delta > 0.0:
		_trail(np.distance_to(_prev_p) / delta)
	_prev_p = np
	if stage == null and world:
		stage = world.stage
	if stage:
		var sh: float = stage.surface_under(position.x, z)
		shadow_on = sh > -9000.0 and state != S.LEDGE
		shadow_z = sh if shadow_on else 0.0
