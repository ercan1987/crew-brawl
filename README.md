# Crew Brawl

Tekken trifft Smash: 2.5D-Prügelspiel im Comic-Look mit der Crew von Hektor + Rydzewski – gebaut mit **Godot 4.8**, spielbar im Browser (HTML5).

**Spielen:** https://ercan1987.github.io/crew-brawl/

## Modi
- **Brawl** – jeder gegen jeden, bis zu 8 Spieler (Menschen + CPUs), Leben oder Zeitlimit
- **Team-Brawl** – bis zu 4 Teams
- **Arcade** – 1 gegen 1 im Tekken-Stil, Runden (Best of 3), Leiter mit 7 Gegnern bis zum Endboss
- **Straßen-Modus** – Koop für bis zu 4 Spieler, Gegnerwellen, Mülltonnen mit Items, Endboss
- **Training** – Eingabeanzeige, Combo-Schaden, Dummy (stehen / blocken / CPU)
- **Party-Modi** – *King of the Hill* (allein in der wandernden Zone bleiben), *Heiße Kartoffel* (Bombe per Treffer weitergeben), *Münzjagd* (Treffer lassen Münzen fliegen) und *Chef-Kampf* (alle gegen einen Riesen-Chef)
- **Abenteuer** – Story-Kampagne „Die Deadline des Grauens“ in 5 Kapiteln (Büro, Backstage, Straße, Serverraum, Dach), Koop bis 4, Comic-Zwischensequenzen, eigene Gegner (Spam-Mails, Bugs, Deadlines, Kundenberater) und Endboss Dr. Änderung. Fortschritt wird im Browser gespeichert.
- **Online** – Brawl oder Team-Brawl mit bis zu 8 Spielern über das Internet (ein Spieler pro Browser, freie Plätze mit CPUs auffüllbar). Öffentliche Räume erscheinen in der Liste, private Räume per 5-stelligem Code. Lobby läuft über Supabase Realtime, das Spiel selbst per WebRTC direkt zwischen den Browsern (der Raum-Ersteller ist Host). Nur STUN, kein TURN – in sehr strengen Firmen-/Mobilfunknetzen kann die Verbindung scheitern.

Arenen: **H+R Studio** (Wände → Wandtreffer), **Straße**, **Dach** (offene Kanten → Ring-out).
Mit **Arena-Ereignissen**: fallender Scheinwerfer und Kamerakran im Studio, Lieferwagen auf der Straße, Windböen und Hubschrauber auf dem Dach (in den Einstellungen abschaltbar).

**Regeln:** Standard sind Smash-Regeln – Schaden in Prozent, je mehr Prozent desto weiter fliegt man, K.O. heißt aus dem Bild oder in den Himmel geschleudert (im Studio auch durch die Wand). In den Einstellungen auf Lebensbalken umstellbar. Arcade und Training nutzen immer Lebensbalken (Tekken-Stil).

## Angriffe (wie Smash)

Jeder Kämpfer hat ein eigenes Set aus seinem Kampfstil (Boxer, Karate, Chef, Tänzer, Panzer …):

- **P** neutral = Jab-Kombo · **vor/hoch/runter + P** = Tilt-Angriffe · **Rennen + P** = Dash-Angriff
- **K** (+ hoch/runter) = Smash-Angriffe, **K halten** lädt auf
- In der Luft **P/K** + Richtung = 5 Luftangriffe (neutral, vor, zurück, hoch, runter = Meteor)
- **S** neutral / vor / hoch (Erholungssprung) / runter, in der Luft runter + S = Sturzangriff
- **G** greifen, dann Richtung = Wurf vor/zurück/hoch/runter
- **J** springen, in der Luft nochmal = Doppelsprung, kurz tippen = kleiner Sprung, in der Luft runter tippen = Fast-Fall
- Richtung halten = automatisch rennen

Die komplette Liste pro Kämpfer steht im Pausemenü unter „Befehlsliste“ und rechts in der Kämpferwahl.

## Sound

Alles selbst erzeugt und gemastert (Skripte in `tools/audio/`):

- **Effekte** (`assets/sfx`): mehrschichtige Treffer (leicht, mittel, schwer, Tritt, K.O.) mit mehreren Varianten, dazu Block, Parade, Konter, Whooshes, Landung, Doppelsprung, Dash, Smash-Aufladen, Explosionen, Sternen-K.O., Publikum und Menü-Klänge. Das Spiel wählt die Variante zufällig und den Treffer-Klang nach Schaden.
- **Ansager** (`assets/voice`): deutsche Stimme mit Arena-Bearbeitung. Er sagt Runden, „Kämpft!“, „K.O.!“, die Party-Modi, Kämpfernamen in der Auswahl und „<Name> gewinnt!“.
- **Musik** (`assets/music`): 5 nahtlose Loops (Menü, 2× Kampf, Straße, Boss) sowie Sieg- und Niederlagen-Jingle, gemastert auf −14 LUFS.
- Lautstärke für Musik, Effekte und Ansager unter **Einstellungen**.

## Steuerung
| | Tastatur (1 Spieler) | Tastatur links / rechts | Gamepad |
|---|---|---|---|
| Laufen | WASD / Pfeile | WASD / Pfeile | Stick / Steuerkreuz |
| Schlag (P) | J | F / J | X |
| Tritt (K) | K | G / K | B |
| Sprung (J) | L / Leertaste | Leertaste / L | A |
| Spezial (S) | U | H / U | Y |
| Block (B) | I / Shift | R / I | RB / RT |
| Griff (G) | O (oder P+K) | T / O | LB |
| Super | P (oder B+S) | V / P | LT (oder RB+Y) |
| Pause | Esc | Esc / Enter | Start |

Am Handy/Tablet erscheinen Joystick und Knöpfe automatisch.

**Moves:** P P P P Combo · P P K Drehkick · K K · vor+P Vorstoß · zurück+P Konter-Ellbogen · vor+K Sprungknie (Launcher) · zurück+K Feger · 2× vor tippen = Rennen → Rennen+P Rempler / Rennen+K Rutschtritt · Sprung+P/K · Sprung+unten+K Sturztritt · B halten = Block, B kurz vor dem Treffer = Parieren · B halten + Richtung = Ausweichen/Seitschritt · Griff (zurück halten = Rückwurf), Griff lösen mit P/G · Items mit P aufheben, mit G werfen.

**Jeder Charakter** hat 4 eigene Spezialmoves (S, vor+S, zurück+S, in der Luft S) und einen Super-Move (Leiste voll, B+S). Die Befehlsliste gibt es im Pause-Menü.

## Anpassen
- **Kader, Namen, Spitznamen, Farben, Werte, Moves:** `data/characters.json`
  (Move-Typen: projectile, rush, rising, slam, spin, counter, teleport, beam, trap, buff, cmdgrab, flurry, flash, pull, reflect, wave, dive · Super-Typen: screen, barrage, rain, giant)
- **Köpfe:** `assets/heads/<ID>.png` (Comic-Stil, freigestellt), **Büsten:** `assets/busts/<ID>.png`
- **Angriffe:** `N` in `scripts/fighter.gd` · **CPU-Verhalten:** `scripts/brain.gd` · **Items:** `scripts/item.gd`

## Neu exportieren
`GODOT=/pfad/zu/godot ./build_web.sh` → exportiert nach `docs/` (GitHub Pages) mit Versionsnummer gegen alte Browser-Caches.

## Aufbau
`game.gd` (Autoload) · `controls.gd` (Eingabe pro Spieler, Puffer, Kombinationen) · `fighter.gd` (Kampfsystem + Zeichnen) · `brain.gd` (CPU) · `arena.gd` (Match, Modi, Kamera, Items) · `arena_bg.gd` / `backdrop.gd` (Hintergründe) · `hud.gd` · `char_select.gd` · `vs_screen.gd` · `menu.gd` · `projectile.gd` · `item.gd` · `effects.gd` · `touch_controls.gd`

Schrift: Bangers (SIL Open Font License, `assets/fonts/OFL.txt`).
