extends RefCounted
## Erfolge, freischaltbare Outfits und die Tagesaufgabe.
## Jeder Erfolg schaltet ein Outfit (Farbvariante für alle Kämpfer) frei.

const LIST := [
	{"id": "erster_sieg", "name": "Erster Sieg", "desc": "Gewinne ein Match"},
	{"id": "sieg_10", "name": "Stammgast", "desc": "Gewinne 10 Matches"},
	{"id": "sieg_50", "name": "Legende der Crew", "desc": "Gewinne 50 Matches"},
	{"id": "kos_3", "name": "Abräumer", "desc": "3 K.O.s in einem Match"},
	{"id": "perfekt", "name": "Unberührbar", "desc": "Gewinne, ohne ein Leben zu verlieren"},
	{"id": "comeback", "name": "Comeback-Kid", "desc": "Gewinne auf deinem letzten Leben"},
	{"id": "schnell", "name": "Kurzer Prozess", "desc": "Gewinne in unter 60 Sekunden"},
	{"id": "sternko", "name": "Bis zu den Sternen", "desc": "Schicke jemanden per Stern-K.O. weg"},
	{"id": "arenen_10", "name": "Weltenbummler", "desc": "Kämpfe in 10 verschiedenen Arenen"},
	{"id": "arenen_20", "name": "Ortskundig", "desc": "Kämpfe in allen 20 Arenen"},
	{"id": "crew_10", "name": "Teamplayer", "desc": "Gewinne mit 10 verschiedenen Kämpfern"},
	{"id": "crew_50", "name": "Die ganze Crew", "desc": "Gewinne mit allen 50 Kämpfern"},
	{"id": "party", "name": "Partylöwe", "desc": "Spiele alle vier Party-Modi"},
	{"id": "online", "name": "Netzwerker", "desc": "Spiele ein Online-Match"},
	{"id": "tagesheld", "name": "Tagesheld", "desc": "Schaffe eine Tagesaufgabe"},
	{"id": "tagesheld_7", "name": "Dranbleiber", "desc": "Schaffe 7 Tagesaufgaben"},
]

## Outfits: Index 0 = Original, danach je eines pro Erfolg (Hemd, Hose, Akzent)
const OUTFITS := [
	{"name": "Original"},
	{"name": "Feuerrot", "shirt": Color(0.85, 0.15, 0.15), "pants": Color(0.15, 0.15, 0.18), "accent": Color(1, 0.75, 0.2)},
	{"name": "Eisblau", "shirt": Color(0.55, 0.8, 1.0), "pants": Color(0.2, 0.3, 0.55), "accent": Color(0.9, 0.97, 1.0)},
	{"name": "Waldgrün", "shirt": Color(0.25, 0.55, 0.25), "pants": Color(0.35, 0.28, 0.2), "accent": Color(0.9, 0.8, 0.3)},
	{"name": "Gold", "shirt": Color(0.95, 0.78, 0.25), "pants": Color(0.2, 0.18, 0.12), "accent": Color(1, 0.95, 0.6)},
	{"name": "Nachtschwarz", "shirt": Color(0.12, 0.12, 0.14), "pants": Color(0.08, 0.08, 0.1), "accent": Color(0.85, 0.2, 0.9)},
	{"name": "Karneval", "shirt": Color(0.9, 0.2, 0.25), "pants": Color(0.95, 0.95, 0.95), "accent": Color(0.2, 0.6, 0.3)},
	{"name": "Retro-Pixel", "shirt": Color(0.3, 0.5, 1.0), "pants": Color(0.85, 0.3, 0.2), "accent": Color(1, 0.85, 0.2)},
	{"name": "Pink Power", "shirt": Color(1.0, 0.45, 0.7), "pants": Color(0.35, 0.15, 0.4), "accent": Color(1, 1, 1)},
	{"name": "Neon", "shirt": Color(0.2, 1.0, 0.5), "pants": Color(0.1, 0.1, 0.15), "accent": Color(0.2, 0.9, 1.0)},
	{"name": "Sternenstaub", "shirt": Color(0.25, 0.2, 0.55), "pants": Color(0.12, 0.1, 0.3), "accent": Color(1, 0.9, 0.4)},
	{"name": "Sonnenuntergang", "shirt": Color(1.0, 0.55, 0.25), "pants": Color(0.45, 0.2, 0.4), "accent": Color(1, 0.85, 0.5)},
	{"name": "Weiß wie Schnee", "shirt": Color(0.96, 0.96, 0.98), "pants": Color(0.75, 0.78, 0.85), "accent": Color(0.85, 0.15, 0.2)},
	{"name": "Tarnfarben", "shirt": Color(0.4, 0.45, 0.28), "pants": Color(0.3, 0.32, 0.22), "accent": Color(0.6, 0.55, 0.35)},
	{"name": "Altbier", "shirt": Color(0.5, 0.3, 0.12), "pants": Color(0.25, 0.15, 0.08), "accent": Color(0.95, 0.85, 0.6)},
	{"name": "Polizei-Blau", "shirt": Color(0.15, 0.25, 0.55), "pants": Color(0.12, 0.15, 0.3), "accent": Color(0.95, 0.95, 0.95)},
	{"name": "Diamant", "shirt": Color(0.7, 0.95, 1.0), "pants": Color(0.4, 0.6, 0.85), "accent": Color(1, 1, 1)},
]


static func unlocked() -> Dictionary:
	var d = Game.settings.get("achievements", {})
	if not (d is Dictionary):
		d = {}
		Game.settings.achievements = d
	return d


static func has(id: String) -> bool:
	return unlocked().has(id)


## Anzahl verfügbarer Outfits (Original + je Erfolg eines)
static func outfit_count() -> int:
	return mini(OUTFITS.size(), 1 + unlocked().size())


static func info(id: String) -> Dictionary:
	for a in LIST:
		if a.id == id:
			return a
	return {}


## Freischalten; gibt true zurück, wenn neu
static func grant(id: String) -> bool:
	var u := unlocked()
	if u.has(id) or info(id).is_empty():
		return false
	u[id] = Time.get_date_string_from_system()
	Game.save_settings()
	return true


static func _prog() -> Dictionary:
	var p = Game.settings.get("ach_prog", {})
	if not (p is Dictionary):
		p = {}
	if not p.has("stages"):
		p.stages = []
	if not p.has("win_chars"):
		p.win_chars = []
	if not p.has("modes"):
		p.modes = []
	if not p.has("wins"):
		p.wins = 0
	if not p.has("dailies"):
		p.dailies = 0
	Game.settings.ach_prog = p
	return p


## Nach jedem Match aufrufen (nur für menschliche Spieler). Gibt neu freigeschaltete Erfolge zurück.
static func on_match(mode: String, stage: String, cid: String, won: bool, kos: int, falls: int, stocks: int, secs: float, online: bool) -> Array:
	var p := _prog()
	var new := []
	if stage != "" and not stage in p.stages and stage in Game.STAGES:
		p.stages.append(stage)
	if mode in ["koth", "potato", "coins", "boss"] and not mode in p.modes:
		p.modes.append(mode)
	if won:
		p.wins = int(p.wins) + 1
		if not cid in p.win_chars:
			p.win_chars.append(cid)
		_try(new, "erster_sieg", true)
		_try(new, "sieg_10", int(p.wins) >= 10)
		_try(new, "sieg_50", int(p.wins) >= 50)
		_try(new, "perfekt", falls == 0 and stocks >= 2)
		_try(new, "comeback", stocks >= 2 and falls == stocks - 1)
		_try(new, "schnell", secs > 0.0 and secs < 60.0)
		_try(new, "crew_10", p.win_chars.size() >= 10)
		_try(new, "crew_50", p.win_chars.size() >= Game.characters.size())
	_try(new, "kos_3", kos >= 3)
	_try(new, "arenen_10", p.stages.size() >= 10)
	_try(new, "arenen_20", p.stages.size() >= Game.STAGES.size())
	_try(new, "party", p.modes.size() >= 4)
	_try(new, "online", online)
	Game.save_settings()
	return new


static func _try(new: Array, id: String, cond: bool) -> void:
	if cond and grant(id):
		new.append(id)


# ------------------------------------------------------------------ Tagesaufgabe

const DAILY_RULES := [
	{"txt": "Gewinne gegen 3 CPUs", "cpus": 3, "lvl": 3},
	{"txt": "Gewinne im Duell gegen eine starke CPU", "cpus": 1, "lvl": 5},
	{"txt": "Gewinne gegen 2 CPUs – nur mit einem Leben", "cpus": 2, "lvl": 3, "stocks": 1},
	{"txt": "Gewinne gegen 5 CPUs im Chaos", "cpus": 5, "lvl": 2},
	{"txt": "Gewinne gegen 3 CPUs – ohne Gegenstände", "cpus": 3, "lvl": 4, "items": false},
]


static func today() -> String:
	return Time.get_date_string_from_system()


## Tagesaufgabe: Kämpfer, Arena und Regel aus dem Datum (für alle gleich)
static func daily() -> Dictionary:
	var h := absi(hash(today()))
	var n := Game.characters.size()
	var rule: Dictionary = DAILY_RULES[h % DAILY_RULES.size()]
	return {"char": (h / 7) % n, "stage": Game.STAGES[(h / 13) % Game.STAGES.size()], "rule": rule,
		"done": str(Game.settings.get("daily_done", "")) == today()}


static func daily_text() -> String:
	var d := daily()
	var c: Dictionary = Game.characters[int(d.char)]
	return "%s mit %s in „%s“%s" % [d.rule.txt, c.short, Game.STAGE_NAMES.get(d.stage, d.stage), "  · heute geschafft!" if d.done else ""]


static func start_daily(dev: String) -> void:
	var d := daily()
	var rule: Dictionary = d.rule
	var n := Game.characters.size()
	var players := [{"char": int(d.char), "device": dev, "team": 0}]
	var used := [int(d.char)]
	var r := RandomNumberGenerator.new()
	r.seed = hash(today())
	for i in int(rule.cpus):
		var c := r.randi() % n
		while c in used:
			c = r.randi() % n
		used.append(c)
		players.append({"char": c, "cpu": true, "level": int(rule.lvl), "team": i + 1})
	Game.match = {"mode": "brawl", "players": players, "stage": d.stage, "daily": true,
		"stocks": int(rule.get("stocks", 0)), "items": rule.get("items", true)}
	Game.goto("vs")


static func daily_won() -> bool:
	if str(Game.settings.get("daily_done", "")) == today():
		return false
	Game.settings.daily_done = today()
	var p := _prog()
	p.dailies = int(p.dailies) + 1
	Game.save_settings()
	return true
