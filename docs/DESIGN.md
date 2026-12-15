# Design – Spirit Drive (Vertical Slice)

Ernstes, mysterioeses Dark-Fantasy-Setting im Stylized-Look: alte Gothic-Ruinen, Kathedralen,
post-apokalyptischer Verfall – mit Natur-/Wasser-Kontrast in derselben Map.
Kein Kinder-Cartoon, kein Fotorealismus.

## 5 Style-Regeln
1. **Gedaempfte Welt, starke Akzente.** Stein, Schatten, Nebel, Verfall. Farbe nur fuer Spirits
   (theme_color), Ankerpunkte, Loot (Erz-Kristalle blau) und Gefahren (rote Augen/Telegraph).
2. **Silhouette vor Mikro-Detail.** Im High-Speed-Flug muss jede Form sofort lesbar sein
   (Turm intakt vs. gebrochen, Stacheln = feindlich, Fluegel = Flieger).
3. **Atmosphaere durch Licht & Raum.** Nebel, Lichtschaechte, Kontraste, Rim-Light statt Material-Ueberladung.
4. **Lesbarkeit schlaegt "cooles Chaos".**
5. **Stimmungswechsel ueber Kontrast** (Licht, Farbtemperatur, Nebel), nie ueber Stilbruch:
   warm = Kathedrale / hinauf, kalt-gruen = Sumpf / hinab.

Umsetzung heute (Greybox): `world.tscn` – dunkler, entsaettigter Himmel, kuehle schwache Sonne, Distanz-
Nebel + volumetrischer Nebel (nur ueber FogVolumes). `CathedralReach`: Feuerschalen (warm) am Aufgang und
Portal, Lichtschaechte (Spots) durch fehlende Balken, kalte Lichter + Bodennebel im Sumpf.

## Welt-Layout: Kathedralen-Areal (`scenes/areas/cathedral_reach.tscn`)
Hinter dem zweiten Tor (+Z) der Homebase. Draufsicht (oben = weg von der Homebase):

```
            Rueckwand
   +-----------------------------------------+
   |  SUMPF (-25 m)   |          .-~~ Bergbogen (rechts)
   |  Alpha-Arena     |  Apsis  /     Gipfel 61-72 m
   |~~ SCHLEUSE ~~~~~~|  [KATH] <====== Felsvorsprung ("Hand")
   |  tote Baeume     |  [EDRA]  |    Pilgerpfad steigt innen
   |   (@) Wendel     |  Vorhof  |    an der Sichel auf
   |   Felsnadel      |   (12 m) /
   |  Geroell-Tunnel  |  Aufgang \__
   |                  |   links     Tal (0 m), Moosgrazer
   +-------------- Geroell-Pass --------------+
                        Homebase
```

- **Erhoehte zentrale Kathedrale** (Plateau 12 m): weiter Vorhof mit 5–8 m Einfassungsmauern (Luecken,
  Einstuerze), Fassade mit Portal, linker Turm intakt (40 m), rechter Turm gebrochen, Schiff mit
  Saeulenreihen und Querbalken (Grapple-Anker), zwei fehlende Balken = Lichtschaechte, Strebebogen, Apsis.
- **Rechts – Bergbogen:** Sichel aus Fels, Pilgerpfad an der Innenseite bis 61 m, endet am
  **Felsvorsprung**, der mit dicker Wurzel im Gestein steckt und wie eine schuetzende Hand bis ueber das
  Schiff ragt. Hinab nur per Sprung/Schwung (Einbahn), Ziele Dach-Balken und Vorhof – kein Verlaufen,
  der Pfad bleibt der Rueckweg.
- **Links – Wendel-Abstieg:** Bruecke vom Talrand zur Felsnadel, 1,25 Umdrehungen hinab in den Sumpf
  (-25 m). Alternative: Schutthang mit **Geroell-Tunnel** (zwei Brocken + Deckstein).
- **Sumpf:** watbares Wasser, tote Baeume mit Aesten (Anker), Wurzelboegen, **Schleuse** quer durchs
  Becken (Tor mit halb offenem Fallgatter) – dahinter die Alpha-Arena.
- **Orientierung:** hinauf = breit, hell, warm, Stein; hinab = schmal, gewunden, kalt, Nebel.

## Rollen & Konzepte (`data/creatures/*.tres`, `CreatureData.concept`)
| Rolle | Kreatur | Verhalten | Lesbarkeit |
|---|---|---|---|
| Passiv | **Moosgrazer** | Pflanzenfresser, streift, flieht | flach, breit, gruene Moos-Augen |
| Passiv | **Schleiermotte** | grosses Insekt, kreist um Tuerme/Sumpf (bewegliches Grapple-Ziel) | fahl leuchtende Fluegel |
| Klein | **Grabkralle** | Rudel in Vorhof/Schiff, Telegraph -> Biss | flach, Stacheln, rote Augen |
| Klein | **Sumpfstecher** | Flieger, Sturzangriff im Nebel | orange Stachel-Glut |
| Alpha | **Moorschlund** (Wasser, Rang 2) | 2x Hieb nach vorn, dann Schockwelle am Boden | Glow wird vor jedem Angriff rot |

- **Spirits:** geisterhaft/mystisch, duerfen freundlich wirken; tragen als einzige kraeftige
  Eigenfarbe (`theme_color`). Abgesplitterte Gegenstuecke liegen als pulsierende Kristalle in der Welt.
- **Monster:** verzerrt/bedrohlich, aber gleiche Materialitaet (Stein, Chitin, Moos) – Gefahr wird ueber
  Rot/Orange-Akzente und Telegraph gelesen.
- **Guardian:** Jaeger zwischen beiden Welten – kuehles Blau mit goldenem Visier (heute Greybox-Kapsel),
  Rang = Vertrauen der Spirits.

## Core Loop
1. Start: Starter-Jagdmesser / Starter-Haken / Starter-Leder-Set (Rang 1).
2. Alpha (Rang 2) nimmt mit Rang-1-Waffe nur 12 % Schaden (`GuardianProgress.TIER_PENALTY`) – direkter
   Kampf lohnt nicht.
3. Kleine Monster jagen (Krallen, Chitin), Erz-Adern anschlagen (Daemmererz), Quests am Board.
4. Schmied -> Fertigung: **Daemmererz-Klinge** (Rang 2, x1.4) bzw. **Krallenknochen-Set** (35 % Schutz).
5. Alpha jagen -> Alpha-Essenz, viel Spirit-Essenz, Quest-Abgabe -> **Guardian-Rang 2**.

## Spirit-Wachstum
- Essenz (jeder Kill gibt allen Roster-Spirits Essenz, Alphas viel) -> XP -> Level (XP_BASE * Level).
- Deckel: `guardian_rank * LEVELS_PER_RANK`. Am Deckel bleibt hoechstens **ein** Level vorgemerkt; beim
  Rang-Aufstieg zieht der Spirit genau dieses eine Level nach – nie ein Sprung ueber viele Level.
- Level -> +6 % Spirit-Schaden je Level (Waffen-Sockel und Feld-Spirit).
- **Split-Fusion:** Splitter-Kristall brechen (Feuer-Splitter auf dem Felsvorsprung) -> am Spirit-Altar
  (Tab "Wachstum") ab Level 3 fusionieren -> Stufe ASPIRANT, x1.35 Schaden. Weitere Faehigkeiten haengen
  spaeter an `spirit_stage()`.

## Grapple-/Targeting-Feedback
Fadenkreuz-Symbol (`TargetIcon`): Struktur/Vorsprung = nichts, passiv = gruenes Blatt, feindlich = rote
Zacken-Raute. Passive Kreaturen sind normale Lock-Ziele (Combat-Grapple, Jagd, Schwung).
