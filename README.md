# Crew Brawl

Beat 'em up mit der Crew – gebaut mit **Godot 4.8** (GDScript, Compatibility-Renderer), spielbar als HTML5 im Browser.

## Spielen
- Fertiger Web-Build liegt in `docs/` (GitHub Pages: *Settings → Pages → Deploy from branch → main /docs*).
- Steuerung: Pfeiltasten/WASD laufen (2x tippen oder halten = rennen) · J Schlag · K Tritt · L/Leertaste Sprung · U Spezial · I Super · Esc/P Pause
- Moves: JJJJ 4er-Combo · JJ+K Drehkick · Rennen+J Rempler · Rennen+K Rutschtritt · Sprung+J/K Luftangriff · Sprung+unten+K Sturztritt · U Wirbelsturm · Richtung+U Energiewelle · I Super-Move (Leiste voll)
- Super-Leiste füllt sich durch Treffer; Spezialmoves nutzen die Leiste, sonst kosten sie etwas HP
- 5 Leben, 150 HP, Extraleben alle 20.000 Punkte und in Mülltonnen
- Gamepad: X Schlag · B Tritt · A Sprung · Y Spezial · LB/RB Super
- Handy/Tablet: Joystick links, Knöpfe rechts (erscheinen automatisch)

## Anpassen
- **Namen, Spitznamen, Kleidungsfarben, Kraft/Tempo:** `data/characters.json`
- **Gesichter:** `assets/faces/head_XX.png` (ovaler Kopf-Ausschnitt), **Porträts:** `assets/portraits/portrait_XX.png`
- **Gegnerwellen:** `waves` oben in `scripts/stage.gd`
- **Angriffe/Schaden:** `ATTACKS` in `scripts/fighter.gd`

## Neu exportieren
Am einfachsten: `GODOT=/pfad/zu/godot ./build_web.sh` (exportiert nach `docs/` und setzt eine Versionsnummer, damit Browser keine alte Version aus dem Cache laden).
Alternativ: Godot 4.8 öffnen → Projekt → Exportieren → Preset „Web“ → nach `docs/index.html`.
Threads sind aus, damit es ohne Spezial-Header auf GitHub Pages läuft.

## Aufbau
| Datei | Inhalt |
|---|---|
| `scripts/game.gd` | Autoload: Charakterdaten, Tastenbelegung, Sound |
| `scripts/title_screen.gd` | Titel |
| `scripts/select_screen.gd` | Charakterauswahl (12 Kämpfer) |
| `scripts/stage.gd` | Level, Wellen, Boss, Kamera |
| `scripts/fighter.gd` | Kämpfer: Steuerung, KI, Treffer, Puppen-Animation |
| `scripts/hud.gd`, `touch_controls.gd` | Anzeige und Touch-Steuerung |

Schrift: Bangers (SIL Open Font License, siehe `assets/fonts/OFL.txt`).
