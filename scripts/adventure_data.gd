extends RefCounted
## Kapitel des Abenteuer-Modus "Die Deadline des Grauens".
## Sprecher: "P1" = Kämpfer von Spieler 1, sonst ID aus characters.json bzw. mobs.json.
## Wellen: x = Kameraposition, mobs = Gegner-IDs (aus mobs.json), boss = Boss am Ende.

const CHAPTERS := [
	{
		"title": "Montagmorgen", "place": "Im Büro", "theme": "office", "len": 5200.0, "col": "#4aa3ff",
		"waves": [
			{"x": 900.0, "mobs": ["SPAM", "SPAM", "SPAM"]},
			{"x": 1900.0, "mobs": ["SPAM", "BUG", "SPAM", "BUG"]},
			{"x": 2900.0, "mobs": ["BUG", "BUG", "BUG", "SPAM"]},
			{"x": 3900.0, "mobs": ["SPAM", "BUG", "CLOCK", "SPAM"]},
			{"x": 4560.0, "boss": "SD", "mobs": ["SPAM", "SPAM"]},
		],
		"crates": ["cola", "pizza", "bat", "doener", "energy", "pizza"],
		"intro": [
			["DR", "Guten Morgen, Hektor + Rydzewski! Hier spricht Dr. Änderung. Ich hätte da noch eine Kleinigkeit …"],
			["TH", "Eine Kleinigkeit? Am Freitag ist Abgabe!"],
			["DR", "Komplett neu. Logo größer. Meine Änderungswünsche sind schon unterwegs. MUAHAHA!"],
			["P1", "Das Büro ist voller Spam-Mails! Crew – aufräumen!"],
		],
		"outro": [
			["SD", "Wo bin ich? Ich habe gerade 400 Mails abgelegt …"],
			["P1", "Dr. Änderung hat dich hypnotisiert. Er will das Projekt sabotieren!"],
			["SD", "Dann holt ihn euch. Moritz ist im Studio – der Zeitplan ist in Gefahr!"],
		],
	},
	{
		"title": "Dreh unter Druck", "place": "Backstage im Studio", "theme": "backstage", "len": 5600.0, "col": "#ff4fd8",
		"waves": [
			{"x": 900.0, "mobs": ["CLOCK", "CLOCK", "BUG"]},
			{"x": 2000.0, "mobs": ["CLOCK", "BUG", "BUG", "SPAM"]},
			{"x": 3100.0, "mobs": ["CLOCK", "CLOCK", "CLOCK", "BUG"]},
			{"x": 4200.0, "mobs": ["BUG", "SPAM", "CLOCK", "CLOCK", "BUG"]},
			{"x": 4960.0, "boss": "MR", "mobs": ["CLOCK", "CLOCK"]},
		],
		"crates": ["energy", "tripod", "pizza", "bomb", "cola", "oneup"],
		"intro": [
			["MR", "Neuer Zeitplan: Alles bis gestern. Keiner kommt an mir vorbei!"],
			["P1", "Moritz ist auch hypnotisiert. Und das Studio wimmelt vor Deadlines!"],
			["DR", "Tick, tack! Jede Deadline ist eine Deadline mehr. MUAHAHA!"],
		],
		"outro": [
			["MR", "Uff. Ich hatte 47 Deadlines gleichzeitig im Kopf."],
			["MR", "Dr. Änderung schickt seine Kundenberater mit dem finalen Briefing los – per Lieferwagen!"],
			["P1", "Dann fangen wir sie auf der Straße ab!"],
		],
	},
	{
		"title": "Die Lieferung", "place": "Auf der Straße", "theme": "street", "len": 6400.0, "col": "#ffd23f",
		"waves": [
			{"x": 1000.0, "mobs": ["SUIT", "SPAM", "SPAM"]},
			{"x": 2200.0, "mobs": ["SUIT", "SUIT", "CLOCK"]},
			{"x": 3400.0, "mobs": ["SUIT", "SPAM", "BUG", "SUIT"]},
			{"x": 4600.0, "mobs": ["SUIT", "SUIT", "CLOCK", "CLOCK"]},
			{"x": 5760.0, "boss": "SUIT", "boss_name": "Oberberater", "mobs": ["SUIT", "SPAM"]},
		],
		"crates": ["cola", "bat", "pizza", "oneup", "bomb", "doener", "tripod", "energy"],
		"intro": [
			["SUIT", "Guten Tag. Wir hätten da noch ein paar Rückfragen …"],
			["P1", "Keine Rückfragen mehr! Hinterher – zur Lagerhalle!"],
		],
		"outro": [
			["P1", "Das Briefing ist sicher! Aber … warum flackert das Licht?"],
			["DR", "Zu spät! Ich habe einen Bug in eure Server eingeschleust. Ohne Daten keine Abgabe!"],
		],
	},
	{
		"title": "Blackout", "place": "Im Serverraum", "theme": "server", "len": 5600.0, "col": "#3dffa0",
		"waves": [
			{"x": 900.0, "mobs": ["BUG", "BUG", "BUG", "BUG"]},
			{"x": 2000.0, "mobs": ["BUG", "CLOCK", "BUG", "BUG", "SPAM"]},
			{"x": 3100.0, "mobs": ["SUIT", "BUG", "BUG", "BUG"]},
			{"x": 4200.0, "mobs": ["BUG", "BUG", "CLOCK", "SUIT", "BUG", "BUG"]},
			{"x": 4960.0, "boss": "NB", "mobs": ["BUG", "BUG", "BUG"]},
		],
		"crates": ["energy", "pizza", "bat", "oneup", "cola", "bomb"],
		"intro": [
			["NB", "Blackout! Alle Systeme gehören jetzt Dr. Änderung!"],
			["P1", "Niklas, komm zu dir! Erst die Bugs, dann du."],
		],
		"outro": [
			["NB", "Server laufen wieder. Sorry, Leute – das Feedback war einfach zu endlos."],
			["NB", "Dr. Änderung wartet auf dem Dach. Er will mit dem Hubschrauber abhauen!"],
			["UR", "Alle Mann nach oben. Das bringen wir zu Ende!"],
		],
	},
	{
		"title": "Das Finale", "place": "Auf dem Dach", "theme": "roof", "len": 5200.0, "col": "#ff7a33",
		"waves": [
			{"x": 900.0, "mobs": ["SUIT", "SUIT", "CLOCK"]},
			{"x": 2000.0, "mobs": ["SPAM", "BUG", "SUIT", "CLOCK"]},
			{"x": 3100.0, "mobs": ["SUIT", "SUIT", "SUIT", "CLOCK", "BUG"]},
			{"x": 4560.0, "boss": "DR", "mobs": ["SUIT", "SUIT"], "final": true},
		],
		"crates": ["oneup", "energy", "pizza", "bat", "doener", "cola"],
		"intro": [
			["DR", "Ihr seid weit gekommen. Aber ich habe noch EINE letzte Änderung …"],
			["P1", "Die einzige Änderung heute: Du fliegst raus!"],
		],
		"outro": [
			["DR", "Na gut … nehmen wir die erste Version."],
			["TH", "Projekt abgegeben. Pünktlich. Freitag, 16:59 Uhr."],
			["UR", "Feierabend, Crew! Die erste Runde geht auf mich."],
			["P1", "ENDE – danke fürs Spielen!"],
		],
	},
]
