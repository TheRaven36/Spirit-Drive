# Workflow – Spirit Drive

## Branches
| Branch | Zweck |
|---|---|
| `main` | Stabiler, jederzeit spielbarer Release-Stand. Kein direktes Entwickeln/Committen. |
| `Robin-Branch` | Aktiver Entwicklungs- und Test-Branch. **Alle** Features und Experimente landen hier. |

## Entwickeln & Testen (`Robin-Branch`)
1. Feature/Fix im `Robin-Branch` umsetzen.
2. Checks laufen lassen (siehe unten).
3. Eintrag in `docs/PATCHNOTES.md` unter **Unreleased** ergänzen (neueste Einträge oben).
4. Committen und `git push origin Robin-Branch` – Robin zieht den Stand lokal und spielt an.

## Release (nur nach ausdrücklicher Freigabe durch Robin)
1. Alle finalen Änderungen sind im `Robin-Branch` committed und gepusht.
2. `git fetch origin` → `git merge origin/main` in den `Robin-Branch` (kein Rebase, kein Force-Push).
3. `docs/PATCHNOTES.md` prüfen: Unreleased-Block wird zur neuen Version.
4. Checks laufen lassen.
5. Falls Build-Hook aktiv: `GAME_BUMP=1 git commit --allow-empty -m "Release: Build hochzaehlen"`
6. `git push origin Robin-Branch`, danach `git push origin Robin-Branch:main` (nur Fast-Forward, nie `--force`).

## Regel: Godot-UIDs
Godot 4.4+ legt zu jedem Skript/Shader eine `.uid`-Datei an. Vor jedem Commit
`godot --headless --path . --import` laufen lassen und die erzeugten `.uid`-Dateien
**mit** dem neuen Skript committen – sonst erzeugt Robins Editor sie lokal und der
nächste `git pull` bricht ab. `tests/*.uid` sind ausgenommen (gitignored).
`start_game.bat` repariert diesen Konflikt notfalls automatisch (`tools/fix_uid_conflicts.bat`).

## Checks
```bash
# Projekt importieren + Skripte parsen
godot --headless --path . --import
# Movement-Smoke-Test (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/movement_smoke_test.gd
# Spirit-System + Minimal-HUD (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/spirit_system_test.gd
# Feld-Spirit-KI (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/spirit_entity_test.gd
# Homebase-Stationen + Tunnel-Loading-Gate (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/homebase_test.gd
godot --headless --path . --script res://tests/tunnel_test.gd
# Kathedralen-Karte: Graph, Sperren, Lager, Schnellreise, Streaming-Kette, Vorladen (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/world_map_test.gd
# Uebergaenge: beidseitig passierbar, Umkehr, Pass-Varianten, langer Weg (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/transition_test.gd
# Minimap: Layout, Ausschnitt, Spieler-Punkt, Vollkarte (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/minimap_test.gd
# Basis-Aufbau: Prolog, Ruinen, Auftraege, Truhen-Zugriff, Schmied-Stufen, Schnellreise, Loot (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/base_progress_test.gd
# Garten: 2-Auftraege-Takt, Aussenwelt-Zeit, Dung, Stadien, Gaertner (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/garden_test.gd
# Tag-/Nacht-Zyklus + Wetter + HUD-Uhr (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/day_night_test.gd
# 9 Spirits in 3 Zirkeln, Faehigkeiten-Slots, Rotation, Heil-Schwelle (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/spirit_circles_test.gd
# Squad-Befehlsrat: Unterstuetzen/Adds/Defensiv/Frei (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/squad_command_test.gd
# Status-Zustaende, Elementar-Combos, Hitze/Kaelte (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/status_climate_test.gd
# Fauna-Katalog, neutrale Tiere, Rudel-Profile (Fernkampf/Wand/Defensiv), Alpha-Jagd (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/fauna_test.gd
# Gross-Monster: Ruestungszonen, Armor-Break, Ruf/Aura, Add-Limit, Unterbrechen, Rueckzug (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/big_monster_test.gd
# Oekosystem: 9 Bosse + Freischaltung, Essenz, Population, Besiedlung, monster_only-Rueckzug (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/ecosystem_test.gd
# Weltstruktur + Weltgrenzen: Themen, Nischen, Freischaltung, Pass-Formen, Strahl-Sonden, Absturz (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/world_bounds_test.gd
# Prolog: Portal-Schluessel, Ruine, Guardian-Geschirr, Spirit-Statuen + Konfrontationen, Ausgang (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/prologue_test.gd
# Fliegende Gegner: Luft-Position, Luft-Schuss, Sturzflug, Absturz/Konter, Grapple-Reaktion (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/flying_enemy_test.gd
# Lebensbalken an allen Gegnern: Abzug pro Treffer, Ruestung, Nachlauf, neutrale Tiere (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/health_bar_test.gd
# Guardian-Modell/Skelett, Animation, Hakenflug, Auto-Schlag + Durchschnitt, FX, HUD-Uebersicht (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/guardian_feel_test.gd
# Loot-Meldungen, Abgabe-Hinweis, Item-Daten (Kategorien/Kraeuter/Alchemie/Waffen-Pfade), Ernte (Exit-Code 0 = ok)
godot --headless --path . --script res://tests/harvest_loot_test.gd
```

## Lokal starten (Windows)
- Der lokale Klon steht auf `Robin-Branch`. Im Klon nichts von Hand ändern.
- `start_game.bat` holt per `git pull --ff-only` den aktuellen Stand und öffnet das Projekt in Godot.
  Vorher verwirft es lokale Editor-Änderungen an `project.godot` (Godot schreibt die Datei beim Öffnen um).
  Beim ersten Start fragt es einmal nach dem Pfad zur Godot-EXE und merkt ihn sich in
  `godot_path.local` (nicht im Repo).
- **Direkt spielen ohne Editor:** `start_game_exe.bat` holt den aktuellen Stand und startet
  `builds/windows/SpiritDrive.exe`. Die EXE wird nur neu gebaut (`tools/build_exe.bat`, Preset
  „Windows Desktop“ aus `export_presets.cfg`, Spiel in die EXE eingebettet), wenn sie fehlt oder ein neuerer
  Commit da ist; der gebaute Commit steht in `builds/windows/build_commit.txt`. `start_game_exe.bat nobuild`
  startet sofort ohne Pull/Build. `builds/` ist nicht im Repo.
  Einmalig nötig: Export-Vorlagen im Godot-Editor installieren (Editor > Export-Vorlagen verwalten >
  Herunterladen und installieren) – die Vorlagen-Version muss exakt zur Godot-Version passen
  (`build_exe.bat` nennt beide). Fehlen sie, sagt `build_exe.bat` das, und `start_game_exe.bat` startet
  das Spiel ersatzweise ohne Editor direkt aus dem Projekt (wie `start_game.bat play`).
- **Startet die EXE nicht:** Export-Ausgabe steht in `builds/windows/export.log`. `start_game_exe.bat` prüft
  nach dem Start, ob das Spiel noch läuft; wenn nicht, startet es `SpiritDrive.console.exe` im selben Fenster
  (Fehler sichtbar). `start_game_exe.bat debug` startet direkt die Konsolen-EXE mit `--verbose`.
  Laufzeit-Log: `%APPDATA%\Godot\app_userdata\Spirit Drive\logs\godot.log`.
- Einmal pro Klon: `git config core.hooksPath hooks` (sobald ein `hooks/`-Ordner existiert).

## Projektstruktur
```
scenes/          Szenen (.tscn); scenes/areas/ = streamfähige Areale
scenes/areas/world/  Whitebox-Sektoren der Kathedralen-Karte
scenes/areas/prologue.tscn  Prolog-Areal (Start ueber scenes/main.tscn)
scenes/transitions/  Felspass-Varianten, abfallende Hoehlen-Abkuerzung, langer Weg
scenes/ui/       HUD-Szenen (minimal_hud.tscn)
scripts/         GDScript-Logik (Guardian, Injects, Mobs …)
scripts/spirits/ Spirit-Daten, Faehigkeiten, Roster-Komponente, Feld-Avatar
scripts/ecosystem/ Oekosystem: Tierarten-Daten, Klein-Tiere/Rudel/Flieger, Gross-Monster (Alpha/Boss), Welt-Knoten
scripts/prologue/ Prolog-Ablauf (Prologue) + Spirit-Statuen
scripts/ui/      HUD-Skripte und -Widgets
data/spirits/    Die 9 Basis-Spirits (.tres) inkl. Faehigkeiten-Pools
data/world/      Welt-Graph (cathedral_world.tres) + Hardcore-Platzhalter
data/ecosystem/  fauna_catalog.tres (neutrale Fauna, 9 Rudel, 4 Flieger, Alphas, 9 Spirit-Hauptbosse)
assets/          shaders/, models/ (guardian.glb), textures/ …
tools/           build_guardian_model.gd (erzeugt guardian.glb), UID-Fix
tests/           Headless-Tests
docs/            WORKFLOW.md, PATCHNOTES.md
```

## Performance-Regeln
- Umgebung, Props, Mob-Schwärme: **MultiMeshInstance3D** statt vieler Einzel-Meshes (Draw Calls minimal).
- Statische Kollision eines Clusters: ein `StaticBody3D` mit mehreren Shapes statt vieler Bodies.
- Welt modular in streamfähigen Arealen (`scenes/areas/`), keine monolithische Megaszene.
- Physics-Interpolation ist aktiv: Bewegung in `_physics_process`, Kamera/Visuals in `_process`
  über `get_global_transform_interpolated()`.
