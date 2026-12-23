# CLAUDE.md – Spirit Drive

Godot 4.7 (Forward+, Jolt Physics, Physics-Interpolation aktiv), GDScript.
High-Speed-Action mit Grapple-Movement und Spirit-System.
Ablauf, Branches, Release und Checks: [docs/WORKFLOW.md](docs/WORKFLOW.md) – gilt verbindlich.

## Projektstruktur
```
scenes/main.tscn            Hauptszene (F5): world.tscn mit aktivem Prolog (Areas/Prologue.start_active)
scenes/world.tscn           Welt: Peninsula (statische Landzunge), Guardian (Start im Vorhof), HUDs, Licht,
                            Areas (Zonen-Inhalt + Prolog inaktiv), WorldMap (Zonen-Streamer),
                            Map (MiniMap unten rechts + FullMap-Overlay auf M), QuestLog, Garden,
                            DayNightCycle, StoryHUD (Uhr + Auftrag + Prolog), Ecosystem
scenes/test_arena.tscn      Hoehlen-Arena (nur in training_cave.tscn)
scenes/training_cave.tscn   Testszene: world.tscn ohne Landzunge/Streamer, mit Hoehlen-Arena (Bewegung/Kampf-Tests)
scenes/homebase_outpost.tscn  Camp-Prefab der Aussenlager: SafeZone, Zimmer (Truhe + Ausruestungsstand), Schrein (Altar),
                            Schmied, Haendler, Garten (Gaertner), Auftragstafel
scenes/homebase_sanctuary.tscn  HQ (Camp der Zuflucht) = zerstoertes Expeditionslager der Vorfahren: ganzer Platz =
                            SafeZone, je Station ein Areal (Expeditionshaus, Fundstelle/Schrein, Feldschmiede,
                            Lagerzelt, Versuchsbeet), Seilmasten (Tor-Portale), Verteidigung je Ausbaustufe
scenes/props/               Einzelne Props/Gegner-Szenen (training_dummy.tscn, brazier_fire.tscn = Feuer + Licht)
scenes/spirits/spirit_entity.tscn  Feld-Spirit (Geist: durchsichtiger Leib + Schweif, Aura-Shader, Funken, Licht; Hitbox)
scenes/ui/minimal_hud.tscn  Minimal-HUD (Haken-Klammern am Fadenkreuz, Tempo + HP unten Mitte, Spirit-Slots,
                            Uebersicht auf Tab/+: Tastenbelegung + Status + Live-Werte)
scenes/ui/damage_number.tscn  Eine Floating Damage Number (Label + Pop-Tween)
scenes/areas/prologue.tscn  Prolog-Areal (eigener ummauerter Hof abseits der Landzunge)
scripts/
  guardian_controller.gd    Spieler: Movement, Wall-Run, Slam (Strg/B), Ausklinken mit Schwung (Perfekt-Loslassen = Kick),
                            Windstoss (Shift in der Luft, 2 Ladungen), verlustfreies Pendel, Seilphysik, Kamera (Wackeln/FOV-Kick/Schraeglage),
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
  world/                    Peninsula (statische Landzunge + ganze Insel: gebackene Hoehenkarte (RF Hoehe) + Masken
                            (RG8: nass, Wueste) in 8x8 Kacheln mit 2 LOD-Gittern, HeightMapShape3D, Plateau (Zuflucht mit
                            Graben), Hals, Festland mit Kathedral-Bauplatz am Wandfuss,
                            Steilkueste mit Rinnen/Zacken + Felsbrocken, Osthang, maeandernder Fluss in flacher Mulde,
                            Becken + Wasserfall-Baender, Graben ums HQ, Rechteck MAP ueber die ganze Insel (verdeckte Rampe
                            im Fels), Meer, Decke; height_at/ground_point),
                            Island (die runde Insel ~4x4 km um das Massiv: Tiefland mit Biom-Sektoren – Prielsumpf,
                            Glutduenen + Tafelberge, Seenplatte (Kessel), Mammutwald, Kratersteppe, Wurzelschluchten –,
                            Buchten neben der Landzunge, drei Fluesse vom Massiv mit Wasserfall ueber den Rand,
                            Bauplatz des Suedlagers; Formen zum Backen + Wasser-Optik),
                            Highland (Massiv in der Mitte der Insel: Hochplateau hinter der Steilwand mit Buchten/Spornen
                            am steil abfallenden Rand, spitzer Schneegipfel (Schnee per snow_peak im terrain-Shader),
                            Schmelzbach -> Hochsee -> Quellfluss -> Quellfall, Narben der schwebenden Felsen in der
                            Gipfelflanke; Formen zum Backen + Wasser-Optik),
                            WardenRing (29 Waechter-Statuen, 200 m hoch, auf einem Kreis r 2180 m im tiefen Wasser um die
                            Insel, Arme ausgebreitet = Haken-Ziele, Tor an der Landzunge, violette Runen auf Brust/Ruecken (Bloom);
                            MultiMesh + ein Body),
                            SkyIsland (Himmelsinsel ~560x420 m auf 1350 m ueber dem Gipfel mit Felskegel + Zacken,
                            schwebende Felsen in Gruppen spiralig um den Gipfel + Schweif hinauf, Wasserfall am Nordrand,
                            der sich im Wind aufloest (Nebel-Partikel); Narben-Tiefe fuer Highland; Zone "sky" = 2. Basis mit Lager;
                            Himmelsbasis-Optik: begruente Platte, Plattenplatz, Steinkreis mit Stuerzen, Feuerschalen,
                            Quellbecken + Rinne zum Wasserfall),
                            MammothGrove (Mammutwald im Tiefland westlich des Massivs: ~390 Riesenbaeume so hoch wie die Kathedrale als geschlossener Wald
                            ueber den ganzen Biom-Sektor (Kratersteppe bis Suedlager, verwackeltes Raster),
                            4-5 Aeste mit Laubballen, Haken-Bahn ohne Einzelgaenger; MultiMesh je Form + ein Body),
                            Cathedral (gotische Ruine in der Felsnische der Steilwand, Portal nach Norden: Buendelpfeiler,
                            Spitzboegen aus Kreisboegen,
                            Triforium, Obergaden mit Masswerk, Kreuzrippen, Strebewerk mit Fialen, Querhaus, Chorhaupt,
                            Fassade mit Portal/Koenigsgalerie/Rose, Tuerme mit Helm; eingestuerzter Abschnitt = nur
                            Pfeiler, verbrannte Joche, gebrochene Tuerme; Masswerk nur Optik),
                            Mountain (Steilwand des Hochlands als U um das Festland: Dichtefeld aus Wandlinie +
                            Felsrand + Koerpern, Nische fuer die Kathedrale, Felsstirn mit Zapfen ueber dem Dach,
                            2 Seitenfenster, Felsband als Rampe hinauf, Simse an den Seitenwaenden (Haken-Route,
                            Kristalladern), flacher Felsrand mit Horst (sinkt dahinter unters Hochland), Grenzgebirge
                            an den Seitenarmen (fallen aussen und am Nordende zum Tiefland ab), Klammen fuer zwei Wasserfaelle;
                            offline per Surface Nets gebacken, Trimesh-Kollision, solid(), floor_at(x, z, ground)),
                            OrganicMesh (Roehren/Brocken, facettiert, merged = mehrere Formen als ein Mesh, Surface Nets), BoxCluster (Quader-Cluster als ein
                            Body: Prolog-Hof, Expeditionslager), ZoneProps (Baeume/Nadelbaeume (Alpha-Scissor-Nadeln)/Felsen/Saeulenstuempfe/Sandsteinnadeln je Zone
                            als MultiMesh + ein Body), WorldMapData/WorldSectorData (Zonen: Anker, Radius,
                            floor_height = schwebende Zone, Rueckzugsplaetze, Bann; LOOP_THEMES inkl. Glutduenen = Wueste, SPOT_TAGS)/SectorLink (Uebergangs-Art: Grat, Hang,
                            Bresche, Ufer, Klippe, Felsrippe), WorldMapManager (Zonen-Streamer: Voronoi-Zonen mit
                            Hysterese, aktuelle Zone + Nachbarn aktiv, 1 Aufbau/Frame, Lager-Szenen vorladen,
                            Bann (Nebelwand + Rueckstoss), Rettung aus Meer/Tiefe, Tiere auf dem Boden halten,
                            Lager, Schnellreise, Loot), LootPickup (Material draussen; drop: Beute faellt zu Boden),
                            HarvestNode (Erntestelle: Kraut/Erz/Kristall, [F] + Messer -> Ernte-Hocke),
                            DayNightCycle (Uhr, Phasen, Wetter, Himmel/Nebel/Mond-Ambient, Monster-Faktoren)
  homebase/                 HomebaseOutpost, sanctuary_ruins.gd (Expeditionslager des HQ als ein Body +
                            MultiMesh: Holzhaeuser, Zelte, Kisten, Seilmasten), camp_defense.gd (Truemmer ->
                            Palisade -> Graben-Reiter -> Steinmauer je QuestLog "defense"), InteractionStation (F/ESC, Ruine bis `requires` ausgebaut)
                            + StationWindow, SpiritAltar, EquipmentStash, ForgeStation, MerchantStation,
                            QuestBoard, GardenStation; Welt-Zustand: QuestLog (Auftraege + Ausbau), Garden
  spirits/                  SpiritData (Resource, 3 Zirkel, Faehigkeiten-Pool), SpiritAbility (Resource),
                            SpiritLibrary, SpiritRosterComponent (3er-Roster, Feld 1/2/3, Waffen-Sockel Q/E,
                            Saeulen-Vorteil, 3 Faehigkeiten-Slots je Spirit), SpiritEntity (Feld-Spirit-KI:
                            Faehigkeiten-Rotation, Heil-Schwelle, Befehlsrat auf C)
  ui/                       MinimalHUD + Widgets (HookIndicator, SpiritSlot),
                            DamageNumberManager (Treffer -> Zahl an der Trefferstelle),
                            HealthBar3D (Lebensbalken ueber Gegnern, Billboard-Shader + Nachlauf),
                            MiniMap (Zonen-Karte: Ausschnitt um die Zone oder ganze Landzunge),
                            StoryHUD + DayClock (kompakte Uhr + Auftrag oben rechts, Abgabe-Hinweis gold,
                            Loot-Meldungen "+1 Stein (11)", Prolog-/Tod-Zeilen)
  prologue/                 Prologue (Portal-Schluessel, Ruine, Guardian-Geschirr, Statuen + Konfrontationen,
                            Lichtimpuls, Ausgang), SpiritStatue (leuchtet mit Geschirr, [F] aktivieren)
  ecosystem/                CreatureData + FaunaCatalog (Arten-Daten), Creature (neutrale Fauna + Rudel:
                            RANGED/WALL_CLING/DEFENSIVE, Bedraengen, Rudel-Alarm; Flieger: DIVE/AIR_RANGED,
                            Sturzflug, Luft-Beschuss, Konter, Grapple-Reaktion), CreatureRig (Tier-Koerper aus
                            facettierten Brocken + prozedurale Animation: Beine/Kopf/Fluegel), MomentumShot (Fernkampf-
                            Projektil, nimmt Momentum), BigMonster (extends TrainingGiant: Alpha/Boss mit
                            Ruestungszonen, Ruf + Aura, Jagd, Schlag, Rueckzug/Ruhe), GiantRig (Riesen-Animation:
                            Gang, Ausholen/Schlag, Schrei/In-sich-Gehen, Ruhe; Hitboxen bleiben), Ecosystem (Welt-Zustand:
                            Population, Besiedlung je Zone, Boss-Freischaltung, Essenz, ruhende Monster)
  test_arena.gd             Geschlossene Greybox-Hoehle (MultiMesh je Form, ein StaticBody3D),
                            Stalagmiten/Stalaktiten/Mega-Saeulen, 3 Elementar-Riesen
                            (Feuer 1.0x, Wasser 1.4x, Erde 2.0x)
  training_dummy.gd         Trainings-Ziel
  training_giant.gd         Test-Gegner mit LockPoints, size_scale, Element (Saeule + Glow), Ruestung
data/spirits/               Die 9 Basis-Spirits (.tres) mit Faehigkeiten-Pools
data/world/                 cathedral_world.tres (25 Zonen: Landzunge, Festland, Massiv, Tiefland der Insel, Himmelsinsel + Uebergaenge), hardcore_contrast_map.tres (Platzhalter)
data/ecosystem/             fauna_catalog.tres (neutrale Fauna, 9 Rudel, 4 Flieger inkl. Riesenlibelle, Alphas, 9 Spirit-Hauptbosse)
assets/models/guardian.glb  Guardian: Low-Poly-Humanoid mit Skelett (SkeletonProfileHumanoid-Namen), Blender-tauglich
assets/world/peninsula_height.res  Gebackene Hoehenkarte der Landzunge (tools/build_peninsula.gd)
assets/world/mountain_mesh.res     Gebackenes Steilwand-Mesh (tools/build_mountain.gd)
assets/shaders              health_bar, world_stone (Stein von Kathedrale, Fels, Ruinen; Farbvariation je Block + Patina), terrain (Gelaende:
                            Gras/Fels/Sand/Steppe/Wueste per Hoehenkarte, Schnee am Gipfel, Fels triplanar, Bump-Relief, nasse Flussufer, Moos auf Felsbaendern, Makro-Farbvariation), slash_arc (Slash-Bogen), speed_lines (Bildschirm-Speedlines),
                            spirit_aura (Fresnel-Geister-Schleier der Feld-Spirits), water (Wellen, Ufer-Schaum,
                            Wasserlinie in Flecken, Stroemung, Wasserfall, weiche Fluss-Raender, fade_end = Ausblenden am Ende, Tiefen-Verlauf tuerkis -> dunkel), sky (Himmel: Verlauf,
                            Sonnen-/Mondscheibe mit Hof, Wolkendecke je Wetter, Gottstrahlen in Wolkenluecken; Farben setzt DayNightCycle)
assets/audio/               Effekt-Sounds (Haken, Slash, Treffer, Landung, Fahrtwind-Schleife)
tools/build_guardian_model.gd  Erzeugt guardian.glb (godot --headless --path . --script res://tools/build_guardian_model.gd)
tools/build_sfx.gd          Synthetisiert assets/audio/*.wav (gleicher Aufruf)
tools/build_peninsula.gd    Backt die Hoehenkarte der Landzunge (nach jeder Aenderung an Peninsula-Formen/FLATS)
tools/build_mountain.gd     Backt das Steilwand-Mesh (nach jeder Aenderung an Mountain-Konstanten)
tests/movement_smoke_test.gd  Headless-Smoke-Test (Exit-Code 0 = ok)
tests/spirit_system_test.gd   Spirit-System + Minimal-HUD (Exit-Code 0 = ok)
tests/spirit_entity_test.gd   Feld-Spirit-KI: Follow, Bodyguard, Hard-Lock-Befehl (Exit-Code 0 = ok)
tests/homebase_test.gd        Homebase: Stationen, Interaktion, Altar-Kombinationen, SafeZone
tests/world_test.gd           Landzunge: Kathedrale + Steilwand genau einmal fest, verankert, Portal nach Norden,
                            Hochland (Flaeche, Schneegipfel, Hochsee + Baeche), Tiefland (Mammutwald, Duenen, Fluesse
                            mit Faellen, Seen), Wasserfaelle, Waechter-Ring (Kreis, Wasser, Hand-Abstand, Tor),
                            schwebende Felsen (Gruppen, Luecken, Schritt) + Narben, Himmelsinsel (Schweif, traegt, Wasserfall,
                            Himmelsbasis: Zone nur auf ihrer Hoehe, Lager, Streupunkte auf der Platte, Steinkreis + Quellbecken),
                            Felsnische/Zapfen/Tunnel, Aufstieg ueber das Felsband, ebenes Hochland, Horst, Kartenrand,
                            Simse + Kristalladern, kein Fels in
                            Spawns/Fusswegen, keine Kasten-Raeume,
                            Zonen-Graph, begehbare Uebergaenge, Sichtlinien, Zonenwechsel <= 200 ms, Hysterese,
                            Bann, Rettung, Tiere auf dem Boden
tests/minimap_test.gd         Minimap: Kartenlayout, Fokus/Ausschnitt, Spieler-Punkt, Vollkarte (M)
tests/base_progress_test.gd   Basis-Aufbau: Prolog, Ruinen, Verteidigung/Seilmasten, Auftraege, Truhen-Zugriff, Schmied-Stufen, Schnellreise
tests/garden_test.gd          Garten: 2-Auftraege-Takt, Aussenwelt-Zeit, Dung, Stadien, Gaertner
tests/day_night_test.gd       Tag-/Nacht-Zyklus, Wetter, Monster-Faktoren, HUD-Uhr
tests/spirit_circles_test.gd  9 Spirits/3 Zirkel, Pools, 3 Slots, Rotation, Heil-Schwelle
tests/squad_command_test.gd   Befehlsrat: Unterstuetzen (Lock/Grapple/Messer), Adds, Defensiv, Frei
tests/status_climate_test.gd  Status-Zustaende, Combos, Visuals, Hitze-/Kaelte-Stufen, Konter
tests/fauna_test.gd           Fauna-Katalog, neutrale Tiere, Rudel-Profile, Rudel-Alarm, Alpha-Jagd
tests/big_monster_test.gd     Ruestungszonen/Armor-Break/Essenz, Ruf + Aura, Add-Limit, Unterbrechen, Schlag, Rueckzug
tests/ecosystem_test.gd       9 Bosse + Story-Freischaltung, Population, Besiedlung, Rueckzug/Territoriumswechsel
tests/prologue_test.gd        Prolog in main.tscn: Schluessel -> Ruine -> Geschirr -> 3 Statuen -> Ausgang
tests/flying_enemy_test.gd    Flieger: Luft-Position, Luft-Schuss, Sturzflug, Absturz/Konter, Grapple-Reaktion
tests/health_bar_test.gd      Lebensbalken: Abzug pro Treffer, Ruestung, neutrale Tiere, Nachlauf-Segment
tests/guardian_feel_test.gd   Modell/Skelett, Animation, Pendel/Perfekt-Loslassen/Windstoss, Hakenflug, Auto-Schlag + Durchschnitt, Crit, FX, HUD/Uebersicht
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
   spirit_system_test, spirit_entity_test, homebase_test, world_test,
   minimap_test, base_progress_test, garden_test, day_night_test, spirit_circles_test,
   squad_command_test, status_climate_test, fauna_test, big_monster_test, ecosystem_test,
   prologue_test, flying_enemy_test, health_bar_test, guardian_feel_test, harvest_loot_test.
3. Eintrag in `docs/PATCHNOTES.md` (neueste oben).
4. Nur auf `Robin-Branch` committen und pushen; `main` nur nach Robins Freigabe.
