# CLAUDE.md – Spirit Drive

Godot 4.7 (Forward+, Jolt Physics, Physics-Interpolation aktiv), GDScript.
High-Speed-Action mit Grapple-Movement und Spirit-System.
Ablauf, Branches, Release und Checks: [docs/WORKFLOW.md](docs/WORKFLOW.md) – gilt verbindlich.

## Projektstruktur
```
scenes/main.tscn            Hauptszene (F5): world.tscn mit aktivem Prolog (Areas/Prologue.start_active)
scenes/world.tscn           Welt: Guardian, HUDs, Licht, Areas (Hoehle, Tunnel, Prolog inaktiv), WorldMap,
                            Map (MiniMap unten rechts + FullMap-Overlay auf M), QuestLog, Garden,
                            DayNightCycle, StoryHUD (Uhr + Auftrag + Prolog), Ecosystem
scenes/test_arena.tscn      Hoehlen-Arena (Areal, wird vom Tunnel ent-/geladen)
scenes/homebase_outpost.tscn  Camp-Prefab der Aussenlager: SafeZone, Zimmer (Truhe + Ausruestungsstand), Schrein (Altar),
                            Schmied, Haendler, Garten (Gaertner), Auftragstafel
scenes/homebase_sanctuary.tscn  HQ-Sanctuary (Camp im HQ): ganzer Sektor = SafeZone, je Station ein eigenes
                            Ruinen-Gebaeude (Guardian-Halle, Schrein, Schmiede, Markthalle, Garten) um einen Platz
scenes/organic_transition_tunnel.tscn  3D-Grapple-Tunnel mit asynchronem Loading Gate
scenes/props/               Einzelne Props/Gegner-Szenen (training_dummy.tscn, brazier_fire.tscn = Feuer + Licht)
scenes/spirits/spirit_entity.tscn  Feld-Spirit (Geist: durchsichtiger Leib + Schweif, Aura-Shader, Funken, Licht; Hitbox)
scenes/ui/minimal_hud.tscn  Minimal-HUD (Haken-Klammern am Fadenkreuz, Tempo + HP unten Mitte, Spirit-Slots,
                            Uebersicht auf Tab/+: Tastenbelegung + Status + Live-Werte)
scenes/ui/damage_number.tscn  Eine Floating Damage Number (Label + Pop-Tween)
scenes/areas/               Streamfaehige Areale (keine Megaszene); prologue.tscn = Prolog-Areal
scenes/areas/world/         Whitebox-Sektoren der Kathedralen-Karte (hq.tscn = HQ mit Homebase-Prefab als Camp;
                            Vorhof/Kirchenschiff/Dach/Friedhof, Felsspirale + Hand, Kueste/Fluss/Wald;
                            Boss-Reviere mit Retreats/ = Rueckzugs-Ausbuchtungen)
scenes/transitions/         rock_pass_{canyon,gorge,serpentine,steep}.tscn (Pass-Varianten),
                            sloped_cave_shortcut.tscn, long_trail_transition.tscn (langer RockPass)
scripts/
  guardian_controller.gd    Spieler: Movement, Wall-Run, Slam (Strg/B), Ausklinken mit Schwung, Seilphysik, Kamera (Wackeln/FOV-Kick/Schraeglage),
                            Auto-Schlag beim Anflug, Durchschnitt, Seil-Optik (Hakenflug, Welle, Durchhang)
  guardian_animator.gd      Prozedurale Animation des Guardian-Modells (Knochen je Zustand, Slash, Salto, Schal)
  combat_fx.gd              Kampf-/Bewegungs-FX: Hakenkopf, Einrasten, Slash-Bogen, Treffer + Hit-Stop,
                            Speedlines, Spur, Nachbilder, Staub + Brocken (Landung/Wand/Laufen), Sounds + Fahrtwind,
                            Slam (Bodenrisse, Brocken-Ring, Druckwellen), Impact-Frame, Grapple-Shift (Zug-/Ausklink-Ring)
  guardian_input.gd         Input-Actions zur Laufzeit (Tastatur/Maus + Xbox)
  grapple_hook.gd           Ein Seil: Anker, Ziel, Knickpunkte (Bending)
  knife_combat.gd           Jagdmesser: Combo, Treffer, Momentum-Schaden
  lock_point.gd             Anvisierbarer Trefferpunkt an Gegnern
  lock_reticle.gd           Hard-Lock-Rahmen (HUD)
  debug_hud.gd              DebugHUD: gezeichnetes Fadenkreuz + Lock-Rahmen; Live-Werte fuer die Uebersicht
  health_component.gd       Lebenspunkte (Komponente, Signal health_changed)
  status_effects.gd         Elementar-Zustaende am Ziel (lazy Kind "StatusEffects"): Nass/Brennend/Frost/
                            Geladen/Geschwaecht, Combos, Partikel + Tint am Monster
  climate_component.gd      Klima am Guardian (Kind "Climate"): Temperatur aus Region/Tageszeit/Wetter,
                            Hitze-Stufen (HP), Kaelte-Stufen (movement_factor -> Lauf-Tempo + Winde)
  guardian_progress.gd      Besitz/Fortschritt (Material, Rucksack, Truhe, Ausruestung, Upgrades); Daten:
                            Material-Kategorien, Kraut-Wirkungen, Alchemie-Rezepte, Waffen-Pfade (Tempo/Wucht)
  organic_transition_tunnel.gd  Tunnel: CSG-Roehre + Felsvorspruenge (extends SeamlessLoadingGate)
  world/                    SeamlessLoadingGate (async Laden/Entladen, Exit-Marker, Sperren als Felssturz an beiden
                            Eingaengen, Einbahn-Geroell (von innen weggestossen -> beidseitig offen), Torrahmen,
                            Ziel erst grob, Details ab detail_fraction), RockPassTransition (Varianten per
                            Szene, hohe Waende + unsichtbare Decke), SlopedCaveShortcut,
                            WhiteboxSector (Grundriss je layout: Saeulen, Kirchenschiff, Vorhof, Friedhof,
                            Wald, Kueste mit Felstor, Wrackbucht (Schiffswrack), Fluss mit Wasserfall,
                            Felsspirale, Hand, Dach; Wasser (Wellen, Schaum, Stroemung), Kathedralen-Silhouette ohne
                            Nebel, Felsbogen mit Hand in Weltachsen, Fassade hinter dem Vorhof,
                            Fenster/Fensterrose/Lichtkegel im Kirchenschiff, Spiralgrat-Bogen, Hand greift den Kern;
                            Grob-Stufe "Geometry" + Detail-Stufe "Detail", Weltgrenze:
                            hohe Randwaende, Torsturz, Decke auf BOUNDARY_LAYER, Ausbuchtungen),
                            WorldMapData/WorldSectorData (LOOP_THEMES, SPOT_TAGS)/SectorLink (Graph-Daten,
                            Freischalt-Bedingungen), WorldMapManager (Uebergaenge setzen/freigeben, Sperren +
                            refresh_unlocks, Absturz-Rettung, Lager, Schnellreise, Loot, Vorladen bis 2 Schritte),
                            LootPickup (Material draussen; drop: Beute faellt zu Boden), HarvestNode (Erntestelle:
                            Kraut/Erz/Kristall, [F] + Messer -> Ernte-Hocke), DayNightCycle (Uhr, Phasen, Wetter, Monster-Faktoren)
  homebase/                 HomebaseOutpost, sanctuary_ruins.gd (Gebaeude des HQ als ein Body +
                            MultiMesh), InteractionStation (F/ESC, Ruine bis `requires` ausgebaut)
                            + StationWindow, SpiritAltar, EquipmentStash, ForgeStation, MerchantStation,
                            QuestBoard, GardenStation; Welt-Zustand: QuestLog (Auftraege + Ausbau), Garden
  spirits/                  SpiritData (Resource, 3 Zirkel, Faehigkeiten-Pool), SpiritAbility (Resource),
                            SpiritLibrary, SpiritRosterComponent (3er-Roster, Feld 1/2/3, Waffen-Sockel Q/E,
                            Saeulen-Vorteil, 3 Faehigkeiten-Slots je Spirit), SpiritEntity (Feld-Spirit-KI:
                            Faehigkeiten-Rotation, Heil-Schwelle, Befehlsrat auf C)
  ui/                       MinimalHUD + Widgets (HookIndicator, SpiritSlot),
                            DamageNumberManager (Treffer -> Zahl an der Trefferstelle),
                            HealthBar3D (Lebensbalken ueber Gegnern, Billboard-Shader + Nachlauf),
                            MiniMap (Welt-Graph: Ausschnitt um den Sektor oder ganze Karte),
                            StoryHUD + DayClock (kompakte Uhr + Auftrag oben rechts, Abgabe-Hinweis gold,
                            Loot-Meldungen "+1 Stein (11)", Prolog-/Tod-Zeilen)
  prologue/                 Prologue (Portal-Schluessel, Ruine, Guardian-Geschirr, Statuen + Konfrontationen,
                            Lichtimpuls, Ausgang), SpiritStatue (leuchtet mit Geschirr, [F] aktivieren)
  ecosystem/                CreatureData + FaunaCatalog (Arten-Daten), Creature (neutrale Fauna + Rudel:
                            RANGED/WALL_CLING/DEFENSIVE, Bedraengen, Rudel-Alarm; Flieger: DIVE/AIR_RANGED,
                            Sturzflug, Luft-Beschuss, Konter, Grapple-Reaktion), MomentumShot (Fernkampf-
                            Projektil, nimmt Momentum), BigMonster (extends TrainingGiant: Alpha/Boss mit
                            Ruestungszonen, Ruf + Aura, Jagd, Schlag, Rueckzug/Ruhe), Ecosystem (Welt-Zustand:
                            Population, Besiedlung je Sektor, Boss-Freischaltung, Essenz, ruhende Monster)
  test_arena.gd             Geschlossene Greybox-Hoehle (MultiMesh je Form, ein StaticBody3D),
                            Stalagmiten/Stalaktiten/Mega-Saeulen, 3 Elementar-Riesen
                            (Feuer 1.0x, Wasser 1.4x, Erde 2.0x)
  training_dummy.gd         Trainings-Ziel
  training_giant.gd         Test-Gegner mit LockPoints, size_scale, Element (Saeule + Glow), Ruestung
data/spirits/               Die 9 Basis-Spirits (.tres) mit Faehigkeiten-Pools
data/world/                 cathedral_world.tres (Welt-Graph der Kathedralen-Karte), hardcore_contrast_map.tres (Platzhalter)
data/ecosystem/             fauna_catalog.tres (neutrale Fauna, 9 Rudel, 4 Flieger inkl. Riesenlibelle, Alphas, 9 Spirit-Hauptbosse)
assets/models/guardian.glb  Guardian: Low-Poly-Humanoid mit Skelett (SkeletonProfileHumanoid-Namen), Blender-tauglich
assets/shaders              health_bar, world_stone (Welt-Stein aller Greybox-Geometrie), slash_arc (Slash-Bogen), speed_lines (Bildschirm-Speedlines),
                            spirit_aura (Fresnel-Geister-Schleier der Feld-Spirits), water (Wellen, Ufer-Schaum,
                            Wasserlinie, Stroemung, Wasserfall)
assets/audio/               Effekt-Sounds (Haken, Slash, Treffer, Landung, Fahrtwind-Schleife)
tools/build_guardian_model.gd  Erzeugt guardian.glb (godot --headless --path . --script res://tools/build_guardian_model.gd)
tools/build_sfx.gd          Synthetisiert assets/audio/*.wav (gleicher Aufruf)
tests/movement_smoke_test.gd  Headless-Smoke-Test (Exit-Code 0 = ok)
tests/spirit_system_test.gd   Spirit-System + Minimal-HUD (Exit-Code 0 = ok)
tests/spirit_entity_test.gd   Feld-Spirit-KI: Follow, Bodyguard, Hard-Lock-Befehl (Exit-Code 0 = ok)
tests/homebase_test.gd        Homebase: Stationen, Interaktion, Altar-Kombinationen, SafeZone
tests/tunnel_test.gd          Tunnel: Geometrie, asynchrones Laden/Entladen in beide Richtungen
tests/world_map_test.gd       Kathedralen-Graph + Grundrisse + Details (Kathedrale, Felsbogen, Kueste, Fluss), Sperren, Lager/Schnellreise, Streaming-Kette, Vorladen
tests/transition_test.gd      Alle Verbindungen beidseitig passierbar, Umkehr, Pass-Varianten, langer Weg
tests/minimap_test.gd         Minimap: Kartenlayout, Fokus/Ausschnitt, Spieler-Punkt, Vollkarte (M)
tests/base_progress_test.gd   Basis-Aufbau: Prolog, Ruinen, Auftraege, Truhen-Zugriff, Schmied-Stufen, Schnellreise
tests/garden_test.gd          Garten: 2-Auftraege-Takt, Aussenwelt-Zeit, Dung, Stadien, Gaertner
tests/day_night_test.gd       Tag-/Nacht-Zyklus, Wetter, Monster-Faktoren, HUD-Uhr
tests/spirit_circles_test.gd  9 Spirits/3 Zirkel, Pools, 3 Slots, Rotation, Heil-Schwelle
tests/squad_command_test.gd   Befehlsrat: Unterstuetzen (Lock/Grapple/Messer), Adds, Defensiv, Frei
tests/status_climate_test.gd  Status-Zustaende, Combos, Visuals, Hitze-/Kaelte-Stufen, Konter
tests/fauna_test.gd           Fauna-Katalog, neutrale Tiere, Rudel-Profile, Rudel-Alarm, Alpha-Jagd
tests/big_monster_test.gd     Ruestungszonen/Armor-Break/Essenz, Ruf + Aura, Add-Limit, Unterbrechen, Schlag, Rueckzug
tests/ecosystem_test.gd       9 Bosse + Story-Freischaltung, Population, Besiedlung, monster_only-Rueckzug
tests/world_bounds_test.gd    Gebiets-Themen, aeussere Nischen, Arena-Ausbuchtungen, Freischaltung,
                            Pass-Formen, Strahl-Sonden (lueckenlose Weltgrenze), Decke, Absturz-Rettung
tests/prologue_test.gd        Prolog in main.tscn: Schluessel -> Ruine -> Geschirr -> 3 Statuen -> Ausgang
tests/flying_enemy_test.gd    Flieger: Luft-Position, Luft-Schuss, Sturzflug, Absturz/Konter, Grapple-Reaktion
tests/health_bar_test.gd      Lebensbalken: Abzug pro Treffer, Ruestung, neutrale Tiere, Nachlauf-Segment
tests/guardian_feel_test.gd   Modell/Skelett, Animation, Hakenflug, Auto-Schlag + Durchschnitt, Crit, FX, HUD/Uebersicht
tests/harvest_loot_test.gd    Loot-Meldungen (Stapeln, Ausblenden), Abgabe-Hinweis, Item-Daten, Waffen-Pfade, Ernte
tools/, start_game.bat      Windows-Start (Editor; "play" = Spiel aus dem Projekt) + UID-Konflikt-Fix
start_game_exe.bat          Spiel direkt als EXE: Pull, bei neuem Commit tools/build_exe.bat
                            (Export-Preset "Windows Desktop" in export_presets.cfg -> builds/windows/, nicht im Repo)
docs/WORKFLOW.md, docs/PATCHNOTES.md
```

## Code-Prinzip: minimal und klar (strikt)
- **Kein Over-Engineering.** Nur bauen, was das aktuelle Feature braucht. Keine Vorrats-Features,
  keine "fuer spaeter"-Hooks, keine Konfigurationsschichten ohne konkreten Bedarf.
- **Keine unnoetigen Abstraktionen.** Keine Manager-, Factory-, Basis- oder Wrapper-Klassen,
  keine Interfaces/Vererbungsketten fuer einen einzigen Anwendungsfall. Eine neue Klasse nur,
  wenn sie eigenen Zustand mit klarer Verantwortung kapselt (z. B. `GrappleHook`).
- **Engine zuerst.** Bestehende Godot-Funktionen und -Nodes nutzen statt nachzubauen
  (Raycasts/Shape-Queries, `move_and_slide`, Signale, Gruppen, `Tween`, `MultiMeshInstance3D`,
  `Vector3`-Methoden wie `slide`, `project`, `lerp`, `move_toward` …).
- **Bestehenden Code wiederverwenden.** Vor neuem Code pruefen, ob es die Funktion im Projekt
  schon gibt; vorhandene Konventionen (`take_hit(damage, dir, source)`, Gruppen `lock_target`,
  `damageable`) einhalten.
- **Kurze, lesbare Funktionen.** Eine Funktion = eine Aufgabe, Richtwert unter ~30 Zeilen.
  Sprechende Namen, flache Verschachtelung (Early Return), statische Typen (`:=`, `-> void`).
- **Tuning-Werte als `@export` oder `const`** oben im Skript, keine Magic Numbers im Code.
- **Kommentare kurz, auf Deutsch**, erklaeren das *Warum*. Doc-Kommentar (`##`) oben in jedem Skript.
- **Kleine Diffs.** Nur aendern, was die Aufgabe verlangt; kein ungefragtes Refactoring.
- Performance-Regeln aus `docs/WORKFLOW.md` beachten (MultiMesh, ein StaticBody3D pro Cluster,
  Bewegung in `_physics_process`, Visuals in `_process`).

## Vor jedem Commit
1. `godot --headless --path . --import` und erzeugte `.uid`-Dateien mitcommitten.
2. Alle Suites in `tests/` muessen Exit-Code 0 liefern:
   `godot --headless --path . --script res://tests/<suite>.gd` fuer movement_smoke_test,
   spirit_system_test, spirit_entity_test, homebase_test, tunnel_test, world_map_test, transition_test,
   minimap_test, base_progress_test, garden_test, day_night_test, spirit_circles_test,
   squad_command_test, status_climate_test, fauna_test, big_monster_test, ecosystem_test, world_bounds_test,
   prologue_test, flying_enemy_test, health_bar_test, guardian_feel_test, harvest_loot_test.
3. Eintrag in `docs/PATCHNOTES.md` (neueste oben).
4. Nur auf `Robin-Branch` committen und pushen; `main` nur nach Robins Freigabe.
