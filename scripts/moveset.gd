extends RefCounted
## Smash-artiges Angriffsset pro Kämpfer.
## Erzeugt aus Kampfstil (look.stance), Werten (Kraft/Tempo) und Requisit für jeden Kämpfer ein eigenes Set:
## Jab-Kombo, Tilts (vor/hoch/runter), Dash-Angriff, aufladbare Smash-Angriffe (vor/hoch/runter),
## 5 Luftangriffe und 4 Würfe. Spezialangriffe kommen aus characters.json (neutral/seitlich/hoch/runter).

const BASE := {
	"jab1":   {"dur": 0.12, "a0": 0.025, "a1": 0.065, "dmg": 3.0, "reach": 84.0, "knock": 40.0, "stun": 0.22, "pose": "jab", "lunge": 60.0},
	"jab2":   {"dur": 0.13, "a0": 0.025, "a1": 0.07, "dmg": 3.0, "reach": 88.0, "knock": 50.0, "stun": 0.24, "pose": "cross", "lunge": 70.0},
	"jab3":   {"dur": 0.28, "a0": 0.05, "a1": 0.12, "dmg": 6.0, "reach": 96.0, "knock": 230.0, "launch": 220.0, "heavy": true, "pose": "hook", "lunge": 110.0},
	"ftilt":  {"dur": 0.28, "a0": 0.07, "a1": 0.13, "dmg": 9.0, "reach": 118.0, "knock": 240.0, "launch": 140.0, "pose": "kick", "lunge": 60.0},
	"utilt":  {"dur": 0.28, "a0": 0.06, "a1": 0.14, "dmg": 8.0, "reach": 84.0, "knock": 50.0, "launch": 640.0, "pose": "utilt", "both": true, "lunge": 20.0},
	"dtilt":  {"dur": 0.22, "a0": 0.05, "a1": 0.1, "dmg": 6.0, "reach": 112.0, "knock": 130.0, "launch": 260.0, "pose": "sweep", "lunge": 30.0},
	"dash":   {"dur": 0.4, "a0": 0.04, "a1": 0.24, "dmg": 10.0, "reach": 96.0, "knock": 320.0, "launch": 360.0, "heavy": true, "pose": "tackle", "lunge": 620.0, "slide": true},
	"fsmash": {"dur": 0.5, "a0": 0.16, "a1": 0.24, "dmg": 16.0, "reach": 126.0, "knock": 440.0, "launch": 330.0, "heavy": true, "pose": "haymaker", "lunge": 120.0, "smash": true},
	"usmash": {"dur": 0.48, "a0": 0.13, "a1": 0.24, "dmg": 15.0, "reach": 92.0, "knock": 80.0, "launch": 920.0, "heavy": true, "pose": "uppercut_big", "both": true, "lunge": 20.0, "smash": true},
	"dsmash": {"dur": 0.46, "a0": 0.12, "a1": 0.22, "dmg": 13.0, "reach": 124.0, "knock": 400.0, "launch": 280.0, "heavy": true, "pose": "split", "both": true, "lunge": 0.0, "smash": true},
	"nair":   {"dur": 0.34, "a0": 0.05, "a1": 0.24, "dmg": 8.0, "reach": 92.0, "knock": 180.0, "launch": 220.0, "pose": "spinkick", "both": true, "air": true},
	"fair":   {"dur": 0.36, "a0": 0.08, "a1": 0.16, "dmg": 11.0, "reach": 110.0, "knock": 310.0, "launch": 260.0, "heavy": true, "pose": "jumpkick", "air": true},
	"bair":   {"dur": 0.32, "a0": 0.07, "a1": 0.14, "dmg": 12.0, "reach": 104.0, "knock": 360.0, "launch": 240.0, "heavy": true, "pose": "bair", "air": true, "back": true},
	"uair":   {"dur": 0.32, "a0": 0.06, "a1": 0.15, "dmg": 9.0, "reach": 88.0, "knock": 60.0, "launch": 740.0, "pose": "uair", "air": true, "both": true},
	"dair":   {"dur": 0.4, "a0": 0.1, "a1": 0.2, "dmg": 12.0, "reach": 84.0, "knock": 120.0, "launch": 380.0, "heavy": true, "pose": "divekick", "air": true, "both": true, "spike": true},
}

## Smash-Bildzahlen (Sekunden bei 60 fps) und Rückstoß: bkb = Grund-, kbg = Wachstums-Rückstoß, ang = Winkel
## (361 = Sakurai-Winkel), ll = Landeverzögerung bei Luftangriffen. Überschreibt BASE nur im Smash-Modus.
const SMASH := {
	"jab1":   {"a0": 0.05, "a1": 0.083, "dur": 0.3, "dmg": 2.5, "bkb": 8.0, "kbg": 25.0, "ang": 30.0, "lunge": 30.0},
	"jab2":   {"a0": 0.05, "a1": 0.083, "dur": 0.3, "dmg": 2.5, "bkb": 8.0, "kbg": 25.0, "ang": 30.0, "lunge": 30.0},
	"jab3":   {"a0": 0.067, "a1": 0.117, "dur": 0.45, "dmg": 5.0, "bkb": 35.0, "kbg": 110.0, "ang": 40.0, "lunge": 40.0},
	"ftilt":  {"a0": 0.083, "a1": 0.15, "dur": 0.43, "dmg": 9.0, "bkb": 12.0, "kbg": 100.0, "ang": 361.0, "lunge": 20.0},
	"utilt":  {"a0": 0.083, "a1": 0.2, "dur": 0.48, "dmg": 7.0, "bkb": 28.0, "kbg": 118.0, "ang": 92.0, "lunge": 0.0},
	"dtilt":  {"a0": 0.067, "a1": 0.133, "dur": 0.36, "dmg": 6.0, "bkb": 32.0, "kbg": 55.0, "ang": 78.0, "lunge": 0.0},
	"dash":   {"a0": 0.1, "a1": 0.3, "dur": 0.66, "dmg": 9.0, "bkb": 60.0, "kbg": 60.0, "ang": 62.0},
	"fsmash": {"a0": 0.25, "a1": 0.317, "dur": 0.85, "dmg": 16.0, "bkb": 30.0, "kbg": 100.0, "ang": 361.0, "lunge": 50.0},
	"usmash": {"a0": 0.15, "a1": 0.25, "dur": 0.78, "dmg": 15.0, "bkb": 32.0, "kbg": 97.0, "ang": 88.0, "lunge": 0.0},
	"dsmash": {"a0": 0.1, "a1": 0.2, "dur": 0.76, "dmg": 13.0, "bkb": 25.0, "kbg": 98.0, "ang": 28.0, "lunge": 0.0},
	"nair":   {"a0": 0.05, "a1": 0.35, "dur": 0.62, "dmg": 8.0, "bkb": 12.0, "kbg": 100.0, "ang": 361.0, "ll": 0.12},
	"fair":   {"a0": 0.2, "a1": 0.267, "dur": 0.85, "dmg": 13.0, "bkb": 24.0, "kbg": 100.0, "ang": 361.0, "ll": 0.25},
	"bair":   {"a0": 0.1, "a1": 0.2, "dur": 0.55, "dmg": 11.0, "bkb": 12.0, "kbg": 100.0, "ang": 361.0, "ll": 0.15},
	"uair":   {"a0": 0.067, "a1": 0.167, "dur": 0.45, "dmg": 8.0, "bkb": 15.0, "kbg": 125.0, "ang": 70.0, "ll": 0.1},
	"dair":   {"a0": 0.23, "a1": 0.3, "dur": 0.8, "dmg": 12.0, "bkb": 22.0, "kbg": 80.0, "ang": 270.0, "ll": 0.27},
}

## Smash-Würfe: Winkel, Grund- und Wachstums-Rückstoß
const SMASH_THROWS := {
	"f": {"bkb": 55.0, "kbg": 68.0, "ang": 45.0},
	"b": {"bkb": 60.0, "kbg": 72.0, "ang": 45.0},
	"u": {"bkb": 70.0, "kbg": 55.0, "ang": 90.0},
	"d": {"bkb": 62.0, "kbg": 45.0, "ang": 74.0},
}

const THROWS := {
	"f": {"dmg": 9.0, "knock": 460.0, "launch": 320.0, "name": "Wurf nach vorn"},
	"b": {"dmg": 11.0, "knock": 500.0, "launch": 300.0, "name": "Rückwurf", "back": true},
	"u": {"dmg": 8.0, "knock": 60.0, "launch": 980.0, "name": "Wurf nach oben"},
	"d": {"dmg": 7.0, "knock": 90.0, "launch": 420.0, "name": "Bodenknaller", "slam": true},
}

## Kampfstile: Posen, Namen und Anpassungen (spd = Tempo-Faktor, pow = Schadens-Faktor)
const STYLES := {
	"boxer": {"spd": 0.88, "pow": 1.0, "names": {
		"jab1": "Jab", "jab3": "Leberhaken", "ftilt": "Gerade", "utilt": "Aufwärtshaken", "dtilt": "Tiefschlag", "dash": "Sturmangriff",
		"fsmash": "Heumacher", "usmash": "Mega-Uppercut", "dsmash": "Doppelhaken", "nair": "Wirbelfäuste", "fair": "Luftgerade",
		"bair": "Rückhand", "uair": "Himmelsfaust", "dair": "Hammerfaust"},
		"mod": {"ftilt": {"pose": "cross", "reach": 104.0}, "dtilt": {"pose": "hook", "reach": 96.0}, "nair": {"pose": "airpunch"},
			"fair": {"pose": "airpunch"}, "dair": {"pose": "pound_air"}, "dsmash": {"pose": "pound"}}},
	"brawler": {"spd": 1.1, "pow": 1.12, "names": {
		"jab1": "Schubser", "jab3": "Kopfnuss", "ftilt": "Schwinger", "utilt": "Kopfstoß", "dtilt": "Schienbeintritt", "dash": "Bodycheck",
		"fsmash": "Überkopf-Hammer", "usmash": "Stiernacken", "dsmash": "Erdstampfer", "nair": "Knie-Wirbel", "fair": "Ellbogen-Sturz",
		"bair": "Rückentritt", "uair": "Kopfnuss nach oben", "dair": "Arschbombe"},
		"mod": {"jab3": {"pose": "headbutt"}, "ftilt": {"pose": "hook", "reach": 104.0}, "utilt": {"pose": "headbutt_up"},
			"fsmash": {"pose": "overhead", "reach": 116.0}, "dsmash": {"pose": "pound"}, "dash": {"pose": "tackle"},
			"dair": {"pose": "bellyflop", "reach": 96.0}, "nair": {"pose": "knee"}}},
	"karate": {"spd": 0.92, "pow": 1.0, "names": {
		"jab1": "Handkante", "jab3": "Fußfeger", "ftilt": "Seitwärtstritt", "utilt": "Axt-Kick", "dtilt": "Tiefer Feger", "dash": "Flugtritt",
		"fsmash": "Drehtritt", "usmash": "Halbmond", "dsmash": "Spagat-Tritt", "nair": "Wirbeltritt", "fair": "Flying Kick",
		"bair": "Eselstritt", "uair": "Salto-Kick", "dair": "Axt von oben"},
		"mod": {"jab3": {"pose": "sweep"}, "ftilt": {"pose": "kick", "reach": 128.0}, "fsmash": {"pose": "roundhouse", "reach": 134.0},
			"dash": {"pose": "jumpkick", "launch": 300.0}, "usmash": {"pose": "crescent"}}},
	"casual": {"spd": 1.0, "pow": 1.0, "names": {
		"jab1": "Klaps", "jab3": "Schulterstoß", "ftilt": "Lässiger Tritt", "utilt": "High Five", "dtilt": "Fußangel", "dash": "Rutscher",
		"fsmash": "Ohrfeige deluxe", "usmash": "Hochwerfer", "dsmash": "Breakdance-Feger", "nair": "Hampelmann", "fair": "Luft-Klatscher",
		"bair": "Hackentrick", "uair": "Fallrückzieher", "dair": "Stampfer"},
		"mod": {"utilt": {"pose": "utilt"}, "dash": {"pose": "slide"}, "fsmash": {"pose": "haymaker"}}},
	"nerd": {"spd": 0.95, "pow": 0.92, "names": {
		"jab1": "Brillen-Stupser", "jab3": "Strg+Z", "ftilt": "Tastatur-Hieb", "utilt": "Geistesblitz", "dtilt": "Kabelsalat", "dash": "Deadline-Sprint",
		"fsmash": "Laptop-Schwung", "usmash": "Upload", "dsmash": "Neustart", "nair": "Ladekreisel", "fair": "Enter-Taste",
		"bair": "Rückgängig", "uair": "Cloud-Kick", "dair": "Download"},
		"mod": {"ftilt": {"reach": 130.0, "pose": "swing_s"}, "fsmash": {"pose": "swing_big", "reach": 140.0, "prop_hit": true}, "utilt": {"pose": "utilt"}}},
	"boss": {"spd": 1.15, "pow": 1.18, "names": {
		"jab1": "Fingerzeig", "jab3": "Rauswurf", "ftilt": "Aktenkoffer", "utilt": "Ansprache", "dtilt": "Tischkante", "dash": "Chef-Walze",
		"fsmash": "Kündigung", "usmash": "Beförderung", "dsmash": "Krisensitzung", "nair": "Rundumschlag", "fair": "Ansage",
		"bair": "Rückendeckung", "uair": "Gehaltserhöhung", "dair": "Kostensenkung"},
		"mod": {"ftilt": {"pose": "swing_s", "reach": 120.0}, "fsmash": {"pose": "overhead", "knock": 500.0}, "dsmash": {"pose": "pound"},
			"utilt": {"pose": "utilt"}, "dash": {"pose": "tackle"}}},
	"dancer": {"spd": 0.86, "pow": 0.95, "names": {
		"jab1": "Fingerschnipp", "jab3": "Pirouette", "ftilt": "Moonwalk-Kick", "utilt": "Arme hoch", "dtilt": "Breakdance-Fuß", "dash": "Rutsch-Spagat",
		"fsmash": "Discofieber", "usmash": "Windmühle", "dsmash": "Headspin", "nair": "Kreisel", "fair": "Grand Jeté",
		"bair": "Twerk-Stoß", "uair": "Backflip", "dair": "Stage-Dive"},
		"mod": {"jab3": {"pose": "spinkick", "both": true}, "fsmash": {"pose": "roundhouse"}, "usmash": {"pose": "crescent"},
			"dsmash": {"pose": "split"}, "dash": {"pose": "slide"}, "nair": {"a1": 0.3}}},
	"tank": {"spd": 1.18, "pow": 1.2, "names": {
		"jab1": "Pranke", "jab3": "Bärentatze", "ftilt": "Schaufel", "utilt": "Hebebühne", "dtilt": "Walze", "dash": "Lawine",
		"fsmash": "Abrissbirne", "usmash": "Kranhaken", "dsmash": "Bauchplatscher", "nair": "Kugelblitz", "fair": "Dampfhammer",
		"bair": "Hüftschwung", "uair": "Kopfball", "dair": "Erdbeben"},
		"mod": {"fsmash": {"pose": "overhead", "reach": 112.0}, "dsmash": {"pose": "pound"}, "dash": {"pose": "tackle", "armor": true},
			"dair": {"pose": "bellyflop", "reach": 100.0}, "jab3": {"pose": "overhead"}}},
}

const UP_SPECIAL := {"boxer": "Raketen-Uppercut", "brawler": "Hochstemmer", "karate": "Drachenaufstieg", "casual": "Superjump",
	"nerd": "Cloud-Upload", "boss": "Karriereleiter", "dancer": "Luftsprung-Pirouette", "tank": "Kranlift"}


static func up_special_name(data: Dictionary) -> String:
	return UP_SPECIAL.get(data.get("look", {}).get("stance", "casual"), "Superjump")


const PROP_FSMASH := {"coffee": "Kaffee-Schwall", "clipboard": "Klemmbrett-Klatscher", "tablet": "Tablet-Hieb", "clapper": "Klappe – und Action!", "mic": "Mikro-Schwinger"}


static func build(data: Dictionary, power: float, speed: float) -> Dictionary:
	var lk: Dictionary = data.get("look", {})
	var stance: String = lk.get("stance", "casual")
	var style: Dictionary = STYLES.get(stance, STYLES["casual"])
	var moves := {}
	var tempo: float = style.spd / sqrt(maxf(speed, 0.5))
	for k in BASE:
		var m: Dictionary = BASE[k].duplicate()
		var mod: Dictionary = style.mod.get(k, {})
		for mk in mod:
			m[mk] = mod[mk]
		for tk in ["dur", "a0", "a1"]:
			m[tk] = float(m[tk]) * tempo
		m["dmg"] = float(m["dmg"]) * style.pow
		m["name"] = style.names.get(k, k)
		m["slot"] = k
		moves[k] = m
	var prop: String = lk.get("prop", "")
	if prop != "" and PROP_FSMASH.has(prop):
		moves.fsmash["name"] = PROP_FSMASH[prop]
		moves.fsmash["pose"] = "swing_big"
		moves.fsmash["prop_hit"] = true
		moves.fsmash["reach"] = 140.0
	return moves


## Smash-Set: BASE + Smash-Bildzahlen, Stil bestimmt Posen, Namen, Reichweite und Tempo
static func build_smash(data: Dictionary, power: float, speed: float) -> Dictionary:
	var lk: Dictionary = data.get("look", {})
	var stance: String = lk.get("stance", "casual")
	var style: Dictionary = STYLES.get(stance, STYLES["casual"])
	var tempo: float = clampf(lerpf(1.0, style.spd, 0.5) / sqrt(maxf(speed, 0.5)), 0.88, 1.15)
	var moves := {}
	for k in BASE:
		var m: Dictionary = BASE[k].duplicate()
		for sk in SMASH.get(k, {}):
			m[sk] = SMASH[k][sk]
		var mod: Dictionary = style.mod.get(k, {})
		for mk in mod:
			if mk in ["pose", "reach", "both", "prop_hit", "armor"]:
				m[mk] = mod[mk]
		for tk in ["dur", "a0", "a1"]:
			m[tk] = float(m[tk]) * tempo
		m["dmg"] = float(m["dmg"]) * lerpf(1.0, style.pow, 0.6)
		m["name"] = style.names.get(k, k)
		m["slot"] = k
		moves[k] = m
	var prop: String = lk.get("prop", "")
	if prop != "" and PROP_FSMASH.has(prop):
		moves.fsmash["name"] = PROP_FSMASH[prop]
		moves.fsmash["pose"] = "swing_big"
		moves.fsmash["prop_hit"] = true
		moves.fsmash["reach"] = 140.0
	return moves


## Befehlsliste im Smash-Modus (A = Angriff, B = Spezial, Smash-Taste = C-Stick)
static func move_list_smash(data: Dictionary, moves: Dictionary) -> Array:
	var sp: Dictionary = data.get("specials", {})
	var l := []
	var simple: bool = Game.settings.get("controls", "simple") == "simple"
	var A := "ANGRIFF" if simple else "A"
	var B := "SPEZIAL" if simple else "B"
	l.append(["SPEZIAL", str(sp.get("n", {}).get("name", "-")), B])
	l.append(["SPEZIAL", str(sp.get("f", {}).get("name", "-")), "SEITE + " + B])
	l.append(["SPEZIAL", str(sp.get("u", {}).get("name", up_special_name(data))), "HOCH + " + B + " (Rückkehr)"])
	l.append(["SPEZIAL", str(sp.get("b", {}).get("name", "-")), "RUNTER + " + B])
	l.append(["SPEZIAL", str(sp.get("a", {}).get("name", "-")), "LUFT + RUNTER + " + B])
	l.append(["FINAL", str(data.get("super", {}).get("name", "-")), (A + " + " + B + " (Leiste voll)" if simple else "SCHILD + B (Leiste voll)")])
	l.append(["BODEN", moves.jab1.name + "-Kombo", (A + " " + A + " " + A) if not simple else "ANGRIFF TIPPEN"])
	l.append(["BODEN", moves.ftilt.name, "SEITE + " + A])
	l.append(["BODEN", moves.utilt.name, "HOCH + " + A])
	l.append(["BODEN", moves.dtilt.name, "RUNTER + " + A])
	l.append(["BODEN", moves.dash.name, "RENNEN + " + A])
	l.append(["SMASH", moves.fsmash.name, "SEITE + ANGRIFF HALTEN" if simple else "SMASH + SEITE (halten)"])
	l.append(["SMASH", moves.usmash.name, "HOCH + ANGRIFF HALTEN" if simple else "SMASH + HOCH"])
	l.append(["SMASH", moves.dsmash.name, "RUNTER + ANGRIFF HALTEN" if simple else "SMASH + RUNTER"])
	l.append(["LUFT", moves.nair.name, "LUFT + " + A])
	l.append(["LUFT", moves.fair.name, "LUFT + VOR + " + A])
	l.append(["LUFT", moves.bair.name, "LUFT + ZURÜCK + " + A])
	l.append(["LUFT", moves.uair.name, "LUFT + HOCH + " + A])
	l.append(["LUFT", moves.dair.name, "LUFT + RUNTER + " + A])
	l.append(["GRIFF", "Würfe", ("SCHILD + ANGRIFF, dann Richtung" if simple else "GREIFEN, dann Richtung")])
	return l


## Befehlsliste für Anzeige (Auswahl, Pause): [Eingabe, Name]
static func move_list(data: Dictionary, moves: Dictionary) -> Array:
	var sp: Dictionary = data.get("specials", {})
	var l := []
	l.append(["SPEZIAL", str(sp.get("n", {}).get("name", "-")), "S"])
	l.append(["SPEZIAL", str(sp.get("f", {}).get("name", "-")), "VOR + S"])
	l.append(["SPEZIAL", str(sp.get("u", {}).get("name", up_special_name(data))), "HOCH + S"])
	l.append(["SPEZIAL", str(sp.get("b", {}).get("name", "-")), "RUNTER + S"])
	l.append(["SPEZIAL", str(sp.get("a", {}).get("name", "-")), "LUFT + RUNTER + S"])
	l.append(["SUPER", str(data.get("super", {}).get("name", "-")), "BLOCK + S (Leiste voll)"])
	l.append(["BODEN", moves.jab1.name + "-Kombo", "P P P"])
	l.append(["BODEN", moves.ftilt.name, "VOR + P"])
	l.append(["BODEN", moves.utilt.name, "HOCH + P"])
	l.append(["BODEN", moves.dtilt.name, "RUNTER + P"])
	l.append(["BODEN", moves.dash.name, "RENNEN + P"])
	l.append(["SMASH", moves.fsmash.name, "K (halten = aufladen)"])
	l.append(["SMASH", moves.usmash.name, "HOCH + K"])
	l.append(["SMASH", moves.dsmash.name, "RUNTER + K"])
	l.append(["LUFT", moves.nair.name, "LUFT + P/K"])
	l.append(["LUFT", moves.fair.name, "LUFT + VOR"])
	l.append(["LUFT", moves.bair.name, "LUFT + ZURÜCK"])
	l.append(["LUFT", moves.uair.name, "LUFT + HOCH"])
	l.append(["LUFT", moves.dair.name, "LUFT + RUNTER"])
	l.append(["WURF", "Greifen, dann Richtung", "G + RICHTUNG"])
	return l
