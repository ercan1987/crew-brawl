# Crew Brawl

Beat 'em up mit der Crew – gebaut mit **Godot 4.8** (GDScript, Compatibility-Renderer), spielbar als HTML5 im Browser.

## Spielen
- Fertiger Web-Build liegt in `docs/` (GitHub Pages: *Settings → Pages → Deploy from branch → main /docs*).
- Steuerung: Pfeiltasten/WASD laufen · J Schlag (3x = Combo) · K Tritt · L/Leertaste Sprung (+ J/K = Sprungtritt) · U Spezial (kostet 8 HP) · Esc/P Pause
- Gamepad: X Schlag · B Tritt · A Sprung · Y Spezial
- Handy/Tablet: Joystick links, Knöpfe rechts (erscheinen automatisch)

## Anpassen
- **Namen, Spitznamen, Kleidungsfarben, Kraft/Tempo:** `data/characters.json`
- **Gesichter:** `assets/faces/head_XX.png` (ovaler Kopf-Ausschnitt), **Porträts:** `assets/portraits/portrait_XX.png`
- **Gegnerwellen:** `waves` oben in `scripts/stage.gd`
- **Angriffe/Schaden:** `ATTACKS` in `scripts/fighter.gd`

## Neu exportieren
Godot 4.8 öffnen → Projekt → Exportieren → Preset „Web“ → nach `docs/index.html`.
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
