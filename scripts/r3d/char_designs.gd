class_name CharDesigns
extends RefCounted
## Berufs-Designs der Kämpfer. resolve() baut aus Farben + look die Grundausstattung
## und legt das individuelle Design aus DESIGNS darüber.

const DESIGNS := {
	# Geschäftsführer: Dreiteiler-Look, roter Akzent, Aktenkoffer
	"TH": {"top": {"type": "shirt", "col": "#f4f4f6", "tuck": true, "sleeve": "long", "replace": true},
		"outer": {"type": "blazer", "col": "#2a2c35", "lapel": "#1d1e25", "btn": "#111111", "replace": true},
		"legs": {"type": "suit", "col": "#2a2c35", "belt": "#1a1210", "replace": true},
		"shoes": {"type": "dress", "col": "#4a1c14", "replace": true},
		"acc": [{"t": "tie", "col": "#e0301e", "clip": true}, {"t": "pocket_square", "col": "#e0301e"}, {"t": "watch", "col": "#f2c55c", "band": "#3a2416"}],
		"prop": {"t": "briefcase", "col": "#3b2414"}},
	# Der Kapitän: Bretonisches Ringelshirt, Marine-Sakko mit Goldknöpfen, Kapitänsmütze
	"UR": {"top": {"type": "tee", "col": "#f6f2e8", "pattern": "stripes", "col2": "#1d2f5c", "sleeve": "short", "replace": true},
		"outer": {"type": "blazer", "col": "#1f2d52", "btn": "#f2c55c", "buttons": 3, "v_from": 0.25, "v_w": 0.22, "replace": true},
		"legs": {"type": "chinos", "col": "#d8c6a2", "replace": true},
		"shoes": {"type": "loafer", "col": "#6b4226", "acc": "#f2c55c", "replace": true},
		"acc": [{"t": "scarf", "col": "#2fb8ff", "stripes": "#ffffff"}, {"t": "watch", "col": "#f2c55c"}],
		"hat": {"t": "captain", "col": "#f8f8f8"},
		"prop": {"t": "coffee", "col": "#2fb8ff"}},
	# Werkstudent: Hoodie mit Blitz, Kopfhörer, Rucksack, Energy-Drink
	"MI": {"top": {"type": "hoodie", "col": "#232329", "print": "bolt", "print_col": "#ffd23f", "string": "#ffd23f"},
		"legs": {"type": "jogger", "col": "#4a4f5c", "stripe": "#ffd23f"},
		"shoes": {"type": "sneaker", "col": "#f2f2f2", "acc": "#ffd23f"},
		"acc": [{"t": "headphones", "col": "#1a1a1e", "acc": "#ffd23f"}, {"t": "backpack", "col": "#3d5a80"}],
		"prop": {"t": "can", "col": "#1f2fa8", "col2": "#ffd23f"}},
	# Bürokauffrau: Strickjacke, Bluse, Ausweis, Tacker
	"SD": {"top": {"type": "blouse", "col": "#f6f1e7", "sleeve": "long", "replace": true},
		"outer": {"type": "cardigan", "col": "#3f8f8a", "buttons": 4, "replace": true},
		"legs": {"type": "chinos", "col": "#3c3f4c"},
		"shoes": {"type": "loafer", "col": "#5a3a28", "acc": "#c8a060", "replace": true},
		"acc": [{"t": "lanyard", "col": "#3f8f8a"}, {"t": "pens", "n": 2}],
		"prop": {"t": "stapler", "col": "#d43c3c"}},
	# Mediengestalterin: Senf-Cardigan, Zeichentablett mit Stift
	"RE": {"top": {"type": "tee", "col": "#f4f1ea", "print": "pen", "print_col": "#e07a5f", "replace": true},
		"outer": {"type": "cardigan", "col": "#d9a441", "replace": true},
		"legs": {"type": "jeans", "col": "#41567a"},
		"acc": [{"t": "headphones", "col": "#f0f0f0", "acc": "#e07a5f"}],
		"prop": {"t": "tablet", "col": "#e07a5f", "pen": true}},
	# Anwendungsentwickler: Code-Shirt, Rucksack, Kaffee
	"PH": {"top": {"type": "tee", "col": "#20232b", "print": "code", "print_col": "#4ade80"},
		"legs": {"type": "jeans", "col": "#2f3e5a"},
		"acc": [{"t": "backpack", "col": "#2b3a4a"}, {"t": "fitness", "col": "#4ade80"}],
		"prop": {"t": "mug", "col": "#4ade80", "text": "DEV", "text_col": "#20232b"}},
	# Fotograf: Fotografenweste, Kamera vor der Brust, Objektivtasche
	"MT": {"top": {"type": "tee", "col": "#30343c", "replace": true},
		"outer": {"type": "vest", "col": "#5b6a3c", "replace": true},
		"legs": {"type": "cargo", "col": "#3c3a32"},
		"shoes": {"type": "boot", "col": "#5a4230"},
		"acc": [{"t": "camera"}, {"t": "belt_pouch", "col": "#2a2a2e"}],
		"prop": {}},
	# Medienkauffrau: Camel-Blazer, goldene Kette, Smartphone
	"MS": {"top": {"type": "tee", "col": "#f5f5f5", "replace": true},
		"outer": {"type": "blazer", "col": "#c49a6c", "lapel": "#a8804f", "replace": true},
		"legs": {"type": "jeans", "col": "#2e3a52"},
		"acc": [{"t": "chain", "col": "#f2c55c", "pendant": true}, {"t": "bag", "col": "#7a4a2a"}],
		"prop": {"t": "phone", "screen": "#ff6fb5"}},
	# Motion-Designer: Play-Hoodie, Kopfhörer, Stream-Deck
	"JK": {"top": {"type": "hoodie", "col": "#2a3b6b", "print": "play", "print_col": "#ff5d5d", "string": "#ff5d5d"},
		"legs": {"type": "jogger", "col": "#26262c", "stripe": "#ff5d5d"},
		"acc": [{"t": "headphones", "col": "#141418", "acc": "#ff5d5d"}],
		"prop": {"t": "streamdeck"}},
	# Projektleiter: hochgekrempeltes Hemd, Klemmbrett mit Plan, Stifte
	"MR": {"top": {"type": "shirt", "col": "#bcd6f2", "sleeve": "rolled", "tuck": true, "replace": true},
		"legs": {"type": "chinos", "col": "#2c3550", "belt": "#3a2416", "replace": true},
		"acc": [{"t": "watch", "col": "#c0c4cc"}, {"t": "lanyard", "col": "#ff7a2f"}, {"t": "pens", "n": 3}],
		"prop": {"t": "clipboard", "col": "#7a5230"}},
	# Medienkauffrau: Bordeaux-Blazer über Rollkragen, Tablet
	"NW": {"top": {"type": "turtleneck", "col": "#1b1b20", "replace": true},
		"outer": {"type": "blazer", "col": "#7a1f35", "lapel": "#5c1527", "replace": true},
		"legs": {"type": "suit", "col": "#1e1e24"},
		"shoes": {"type": "boot", "col": "#141416"},
		"acc": [{"t": "chain", "col": "#f2c55c"}],
		"prop": {"t": "tablet", "col": "#7a1f35"}},
	# Videograf: Bomberjacke, Kamera vor der Brust, Camcorder
	"AS": {"top": {"type": "tee", "col": "#1b1b1d", "replace": true},
		"outer": {"type": "bomber", "col": "#2b2e2a", "col2": "#ff8a1f", "replace": true},
		"legs": {"type": "cargo", "col": "#4a4636"},
		"shoes": {"type": "boot", "col": "#2a2420"},
		"acc": [],
		"prop": {"t": "camcorder"}},
	# Werkstudent: sportlich, Blitz-Shirt, Fitnessband, Handy
	"CH": {"top": {"type": "tee", "col": "#e8343a", "print": "bolt", "print_col": "#ffffff"},
		"legs": {"type": "jogger", "col": "#202026", "stripe": "#ffffff"},
		"acc": [{"t": "chain", "col": "#d8d8dc"}, {"t": "fitness", "col": "#e8343a"}],
		"prop": {"t": "phone", "screen": "#e8343a"}},
	# Systemintegrator: Polo mit WLAN-Logo, Kabeltrommel über der Schulter, Festplatte
	"NB": {"top": {"type": "polo", "col": "#2d4a6e", "print": "wifi", "print_col": "#7ec8ff", "replace": true},
		"legs": {"type": "cargo", "col": "#2b2b30"},
		"shoes": {"type": "workboot", "col": "#3a3026"},
		"acc": [{"t": "cable", "col": "#2f7dff", "col2": "#f2f2f2"}, {"t": "belt_pouch"}, {"t": "lanyard", "col": "#2f7dff"}],
		"prop": {"t": "hdd"}},
	# Medienkauffrau: Flammen-Pulli, Schal, Angebotsmappe
	"LJ": {"top": {"type": "sweater", "col": "#ece2d0", "print": "flame", "print_col": "#ff6b2b", "replace": true},
		"legs": {"type": "jeans", "col": "#33415e"},
		"shoes": {"type": "boot", "col": "#3a2418"},
		"acc": [{"t": "scarf", "col": "#ff6b2b"}],
		"prop": {"t": "folder", "col": "#ff6b2b", "text": "DEAL"}},
	# Livestreamer: Play-Shirt, Kopfhörer, Mikrofon mit LIVE-Würfel
	"EB": {"top": {"type": "tee", "col": "#1e2233", "print": "play", "print_col": "#ff2d55"},
		"legs": {"type": "jeans", "col": "#2b3550"},
		"shoes": {"type": "sneaker", "col": "#f2f2f2", "acc": "#ff2d55"},
		"acc": [{"t": "headphones", "col": "#111114", "acc": "#ff2d55"}, {"t": "fitness", "col": "#ff2d55"}],
		"prop": {"t": "mic", "col": "#ff2d55", "text": "LIVE"}},
	# Systemintegrator: Sternen-Hoodie, Netzwerk-Tester, Schlüsselbund
	"NI": {"top": {"type": "hoodie", "col": "#27306b", "pattern": "", "print": "star", "print_col": "#ffe066", "string": "#ffe066"},
		"legs": {"type": "jeans", "col": "#30374a"},
		"acc": [{"t": "keys"}, {"t": "chain", "col": "#d8d8dc"}],
		"prop": {"t": "tester", "col": "#ff9f1c"}},
	# Mediengestalter: Kameramann mit Gimbal, Kapuzenjacke, Cargohose
	"DS": {"top": {"type": "hoodie", "col": "#e86a1a", "string": "#1d3a8a"},
		"legs": {"type": "cargo", "col": "#1d3a8a"},
		"shoes": {"type": "boot", "col": "#1d3a8a"},
		"acc": [{"t": "camera"}],
		"prop": {"t": "gimbal"}},
	# Systemintegrator: Hemd, Ausweis, Patchkabel, Crimpzange
	"PN": {"top": {"type": "shirt", "col": "#e9edf3", "sleeve": "rolled", "tuck": false, "replace": true},
		"legs": {"type": "chinos", "col": "#3a3f4b"},
		"acc": [{"t": "lanyard", "col": "#00a6a6"}, {"t": "cable_rj45", "col": "#00a6a6"}, {"t": "pens", "n": 1}],
		"prop": {"t": "crimp", "col": "#00a6a6"}},
	# Regisseur: Filmklappe, Barett, Schal
	"LT": {"top": {"type": "tee", "col": "#121216", "print": "film", "print_col": "#f2f2f2"},
		"legs": {"type": "jeans", "col": "#2b2f3a"},
		"shoes": {"type": "boot", "col": "#3a2a20"},
		"acc": [{"t": "scarf", "col": "#b23a48"}],
		"hat": {"t": "beret", "col": "#1a1a1e"},
		"prop": {"t": "clapper"}},
	# Mediengestalter, Kinofan: Herz-Hoodie, Kopfhörer, Popcorn
	"SB": {"top": {"type": "hoodie", "col": "#3b3b45", "print": "heart", "print_col": "#ff4d6d", "string": "#ff4d6d"},
		"legs": {"type": "jeans", "col": "#2c3448"},
		"acc": [{"t": "headphones", "col": "#202024", "acc": "#ff4d6d"}],
		"prop": {"t": "popcorn"}},
	# Entwickler, Tank: Code-Shirt, großer Rucksack, Tasse mit BUG
	"TD": {"top": {"type": "tee", "col": "#3a4a2a", "print": "code", "print_col": "#c6f432"},
		"legs": {"type": "jeans", "col": "#2c3550"},
		"shoes": {"type": "boot", "col": "#3a3026"},
		"acc": [{"t": "backpack", "col": "#5a3a22"}],
		"prop": {"t": "mug", "col": "#f2f2f2", "text": "BUG", "text_col": "#d43c3c"}},
	# Art Director: schwarzer Rollkragen, Skizzenbuch
	"SM": {"top": {"type": "turtleneck", "col": "#141418"},
		"legs": {"type": "jeans", "col": "#3a4560"},
		"shoes": {"type": "sneaker", "col": "#f2f2f2", "acc": "#c0c0c0"},
		"acc": [{"t": "chain", "col": "#c0c4cc"}, {"t": "watch", "col": "#c0c4cc", "band": "#141418"}],
		"prop": {"t": "sketchbook", "col": "#141418"}},
	# Der Verräter: halb H+R, halb Kunde – Kunden-Ausweis und Kundenmappe
	"V01": {"top": {"type": "tee", "col": "#ff7a2f", "pattern": "halves", "col2": "#1f5fbf", "replace": true},
		"outer": {"type": "jacket", "col": "#2a2d36", "zip": "#c0c4cc", "replace": true},
		"legs": {"type": "jeans", "col": "#2c3448"},
		"acc": [{"t": "lanyard", "col": "#1f5fbf"}, {"t": "watch"}],
		"prop": {"t": "folder", "col": "#1f5fbf", "text": "KUNDE"}},
	# Der Vielfraß: großer Hoodie, Lätzchen, Döner
	"V04": {"top": {"type": "hoodie", "col": "#8a2a2a", "string": "#f2f2f2"},
		"legs": {"type": "jogger", "col": "#2a2a30", "stripe": "#f2f2f2"},
		"acc": [{"t": "bib", "col": "#f8f8f8", "text": "MAHLZEIT", "text_col": "#c62828"}],
		"prop": {"t": "doener"}},
	# Versicherungskaufmann: grauer Anzug, gestreifte Krawatte, Regenschirm
	"V07": {"top": {"type": "shirt", "col": "#eef3fa", "tuck": true, "sleeve": "long", "replace": true},
		"outer": {"type": "blazer", "col": "#5a6170", "lapel": "#4a505d", "replace": true},
		"legs": {"type": "suit", "col": "#5a6170", "belt": "#141416", "replace": true},
		"shoes": {"type": "dress", "col": "#141416"},
		"acc": [{"t": "tie", "col": "#1f4e9a", "pattern": "stripes", "col2": "#e6eef8"}, {"t": "watch"}, {"t": "badge", "col": "#ffffff"}],
		"prop": {"t": "umbrella", "col": "#1f4e9a"}},
	# Karnevals-Jeck: Rautenkostüm, Narrenkappe, Orden, Kamelle
	"V08": {"top": {"type": "jester", "col": "#d62828", "col2": "#ffd23f", "pattern": "diamonds", "replace": true},
		"legs": {"type": "jester", "col": "#d62828", "col2": "#ffd23f", "replace": true},
		"shoes": {"type": "sneaker", "col": "#ffd23f", "acc": "#d62828"},
		"acc": [{"t": "orden", "n": 5}],
		"hat": {"t": "jester", "col": "#d62828", "col2": "#ffd23f", "col3": "#1f5fbf"},
		"prop": {"t": "kamelle", "col": "#f2f2f2"}},
	# Polizist: Uniformjacke POLIZEI, Mütze, Einsatzgürtel, Funkgerät
	"V09": {"top": {"type": "shirt", "col": "#c9d8ea", "tuck": true, "replace": true},
		"outer": {"type": "police", "col": "#1f2a44", "col2": "#c9d8ea", "zip": "#8a96aa", "text": "POLIZEI", "front_text": "POLIZEI", "text_col": "#f2f2f2", "patch": "#3a6fd8", "replace": true},
		"legs": {"type": "cargo", "col": "#1f2a44", "replace": true},
		"shoes": {"type": "boot", "col": "#121214"},
		"acc": [{"t": "dutybelt"}, {"t": "radio"}, {"t": "star_badge", "col": "#f2c55c"}],
		"hat": {"t": "police", "col": "#1f2a44", "band": "#c9d8ea"},
		"prop": {"t": "walkie"}},
	# Sozialpflege: Kasack, Namensschild, Taschenuhr, Fieberthermometer
	"V10": {"top": {"type": "scrubs", "col": "#3fb6a8", "sleeve": "short", "replace": true},
		"legs": {"type": "scrubs", "col": "#3fb6a8", "replace": true},
		"shoes": {"type": "clog", "col": "#f2f2f2", "sole": "#d8d8d8", "replace": true},
		"acc": [{"t": "badge", "col": "#ffffff"}, {"t": "fobwatch"}, {"t": "pens", "n": 2}],
		"prop": {"t": "thermo"}},
	# Oberbürgermeister: Anzug, Amtskette, goldener Füller
	"V12": {"top": {"type": "shirt", "col": "#f2f4f8", "tuck": true, "replace": true},
		"outer": {"type": "blazer", "col": "#1b2236", "lapel": "#131828", "replace": true},
		"legs": {"type": "suit", "col": "#1b2236", "belt": "#141416", "replace": true},
		"shoes": {"type": "dress", "col": "#141416"},
		"acc": [{"t": "tie", "col": "#b0122a"}, {"t": "amtskette"}],
		"prop": {"t": "pen", "col": "#141418"}},
	# Studioleiter beim Kunden: Hemd, Weste, Kunden-Ausweis, Kaffee
	"TL": {"top": {"type": "shirt", "col": "#ffffff", "sleeve": "rolled", "tuck": true, "replace": true},
		"outer": {"type": "waistcoat", "col": "#3a4150", "btn": "#141416", "replace": true},
		"legs": {"type": "chinos", "col": "#c8b48c", "belt": "#5a3a22", "replace": true},
		"acc": [{"t": "watch"}, {"t": "lanyard", "col": "#1f5fbf"}],
		"prop": {"t": "coffee", "col": "#1f5fbf"}},
	# Türsteher & Security: SECURITY-Bomber, Ohrhörer, Handschuhe, Taschenlampe
	"DI": {"top": {"type": "tee", "col": "#141416", "replace": true},
		"outer": {"type": "security", "col": "#16161a", "text": "SECURITY", "front_text": "SECURITY", "text_col": "#ffd23f", "replace": true},
		"legs": {"type": "cargo", "col": "#1c1c20"},
		"shoes": {"type": "boot", "col": "#0e0e10"},
		"acc": [{"t": "earpiece"}, {"t": "gloves", "col": "#121214"}, {"t": "radio"}],
		"prop": {"t": "flashlight"}},
	# Moderator: Glitzer-Sakko, Fliege, Mikrofon
	"MA": {"top": {"type": "shirt", "col": "#f6f6f8", "tuck": true, "replace": true},
		"outer": {"type": "blazer", "col": "#5b2a86", "lapel": "#1c1c22", "btn": "#f2c55c", "replace": true},
		"legs": {"type": "suit", "col": "#1c1c22", "belt": "#141416", "replace": true},
		"shoes": {"type": "dress", "col": "#141416"},
		"acc": [{"t": "bowtie", "col": "#f2c55c"}, {"t": "pocket_square", "col": "#f2c55c"}],
		"prop": {"t": "mic", "col": "#5b2a86", "text": "HR"}},
	# Der Kunde: Anzug, Krawatte, Briefing-Mappe, Gäste-Ausweis
	"N01": {"top": {"type": "shirt", "col": "#cfe0f2", "tuck": true, "replace": true},
		"outer": {"type": "blazer", "col": "#30394a", "replace": true},
		"legs": {"type": "suit", "col": "#30394a", "belt": "#141416", "replace": true},
		"shoes": {"type": "dress", "col": "#3a2418"},
		"acc": [{"t": "tie", "col": "#f2a71b"}, {"t": "watch", "col": "#f2c55c"}, {"t": "lanyard", "col": "#f2a71b"}],
		"prop": {"t": "folder", "col": "#f2a71b", "text": "BRIEFING"}},
	# Systemintegration: Karohemd, Ausweis, Laptop
	"N02": {"top": {"type": "shirt", "col": "#4a6a8a", "pattern": "check", "col2": "#1c2a3a", "sleeve": "rolled", "replace": true},
		"legs": {"type": "jeans", "col": "#2c3448"},
		"acc": [{"t": "lanyard", "col": "#ff7a2f"}, {"t": "keys"}],
		"prop": {"t": "laptop", "text": "SSH"}},
	# Azubi IT: Hoodie, Kopfhörer, Energy-Drink
	"N03": {"top": {"type": "hoodie", "col": "#5b6b7a", "string": "#f2f2f2"},
		"legs": {"type": "jogger", "col": "#26262c"},
		"acc": [{"t": "headphones", "col": "#18181c", "acc": "#4ade80"}, {"t": "armband", "col": "#4ade80", "text": "AZUBI"}],
		"prop": {"t": "can", "col": "#4ade80", "col2": "#141416"}},
	# Fachinformatiker Lead: Hemd, Headset, Tablet mit Ticket-Liste
	"N04": {"top": {"type": "shirt", "col": "#2a3b55", "tuck": true, "replace": true},
		"legs": {"type": "chinos", "col": "#5a5f6a", "belt": "#141416"},
		"acc": [{"t": "watch"}, {"t": "pens", "n": 1}],
		"hat": {"t": "headset", "col": "#141416", "mic": "#2fb8ff"},
		"prop": {"t": "tablet", "col": "#2fb8ff"}},
	# Azubi Mediengestalterin: Hemdbluse, Kette, Skizzenbuch mit Stift
	"N05": {"top": {"type": "blouse", "col": "#f7d6e0", "sleeve": "rolled", "replace": true},
		"legs": {"type": "jeans", "col": "#41567a"},
		"acc": [{"t": "chain", "col": "#f2c55c"}, {"t": "armband", "col": "#ff8fab", "text": "AZUBI"}],
		"prop": {"t": "sketchbook", "col": "#ff8fab"}},
	# Reinigungskraft & Büro: Kittelschürze, Gummihandschuhe, Wischmopp
	"N06": {"top": {"type": "tee", "col": "#e8e8ee", "sleeve": "short", "replace": true},
		"outer": {"type": "apron", "col": "#2f6fd8", "col2": "#1f4e9a", "hem": -0.25, "replace": true},
		"legs": {"type": "jeans", "col": "#3a4560"},
		"acc": [{"t": "gloves", "col": "#ffd23f", "cuff": "#ffe680"}],
		"prop": {"t": "mop", "col": "#2f6fd8"}},
	# Werkstudent Video: Film-Shirt, Kopfhörer, Kamera-Gimbal am Handy
	"N07": {"top": {"type": "tee", "col": "#5a3a8a", "print": "film", "print_col": "#ffd23f"},
		"legs": {"type": "jeans", "col": "#2c3448"},
		"acc": [{"t": "headphones", "col": "#18181c", "acc": "#ffd23f"}],
		"prop": {"t": "gimbal"}},
	# Werkstudent Fachinformatik: Flanellhemd offen über Shirt, Rucksack, Tastatur
	"N08": {"top": {"type": "tee", "col": "#18181c", "print": "code", "print_col": "#ff5d5d", "replace": true},
		"outer": {"type": "cardigan", "col": "#a33a3a", "replace": true},
		"legs": {"type": "jeans", "col": "#2c3448"},
		"acc": [{"t": "backpack", "col": "#2b3a4a"}],
		"prop": {"t": "keyboard", "col": "#ff5d5d"}},
	# LIVE-Operator: Hoodie, Headset mit Mikro, Stream-Deck
	"N09": {"top": {"type": "hoodie", "col": "#1c1c22", "print": "LIVE", "print_col": "#ff2d55", "string": "#ff2d55"},
		"legs": {"type": "jogger", "col": "#2a2a30", "stripe": "#ff2d55"},
		"hat": {"t": "headset", "col": "#141416", "mic": "#ff2d55"},
		"prop": {"t": "streamdeck"}},
	# Ehem. Werkstudentin Büro: Salbei-Cardigan, Umhängetasche, Kaffee
	"N10": {"top": {"type": "tee", "col": "#f4f1ea", "replace": true},
		"outer": {"type": "cardigan", "col": "#7a9a84", "replace": true},
		"legs": {"type": "jeans", "col": "#41567a"},
		"acc": [{"t": "chain", "col": "#f2c55c"}, {"t": "bag", "col": "#a0703a"}],
		"prop": {"t": "coffee", "col": "#7a9a84"}},
	# Ehem. Azubi Mediengestalter: Polo, Uhr, Handy
	"N11": {"top": {"type": "polo", "col": "#1f6f5a", "replace": true},
		"legs": {"type": "chinos", "col": "#c8b48c"},
		"acc": [{"t": "watch"}],
		"prop": {"t": "phone", "screen": "#4ade80"}},
	# Eventtechniker & Bühnenbauer: CREW-Shirt, Werkzeuggürtel, Kabel, Helm, Schraubenschlüssel
	"N12": {"top": {"type": "tee", "col": "#141416", "print": "CREW", "print_col": "#ffd23f", "replace": true},
		"legs": {"type": "cargo", "col": "#2a2a30"},
		"shoes": {"type": "workboot", "col": "#4a3a2a"},
		"acc": [{"t": "toolbelt", "tape": true}, {"t": "gloves", "col": "#3a3a40", "cuff": "#ffd23f"}, {"t": "cable", "col": "#ff7a1a", "col2": "#141416"}],
		"hat": {"t": "hardhat", "col": "#ffd23f", "sink": 4.0},
		"prop": {"t": "wrench"}},
	# Fachinformatiker, Kraftpaket: Server-Shirt, Tastatur
	"N13": {"top": {"type": "tee", "col": "#2a2f3a", "print": "wifi", "print_col": "#2fb8ff"},
		"legs": {"type": "cargo", "col": "#2b2b30"},
		"shoes": {"type": "boot", "col": "#2a2420"},
		"acc": [{"t": "chain", "col": "#c0c4cc"}, {"t": "keys"}],
		"prop": {"t": "keyboard", "col": "#2fb8ff"}},
	# Umschüler Fachinformatik: Hemd, Uhr, dickes Fachbuch
	"N14": {"top": {"type": "shirt", "col": "#e8eef6", "tuck": true, "replace": true},
		"legs": {"type": "chinos", "col": "#3a3f4b", "belt": "#3a2416"},
		"acc": [{"t": "watch"}, {"t": "armband", "col": "#2fb8ff", "text": "IT"}],
		"prop": {"t": "book", "col": "#2f5fbf"}},
	# Der Admin: dunkles Hemd, Ausweis, Laptop mit ROOT
	"N15": {"top": {"type": "shirt", "col": "#4f2022", "sleeve": "rolled", "replace": true},
		"legs": {"type": "jeans", "col": "#24262e"},
		"acc": [{"t": "lanyard", "col": "#ad1457"}, {"t": "keys"}],
		"prop": {"t": "laptop", "text": "ROOT"}},
	# Medientechniker: Kopfhörer, Werkzeuggürtel, Kabel, Multimeter
	"N16": {"top": {"type": "tee", "col": "#33353b", "print": "music", "print_col": "#ffd600"},
		"legs": {"type": "jogger", "col": "#1d1d22", "stripe": "#ffd600"},
		"acc": [{"t": "headphones", "col": "#141416", "acc": "#ffd600"}, {"t": "toolbelt", "col": "#2a2a30"}],
		"prop": {"t": "multimeter"}},
	# Drehbuchautorin: Herz-Shirt, Schal, Drehbuch
	"N17": {"top": {"type": "tee", "col": "#f6f3ee", "print": "heart", "print_col": "#ea80fc"},
		"outer": {"type": "cardigan", "col": "#5a4a7a"},
		"legs": {"type": "jeans", "col": "#3d4250"},
		"acc": [{"t": "scarf", "col": "#ea80fc"}],
		"prop": {"t": "script", "col": "#ea80fc", "text": "AKT 3"}},
}


static func _c(d: Dictionary, k: String, fb: String) -> Color:
	var v := str(d.get(k, fb))
	return Color.html(v) if v != "" else Color.html(fb)


static func base(d: Dictionary) -> Dictionary:
	var lk: Dictionary = d.get("look", {})
	var shirt := _c(d, "shirt", "#808080")
	var accent := _c(d, "accent", "#ffaa33")
	if shirt.get_luminance() < 0.12:
		shirt = shirt.lerp(accent, 0.16).lightened(0.05)
	var pants := _c(d, "pants", "#404040")
	if pants.get_luminance() < 0.1:
		pants = pants.lightened(0.08)
	var inner_s := str(lk.get("inner", ""))
	var inner := Color.html(inner_s) if inner_s != "" else shirt.lightened(0.3)
	var lt := str(lk.get("top", "tee"))
	var long := str(d.get("sleeves", "short")) == "long"
	var D := {"top": {}, "outer": {}, "legs": {}, "shoes": {}, "acc": [], "hat": {}, "prop": {}}
	match lt:
		"blazer", "jacket", "cardigan":
			D.top = {"type": "shirt" if lt == "blazer" else "tee", "col": inner, "tuck": lt == "blazer"}
			D.outer = {"type": lt, "col": shirt}
		"vest":
			D.top = {"type": "shirt", "col": inner}
			D.outer = {"type": "vest", "col": shirt}
		_:
			D.top = {"type": lt, "col": shirt}
	if lt in ["tee", "polo"]:
		D.top["sleeve"] = "short"
	elif lt == "shirt":
		D.top["sleeve"] = "long" if long else "rolled"
		D.top["tuck"] = str(lk.get("pants_type", "")) in ["suit", "chinos"]
	var pat := str(lk.get("pattern", ""))
	if pat != "":
		D.top["pattern"] = pat
		D.top["col2"] = Color(0.12, 0.16, 0.38) if pat == "stripes" else accent
	if str(lk.get("print", "")) != "":
		D.top["print"] = str(lk.get("print"))
	D.legs = {"type": str(lk.get("pants_type", "jeans")), "col": pants}
	if D.top.get("tuck", false):
		D.legs["belt"] = Color(0.18, 0.12, 0.08)
	D.shoes = {"type": str(lk.get("shoe_type", "sneaker")), "col": _c(d, "shoes", "#202020")}
	var acc: Array = []
	for a in lk.get("acc", []):
		match str(a):
			"tie":
				acc.append({"t": "tie", "col": accent})
			"bowtie":
				acc.append({"t": "bowtie", "col": accent})
			_:
				acc.append({"t": str(a)})
	D.acc = acc
	if str(lk.get("prop", "")) != "":
		D.prop = {"t": str(lk.get("prop"))}
	return D


## Grundausstattung + individuelles Design. Schlüssel im Design ersetzen die Grundwerte;
## "top"/"outer"/"legs"/"shoes" werden zusammengeführt, außer "replace": true.
static func resolve(d: Dictionary) -> Dictionary:
	var D := base(d)
	var over: Dictionary = (DESIGNS.get(str(d.get("id", "")), {}) as Dictionary).duplicate(true)
	if over.has("top") and not over.has("outer"):
		D["outer"] = {}
	for k in over:
		var v = over[k]
		if v is Dictionary and D.get(k) is Dictionary and not (v as Dictionary).get("replace", false) and not (k in ["prop", "hat"]):
			var merged: Dictionary = (D[k] as Dictionary).duplicate()
			for kk in v:
				merged[kk] = v[kk]
			D[k] = merged
		else:
			D[k] = v
	for k in ["top", "outer", "legs", "shoes", "hat", "prop"]:
		var dd: Dictionary = D.get(k, {})
		for kk in dd.keys():
			if dd[kk] is String and str(dd[kk]).begins_with("#"):
				dd[kk] = Color.html(str(dd[kk]))
	var acc: Array = []
	for a in D.get("acc", []):
		var ad: Dictionary = (a as Dictionary).duplicate()
		for kk in ad.keys():
			if ad[kk] is String and str(ad[kk]).begins_with("#"):
				ad[kk] = Color.html(str(ad[kk]))
		acc.append(ad)
	D["acc"] = acc
	# freigeschaltetes Outfit: Oberteil, Jacke und Hose umfärben
	var oi := int(d.get("outfit", 0))
	if oi > 0:
		var o: Dictionary = load("res://scripts/achievements.gd").OUTFITS[oi]
		if D.get("top") is Dictionary and not (D.top as Dictionary).is_empty():
			D.top.col = o.shirt
		if D.get("outer") is Dictionary and not (D.outer as Dictionary).is_empty():
			D.outer.col = (o.shirt as Color).darkened(0.35)
		if D.get("legs") is Dictionary and not (D.legs as Dictionary).is_empty():
			D.legs.col = o.pants
	return D
