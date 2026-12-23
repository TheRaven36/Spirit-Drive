# Patchnotes – Spirit Drive

Neueste Einträge immer oben.

## Unreleased

### 2026-12-23 – Mammutwald: ein riesiger, dichter Wald zum Durchhangeln
- **Dreimal so groß:** 388 statt 129 Riesenbäume (120–160 m). Der Wald zieht sich jetzt über den ganzen
  Westen der Insel, vom Steppenkrater bis zum Südlager, etwa 1,6 km von Nord nach Süd.
- **Dicht und geschlossen:** Die Bäume stehen auf einem verwackelten Raster statt zufällig verstreut.
  Oben schließt sich das Kronendach, unten steht ein Wald aus Säulen. Lichtungen gibt es nur noch
  vereinzelt und an den Zonen-Ankern (Mammutwald, Kratersteppe, Südlager).
- **Überall eine Haken-Bahn:** Jeder Baum hat einen Nachbarn in höchstens 61 m Abstand
  (Hakenreichweite 70 m), der Wald lässt sich also an jeder Stelle durchschwingen.
- Technik: Der Wald baut sich trotz dreifacher Größe in rund 80 ms auf, weil der Kollisionskörper
  erst gefüllt und dann eingehängt wird. Neue Prüfung in world_test: mindestens 300 Bäume über
  mindestens 1200 m.

## v0.12 – Release 2026-12-22

### 2026-12-22 – Zonen laden schneller, Zeit-Test stabil
- **HQ lädt rund 4-mal schneller** (21 ms → 4–6 ms pro Aufbau). Ursache war der Kollisionskörper des
  Expeditionslagers: Er wurde zuerst eingehängt und dann Box für Box gefüllt, wodurch die Physik
  jede der 237 Boxen einzeln verarbeitet hat. Jetzt wird er erst gefüllt und dann eingehängt.
  Das gilt für alle Box-Cluster (Lager, Kathedrale, Prolog).
- **world_test:** Die Zeitmessungen gelten jetzt als der beste von 3 Versuchen. Ein langsamer
  Zonenwechsel wird noch einmal gemessen, bevor er als Fehler zählt, denn Zeitmessungen ohne
  Bildschirm schwanken stark, wenn andere Prozesse laufen.

### 2026-12-22 – Nadelbäume
- **Neue Baumart:** schlanke Nadelbäume (bis gut 35 m) mit sechs übereinander gestuften Nadel-Kegeln.
  Die Ränder fransen aus und haben kleine Lücken (ausgeschnittene Nadeln), statt glatter Kegel.
- **Wo sie wachsen:**
  - Wurzelwald (als Mischwald)
  - Küstenhang unter der Zuflucht
  - Alte Warte
  - Himmelsinsel
- Am Stamm kann man sich festhaken, wie bei den Laubbäumen.
- Technik:
  - Neuer Zonen-Tag `conifer`.
  - Die Nadel-Textur wird einmal beim Start erzeugt, das Material wird von allen Zonen geteilt.
  - Je Form gibt es ein MultiMesh.
  - Der Windhorst bleibt ohne Nadelbäume, damit sein Aufbau im Zeitbudget bleibt.

### 2026-12-22 – Grafik nach Key-Art: klare Fernsicht, Gottstrahlen, Runen, tiefes Wasser
- **Klarere Fernsicht:** Bei klarem und bewölktem Wetter ist der Dunst deutlich schwächer. Ferne
  Berge nehmen die Himmelsfarbe an (Luftperspektive), statt grau zu verschwimmen. Gegen die Sonne
  leuchtet der Dunst leicht.
- **Gottstrahlen:** Bei Bewölkung fallen feine Lichtstrahlen durch die Wolkenlücken um die Sonne,
  fleckig und unregelmäßig. Figuren werden dabei nicht überstrahlt.
- **Engerer Bloom:** Leuchtendes glüht scharf statt großflächig zu verwischen.
- **Schatten in Spalten (Umgebungsverdeckung):** größerer Radius, dunkler in Spalten, an
  Statuen-Füßen und unter Überhängen.
- **Wächter-Runen:** Jeder Wächter trägt auf Brust und Rücken eine violett leuchtende
  Doppelwinkel-Rune. Sie ist vom Meer und von der Insel aus zu sehen.
- **Tiefes Wasser:** Das Meer ist im Flachen türkis und klar (Küstensaum, Buchten) und wird zur Tiefe
  hin dunkel.
- **Stein ohne Wiederholmuster:** Jeder Block im Mauerwerk ist leicht anders getönt. Dazu kommen
  großflächige warme und kühle Patina-Flecken, auch auf Fels und Naturstein.
- **Gelände:** Auf flacheren Felsbändern wächst Moos. Eine großflächige Farbvariation bricht
  gleichförmige Flächen über Kilometer auf.

### 2026-12-21 – Himmelsbasis bekommt ihr eigenes Aussehen
- **Die Platte der Himmelsinsel ist begrünt.** Die Felsblöcke darauf bleiben Stein.
- **Plattenplatz und Steinkreis:** Das Lager steht jetzt auf einem gepflasterten Platz (46 × 46 m).
  Darum stehen zwölf Pfeiler der Vorfahren:
  - teils mit Sturz wie ein Tor, teils abgebrochen, leicht schief;
  - alle dienen auch als Haken-Punkte.
- **Feuerschalen:** Vier Schalen im Kreis leuchten bei Nacht.
- **Quellbecken am Nordrand:** Ein gemauertes Becken mit offener Rinne bis an die Kante speist den
  Wasserfall, der jetzt sichtbar aus der Rinne stürzt.
- In Becken und Rinne wachsen keine Bäume. Die Streupunkte meiden Mauerwerk.

### 2026-12-21 – Himmelsbasis: die Himmelsinsel wird zur zweiten Basis
- **Die Himmelsinsel ist jetzt eine eigene Zone mit Lager** („Himmelsinsel“): Zimmer mit Truhe, Schrein,
  Schmied, Händler, Garten und Auftragstafel.
  - Sie wird beim ersten Betreten entdeckt und ist dann sofort baubar (400 Gold, Ausbau 800 Gold).
    Der Weg hinauf über die schwebenden Felsen ist die Prüfung.
  - Ist das Lager gebaut, ist es ein Schnellreise-Ziel.
- **Die Insel ist eine Basis:** keine Tiere, kein Sammelgut, angenehme 18 °C. Auf der Platte stehen
  Bäume und alte Ruinenreste.
- Wer über den Rand fällt, landet wieder in der Frostzinne darunter. Erreichbar ist die Insel nur per
  Haken von der Frostzinne aus.
- Technik:
  - Zonen können schweben (`floor_height`). Eine schwebende Zone gilt nur auf ihrer Höhe innerhalb
    ihres Radius und hat dort Vorrang. Darunter gelten die Boden-Zonen wie bisher.
  - Anker, Spawn und Streupunkte nutzen `zone_ground`.
  - Streupunkte auf schwebenden Zonen müssen Boden unter sich haben, damit nichts über den Rand gesetzt wird.

### 2026-12-21 – Wächter-Ring, schwebende Felsen und Himmelsinsel
- **29 Wächter stehen in einem perfekten Kreis um die Insel** (Radius 2180 m), alle im tiefen Wasser.
  Jede Statue ist 200 m hoch, 50 m davon unter Wasser, und hat die Arme mit offenen Händen ausgebreitet
  (Spannweite 200 m). Die Hände sind 112 m über dem Wasser und dienen als Haken-Ziele.
- **Die Lücke zwischen zwei Händen beträgt höchstens 255 m.** Ohne gutes Schwingen kommt man nicht
  hinüber; mit Perfekt-Loslassen und Windstoß schafft man es. An der Landzunge bleibt ein 767 m
  breites Tor offen, damit man dort ankommen kann. Auf diesen Positionen kann später eine
  Schutzkuppel aufgebaut werden.
- **Schwebende Felsen kreisen spiralig um den Gipfel:** 51 Brocken in 7 Gruppen. Zwischen den Gruppen
  liegen große Lücken, so dass man ein Viertel bis halb um den Gipfel herumschwingen muss. Dort, wo
  die Brocken herausgerissen wurden, hat die Gipfelflanke Narben.
- **Ein unregelmäßiger Schweif aus Felsen führt vom Gipfel hinauf zur Himmelsinsel.**
- **Die Himmelsinsel schwebt auf 1350 m über dem Gipfel** (etwa 560 × 420 m, die Decke liegt bei 1500 m).
  Sie hat einen flachen Rücken mit Felsblöcken und darunter einen zerklüfteten Felskegel mit
  hängenden Zacken. Sie wird die zweite Basis; die Stationen dort folgen noch.
  - Am Nordrand stürzt ein Wasserfall hinab und löst sich auf halber Höhe im Wind in Nebel auf.
- Technik:
  - `WardenRing` und `SkyIsland` sind je ein MultiMesh mit einem Body.
  - Der Wasser-Shader kann mit `fade_end` sein Ende ausblenden.
  - In `world_test` gibt es neue Prüfungen für Ring, Felsen und Himmelsinsel.

### 2026-12-21 – Die Insel: Massiv in der Mitte, Tiefland mit sechs Biomen ringsum
- **Die Welt ist jetzt eine runde Insel von etwa 4 × 4 km.** Landzunge, Zuflucht, Festland, Kathedrale
  und Steilwand bleiben wie bisher die Ankunft im Norden. Links und rechts der Landzunge liegen Buchten.
- **Das Hochland wird zum Massiv in der Mitte:** ein Hochplateau auf rund 300 m mit dem Schneegipfel
  (960 m) in der Mitte. Der Rand fällt ringsum steil zum Tiefland ab, mit Buchten, Spornen und Graten.
- **Tiefland mit sechs Biomen** um das Massiv:
  - **Prielsumpf** im Nordosten: flach, mit Prielen.
  - **Glutdünen** im Osten, mit vier **Tafelbergen** (eigene Zone).
  - **Seenplatte** im Süden: vier Seen in Kesseln mit buchtigen Ufern.
  - **Mammutwald** im Südwesten: die Riesenbäume sind vom Plateau hierher umgezogen.
  - **Kratersteppe** im Westen: ein Einschlagkrater mit hohem Ringwall und Kratersee.
  - **Wurzelschluchten** im Nordwesten: tiefe Schluchten.
- **Drei Flüsse vom Massiv:** Sie entspringen auf dem Plateau, stürzen als Wasserfall über den Rand und
  laufen durchs Tiefland ins Meer.
- **Südlager:** Ein neuer Bauplatz für ein Außenlager an der Seenplatte, gegenüber der Landzunge.
  Es startet gesperrt.
- **Zonen:** 24 statt 18 Zonen.
  - Das Plateau erreicht man vom Tiefland nur mit Haken (Klippen).
  - Das Tiefland ist ein Rundweg zu Fuß.
  - An die alte Welt ist es über Ostwand und Felsband angebunden.
- **Technik:**
  - Die Höhenkarte deckt jetzt die ganze Insel ab: 4 m Raster, in 8 × 8 Kacheln.
  - In der Nähe wird sie fein gezeichnet, ab 1,1 km grob.
  - Nässe und Wüste liegen in einer eigenen Masken-Textur.
  - Der Prolog-Hof liegt weiter draußen, außerhalb der Karte.

### 2026-12-21 – Schwung: Pendel, Perfekt-Loslassen und Windstoß
- **Pendeln fühlt sich jetzt wie ein echtes Pendel an:** Tempo, das man am Seil durch den Fall gewinnt,
  geht nicht mehr verloren. Von oben eingeschwungen kommt man auf der anderen Seite fast auf derselben
  Höhe wieder heraus (am starren Seil mit S). Gedämpft wird nur noch, was die Winde dazugibt.
- **Perfekt-Loslassen:** Wer nach einem echten Pendel (mindestens 6 m unter dem Anker) im Aufschwung
  loslässt, bekommt einen Schwung-Kick von bis zu 14 m/s obendrauf. Am stärksten wirkt er bei etwa 35°
  nach oben, ab 10° oder 60° gibt es nichts mehr. Dazu kommt eine Windstoß-Ladung zurück.
  - Rückmeldung: goldener Doppelring, Funken, ein kurzer Zeit-Stopp, kräftiger FOV-Stoß und ein heller
    Einrast-Klang.
- **Windstoß (Shift in der Luft):** Ein Druckluft-Stoß in Blickrichtung, der auch einen Fall abfängt.
  - Geht nur in der Luft und ohne Seil.
  - 2 Ladungen; sie füllen sich am Boden und an der Wand wieder auf.
  - Die Ladungen stehen als ◆◆ neben der Tempo-Anzeige.
  - Rückmeldung: Druckluft-Wolke nach hinten, Ring, Nachbilder und ein tiefes Zischen.
- **Flug nach dem Loslassen:** Die verstärkte Schwerkraft beim Aufsteigen ohne gehaltene Sprungtaste gilt
  nur noch für echte Sprünge. Nach dem Ausklinken oder einem Windstoß fliegt man den vollen Bogen.
- **Geprüft für den Wächter-Ring:** Bei 270 m Lücke zwischen zwei Händen (29 Wächter) kommt man aus dem
  Stand mit Perfekt-Loslassen und Windstoß bis auf 58 m an die nächste Hand, also in Haken-Reichweite.
  Ohne Perfekt-Loslassen reicht es nicht.

### 2026-12-19 – Hochland: neue Landfläche hinter der Steilwand mit allen Biomen
- **Das Hochland ist jetzt eine eigene, weite Landschaft:** Hinter der Steilwand liegt eine hügelige
  Hochebene von rund 1,6 × 2 km (gut 2 km² begehbar). Sie steigt nach Süden leicht an und ist ringsum von
  einem zerklüfteten Grenzgebirge mit Massiven und Sätteln eingefasst.
  - Hinauf geht es wie bisher über das Felsband (zu Fuß) und die Simse der Seitenwände (Haken).
  - Der flache Felsrand oben an der Wand (Windhorst mit Horst) bleibt. Dahinter geht der Fels
    unregelmäßig in Wiese über; flache Felsflächen sind bemoost.
- **Biome ziehen vom Festland nach oben:**
  - **Mammutwald (Westen):** 72 Riesenbäume (120–160 m) in lockeren Hainen mit Lichtungen. Jeder Baum
    hat einen Nachbarn in Haken-Reichweite (höchstens 65 m). Einzelgänger werden aussortiert, damit es
    überall eine Haken-Bahn gibt. Darunter wächst normaler Wald.
  - **Glutdünen (Osten):** große Wüste mit Dünen (bis etwa 13 m Hub) und Sandsteinnadeln. Am Rand liegt
    ein Streifen Steppengras, am Wasser bleibt es grün.
  - **Schneegipfel (Südost-Ecke):** ein spitzes Horn mit Graten bis 880 m, weit über dem Grenzgebirge.
    Schnee liegt nur oben, ab etwa 520 m; auch die Grate in der Ecke sind dort verschneit. Bis knapp
    über die Schneegrenze ist der Berg erreichbar.
  - **Hochsee mit Bächen:** Der Schmelzbach läuft vom Fuß des Gipfels in den Hochsee. Der Quellfluss
    läuft vom See an die Kante, stürzt dort als Quellfall die Steilwand hinab und speist den Fluss des
    Festlands. Die Talflanken bleiben zu Fuß begehbar.
- **Neue Zonen:** Quellwiesen, Mammutwald, Hochsee, Glutdünen (verlegt), Frostzinne (kalt) und Alte Warte
  (Ruinen). Es sind jetzt 18 Zonen. Die Ostwand führt per Haken hinauf zu den Glutdünen und ist zu Fuß
  vom Vorhof erreichbar.
- **Festland:** Dünen, Mammutwald und Schneegipfel sind dort entfernt. Die Wasserfälle mit ihren Becken
  bleiben.
- **Decke:** Die unsichtbare Decke liegt jetzt bei 560 m statt 420 m, damit über den Baumkronen und am
  Gipfel Platz zum Schwingen bleibt.
- **Technik:**
  - Die Höhenkarte ist ein Rechteck von −800 bis 2800 m in z (513 × 1153 Texel, 3,125 m Abstand).
  - Zwischen Festland und Hochland steigt sie verdeckt im Fels der Steilwand an.
  - Das Steilwand-Mesh hat keinen Gipfel und kein südliches Grenzgebirge mehr. Sein Felsrand sinkt
    hinter z ≈ 900 m unter das Hochland.
  - Neue Klasse `Highland` für die Formen des Hochlands und sein Wasser.
  - Der Schnee ist vom Stein-Shader in den Terrain-Shader gewandert.
  - Der Welt-Test prüft die Hochland-Fläche, die Biome, den See mit Bächen, die Mündung in die Klamm,
    begehbare Übergänge und die Sicht auf den Gipfel; der Rundgang führt durch Quellwiesen und Mammutwald.

### 2026-12-19 – Festland-Landschaft: Mammutwald, Glutdünen, Schneegipfel, Wasserfälle
- **Mammutwald (Westen des Festlands):** 18 Riesenbäume, 120–160 m hoch und damit so hoch wie die
  Kathedrale.
  - Dicke Stämme (rund 12 m, unten mit Wurzelanlauf), bis weit oben astfrei.
  - Darüber 4–5 dicke Äste mit je 2–3 Laubballen.
  - Stämme, Äste und Laub haben Kollision. Der nächste Nachbarbaum steht höchstens 64 m entfernt, also in
    Grapple-Reichweite: eine Haken-Bahn von Baum zu Baum.
  - Feste Weltposition wie Kathedrale und Steilwand (immer sichtbar, kein Nachladen). Lichtungen um
    Wald- und Felsband-Lager, Abstand zur Steilwand für den Felsband-Weg.
- **Glutdünen (neue Zone, Region Wüste):** Im Osten des Festlands liegen Sanddünen (bis etwa 10 m Hub)
  mit Sandsteinnadeln (18–42 m) als Haken-Anker.
  - Entlang des Flusses bleibt ein grüner Streifen, am Becken des Ostfalls eine Oase.
  - Heiß (Hitze-Stufen des Klimas). Funkenspeier am Boden, Aschenfalken in der Luft. Glutwurz und
    Kristall zum Ernten.
  - Vom Vorhof und von der Ostwand aus zu Fuß erreichbar.
- **Schneegipfel:** In der Südost-Ecke ragt ein spitzer Berg mit Graten bis 640 m auf, weit über das
  Grenzgebirge. Schnee liegt nur auf seiner Spitze, oberhalb von etwa 480 m.
- **Wasserfälle:** Zwei Klammen führen Wasser vom Hochland die Steilwand hinab. Jeder Fall endet in einem
  Becken.
  - Der Quellfall stürzt über der Flussquelle herab.
  - Der Ostfall stürzt an der Ostwand in die Oase.
- **Fluss auf dem Festland:** Er schwebte bisher bis zu 18 m über dem Gelände (Rest des alten
  Rampen-Geländes). Jetzt liegt er in seiner Mulde und beginnt im Becken des Quellfalls.
- **Technik:**
  - Die Höhenkarte hat einen dritten Kanal (Wüste) für den Sand im terrain-Shader.
  - Der Stein-Shader kann Schnee um einen Gipfel legen (`snow_peak`).
  - Das Back-Gitter der Steilwand reicht bis 660 m hoch.
- **Tests:** `world_test` prüft den Mammutwald (Höhe, Abstände in Hakenreichweite), die Dünen, den
  Schneegipfel und die freien Klammen mit Becken. Riesenbäume dürfen wie Zonen-Bäume die Sicht verdecken.

### 2026-12-19 – Zuflucht als Expeditionslager: zerstört, ausbaubar, Seilmasten
- **Neue Geschichte der Basis:** Die Zuflucht ist das Lager einer Forschungs-Expedition der Vorfahren des
  Guardians. Sie kamen wegen des alten Spirit-Schreins auf die Landzunge und bauten schnell und provisorisch:
  Holz auf Steinsockeln, Zelte, Kisten.
  - Die Kreaturen haben das Lager überrannt. Wände sind verkohlt, Zelte eingerissen, der Wachturm liegt
    umgestürzt im Gras, auf dem Platz sind Brandflecken.
  - Stationen: Expeditionshaus (Truhe + Ausrüstung), Fundstelle (der alte Schrein mit Messgerüst und
    Grabungskisten), Feldschmiede, Lagerzelt (Händler), Versuchsbeet (Garten).
- **Verteidigung als Ausbau (neue Infrastruktur `defense`, drei Hauptaufträge):**
  - Stufe 0: nur verkohlte Pfahlstümpfe und umgerissene Pfähle.
  - „Pfahl um Pfahl“ (5 Holz): Palisade aus angespitzten Pfählen rings ums Lager, mit drei Toren
    (Hals im Süden, Osthang, Nordspitze).
  - „Graben und Reiter“ (4 Holz, 2 Stein): Spanische Reiter im Graben, Wachplattformen an den Toren.
  - „Mauer aus Stein“ (8 Stein, 2 Holz, 100 Gold): Steinmauer mit Zinnen und begehbarer Krone statt
    Palisade, Tortürme aus Stein.
- **Graben:** Um das Lager läuft ein Graben (16 m breit, 4 m tief, dunkle Erde) im Gelände. An den Toren
  bleibt ein Erddamm.
- **Seilmasten:** Die Technik der Expedition. Hohe Eisenmasten (30 m) mit gekreuzten Querstreben stehen
  in den Ecken.
  - An jedem Tor bildet ein Portal aus vier Masten (innen und jenseits des Grabens, oben verbunden) eine
    Haken-Bahn. Damit schwingt man über Palisade und Graben ins Lager hinein und wieder hinaus.
- **Performance:** Reine Optik-Teile (Wege, Brandflecken, Streben, Sockel) haben keine Kollision. Die
  Palisade kollidiert als wenige Panels (`BoxCluster.add` nimmt dafür eigene Kollisions-Boxen). Die
  Verteidigung baut einen Frame nach dem Lager.
- **Tests:** `base_progress_test` prüft das zerstörte Lager, den Graben mit Damm, die Seilmast-Portale als
  Haken-Anker, den Palisaden-Auftrag (Palisade blockiert, Torgasse frei) und den Neubau der Stufen.

### 2026-12-19 – Seitenwände bespielt: Simse, Kristalladern, Zone Ostwand
- **Simse als Haken-Route:** In beiden Seitenwänden sitzen je fünf waagerechte Felsbänder (etwa 60 m lang).
  Sie steigen vom Wandfuß (80 m) bis knapp unter die Hochland-Kante (260 m) an und heben sich deutlich von
  den senkrechten Rinnen ab.
  - Von Sims zu Sims sind es höchstens 55 m, also in Grapple-Reichweite. So kommt man auch an den Seiten
    per Haken aufs Hochland.
  - Die Oberseiten sind eben und frei, die Unterseite läuft kegelig in die Wand.
- **Kristalladern:** Auf jedem Sims liegt eine Kristall-Erntestelle. Sie erscheint mit der Zone, zu der
  der Sims gehört (Westwand: Felsband, Ostwand: neue Zone).
- **Neue Zone Ostwand:** Die bisher leere Osthälfte des Festlands am Fuß der Ostwand ist jetzt eine Zone
  (Region Hochland, Fels).
  - Dort gibt es Tiere der Bergregion (Felskraller klettern an Wände), Grathabichte in der Luft sowie
    Erz, Kristall und Stein.
  - Vom Vorhof aus ist sie zu Fuß über das Festland erreichbar.
- **Tests:** `world_test` prüft die Simse (eben, frei, Haken-Kette bis aufs Hochland), ihre Zuordnung zu
  Felsband und Ostwand und die Kristalladern beim Betreten des Felsbands.

### 2026-12-19 – Kartenrand als Fels: Steilwand fasst das Festland ein
- **Keine glatten Rampen mehr:** An der West- und Ostseite des Festlands stieg das Gelände bisher als
  glatte Rampe bis etwa 330 m an, darauf lagen Brocken. Diese Rampen sind weg.
- **Steilwand als U:** Die Steilwand zieht sich jetzt auch an beiden Seiten des Festlands nach Norden und
  fällt dort als zerklüftete Klippe ins Meer. Das Festland liegt so in einem Becken, das auf drei Seiten
  von Fels eingefasst ist.
- **Grenzgebirge an den Seiten:** Hinter den Seitenwänden steigt wie im Süden ein Grenzgebirge mit
  Gipfeln an. An den Ecken ragt kein Gelände mehr durchs Hochland.
- **Tests:** `world_test` prüft, dass man vom Festland nach Westen, Süden und Osten innerhalb der Karte
  auf die Steilwand trifft. Der Felsband-Aufstieg beginnt im Gelände vor dem Bandfuß.

### 2026-12-19 – Kathedrale ans Festland: Steilwand, Felsnische, Felsband, Hochland
- **Kathedrale am Festland:** Die Kathedrale steht jetzt am Südrand des Festlands, im Fuß einer gewaltigen
  Steilwand (etwa 256 m hoch). Das Portal zeigt nach Norden zum Hals; Chor und Vierung stecken in einer
  riesigen Felsnische (etwa 220 m breit, Decke rund 250 m hoch).
  - Vom Hals und vom Vorhof aus sieht man die Fassade vor der Wand, dahinter den dunklen Nischenmund.
- **Steilwand statt Hufeisen-Berg (`Mountain` neu geformt):** Der Berg um die Kathedrale ist weg. Statt
  dessen steigt das Festland als Hochland an:
  - Die Wand zieht sich über das ganze Festland von West nach Ost. Im Osten entspringt der Fluss an
    ihrem Fuß.
  - Die Wand ist senkrecht zerklüftet (Rinnen, Pfeiler, Beulen) und leicht zurückgelehnt, damit sie
    standfest wirkt.
  - Oben liegt das flache Hochland bei 300 m. Dahinter steigt ein Grenzgebirge mit Gipfeln an.
  - Über dem Nischenmund ragt eine Felsstirn vor, die an der ganzen Wand hängt (kein frei ragender
    Überhang mehr). An ihr hängen vier Zapfen über dem eingestürzten Schiff (Grapple-Punkte).
  - Zwei Seitenfenster führen aus der Nische durch die Wand ins Freie (weit genug zum Durchschwingen).
- **Felsband als Aufstieg:** Eine Rampe lehnt an der Wand. Sie beginnt am Lager Felsband im Westen, steigt
  gleichmäßig bis aufs Hochland und geht oben in die Felsstirn über.
  - Das Band ist überall mindestens 10 m breit. Rinnen kerben nur die Kante.
- **Windhorst auf dem Hochland:** Die Grathabichte nisten am Horst. Moosgrasser und Felskraller laufen
  dort oben.
- **Zuflucht auf der Landzunge:** Das HQ liegt jetzt auf dem Plateau der Landzunge im Norden. Der Weg zur
  Kathedrale führt über den Hals nach Süden.
- **Zonen und Übergänge neu verteilt:**
  - Vorhof am Ende des Halses; Kathedrale in der Nische.
  - Felsband-Lager am Wandfuß im Westen; Wurzelwald zwischen Vorhof und Felsband.
  - Wilde Tiere der Lager stehen auf der Seite zur Wand (`Ecosystem.CAMP_WILD_DIR`).
  - Bäume, Felsen und Stümpfe stehen nicht mehr auf der Wand, damit Felsband und Horst frei bleiben.
- **Start:** Der Guardian startet im Vorhof mit Blick auf Fassade und Wand. In der Trainingshöhle bleibt
  die Blickrichtung wie bisher.
- **Technik:** `Mountain.floor_at(x, z, ground)` findet den Boden auf Hochland, Felsband oder in der Nische.
- **Tests:**
  - `world_test` prüft Portal nach Norden, die Vierung in der Felsnische, den Aufstieg übers Felsband (vom
    Gelände bis aufs Hochland, Steigung, Kopffreiheit), das ebene Hochland und die Flieger am Horst.
  - Die Sichtlinien-Prüfung lässt die Wrackbucht aus: Vom Strand unter der Steilküste verdeckt das Plateau
    der Landzunge die Wand.
  - `minimap_test` prüft die neue Lage von Zuflucht und Kathedrale.

### 2026-12-17 – Berg begehbar: Westgrat-Aufstieg, Hochplateau, Horst
- **Hochplateau statt Felsgipfel:** Der Berg ist oben bei 300 m flach abgeschnitten. Über Massiv und
  Überhang liegt ein weites, leicht gewelltes Plateau, auf dem man gut laufen kann. Die Gipfelnadeln sind weg.
- **Aufstieg zu Fuß über den Westgrat:** Der Westgrat beginnt flach am Lager Westgrat und steigt mit
  breitem Kamm (etwa 16 m Gratweg) gleichmäßig bis aufs Plateau. Die Steigung liegt durchweg unter der
  Laufgrenze.
  - Das Felsrauschen wirkt nur noch an steilen Wänden. Kamm und Plateau bleiben glatt, die Flanken
    zerklüftet.
- **Monster am Grat und oben:**
  - Das Rudel des Westgrat-Lagers (Felskraller) und der Grathorn-Alpha stehen auf dem Grat.
  - Die Zone Windhorst liegt jetzt auf dem Plateau, mit Moosgrassern, Felskrallern und Grathabichten.
  - Die Grathabichte nisten an einem Horst aus Ästen auf dem Plateau.
- **Tunnel:** Die Hochgalerie und die westliche Stütze des Überhangs sind weg (das Plateau braucht die Platte
  am Stück). Es bleiben Westgalerie (kürzer), Meerfenster und Ostdurchgang.
- **Boden auf dem Berg:** `Peninsula.ground_point` liefert dort, wo der Berg das Gelände bedeckt, dessen
  Oberfläche (`Mountain.floor_at`: Grat oder Plateau). Unter dem Überhang und in Tunneln bleibt es das
  Gelände.
  - Spots, Spawns und Beute landen so auf Grat und Plateau.
  - Rettung und Boden-Halten der Tiere prüfen weiter nur gegen das Gelände.
- **Welt:** Der Übergang Kathedrale–Windhorst ist jetzt eine Klippe. Der Rückzugsplatz am Westgrat liegt
  am Gratfuß. Die Himmelsdecke liegt wieder bei 420 m.
- **Tests:** `world_test` prüft den Westgrat vom Lager bis aufs Plateau (Steigung, Kopffreiheit), das ebene
  Plateau um den Windhorst-Anker und die Flieger am Horst.

### 2026-12-17 – Berg um die Kathedrale, Kathedrale als gotische Ruine
- **Berg statt Felsbogen (neu `Mountain`):** Der dünne Felsarm ist weg. Ein Bergmassiv zieht sich wie ein
  Hufeisen um die Kathedrale:
  - Westgrat, Nordmassiv mit Gipfelnadeln (fällt im Norden ins Meer) und ein niedrigerer Ostgrat.
  - Nach Süden zum Portal bleibt der Kessel offen.
  - Die Wände sind senkrecht zerklüftet (Rinnen, Pfeiler, Beulen) und eignen sich zum Wandlaufen.
- **Überhang statt Hand:** Eine massive Felsplatte ragt vom Massiv über Chor, Vierung und den eingestürzten
  Abschnitt. Sie wird von West- und Ostgrat gestützt und liegt etwa 60 m über dem First.
  - An der Vorderkante hängen vier Felszapfen in Hakenreichweite.
  - Ein Zapfen reicht bis in das offene Schiff hinab.
- **Tunnel zum Durchschwingen (Ø etwa 36–48 m):**
  - Westgalerie: auf Bodenhöhe von der Westflanke in den Kessel.
  - Meerfenster: vom Kessel durch die Nordwand hinaus über das Meer.
  - Hochgalerie: durch Überhang und Stützen von Grat zu Grat.
  - Ostdurchgang: vom Kessel hoch über die Bucht.
- **Technik:** Der Berg ist ein Dichtefeld (Grat als Höhenfeld, Überhang/Stützen/Zapfen als Körper,
  3D-Rauschen, ausgeschnittene Tunnel).
  - `tools/build_mountain.gd` backt daraus offline ein facettiertes Mesh (Surface Nets, etwa 150 000
    Dreiecke).
  - Zur Laufzeit wird das Mesh nur geladen und eine Trimesh-Kollision erzeugt.
  - `Mountain.solid()` prüft Punkte gegen dieselbe Form: Bäume, Felsen, Beute und Erntestellen landen nie im Fels.
- **Kathedrale neu (etwa 1,5× größer):** Das Schiff ist 270 m lang, die Pfeiler 72 m, der First liegt bei
  122 m und der Westturm mit Helm bei 250 m.
  - Bündelpfeiler mit Diensten und Kapitellen, echte Spitzbögen (zwei Kreisbögen).
  - Dreistufiger Aufriss: Arkaden, Triforium mit Laufgang, Obergaden mit Maßwerk-Lanzetten.
  - Kreuzrippengewölbe.
  - Strebepfeiler mit Fialen und je zwei Strebebögen, steile Dächer mit Traufgesims.
  - Querhaus mit Stirnwand (Portal, Rose, Giebel).
  - Chorhaupt mit Pfeilerkranz, Umgang und strahlenförmigem Strebewerk.
  - Fassade mit Archivolten-Portal und Wimperg, Königsgalerie, Fensterrose und Giebel.
  - Türme mit Eckstreben, Schall-Lanzetten, Fialen und achteckigem Helm mit Krabben.
- **Ruine:**
  - Im Schiff ist ein Abschnitt eingestürzt: Gewölbe, Obergaden und Dach fehlen. Es stehen nur noch die
    Pfeiler, teils gebrochen, mit Bogen- und Rippenstümpfen.
  - Die Seitenwände sind Mauerreste. Geröll, Pfeilertrommeln und Rippenstücke liegen im Schiff.
  - Abgebrannte Joche zeigen verkohlte Sparren.
  - Der Ostturm, der vom Überhang zerschlagene Vierungsturm und der Ost-Querhausarm sind gebrochen.
  - Vom Chorgewölbe stehen nur noch die Rippen.
- **Kollision und Optik:** Pfeiler, Bögen, Rippen, Wände, Strebewerk und Dächer haben Kollision.
  Maßwerk, Dienste, Galerie und Krabben sind nur Optik (zweites MultiMesh).
- **Welt:**
  - Die Kathedrale steht 20 m weiter im Kessel.
  - Windhorst liegt im Kessel hinter dem Chor unter dem Überhang.
  - Die Wrackbucht liegt auf dem Strand unter der Ostwand.
  - Die Zone „Felsbogen“ heißt jetzt „Westgrat“.
  - Die unsichtbare Decke liegt bei 520 m.
- **Tests (world_test):**
  - Berg verankert, Überhang fest über der Vierung, Zapfen in Hakenreichweite.
  - Tunnel frei und überdacht.
  - Kein Fels an Spawns und auf Fußwegen.
  - Sichtlinien zum Gipfel.

### 2026-12-17 – Tiere und Riesen animiert
- **Tiere (neu `CreatureRig`):** Kopf, Beine und Flügel sind eigene Glieder an Gelenken und werden prozedural
  bewegt wie beim Guardian. Die Hitbox bleibt unverändert.
  - Laufen: Die Beine schwingen diagonal im Takt des Tempos, der Leib wippt und schaukelt.
  - Stehen: Das Tier atmet und senkt den Kopf zum Grasen.
  - Angriff: Vor dem Schuss reckt das Tier den Kopf hoch (Telegraph), beim Biss stößt der Kopf vor.
  - Wandklammern: Der Leib steht steil an der Wand.
  - Treffer: Der Körper staucht kurz zusammen.
- **Flieger:**
  - Flug: Flügelschlag, die Nase folgt der Flugbahn.
  - Telegraph: Die Flügel sind hoch gespannt.
  - Sturzflug: Die Flügel sind angelegt, die Nase zeigt nach unten.
  - Abgestürzt und betäubt: Der Flieger liegt auf der Seite, die Flügel hängen.
- **Riesen, Alphas und Bosse (neu `GiantRig`):** Nur die Optik der Körperteile dreht um Hüfte, Schultern und
  Hals. Hitboxen und Lock-Punkte bleiben stehen.
  - Gehen: Die Beine schreiten, die Arme pendeln gegengleich, der Oberkörper wippt. Im Stand atmet er.
  - Schlag: Beim Ausholen gehen beide Arme über den Kopf, danach schmettert er sie mit Vorbeugen nieder.
  - Ruf: Beim Schrei breitet er die Arme weit aus und wirft den Kopf in den Nacken. Beim In-sich-Gehen hält
    er die Arme vor sich und senkt den Kopf.
  - Ruhe: Er steht vorgebeugt, der Kopf hängt.
  - Treffer: Der Oberkörper weicht kurz zurück.
- **Tests:** fauna_test, flying_enemy_test und big_monster_test prüfen die Animation.
  - Tiere: Beine diagonal gegengleich, Kopf beim Telegraph und Biss.
  - Flieger: Flügel bei Schlag, Telegraph, Sturz und Absturz.
  - Riesen: Arme beim Ausholen über dem Kopf, die Hitbox bewegt sich nicht.

### 2026-12-17 – Optik nachgeschärft: Facetten, Bäume, Tiere, Riesen, Mauerwerk
- **Echte Facetten:** Organische Formen (Felsbogen, Hand, Findlinge, Felsbrocken, Bäume, Beute) waren trotz
  „facettiert“ weich schattiert: `generate_normals` hat die Kanten wieder geglättet. Jetzt bekommt jede
  Dreiecksfläche ihre eigene Normale. Der Felsarm wirkt dadurch als zerklüfteter Stein statt als glatte Wurst.
- **Bäume:** Die Krone besteht aus mehreren Laub-Ballen statt einer flachen Scheibe. Zwei Äste führen vom
  Stamm hinein. Kein „Lutscher“ mehr.
- **Findlinge:** Sie stehen höher, sind schräg und kantiger, statt als flache Scheiben im Gras zu liegen.
  Die Säulenstümpfe sind achteckig, leicht rau und dunkler.
- **Tiere:** Facettierte Körper statt Kästen und Kugeln.
  - Neutrale Tiere: Leib und Kopf.
  - Rudel: Leib, Kopf und Rückenstacheln.
  - Flieger: schlanker Leib mit zwei flachen Flügeln.
  - Je Art wird ein Mesh einmal gebaut und von allen Tieren geteilt.
- **Riesen, Alphas und Bosse:** Die Körperteile sind facettierte Brocken statt Quadern.
  Hitboxen und Lock-Punkte bleiben unverändert. Der Element-Glow ist schwächer, damit Form und Licht sichtbar
  sind statt einer flach leuchtenden Figur. Nachts glühen sie weiter in ihrer Farbe.
- **Mauerwerk (`world_stone`-Shader):** Die Steine dunkeln zur Fuge hin ab und wirken so verwittert und plastisch.
  Die Fugen sind weicher, und an Wänden ziehen sich senkrechte Regenschlieren.

### 2026-12-17 – Optik nachgeschärft: Licht, Himmel, Klippenrand, Fassade
- **Himmel (neuer `sky`-Shader statt Standard-Himmel):**
  - Wolkendecke, deren Dichte vom Wetter abhängt (klar locker, Sturm geschlossen). Die Wolken ziehen langsam mit der Spielzeit.
  - Die Wolken nehmen Farbe vom Licht: mittags grauweiß, abends rot angestrahlt, nachts dunkel mit Mondlicht.
  - Sonnen- und Mondscheibe mit Hof.
  - Der Himmel wird nicht mehr vom Distanznebel zugedeckt: Statt einer einheitlich grauen Fläche gibt es
    blauen Zenit, helles Horizontband und Wolken. Bei Nebelwetter vernebelt der Himmel so dicht wie die
    ferne Welt (keine hellen Silhouetten vor dunklem Himmel).
- **Tageszeiten:**
  - Nacht: Blaues Mond-Umgebungslicht statt fast schwarzem Boden. Kathedrale, Felsbogen und Wege bleiben lesbar.
  - Abend und Morgen: violetter Zenit über glühendem Horizont, kräftigeres Abendrot.
  - Weniger Bodendunst: Höhennebel nur noch knapp über dem Meer, dünnerer Volumennebel. Etwas mehr Kontrast und Sättigung.
- **Klippenrand:** Die Zacken stehen in Gruppen, mit einzelnen hohen Spitzen und ruhigen Abschnitten dazwischen –
  kein gleichmäßiger „Lattenzaun“ mehr. Die Rinnen in der Klippenwand haben zwei Größen.
  Der Fuß des Felsbogens steckt jetzt sicher unter dem Meeresgrund.
- **Kathedrale:**
  - Fensterrose mit Maßwerk (12 Speichen, Innenring) statt leuchtender Scheibe.
  - Türme gegliedert: Gesimse auf jedem Rücksprung, Eckpfeiler (auch als Hangelkanten),
    dunkle Schall-Lanzetten mit Spitzbogen an der mittleren Stufe.
- **Beute:** Pickups sind hochkant gestellte, facettierte Splitter statt flacher „Bohnen“.

### 2026-12-16 – Optik nachgeschärft: Klippen, Fluss, Hand, Gelände
- **Gelände (`terrain`-Shader):**
  - Die regelmäßigen Schichtstreifen an Steilwänden sind weg. Fels-Rauschen wird jetzt auf die Wandfläche
    projiziert (nicht mehr von oben gezogen), die Schichten verlaufen unregelmäßig und wellen mit dem Fels.
  - Relief per Bump-Normale: Fels und Boden wirken aus der Nähe nicht mehr glatt.
    Es wird mit der Entfernung ausgeblendet (kein Flimmern in der Ferne).
  - Fels dunkler, erscheint erst an echten Hängen (keine hellen Schlieren auf Wiesen); feinere Bodenkörnung.
  - Flussufer als nasser Kies und Schlamm (eigener Kanal in der gebackenen Höhenkarte).
- **Klippen (`Peninsula`):**
  - Tiefere Rinnen und Rippen in der Kante, Zacken an der Oberkante: keine glatte „Tortenkante“ mehr.
  - Die Westküste der Nordspitze fällt als Steilhang ins Meer statt als senkrechte Wand in einer Gitterzelle.
  - ~350 kantige Felsbrocken liegen als Platten an Klippen und Steilufern (ein MultiMesh, ein Kollisions-Body,
    nutzbar als Grapple-Punkte).
- **Fluss:**
  - Mäandert durchs Tal und wechselt die Breite (Engstellen, Weiten).
  - Flache Mulde statt Rinne mit senkrechten Kanten: Die Uferlinie formt jetzt das Gelände.
  - Klareres, flacheres Wasser; die Ränder des Wasserbands werden weich ausgeblendet (`soft_sides`).
  - Schaum an der Wasserlinie (Fluss und Meer) erscheint in weichen Flecken statt als durchgezogene oder
    gestrichelte Linie – keine „Fahrbahnmarkierung“ mehr.
- **Hand des Felsbogens:**
  - Finger mit drei Gliedern, verdickten Knöcheln und einer nach unten gekrümmten, spitzen Kralle.
  - Gewölbter, rauerer Handrücken statt flacher Platte.
- **Kathedrale:** Der eingestürzte Turm endet in ungleich hohen, verkohlten Mauerresten statt in einer glatten Schnittfläche.
- **Beute:** Pickups sind kantige Brocken statt Würfel.

### 2026-12-16 – Welt-Neustart: durchgehende Landzunge statt Kasten-Räume
- **Entfernt (Altsystem):**
  - Kasten-Sektoren (`WhiteboxSector`, 19 Sektor-Szenen unter `scenes/areas/world/`) mit Randwänden und Decke.
  - Ladetore, Tunnel und Felspässe (`SeamlessLoadingGate`, `RockPassTransition`, `SlopedCaveShortcut`,
    Grapple-Tunnel, `scenes/transitions/`).
  - Kathedralen-Kulissen je Sektor (die Kathedrale sprang beim Wechsel mit), Kasten-Bäume, Felsbogen aus Quaderketten.
  - Sperren an Verbindungen (Felssturz, Einbahn-Geröll, Monster-Pfade).
- **Landzunge (`Peninsula`, statisch in `world.tscn`):**
  - Ein Gelände von 1,6 km aus einer gebackenen Höhenkarte (ein `HeightMapShape3D`), Meer ringsum.
  - Erhöhtes Plateau (72 m) mit der Kathedrale. Ein schmaler Hals führt hinab zum Festland mit der Zuflucht im Süden.
  - Im Westen der Wurzelwald, im Norden die Steilküste.
  - Asymmetrischer Osthang mit Fluss, der in eine Mündung ins Meer und den Sumpf läuft.
  - Neues Werkzeug `tools/build_peninsula.gd` backt die Höhenkarte.
- **Kathedrale (`Cathedral`):** genau einmal, an fester Weltposition auf dem Plateau.
  - Gotisches Schiff (180 m, Pfeiler 50 m) mit Spitzbögen, Obergaden, Seitenschiffen und Strebebögen.
  - Fassade mit Portal und zwei Türmen (einer eingestürzt), Fensterrose, offene Apsis.
  - Teile eingestürzt; verbrannte Joche zeigen den offenen Dachstuhl, Trümmer liegen herum.
  - Pfeiler und Bögen dienen als Grapple- und Schwungpunkte.
- **Felsbogen (`RockArch`):** organischer Felsarm statt Quaderkette.
  - Der Fuß steht im Meer westlich des Plateaus, gestützt von einer Wurzel.
  - Er schwingt um die Kathedrale und ragt mit einer Klauen-Hand über das Dach.
  - Facettierte Röhren mit Trimesh-Kollision.
- **Zonen (11, `cathedral_world.tres`):** Zuflucht, Wurzelwald, Hals, Vorhof, Kathedrale, Felsbogen, Windhorst,
  Osthang, Flusstal, Mündung, Wrackbucht.
  - Jede Zone hat einen Anker und einen Radius; die Zonengrenzen ergeben sich aus dem nächsten Anker.
  - Übergänge: Grat, Hang, Bresche und Ufer sind zu Fuß gangbar; Klippe und Felsrippe gehen nur mit dem Haken.
- **Zonen-Streamer (`WorldMapManager`):** Gelände und Landmarken bleiben immer stehen.
  - Gestreamt wird nur der Inhalt der aktuellen Zone und ihrer Nachbarn: Lager, Props, Loot, Erntestellen, Tiere.
  - Höchstens eine Zone wird pro Frame aufgebaut.
  - Gemessen (headless): Zonenwechsel max. ~34 ms, Aufbau einer Zone 2–20 ms.
  - 12 m Hysterese verhindern Flackern an den Grenzen.
- **Bann:** Gesperrte Zonen (Mündung und Wrackbucht bis zur ersten Essenz) zeigen eine violette Nebelwand und stoßen zurück.
- **Rettung:** Aus tiefem Wasser oder unter dem Gelände geht es zurück zum letzten sicheren Bodenpunkt.
  Tiere, die unter das Gelände geraten, werden wieder auf den Boden gesetzt.
- **Props (`ZoneProps`):** organische Bäume (Stamm + Krone), tote Bäume im Sumpf, Felsbrocken, Säulenstümpfe in Ruinen.
  - Je Mesh ein MultiMesh, je Zone ein Kollisions-Body.
- **Ökosystem:**
  - Tiere stehen auf dem Gelände.
  - In Lager-Zonen bleibt das Lager friedlich; Rudel und Groß-Monster leben am Gegenrand der Zone.
  - Rückzug in eine Ausbuchtung des Reviers oder über den Zonen-Graphen in die nächste Schlafzone.
- **Start:** im Vorhof vor der Kathedrale; „Erwachen“ führt über den Hals zur Zuflucht.
- **Prolog:** eigener ummauerter Hof abseits der Landzunge.
- **Licht und Nebel:**
  - Nebel für die offene Welt ausgedünnt (Höhennebel statt Dunst).
  - Schattendistanz 350 m, Kamera-Sichtweite 4 km.
- **Tests:**
  - Neue Suite `world_test`.
  - `tunnel_test`, `transition_test`, `world_bounds_test` und `world_map_test` entfernt.
  - Bewegungs- und Kampf-Suites laufen in `scenes/training_cave.tscn`; die übrigen Suites sind auf Zonen portiert.
- **Bekannte Grenzen:**
  - Optik noch grob: Streifen an den Steilwänden, der Fluss wirkt von oben dunkel, die Hand ist noch klobig.
  - Das Wrack der Wrackbucht ist noch nicht neu gebaut.
  - Die Höhlen-Arena gibt es nur noch als Testszene.

## v0.11 – Release 2026-12-16

### 2026-12-16 – Küste und Fluss ausgearbeitet: bewegtes Wasser, Wasserfall, Felstor, Schiffswrack
- **Wasser (neuer `water`-Shader, alle Wasserflächen):**
  - Vorher war das Wasser eine glatte, starre Fläche. Jetzt kräuseln Wellen die Oberfläche.
  - Das Muster wandert mit der Strömung: Der Fluss fließt sichtbar, an der Küste rollen die Wellen ans Land.
  - An Ufern und an der Felswand atmet ein Schaumsaum vor und zurück wie Brandung.
  - Wo Felsen, Stämme und Wurzeln aus dem Wasser ragen, zeigt sich eine feine Schaumlinie.
  - Läuft in Forward+ und im Kompatibilitäts-Renderer.
- **Flusslauf:** Am Südende stürzt der Fluss als Wasserfall über eine Felslippe aus der Wand.
  - Gischt-Streifen fallen nach unten, die Seiten sind zerfranst, die Gischt leuchtet leicht.
  - Der Wasserfall ist nur Optik; man kann durch ihn hindurch.
  - Die Felslippe ist eine Grapple-Kante.
  - Der Fluss fließt vom Wasserfall nach Norden zum Klippenpfad.
- **Klippenpfad und Mündung:** Im Meer steht ein **Felstor**, ein Felsbogen parallel zur Küste.
  - Es dient als Landmarke, zum Schwingen und als Durchgang.
  - Seine Füße halten Abstand zu Toren, Spawn und Rückzugs-Ausbuchtung.
- **Wrackbucht (neuer Grundriss `COVE`):** Ein gestrandetes Schiff liegt mit Schlagseite im Flachwasser am Ufer:
  - Kiel und Steven.
  - Neun Spantenpaare als Hangel- und Grapple-Bögen, ein Teil davon gebrochen.
  - Decksbalken zwischen intakten Spanten.
  - Planken als Rumpfwand zum Strand.
  - Ein umgestürzter Mast ragt ins Wasser.
- **Tests:** `world_map_test` prüft:
  - Wasserfall, Felslippe und Fließrichtung des Flusses.
  - Felstor und Wellenrichtung an Klippenpfad und Mündung.
  - Das Wrack im Flachwasser, ohne Tore, Spawn und Ausbuchtung zu versperren.
  - Die neuen Grundrisse.

### 2026-12-16 – Felsbogen ausgearbeitet: Spirale um die Kathedrale, schützende Hand
- **Felsbogen in der Ferne:** Statt 14 Würfeln im Halbkreis ist er jetzt ein kantiges Felsband:
  - Es steigt im Südwesten steil vom Boden auf und windet sich enger werdend über den Westen nach Nordnordwest.
  - Von dort reicht ein Unterarm hoch, und eine **riesige Hand** hängt mit gekrümmten Fingern über der Kathedrale.
  - Er liegt jetzt **in Weltachsen wie auf der Karte**: Der Fuß zeigt zum Bogenfuß, das Handgelenk zum Hand-Areal.
    Vorher drehte sich der Bogen mit jedem Blickpunkt mit. Jetzt sieht man von jedem Areal aus eine andere,
    aber stimmige Seite und kann sich daran orientieren.
  - Vom Friedhof und der Küste aus greift die Hand auf einen zu; vom Wald aus sieht man den Bogen links aufsteigen.
- **Spiralgrat:**
  - Der Kern besteht aus drei gestuften, gegeneinander gedrehten Felsblöcken statt eines glatten Turms.
  - Die Felsbänder liegen jetzt direkt am Fels an.
  - Am freien Rand, ohne Tor, springt ein **Felsbogen** steil vom Boden auf und läuft flach in den Kern.
    Er dient als Rampe nach oben, seine Unterseite zum Anhaken und Schwingen.
  - Windhorst bekommt den Felsbogen ebenfalls.
- **Die schützende Hand:**
  - Die Hand hat jetzt vier Finger aus zwei Gliedern und einen Daumen.
  - Die Finger krümmen sich bis auf den Gipfel des Felskerns; die Hand umgreift ihn.
  - Der Kern ist niedriger, damit die Hand vom Eingang aus über ihm sichtbar ist (vorher verdeckte der Kern sie).
  - Vom Gipfel führen die Finger als Anker nach oben auf die Handfläche.
- **Bugfix – schwarze Unterseiten:** Ohne Nebel waren die Unterseiten der Silhouette tiefschwarz.
  - Ein schwaches Grundlicht hellt sie jetzt auf.
  - Nachts bleibt die Silhouette trotzdem dunkler als der Himmel.
- **Tests:** `world_map_test` prüft:
  - Der Bogen steigt Richtung Bogenfuß auf, die Hand hängt über den Türmen.
  - Der Spiralgrat-Bogen steht nicht vor einem Tor.
  - Die Finger greifen auf den Kern.

### 2026-12-16 – Kathedrale ausgearbeitet: Türme, Fensterrosen, Lichtkegel
- **Kirchenschiff:**
  - Gotische Spitzbögen zwischen den Säulen ersetzen die geraden Längsbalken; weiterhin zum Anhaken und Entlanghangeln.
  - Eingestürzte Säulen sind verkohlt.
  - In beiden Seitenwänden leuchten Lanzettfenster in warmem Licht.
  - Über dem Tor zum Dach sitzt eine kühle Fensterrose mit Maßwerk.
  - Durch jedes dritte Fenster und durch die Rose fallen **Lichtkegel** schräg ins Schiff, sichtbar im Volumen-Nebel.
- **Vorhof:** Hinter der Nordwand ragt die Kathedralen-Fassade auf:
  - Giebel mit Fensterrose.
  - Links ein Turm mit Spitze, rechts ein abgebrochener, verkohlter Turm.
  - Insgesamt rund 345 m hoch, der Guardian ist winzig daneben.
  - Nur Optik: keine Collision, die Unterkante liegt verdeckt hinter der Wand und über den Tunneln nach Norden.
- **Kathedrale in der Ferne:**
  - Gestufte Türme, Satteldach, Strebepfeiler mit Strebebögen, Fassade mit Rose, der Felsbogen darüber.
  - Jetzt auch vom Friedhof aus zu sehen.
- **Bugfix – Silhouette im Nebel:** In Forward+ verschluckte der Volumen-Nebel die ferne Kathedrale fast vollständig;
  nur ein Licht blieb übrig. Die Silhouette nimmt jetzt keinen Nebel mehr an:
  - Sie ist ein dunkler, beleuchteter Umriss, etwas dunkler als der Himmel, und wird nachts mit der Sonne dunkler.
  - Ihre Fensterrose leuchtet gedämpft.
- **Dach:** Die beiden Türme haben eine Galerie (Landepunkt) und eine Fiale.
- **Tests:** `world_map_test` prüft:
  - Fenster, Fensterrose und Lichtkegel im Kirchenschiff.
  - Die Vorhof-Fassade (Höhe, keine Collision).

### 2026-12-16 – Neue Karte: Kathedrale am Meer (ersetzt das Kleeblatt)
Nach dem Entwurf zum Grafik-/Welt-Prompt: eine riesige, teils eingestürzte und verbrannte Kathedrale auf einer
Landzunge, ein Felsbogen, der sich spiralförmig um sie windet und als „schützende Hand“ über ihr hängt, auf der
anderen Seite ein Küstenpfad mit Fluss bis ins Meer. Wie bei Monster Hunter einzelne Areale, verbunden durch
unterschiedliche Ladewege. Alles noch Whitebox (graue Grundformen), aber mit eigenem Grundriss je Areal.
- **20 Areale in 5 Gebieten** (`data/world/cathedral_world.tres`):
  - **Festland:** Waldsaum (Vorposten), Wurzelwald, Moosmulde (Schlafnische).
  - **Landzunge:** Pilgerdamm (Säulenruinen), Torfelsen.
  - **Kathedrale:** Vorhof mit 5-m-Ringmauer (Lager), Kirchenschiff, Kathedraldach, Friedhof.
  - **Felsbogen:** Bogenfuß (Vorposten), Spiralgrat, Die schützende Hand, Windhorst (Nische).
  - **Küste:** Klippenpfad, Flusslauf, Mündung (Vorposten), Gezeitensumpf, Wrackbucht (Nische).
  - HQ und Kathedralen-Höhle bleiben wie bisher.
- **Grundrisse je Areal (`WhiteboxSector.layout`):**
  - **Kirchenschiff:** Säulenreihen, ein Teil davon gebrochen, mit Querbalken zum Schwingen.
  - **Vorhof:** Ringmauer mit eingestürzten Stücken und Torbögen.
  - **Friedhof:** Grabsteinreihen und tote Bäume.
  - **Wald:** Stämme mit Ästen und Bogenwurzeln als Grapple-Punkte.
  - **Küste und Fluss:** Felsen und Wasserflächen.
  - **Spiralgrat:** Felsspirale zum Aufsteigen.
  - **Hand:** Spirale mit Überhang.
  - **Dach:** Dachschrägen mit Brandlöchern.
- **Kathedralen-Kulisse:** In jedem Außen-Areal steht die Kathedrale mit Türmen und Felsbogen als Silhouette am
  Horizont, ohne Kollision, damit man sich immer orientieren kann.
- **Natur ohne Mauerfugen:** Felsen, Bäume und Waldboden zeigen keine Steinblöcke mehr; das bleibt Mauerwerk vorbehalten.
- **Freischaltung:**
  - Offen zu Beginn: Festland, Landzunge, Vorhof und Friedhof.
  - Auftrag „Funken am Amboss“ öffnet den Felsbogen. Von der Hand springt man per Einbahn-Abkürzung aufs Dach oder in den Vorhof.
  - 1. Essenz öffnet die Küste und den Flussweg zum Wald.
  - 2. Essenzen öffnen das Kirchenschiff, sowohl über das Hauptportal als auch vom Dach.
- **Wege dazwischen:**
  - Felspässe: Schlucht, Klamm, Serpentine, Steilhang.
  - Tunnel.
  - Lange Wege: Pilgerweg, Spiralaufstieg, Flussweg.
  - Einbahn-Absprünge.
- **Vorladen:** Nachbar-Areale laden im Hintergrund mit voller Priorität vor, Areale zwei Schritte entfernt nebenbei.
  Gesperrtes und weiter Entferntes wird nicht vorgeladen. Ehrlich dazu:
  - Godot lädt eine Szene ganz oder gar nicht. Die gewünschten „80–95 % / 50 %“ sind deshalb als Priorität umgesetzt, nicht als Prozentwert.
  - Monster laufen erst, wenn das Areal angedockt ist.
- **Fauna:**
  - Neue Riesenlibelle als großer Flieger in Wald und Küste: Sturzflug, ein bewegliches Ziel zum Anhaken.
  - Aschenfalke kreist jetzt über Landzunge und Kathedrale.
  - Bosse und Alphas wohnen in den neuen Arealen.
- **Tests:** `world_map_test`, `world_bounds_test`, `minimap_test`, `ecosystem_test`, `base_progress_test`,
  `transition_test` und `flying_enemy_test` sind auf die neue Karte umgestellt. Neu geprüft werden:
  - Grundrisse der Kathedralen-Areale.
  - Felsbogen als Rundweg um das Kirchenschiff.
  - Küste als zweiter Weg zum Festland.
  - Vorladen.

### 2026-12-15 – Grafik: Dark-Fantasy-Stein statt Prototyp-Raster
Erster Schritt zum Stil aus dem Grafik-Prompt (5 Style-Regeln). Bisher lag auf aller Geometrie das
Prototyp-Raster – deshalb sah das Spiel aus wie der Editor.
- **Neuer Welt-Shader `world_stone.gdshader`** ersetzt `proto_grid` überall (Sektoren, Pässe, Arena, Tunnel, Lager):
  entsättigte Grundfarbe (gedämpfte Welt), Steinblöcke im Mauerverband / Bodenplatten statt Gitterlinien
  (grobe Formen statt Mikro-Detail, weiter Tempo-Feedback), Flecken + Moos/Schmutz auf Oberseiten (Verfall),
  Rim-Light an Kanten.
- **Guardian mit Rim-Light** (Silhouette hebt sich von der Welt ab).
- **Licht/Atmosphäre:** gedämpfter, kühlerer Himmel und Nebel; doppelt so dichter volumetrischer Nebel
  (deutlichere Lichtkegel); etwas mehr SSAO, Kontrast und Bloom. Die Sättigung bleibt bei 1.0 – gedämpft wird nur
  die Welt, damit Spirits, Anker, Loot und Gefahren als Akzente herausstechen.
- Noch offen: neue Karte (Kathedrale, Felsbogen, Küsten-/Flusspfad) – wartet auf die Karten-Zeichnung.

### 2026-12-15 – Kamera nah am Guardian: Körper + Effekte blenden aus
- Rückt die Third-Person-Kamera näher als 3 m an den Guardian (typisch: Blick von unten, Kamera-Arm stößt
  an den Boden), werden Guardian, Klinge und seine Effekte (Slash-Bögen, Nachbilder, Spur, Funken, Staub,
  Bodenrisse, Brocken, Ringe) zunehmend durchsichtig – ab 1 m zu 90 %. Speedlines werden mit gedämpft, der
  Impact-Frame (Bild-Invertieren) entfällt in der Nähe. Seile, Regen, Schwebstaub und der Feld-Spirit bleiben sichtbar.
  Werte im Inspector am Guardian: `near_fade_start`, `near_fade_end`, `near_fade_max`.
- **Tests:** `guardian_feel_test` prüft das Ausblenden (nah: durchsichtig, Seile bleiben; zurück: wieder sichtbar).

### 2026-12-15 – EXE-Start: Fallback ohne Export-Vorlagen
**Bugfixes**
- **`start_game_exe.bat` brach ab, wenn keine EXE gebaut werden konnte** (z.B. nach Godot-Update auf 4.7.2
  ohne passende Export-Vorlagen). Jetzt startet es in dem Fall das Spiel direkt aus dem Projekt
  (wie `start_game.bat play`); der Hinweis auf die fehlenden Vorlagen bleibt sichtbar.

### 2026-12-13 – Feinschliff: EXE-Start, Zoom, Tod, Momentum, Crit, Loot-HUD, Ernte
**Bugfixes**
- **EXE startet nicht:** Das Spiel selbst läuft exportiert (Linux-Export hier 40 s ohne Fehler getestet).
  Ursache auf Windows-Seite: fehlende/unpassende Export-Vorlagen (keine EXE gebaut) oder ein stiller Absturz
  ohne sichtbare Meldung. Jetzt: `build_exe.bat` nennt Godot- und Vorlagen-Version, schreibt
  `builds/windows/export.log` und zeigt die Fehlerzeilen; zusätzlich entsteht `SpiritDrive.console.exe`.
  `start_game_exe.bat` prüft nach 6 s, ob das Spiel noch läuft – sonst startet es die Konsolen-EXE im selben
  Fenster (Fehler sichtbar). `start_game_exe.bat debug` = Konsolen-EXE mit `--verbose`. `start_game.bat` unverändert.
- **Kamera-Zoom stapelte sich:** Der FOV-Kick wurde jeden Frame auf das bereits gekickte FOV addiert.
  Jetzt Basis-FOV + Kick getrennt, Kick hart gedeckelt (`max_zoom_offset` = 10°) und klingt mit
  `zoom_return_speed` sauber zurück – Spammen addiert nicht mehr.
- **Tod bei 1 HP:** Monster-Treffer und Hitze klemmten die HP bei 1. Jetzt voller Schaden; bei 0 HP stirbt der
  Guardian (Seile los, Steuerung aus, Zeile „Du bist gefallen …“) und steht nach `death_respawn_delay` (2 s)
  am Spawn des Sektors mit vollen HP wieder auf.

**Momentum**
- Seil-Schwung baut Tempo ~2× langsamer auf (`rope_momentum_gain` 0.5 oberhalb `rope_gain_from` 25 m/s),
  dafür Höchsttempo 105 statt 75 m/s (`terminal_speed`) – lange Schwung-Ketten in weiten Arenen lohnen sich.
  Messung: 60 m/s nach 4.9 s (vorher 2.7 s), 90 m/s nach 12 s (vorher unerreichbar).
- Kampf-Dash (LMB auf Gegner): zusätzlicher Schub nach Entfernung (`combat_dash_per_m` 0.25, max 14 m/s).

**Crit (aufgeladener Schlag)**
- LMB beim Anflug halten (≥ 0.3 s) und kurz vor dem Gegner loslassen (≤ 0.35 s vor dem Einschlag, goldener
  Blitz + Klick zeigt das Fenster) → Crit: +15 % Schaden (`crit_damage_mult`), goldene Zahl mit „!“, großer
  Treffer-Burst, Druckwelle, Impact-Frame. Normale Klicks bleiben unverändert.

**Loot-Meldungen & Auftrags-Hinweis (oben rechts)**
- `+1 Stein (11)` unter dem Auftrag; gleiche Gegenstände kurz hintereinander zählen dieselbe Zeile hoch,
  jede Zeile blendet nach ~3.6 s aus (höchstens 5 Zeilen).
- Unter dem Auftrag stehen die Liefer-Bedingungen („Stein 2/3 · Holz 1/1 ✓“). Abgabebereite Aufträge
  rutschen nach vorn und leuchten gold („✓ Abgabebereit“).

**Grundlage: Ernte & Material**
- Erntestellen (Kräuter, Eisenerz, Kristall) je Region in den Sektoren: davor `[F] Ernten` → der Guardian
  hockt sich hin und schneidet mit dem Messer (0.7 s), +2 Material, Partikel-Stoß. Ohne Klinge keine Ernte.
- Material-Kategorien (Gestein, Erz, Kristall, Kraut, Holz, Monster-Beute). Kräuter mit Wirkungs-Typen:
  Heilkraut (Heilung), Windblatt (Haken-Boost), Glutwurz (Angriffs-Boost), Steinmoos (−10 % Schaden).
- Datenbasis für Alchemie-Rezepte (4 Tränke) und Waffen-Pfade: **Tempo** (Flinke Klinge, schneller Schwung,
  −15 % Schaden) gegen **Wucht** (Schwere Klinge, langsamer, +30 % Schaden). Flinke Klinge beim Schmied
  (2 Eisenerz, 1 Holz, 50 Gold).

### 2026-12-13 – Spiel als EXE, Slam, Impact-Frames, Grapple-Shift
**Spiel direkt als EXE (ohne Editor)**
- Neu: `export_presets.cfg` mit Preset **„Windows Desktop“** (eine EXE, Spiel eingebettet, ohne Tests/Tools).
- `tools/build_exe.bat` exportiert nach `builds/windows/SpiritDrive.exe` (erst in eine neue Datei – schlägt der
  Export fehl, bleibt die alte EXE spielbar) und merkt sich den gebauten Commit.
- `start_game_exe.bat`: holt den aktuellen Stand, baut nur bei neuem Commit neu und startet die EXE.
  `start_game_exe.bat nobuild` startet sofort. `start_game.bat` bleibt unverändert (Editor).
- Einmalig: Export-Vorlagen im Editor installieren (Editor > Export-Vorlagen verwalten). `builds/` ist ignoriert.

**Slam (Strg / Controller B, in der Luft)**
- Senkrechter Sturz mit mindestens 55 m/s (Seile lösen sich), Pose: Knie angezogen, Klinge über dem Kopf,
  dazu Nachbilder, Speedline-Stoß und FOV-Stoß.
- Aufschlag: Flächenschaden im Radius 4–9 m (wächst mit dem Tempo; Plunge-Formel × 0.6, am Rand 40 %),
  Gegner werden nach außen gestoßen, Schadenszahlen wie beim Messer. Danach kleiner Rückprall.
- Optik: Bodenrisse mit glimmendem Kern in Klingenfarbe, Brocken-Ring nach oben/außen, Staubring + Staubpilz,
  flache Druckwelle am Boden + Ring im Bild, Licht-Blitz, tiefer Doppel-Sound, Hit-Stop, starkes Wackeln.
  Abgefangen (Seil/Wand) = kein Aufschlag. Sehr harte Landungen ohne Slam reißen den Boden leicht.

**Treffer**
- **Impact-Frame**: bei Todesstoß, sehr schnellen Treffern und starkem Slam wird das Bild für einen
  Wimpernschlag invertiert (Anime-Look, läuft in Echtzeit auch während des Hit-Stops).
- Treffer geben zusätzlich einen Speedline-Stoß nach Tempo.

**Grapple-Shift**
- Seil rastet an der Welt ein: Zug-Ring Richtung Anker, Speedline-Stoß, leichter FOV-Stoß.
- **Ausklinken mit Schwung**: Wer mit ≥ 18 m/s loslässt, bekommt +5 m/s in Flugrichtung und etwas Auftrieb –
  dazu Druckring, Nachbilder und FOV-Stoß statt abruptem Ende.
- Übersicht (Tab) listet den Slam.

### 2026-12-13 – Beute fällt zu Boden, Staub & Brocken an Wand und Boden
**Monster-Beute fällt runter**
- Beute (`LootPickup.drop`) springt beim Erlegen kurz hoch, fällt mit Schwerkraft, prallt einmal ab und bleibt
  knapp über dem Boden liegen – auch wenn ein Flieger in der Luft stirbt. Liegende Beute dreht sich und wippt.
  Ohne Boden (Abgrund) verschwindet sie nach 8 s.

**Staub & Brocken (`CombatFX`)**
- **Landung**: Staubwolke wächst mit dem Aufprall-Tempo (Fall + Schwung): flacher Ring, aufsteigender Pilz,
  bei Schwung ein Spritzer in Laufrichtung; ab mittlerem Tempo fliegen Gesteinsbrocken und eine Staub-Schockwelle.
  Auch kleine Hüpfer wirbeln jetzt etwas Staub auf.
- **Wand**: beim Ansetzen zum Wall-Run eine Staubwolke aus der Wand + Brocken; während des Laufs Staubfahne an den
  Füßen und rieselndes Geröll (mehr bei mehr Tempo); beim Abspringen ein Staubstoß.
- **Laufen**: ab hohem Tempo zieht eine Staubfahne hinter den Füßen her.
- Staub sind jetzt weiche Billboard-Puffs (radialer Verlauf, weicher Übergang an Boden/Wand) statt harter Kugeln.

### 2026-12-13 – Sanctuary statt Enge-Raum, logischer Wall-Run, Felsstürze am Eingang, Geister-Spirits, Atmosphäre
**Wall-Run (Haltung korrigiert)**
- Der Guardian lehnte sich bisher **in** die Wand. Jetzt wie beim echten Wandlauf: Füße stemmen sich gegen die Wand
  (Modell rückt an die Wand), der Körper kippt **von der Wand weg**, die wandseitige Hand stützt sich an der Wand ab,
  der äußere Arm balanciert. Die Kamera neigt sich ebenfalls leicht von der Wand weg.

**HQ wird zum Sanctuary (`scenes/homebase_sanctuary.tscn`)**
- Statt eines 26 × 26 m-Raums, in den alles gequetscht war, ist der **ganze HQ-Sektor Schutzraum** (SafeZone 150 × 150 m).
  Jede Station hat ihr **eigenes Ruinen-Gebäude** auf der Fläche – Platz für spätere Gebäude-Aufträge mit Materialien:
  - **Guardian-Halle** (NW): großes Gebäude mit Tor und Sturz, halbes Dach, Bett + Tisch – innen Truhe + Ausrüstungsstand.
  - **Schrein** (NO): Plattform mit Rampe, Säulenring (teils gebrochen, eine umgestürzt) – Spirit-Altar in der Mitte.
  - **Schmiede** (SO): überdachte Halle mit offener Front, Esse mit Feuer, 26 m hoher Schornstein als Grapple-Anker.
  - **Markthalle** (SW): Dach auf Pfeilern, Rückwand, Kisten – Händler.
  - **Garten** (W): niedrige Mauer um die Beete; **Auftragstafel** am zentralen Platz mit der **Heiligen Flamme**.
  - **Nord-Tor** (Ankunft aus der Kathedralen-Höhle): Torpfeiler, heruntergefallener Sturz, Reste der Umfassungsmauer.
- Pflasterwege vom Platz zu jedem Gebäude und zu den Ausgängen, Feuerbecken (Flammen, Glut, warmes Licht) an Wegen und Toren.
- Geometrie in `scripts/homebase/sanctuary_ruins.gd`: ein StaticBody3D + ein MultiMesh, Wände in Stücke mit zerfallener
  Oberkante zerlegt. Die Außenlager nutzen weiter das kompakte `homebase_outpost.tscn`.
- Am Anfang sind die Stationen wie bisher Trümmer (Ausbau über Aufträge); die Gebäude stehen schon als Ruinen.

**Gesperrte Wege: Felssturz direkt am Eingang**
- Sperren (`ROCK_BLOCK`, `BURNABLE_GROWTH`, `CLASH_TREE`) sitzen jetzt an **beiden Eingängen** (6 m hinter dem Tor) statt
  in der Mitte – man läuft nie mehr in eine Sackgasse. Fels/Gestrüpp ist ein **Haufen aus Brocken** über den ganzen
  Querschnitt (später wegräumen/durchbohren); beim Freischalten sacken die Brocken weg.
- **Einbahn-Abkürzungen** (Zentrum → HQ, Gipfel → Senke): Am falschen Eingang liegt **Geröll** – vom HQ aus kommt man
  gar nicht erst in den Tunnel. Wer aus der richtigen Richtung durchkommt, stößt das Geröll von innen weg; danach ist die
  Abkürzung **beidseitig** offen (`WorldMapManager.is_shortcut_open`).

**Spirits als Geister (statt Tic-Tac-Kapsel)**
- Halb durchsichtiger Leib mit nachschwingendem Schweif, dunkle Geisteraugen, wabernde **Fresnel-Aura**
  (`assets/shaders/spirit_aura.gdshader`), aufsteigende Seelen-Funken und Licht in der Spirit-Farbe.
- Schwebt sanft auf und ab und neigt sich in die Flugrichtung (nur Optik). Kollision/Hitbox unverändert.

**Atmosphäre**
- Nacht wird wirklich dunkel (Nebel + Horizont in tiefem Blau statt hellem Tagesnebel); Morgen-/Abendrot färbt Himmel,
  Nebel und Sonne warm.
- **Regen** (Wetter Regen/Sturm) als Partikel um den Guardian, Tropfen verschwinden an Dächern (Heightfield-Kollision).
- Schwebender Staub/Pollen in der Luft rund um den Guardian; **volumetrischer Nebel** mit Lichtstrahlen (Forward+).

**Juicy Treffer**
- Jeder Treffer schlägt einen **Schockwellen-Ring** (größer mit Tempo).
- **Todesstoß-Finisher**: längerer Hit-Stop (0,18 s), großer Ring, doppelte Funken, weißer Blitz, stärkeres Wackeln + FOV-Kick.

**Tests:** Wall-Run-Haltung (Kopf weg von der Wand, Kamera-Neigung), Sperren an beiden Eingängen + Mitte frei,
Einbahn-Geröll + Öffnen von innen, Sanctuary-Layout (Abstände, Dach über Truhe/Schmiede, Altar erhöht, SafeZone),
Geister-Optik, Schockwellen-Ring + Todesstoß.

### 2026-12-12 – Guardian als Mensch mit Skelett, prozedurale Animationen, Grapple-Slash-Effekte, aufgeräumtes HUD
**Guardian-Modell (statt Kapsel)**
- Neues Low-Poly-Modell `assets/models/guardian.glb`: gepanzerter Mensch (Helm mit Visier, Schulter-/Knie-Panzer,
  leuchtende Akzente, Hüft-Werfer, Schal) mit **Skelett und Skinning** – 25 Knochen nach Godots
  `SkeletonProfileHumanoid` (Hips, Spine, Chest, … LeftUpperArm …, plus 3 Schal-Knochen). Die Datei lässt sich direkt
  in **Blender** öffnen (Armature + Vertex-Gewichte); Namen passen fürs spätere Retargeting (z. B. Mixamo).
- Erzeugt wird das Modell reproduzierbar von `tools/build_guardian_model.gd`
  (`godot --headless --path . --script res://tools/build_guardian_model.gd`).
- Die Kollisions-Kapsel bleibt unverändert – Movement und Hitboxen sind dieselben.

**Prozedurale Animationen (`GuardianAnimator`)**
- Idle-Atmen, Lauf-/Sprint-Zyklus (Schrittlänge wächst mit dem Tempo, beim Sprint „Ninja-Run“ mit Armen nach hinten),
  Neigung in Kurven, Lande-Federn je nach Fallhöhe.
- Sprung (Knie angezogen) → Fall (Arme aus), Wall-Run (Hand an der Wand, Körper kippt weg).
- Am Seil greift die Hand der jeweiligen Hüfte das Seil Richtung Anker, die Beine pendeln nach, der Körper kippt mit dem Schwung.
- Combat-Anflug: gestreckter Sturzflug wie ein Pfeil, linke Hand am Seil, Klinge weit zurückgezogen.
- Drei Slash-Varianten passend zur Combo (Vorhand, Rückhand, Überkopf); ab 28 m/s Anflug-Tempo dreht sich der ganze
  Körper als **Korkenzieher** durch den Schlag. Die Third-Person-Klinge sitzt jetzt in der rechten Hand.
- Der Schal weht mit der Geschwindigkeit nach hinten und flattert.

**Grapple-Slash**
- **Auto-Schlag beim Anflug:** LMB gehalten bis zum Ziel → der Schlag startet automatisch, sobald das Ziel (inkl. Ausholzeit)
  in Schlag-Reichweite ist – der Treffer landet mit vollem Anflug-Tempo, statt dass man am Gegner zerschellt.
  Loslassen vorher schlägt wie bisher sofort. Neu greifen erst nach erneutem Drücken (`auto_slash_on_arrival`).
- **Durchschnitt:** Schnelle Treffer (ab 25 m/s) lassen den Guardian 0,3 s durch den Gegner hindurchfliegen – der Schwung bleibt.
- Sichtbarer **Hakenflug**: Der Haken fliegt sichtbar zum Ziel (600 m/s, nur Optik), das Seil wächst mit; beim Einrasten
  Funken + Licht-Blitz, am Gegner zusätzlich FOV-Kick und kurzes Kamera-Wackeln.

**Effekte (`CombatFX`)**
- **Slash-Bogen** in Klingenfarbe (Shader `slash_arc.gdshader`), Größe und Helligkeit wachsen mit dem Anflug-Tempo.
- **Treffer:** Funken in Element-Farbe + weiß, Licht-Blitz, ab hohem Tempo ein **Kreuz-Schnitt** durch die Luft,
  **Hit-Stop** (30–110 ms) und Kamera-Wackeln, skaliert mit dem Tempo.
- **Speedlines** am Bildrand ab ~26 m/s (Shader `speed_lines.gdshader`), im Combat-Anflug stärker und eingefärbt;
  leuchtende Bewegungsspur hinter dem Guardian.
- **Landen/Springen:** Staub-Ring am Boden (stärker bei hohem Fall-Tempo), harte Landung = kurzes Kamera-Wackeln;
  beim Wall-Run zieht eine Staubspur an der Wand mit.
- Slash-Bogen liegt quer zum Blick (aus der Verfolger-Kamera gut sichtbar) und läuft auf Brusthöhe vor dem Guardian durch.
- Max. FOV bei Tempo von 102° auf 96° gesenkt, damit der Charakter im Bild bleibt.
- Licht: AgX-Tonemapping, SSAO, dezenter Bloom, etwas mehr Kontrast/Sättigung, wärmere Sonne, kräftigerer Himmel.
- **Nachbilder:** Im Combat-Anflug und bei schnellen Schlägen bleiben halbtransparente Abbilder der Pose in Klingenfarbe zurück.
- Dunkle Rand-Vignette bei hohem Tempo (Tunnelblick), leichte Kamera-Schräglage in Querbewegungen in der Luft.

**Sound (neu)**
- Synthetisierte Effekt-Sounds (`assets/audio/`, erzeugt von `tools/build_sfx.gd`): Haken-Abschuss („Zip“),
  Einrasten (metallisches Klink, am Gegner lauter), Slash-Schwung (tiefer + lauter bei Tempo), Treffer
  (ab hohem Tempo schwerer Treffer), Landung (je nach Fallhöhe).
- **Fahrtwind** als Schleife: Lautstärke und Tonhöhe steigen mit dem Tempo.

**Schwingen**
- Seil schwingt nach dem Einrasten sichtbar nach und hängt im Doppel-Tap-Fenster durch (nur Optik).
- Prolog ohne Haken: keine Haken-Klammern am Fadenkreuz; ohne Spirits kein „Befehl“-Text.
- First-Person: Slash-Bogen erscheint vor der Kamera, die alten Trail-Würfel werden dort ausgeblendet.
- Seil in voller Fahrt (ab 18 m/s) in der Luft losgelassen → **Salto vorwärts** mit angezogenen Knien
  (bricht ab, sobald ein neues Seil greift, man landet oder schlägt).

**Tests:** neue Suite `tests/guardian_feel_test.gd` (Skelett/Knochen, Laufzyklus, Slash-Arm, Hakenflug + Einrasten,
Auto-Schlag mit vollem Tempo + Durchflug, Effekte räumen sich auf, Uhr oben rechts, Tab-Übersicht, Tempo-Anzeige).

**HUD aufgeräumt**
- Große Uhr in der Mitte entfernt → kompakte Uhr **oben rechts**, darunter der Auftrag als rechtsbündiger Ziel-Tracker.
- Debug-Block rechts oben entfernt; diese Werte (Tempo, Zustand, letzter Treffer, Kamera, FPS) stehen jetzt in der
  **Übersicht auf Tab** (auch `+` / `Num+`): komplette Tastenbelegung + Status (Spirits, Befehl, Leben, Klima) + Live-Werte.
- Neues gezeichnetes Fadenkreuz (spreizt sich mit dem Tempo, dreht sich über einem greifbaren Gegner zum orangen X).
- Haken-Anzeigen als Klammern links/rechts ums Fadenkreuz (Seil = cyan, Combat = orange, Cooldown füllt sich auf).
- Unten Mitte: Tempo-Anzeige (m/s, wird ab 40 m/s orange) über einem schrägen HP-Balken (pulsiert bei < 30 %).
- Erzähl-Zeilen des Prologs stehen über dem Fadenkreuz statt darauf.

### 2026-12-12 – Lebensbalken statt HP-Zahl an allen Gegnern
- Trainings-Dummy, Trainings-Riesen, Alphas/Bosse (`BigMonster`) und die Fauna (Rudel, Flieger, neutrale Tiere)
  zeigen ihr Leben jetzt als **Lebensbalken** über dem Kopf statt als Zahl (`HealthBar3D`, Billboard-Shader
  `assets/shaders/health_bar.gdshader`, ein Material für alle).
- Jeder Treffer zieht den angerichteten Schaden direkt vom Balken ab; der gerade verlorene Teil leuchtet kurz
  **gelb** und läuft dann nach. Bei Rüstung zählt nur, was durch die Rüstung kommt.
- Neutrale Tiere zeigen den Balken erst nach dem ersten Treffer (kein Balken-Wald in der Wildnis);
  besiegte Gegner blenden ihn aus, Respawn/Heilung füllt ihn sofort wieder.
- Name, Rüstung, Zustand (z. B. „RUFT“) und „-Schaden“ stehen weiterhin als Text über dem Balken.
- Neuer Test `tests/health_bar_test.gd`.

### 2026-12-12 – Deep Dive 5: Prolog (Portal-Schlüssel, Ruinen-Altar, Guardian-Geschirr, Spirit-Statuen) + fliegende Gegner
**Neuer Einstieg: Prolog-Areal (`scenes/areas/prologue.tscn`, `Prologue`)**
- F5 startet jetzt `scenes/main.tscn` = `world.tscn` mit aktivem Prolog. `world.tscn` selbst startet wie bisher
  direkt in der Kathedralen-Höhle (Prolog dort inaktiv, entfernt sich sofort) – alle bisherigen Tests bleiben gültig.
- Man beginnt orientierungslos im Prolog-Feld: **ohne Geschirr, ohne Haken, ohne Klinge, ohne Spirits**.
  Reset (R) führt während des Prologs an dessen Start.
- Nähert man sich der Wiese vor der Ruine, **blitzt ganz kurz ein helles Portal auf** und ein **Portal-Schlüssel**
  fällt vor einem zu Boden (Rückbezug für das spätere Zeit-Paradoxon).
- Der Schlüssel öffnet das Süd-Tor der **Ruine** (wird verbraucht). Die Ruine ist der einzige Durchgang durch eine
  wandhohe Querwand – der Außenbereich im Norden ist nur durch sie erreichbar.
- Auf drei Sockeln liegen das **Guardian-Geschirr**, das **Alte Jagdmesser** (Grundschaden ×0,7) und die
  **Alten Hüft-Haken** (Seil-Reichweite ×0,8). Erst mit allen dreien öffnet sich das Nord-Tor.
- Draußen stehen drei **Spirit-Statuen** (Feuer, Wasser, Terra). Mit angelegtem Geschirr leuchten sie auf und lassen
  sich mit **[F]** aktivieren: Der Spirit ist frei (sofort auf dem Feld) und eine kurze Konfrontation beginnt –
  1. Befreiung: Boden-Adds (Nahkampf, Ausweichen), 2.: Boden-Adds + Luft-Schützen, 3.: Boden-Schützen,
  Sturzflieger und Luft-Schütze. Die nächste Statue erst nach der Konfrontation; Reihenfolge frei.
- Dreier-Set komplett → **Lichtimpuls**, der Chronist findet den Weg in die Basis (QuestLog-Infrastruktur
  `chronicler`), im Norden öffnet sich das Portal zurück an den Weltstart; das Prolog-Areal wird danach entladen.
- Das Story-HUD zeigt während des Prologs dessen aktuelles Ziel (inkl. „Wehre die Angreifer ab (n übrig)“).

**Fliegende Gegner (Luft-Adds, neue Fauna-Sorte `FLYER`)**
- **Aschenfalke** (Feuer, Sturzflug), **Grathabicht** (Terra, Sturzflug), **Nebelschwinge** (Wasser, Luft-Beschuss).
  Keine Schwerkraft: sie kreisen im Luftraum über ihrem Heimpunkt bzw. über dem Guardian – auch wenn er schwingt.
- **Sturzflug:** kreist 12 m über dem Ziel, leuchtet kurz auf und stürzt auf einer festen Bahn auf den
  vorausberechneten Punkt (Treffer = Schaden + Stoß, in der Luft auch Momentum-Verlust). Wer ausweicht, lässt ihn
  in den Boden krachen; ein Treffer im Sturz holt ihn herunter – beides betäubt ihn kurz am Boden (Konter-Fenster).
- **Luft-Beschuss:** hält 10 m Höhe und ~14 m Abstand und stört mit Momentum-Schüssen (wie die Fernkampf-Rudel).
- **Riskantes Grapple-Ziel:** Flieger sind anvisierbar und greifbar; hängt ein Seil an ihnen, greifen sie sofort an.
- Ökosystem: offene oder vertikale Wildnis-Sektoren (Wiese, Dünen, Küste, Gipfel, Fels, Monolithe …) bekommen einen
  kleinen Schwarm in Flughöhe (zählt zum Dichte-Deckel, Lager bleiben friedlich). Beute: **Feder**.

**Kontrollierte Eingriffe in Bestehendes**
- `GuardianProgress`: Slot `harness`, optionale Werkzeug-Stärke `power` (relativ umgerechnet, Schmiede-Upgrades bleiben),
  `has_tool()`, `strip_tools()`. `GuardianController`: Seil/Messer nur mit Werkzeug am Geschirr (`has_tool`),
  `set_spawn_point()`. Standard-Ausrüstung hat das Geschirr – ohne Prolog ändert sich nichts.
- `SpiritRosterComponent`: `clear_spirits()`, `add_spirit()` (Roster wächst Spirit für Spirit).
- `Creature`: Zielverlust-Prüfung als `_target_lost()`, Vorhalt als `_lead_point()` (auch vom Fernkampf genutzt).

**Tests:** neue Suites `tests/prologue_test.gd` (kompletter Prolog-Ablauf in der echten Hauptszene) und
`tests/flying_enemy_test.gd` (Katalog/Verbreitung, Schweben, Luft-Positionierung, Luft-Schuss, Sturzflug-Treffer,
Ausweichen/Absturz, Konter, Grapple-Reaktion). `ecosystem_test` prüft Luft-Adds in einem echten Gipfel-Sektor.

### 2026-12-12 – Fix: Absturz, wenn der eingehakte Gegner stirbt
- Crash „Left operand of 'is' is a previously freed instance“ behoben: Hing ein Seil an einem Gegner, der dann
  starb (z. B. ein gerufenes Add im Groß-Monster-Kampf), prüfte `GrappleHook.update_bends` jeden Frame
  `target is CollisionObject3D` auf dem gelöschten Objekt. Jetzt erst Gültigkeit prüfen; ein totes Ziel wird
  vergessen und das Seil hängt am letzten Punkt weiter.
- Gleiche Fehlerklasse vorsorglich behoben: `GuardianController.hit_receiver_of` (u. a. beim Anflug-Schub auf
  den Hard-Lock) nimmt das Ziel untypisiert entgegen und liefert für freigegebene Ziele `null`.
- Regressionstest in `tests/spirit_entity_test.gd` erweitert.

### 2026-12-12 – Fix: Absturz, wenn ein Gegner stirbt, den der Feld-Spirit gerade im Visier hat
- Crash „Invalid type in function '_valid' … (previously freed)“ behoben: Stirbt ein Gegner (durch dich oder
  den Spirit), hielt der Feld-Spirit ihn noch als Ziel. Die Prüf-Funktionen hatten einen typisierten Parameter –
  Godot wirft dann schon beim Aufruf mit einem freigegebenen Objekt einen Fehler, bevor die Gültigkeitsprüfung
  greift. `SpiritEntity._valid/_pick` und `GuardianController._fire_combat_hook` (Doppeltipp aufs Combat-Seil
  eines toten Ziels) nehmen das Ziel jetzt untypisiert entgegen und verwerfen es sauber.
- Regressionstest in `tests/spirit_entity_test.gd` (Ziel wird freigegeben, Spirit kehrt zu FOLLOW_PROTECT zurück).

### 2026-12-11 – Deep Dive 4: Kleeblatt-Weltstruktur, Schwung-Übergänge, Rückzugsnischen, Weltgrenzen
**Lückenlose Weltgrenzen (kein Herausfallen, kein Abkürzen)**
- Sektor-Randwände sind jetzt mindestens 60 m hoch und immer 25 m höher als die höchste Säule. Über jedem
  Tor schließt ein Sturz die Wand ab 30 m; oben liegt eine unsichtbare Decke (eigener Physik-Layer: der
  Guardian prallt ab, der Haken greift dort nicht).
- Jeder Übergang dichtet die Tor-Lücke mit einem **Torrahmen** ab (Felspässe: Rahmen-Boxen; Tunnel und
  Höhlen-Drop: CSG-Platten, aus denen die Röhre ausgeschnitten wird). Die Ritzen rund um die Tunnel-Röhre
  sind damit zu; die Tunnel-Barriere deckt jetzt den ganzen Querschnitt ab.
- Felspässe und der lange Weg haben hohe Felswände und eine unsichtbare Decke auf Wandhöhe – man kann nicht
  mehr nach ein paar Metern über die Kante ins Leere oder ins Nachbar-Areal schwingen.
- **Absturz-Rettung** (WorldMapManager, für alle Guardians): Wer 40 m unter den tiefsten geladenen Boden fällt,
  landet wieder auf seiner letzten sicheren Bodenposition (sonst am Spawn des Sektors).

**Schwung-Übergänge: höher, breiter, länger, geschlängelt**
- Canyon 24 m breit / 32 m Wände / ~350 m, Klamm 14 / 50 / ~235 m, Serpentine 18 / 36 / ~465 m mit starken
  Schwüngen, Steilpass 18 / 38 / ~235 m (+40 m), langer Weg 22 / 30 / ~555 m. Tor-Lücken 26 × 30 m.
- Kurven sind so weit, dass man sauber durchschwingt (Krümmungsradius ≥ halbe Breite + Wand + 2 m), und so
  geschwungen, dass man vom Eingang nicht bis zum Ausgang durchblickt. Wandsegmente dichter (keine Ritzen
  in den Außenkurven).
- Der lange Weg ist jetzt ein langer, hoch umwandeter RockPass (eigenes Skript `LongTrailTransition` entfällt).
- **Laden entlang des Übergangs:** Das Ziel wird beim Eintritt asynchron geladen und dockt bei *allen*
  Übergängen zuerst nur als Grob-Stufe an; die Details entstehen ab der Mitte (langer Weg: ab 80 %).

**Kleeblatt: Themen, Freischaltung, Nischen**
- Jede Schleife hat ein Profil (`WorldSectorData.LOOP_THEMES`): **Wald**, **Küste** (Meer, Sumpf, Fluss –
  Flussmündung, Fischerdorf, Brandungsgrotte), **Gipfel** (Berganstieg zum verschneiten, kälteren Gipfelgrat;
  Vorgebirge milder, Gletscherspalte am kältesten), **Wüste/Fels**.
- **Schrittweise Freischaltung** (`SectorLink.unlock_quest` / `unlock_essences`, geprüft bei jedem erledigten
  Auftrag und jeder neuen Spirit-Essenz): Zu Beginn ist nur die Wald-Schleife offen. „Funken am Amboss“ räumt
  die Felsen vor der Wüste, die 1. Essenz (Glutmutter) brennt das Gestrüpp vor der Küste und dem Verborgenen
  Hain weg, die 2. öffnet den Berganstieg, die 3. Senke, Adlerhorst und Gletscherspalte, die 4. die Krypta.
  Jedes Boss-Revier ist erreichbar, bevor sein Boss freigeschaltet wird.
- Jede Schleife hat **zwei oder mehr äußere Nischen** mit Zweck (Ruhe, Rohstoffe, Futter, Anomalie). Neu:
  Brandungsgrotte (Küste), Gletscherspalte (Gipfel), Glaskrater (Wüste).
- **Rückzugs-Ausbuchtungen** in allen Boss-Arenen: angeschlagene Groß-Monster ziehen sich in die Ausbuchtung
  hinter der Randwand zurück und ruhen dort, statt die Arena zu verlassen.

**Tests:** neue Suite `tests/world_bounds_test.gd` (Themen, Nischen, Ausbuchtungen, Freischaltung,
Pass-Formen/Krümmung/Sichtlinie, Strahl-Sonden aus allen Übergängen und Sektoren samt Übergängen, Decke,
Absturz-Rettung). `transition_test` prüft zusätzlich die Grob-/Detail-Staffelung an jeder Verbindung.

### 2026-12-11 – Deep Dive 3: Lebendiges Ökosystem, Rudel, Alpha-Predatoren, 9 Spirit-Hauptbosse
**Ökosystem (`Ecosystem`, Knoten in `world.tscn`, kein Singleton)**
- Jeder geladene Wildnis-Sektor bekommt eine neutrale Gruppe seiner Region und (außer in Lager-Sektoren)
  ein kleines Rudel, ggf. ein Groß-Monster. Höchstens 10 Tiere pro Sektor; HQ/Kathedrale bleiben leer,
  Lager friedlich (nur neutrale Tiere). Entladen = Tiere weg, ihre Population bleibt.
- **Population je Art:** Erlegen senkt sie, pro Spieltag wächst sie nach, nie unter ein Minimum – jede Art
  (auch die eines besiegten Bosses) bleibt Teil der Welt. Gruppengröße folgt Population und Tageszeit/Wetter
  (nachts mehr Tiere).
- Alle Arten datengetrieben in `data/ecosystem/fauna_catalog.tres` (`CreatureData`/`FaunaCatalog`).

**Neutrale Fauna:** Moosgrasser (Fell, Dung) und Dungkäfer (Chitin, Dung). Grasen um ihren Heimpunkt,
hinterlassen ab und zu Dung für den Garten (max. 2 Haufen), fliehen vor Rudeln, Groß-Monstern und dir.

**Spirit-geprägte Rudel (9, je Spirit eines, je genau ein Profil)**
- **Fernkampf** (Funkenspeier, Lichtsirre, Tickkäfer): halten 10–18 m Abstand, leuchten kurz auf und schießen
  mit Vorhalt – nur 2 Schaden, aber in der Luft/am Seil kostet ein Treffer 45 % deines Tempos.
- **Wandklammern** (Felskraller, Schattenschleicher, Knochenkriecher): rückt ein Groß-Monster an, klettern sie
  an die nächste Wand und warten; sobald das Monster kämpft, springen sie ab und greifen ein.
- **Defensiv** (Strudelmolch, Waagwächter, Dornhüpfer): halten Stellung (am Groß-Monster bzw. Heimpunkt) und
  greifen erst an, wenn das Monster kämpft, du die Stellung betrittst oder das Rudel getroffen wird.
- Ohne Kampf bedrängen Rudel neutrale Tiere (verscheuchen, kein Schaden). Ein Treffer alarmiert das ganze Rudel.
- Monster-Schaden tötet vorerst nicht (stoppt bei 1 HP), solange es keinen Tod-/Respawn-Ablauf gibt.

**Alpha-Predatoren (`BigMonster`):** Aschenhauer (Stamm 2), Moorschlinger, Grathorn, Dornenbrecher. Jagen und
reißen neutrale Tiere (gerissene Tiere geben keine Beute). Loot: **Alpha-Fell, Alpha-Horn, Alpha-Kern**.

**9 Spirit-Hauptbosse („Muttertiere“, je Spirit einer)**
- Glutmutter Ignara, Gezeitenmutter Maraya, Felsenmutter Terragon, Lichtmutter Solenne, Schattenmutter Nyxara,
  Waagmutter Aequis, Wurzelmutter Verdana, Zeitmutter Chronara, Knochenmutter Morwen – jede mit Zuhause in der
  Welt und rufbarem Rudel ihres Spirits.
- **Schrittweise Freischaltung:** Boss n braucht den Sieg über Boss n−1, einzelne zusätzlich einen Hauptauftrag
  (Glutmutter nach „Erwachen“ – also direkt anspielbar in Stamm 3; Gezeitenmutter nach „Funken am Amboss“,
  Lichtmutter nach „Härteres Eisen“, Wurzelmutter nach „Meisterstück“).
- **Sieg = Essenz zurück:** der zugehörige Spirit macht bei jedem Guardian dauerhaft ×1,2 Schaden
  (Waffe und Feld). Ein besiegter Boss kehrt nicht zurück, seine Art lebt weiter.

**Kampf gegen Groß-Monster**
- **Rüstungszonen** (Kopf, Torso, Arme, bei Bossen auch Beine): Treffer gehen in die Zone des getroffenen
  Lock-Punkts. Reiner Stahl bricht sie mit Armor-Break-Bonus, gesockelte Spirits prallen ab. Gebrochene Zone =
  freigelegte Stelle: glüht in Element-Farbe, ×1,5 Trefferpunkt-Faktor, Säulen-Vorteil/Combos wirken voll.
  Spirit-Treffer zählen auf den Torso.
- **Ruf & Aufglühen:** nach 3 s Kampf, Cooldown frei und mit Platz im Raum: Schrei („!! RUFT DAS RUDEL !!“)
  oder Meditation („~ sammelt sich ~“) – die Element-Aura blüht in beiden Fällen hell auf (Emission + Licht).
  Danach 2–3 Adds der eigenen Rudel-Art, nie mehr als 6–8 Rudel-Tiere im Raum. **Unterbrechen:** 4 % Max-HP
  Schaden im Telegraph oder ein Zonen-Bruch → Ruf abgebrochen, nur 60 % Cooldown.
- **Nahkampf:** sichtbares Ausholen („! HOLT AUS !“), dann Schlag mit Hochschleudern.
- **Rückzug:** unter 30 % HP zur nächsten Schlafnische – auch über `monster_only`-Wege (z. B. Tiefer Wald →
  Seeufer → Schilfbucht). Verlässt es den Sektor, ruht es dort weiter und taucht beim nächsten Laden schlafend
  auf (regeneriert bis 70 %, wacht bei Treffern/Annäherung auf). Ohne Weltkarte ruht es am Rückzugsort.

**Kontrollierte Eingriffe in Bestehendes**
- `KnifeCombat.element_multiplier(target, point)` und `SpiritRosterComponent.is_armored/pillar_factor_against`
  kennen optional den getroffenen Lock-Punkt (zonen-genau); ohne Punkt verhält sich alles wie bisher.
- Essenz-Bonus in Messer und Feld-Spirit; Guardian in Gruppe `guardian`; neue Materialien in `GuardianProgress`.

**Tests**
- Neu: `tests/fauna_test.gd`, `tests/big_monster_test.gd`, `tests/ecosystem_test.gd`.

### 2026-12-11 – Deep Dive 2: Spirit-Zirkel, Befehlsrat, Elementar-Combos, Klima
**9 Spirits in drei Zirkeln**
- Zirkel 1 (Ur-Elemente): Feuer, Wasser, **Terra** (vorher „Erde“). Feuer nutzt zusätzlich Blitz/Entladung,
  Wasser Eis/Frost.
- Zirkel 2: Licht, Schatten und neu **Balance** (Gleichgewicht, ersetzt Schwerkraft; Tag `equilibrium`,
  `data/spirits/balance.tres`).
- Zirkel 3: Zeit, Leben, Tod. Säulen-Vorteil (Schere-Stein-Papier) bleibt unverändert.

**Fähigkeiten (`SpiritAbility`)**
- Jeder Spirit hat einen Pool aus 4 Fähigkeiten, davon 3 ausgerüstet (Standard: die ersten 3).
  `SpiritRosterComponent.equip_ability()` tauscht pro Spieler (Spirit-Ressourcen bleiben unverändert).
- Der Feld-Spirit wechselt im Angriffs-Takt zwischen Basis-Lunge und seinen Fähigkeiten (Slot-Reihenfolge,
  eigene Cooldowns). Jedes neue Ziel wird mit der Basis-Lunge eröffnet.
- **Heil-Logik:** geheilt wird erst, wenn das schwächere Ziel (Guardian oder Spirit) unter 50 % HP fällt –
  und nur auf 60–65 % (Defensiv: bis 70 %). Keine Vollheilung, kein Dauer-Spam (Cooldown 16–20 s).
  Heiler: Wasser (Quellwasser), Terra (Moospolster), Licht, Balance, Zeit, Leben.
- Der Feld-Spirit hat jetzt eigene HP (`SpiritEntity/Health`).

**Befehlsrat (Taste C / D-Pad runter, im HUD über den Spirit-Slots)**
- **Unterstützen** (Standard): Hard-Lock, sonst das Ziel, das du gerade grappelst oder mit dem Messer triffst –
  bis es down ist oder du wechselst; sonst Bodyguard wie bisher.
- **Adds:** kleinstes Ziel (niedrigste Max-HP) im Umkreis von 30 m, Hard-Lock auf den Boss ändert das nicht.
- **Defensiv:** bleibt bei dir, greift nur Bedrohungen in deiner Nähe an, heilt etwas höher.
- **Frei:** sucht sich selbst das nächste Ziel im Umkreis von 35 m.

**Status-Zustände & Combos (`StatusEffects`)**
- Fähigkeiten legen zeitlich begrenzte Zustände aufs Ziel (6 s): Durchnässt, Brennend (8 Schaden/s),
  Unterkühlt, Geladen, Geschwächt (+25 % Schaden). Keine dauerhaften Boden-Flächen.
- Combos (verbrauchen beide Zustände, Bonus auf den auslösenden Treffer): Nass + Blitz = **Kurzschluss** ×2,
  Brennend + Frost = **Thermoschock** ×1,8, Brennend + Schock = **Überladung** ×1,6,
  Nass + Frost = **Schockfrost** ×1,5, Brennend + Nass = **Verdampfen** ×1,3.
- Splash-Fähigkeiten (z. B. Flutwelle, Lavafontäne, Erdbeben) treffen alle Gegner im Radius.
- **Am Monster sichtbar:** pro Zustand ein kleiner Partikel-Emitter (Tropfen, Glut, Flocken, Funken,
  Schwaden; 16 Partikel) plus Einfärbung (nass = dunkler/bläulich, Frost = heller). Combo = kurzer Funkenstoß.

**Klima (`ClimateComponent`, Kind `Climate` am Guardian)**
- Temperatur = Region (Wüste 34°, Berg 2°, Sumpf 22°, Hardcore Vulkan 48° / Eis −18° …) ± 8° Tageszeit
  + Wetter (Klar +2 … Sturm −6).
- **Hitze** ab 38°: erst 0,5 HP/s, nach 20 s 3 HP/s. Tötet vorerst nicht (stoppt bei 1 HP), solange es
  keinen Tod-/Respawn-Ablauf gibt.
- **Kälte** ab 0°: alle 20 s eine Stufe mehr (I–III), Lauf-Tempo und Seil-Winde ×0,85 / ×0,7 / ×0,55.
  Einziger Eingriff ins Movement: `climate_factor()` auf Ziel-Tempo am Boden und Winde.
- Konter: Lager/SafeZone = angenehm, Wasser-Spirit auf dem Feld kühlt 12°, Feuer-Spirit wärmt 12°.
- HUD: „Hitze II 44°“ / „Kälte I −3°“ unter den Haken, nur wenn aktiv.

**Tests**
- Neu: `tests/spirit_circles_test.gd`, `tests/squad_command_test.gd`, `tests/status_climate_test.gd`.
- `spirit_system_test` auf Balance umgestellt.

### 2026-12-10 – Deep Dive 1: Ruinen-Basis, Aufträge, Garten, Tag/Nacht
**Prolog & Ruinen-Homebase**
- Start mit kurzem Erwachen-Prolog (Text blendet ein/aus, Steuerung bleibt frei). Erster Hauptauftrag
  „Erwachen“: durch den Tunnel zur Basis, erledigt beim Betreten der HQ-SafeZone.
- Die Basis startet als Ruine: Schrein-Altar, Zimmer, Schmied, Händler und Garten sind Trümmerhaufen
  („Verfallen – siehe Auftragstafel“, keine Collision, Fenster öffnet nicht). Nur die neue **Auftragstafel** steht.
- Ruinen-Start auch im Inventar: Truhe leer, Rucksack nur mit Riesen-Splitter (Klinge, Haken, Titan-Set werden geschmiedet).
- Camp-Layout: eigenes **Zimmer** (Ecke +X/−Z, Wände + Tür) mit Truhe und **Ausrüstungsstand**; **Spirit-Schrein**
  als eigene Nische um den Altar (Rückwand + Seitenpfeiler), klar getrennt vom Zimmer.

**Aufträge & Ausbau (`QuestLog`, Knoten in `world.tscn`, kein Singleton)**
- Hauptaufträge: Erwachen → Ein Dach über dem Kopf (Zimmer) / Der stille Schrein (Altar) → Funken am Amboss
  (Schmied 1) → Härteres Eisen (Schmied 2).
- Nebenaufträge (Händler/Gärtner): Händler auf Durchreise (Händler) → Versorgungsweg (Schnellreise) →
  Meisterstück (Schmied 3); Ein Fleck Erde (Beet 1) → Zweites Beet.
- Ablauf: gesperrt → verfügbar → annehmen → abgeben (Material) → erledigt (+ Gold). Der Ausbau ist Welt-Zustand
  und überlebt das Ent-/Laden des HQ.
- **Truhen-Zugriff:** Kosten (Lieferungen, Schmied, Dünger) zählen Rucksack **und** Truhe – kein Hin-und-Her-Schleppen.
  Neuer Schmied-Tab „Truhe“: Inhalt einsehen und direkt anlegen.
- **Schmied-Stufen:** Upgrades stufenweise (Stufe n braucht Schmied-Ausbau n; Set-Effekt ab Stufe 2), neuer Tab
  „Herstellen“: Schwere Klinge (1), Leicht-Haken (2), Titan-Set (3) – Ergebnis landet in der Truhe.
- **Schnellreise** zusätzlich erst mit Versorgungsweg (`WorldMapManager.has_supply_route()`), weiterhin nur aus einer SafeZone.
- **Loot draußen:** Jeder geladene Sektor streut Material seiner Region (Holz, Stein, Dung, Riesen-Splitter) in die
  säulenfreien Zonen vor den Exits (`LootPickup`); Berühren legt es in den Rucksack.

**Garten (`Garden` + `GardenStation`)**
- 1–2 Beete (Ausbau), Saat Heilkraut → Heiltränke, Glutbeere → Elementar-Gel (Alternative zum Händler).
- Reif nach **2 abgeschlossenen Aufträgen** (Haupt oder Neben). Ohne aktiven Auftrag zählt Zeit draußen
  (außerhalb jeder SafeZone): ½ Spieltag = 1 Auftrag, zwei lange Ausflüge machen die Ernte reif.
- Dung: einmal pro Pflanzung entweder +2 Ertrag oder +1 Auftrag Reife.
- Stadien eingesetzt / keimt / wächst / reif, sichtbar an der Pflanzenhöhe. Der Gärtner sagt es in eigenen Worten
  („Gerade erst eingesetzt, das braucht noch ein wenig“, „Wir sind schon gut dabei, bald können wir ernten“).

**Tag/Nacht & Wetter (`DayNightCycle`)**
- 24 min Echtzeit = 1 Spieltag (Start 07:00). Phasen Morgengrauen / Tag / Abenddämmerung / Nacht.
- Sonne wandert und wird nachts zu schwachem blauem Mondlicht, Himmel dunkelt ab.
- Wetter je Tag (reproduzierbar per Seed): Klar, Bewölkt, Nebel, Regen, Sturm → Nebeldichte und Licht.
- `monster_modifiers()`: Spawn-Rate, Aggression, Sicht je Phase × Wetter (nachts mehr/aggressiver, Nebel = schlechte Sicht)
  – als Abfrage für die Sektor-Monster, sobald es sie gibt.
- **HUD-Uhr** oben mittig: Halbkreis-Himmel, Sonne tagsüber / Mond nachts, Überblendung in der Dämmerung,
  darunter „Tag n · hh:mm · Wetter“ und der aktuelle Auftrag.

**Tests**
- Neu: `tests/base_progress_test.gd`, `tests/garden_test.gd`, `tests/day_night_test.gd`.
- `homebase_test` baut alle Stationen vorab aus (6 Stationen, Schmied mit 5 Tabs); `world_map_test` setzt den Versorgungsweg.

### 2026-11-19 – Minimap + Vollkarte
- **Minimap** unten rechts (immer an): Ausschnitt um den aktuellen Sektor und alle angrenzenden Sektoren,
  der Rest der Karte abgedunkelt. Der Ausschnitt gleitet beim Sektorwechsel weich mit.
- **Vollkarte** (M / D-Pad hoch, `toggle_map`): ganzes Kleeblatt mit allen Sektornamen als Overlay.
- Sektoren farbig nach Region (kleiner = Dead-End-Nische), weißer Ring = aktueller Sektor, Quadrat = Lager
  (gefüllt = gebaut), rote Linie = gesperrter Übergang, Pfeil = Einbahnstraße; Monster-Pfade nicht sichtbar.
- Spieler-Punkt: im Sektor auf dessen Kartenposition, im Übergang anteilig entlang der Verbindung.
- Da die Sektoren zur Laufzeit relativ aneinander andocken, hat jeder Sektor eine feste Kartenposition
  (`WorldSectorData.map_position`, Kleeblatt-Layout: HQ unten, Stängel hoch zum Zentrum, 4 Blätter).
- `WorldMapManager.current_sector()` / `gates()` als Abfragen für die Karte.
- Fix Loading Gate: Wer zum ersten Mal mitten in einem Übergang auftaucht, galt fälschlich als „von der
  leeren Seite kommend“ (Ziel wurde nie geladen). Jetzt endet ein Durchgang nur, wenn man ihn an einem Ende
  verlässt oder weit weg ist (Reset/Teleport); wer mitten drin herausschwingt, setzt ihn fort.
- Neuer Test `tests/minimap_test.gd`; Transition-Test prüft das Herausschwingen auf dem langen Weg.

### 2026-11-19 – Phase 3G: Einbahn-Blockaden behoben, Felspass-Varianten, lange Wege
**Unsichtbare Einbahn-Blockaden (3 Ursachen)**
- **Ungebaute Lager:** Das ausgeblendete Camp-Prefab (Zentrumslager + 4 Vorposten) behielt seine CSG-Wände –
  `visible`/`process_mode` schalten CSG-Collision nicht ab. Von −Z kam man durchs unsichtbare Tor hinein und
  prallte an der Rückwand ab, von den anderen Seiten schon außen. Jetzt wird `use_collision` der CSG-Wurzeln
  mitgeschaltet (`WorldMapManager.apply_camp_state`).
- **Tunnel-Tor B:** Die gebackenen Up-Vektoren der `Curve3D` drehten sich in der S-Kurve auf; am Tor B war der
  Rahmen ~60° gerollt. Röhre und Barriere standen schief, der Röhrenboden lag ~2 m unter der Torschwelle →
  hinein ging, heraus nicht. Kurven jetzt ohne Up-Vektoren (Rahmen bleibt aufrecht), CSG mit
  `PATH_ROTATION_PATH`. Außerdem gerade Endstücke an beiden Toren (vorher tauchte die Kurve dort ~0,9 m
  unter den Sektor-Boden → Stufe an der Schwelle).
- **Umkehren im Übergang:** Wer nach der Biegung umdrehte, stand vor der geschlossenen Barriere der schon
  entladenen Herkunft. Jetzt wird die Herkunft neu geladen (`RETURN_FRACTION` 20 %), die Gegenseite wird
  zur neuen Herkunft und entladen. Wiedereintritt mitten im Durchgang (z. B. nach einem Schwung über die
  Wände) erkennt die Richtung an der geladenen Seite; offene Übergänge haben einen größeren Fangradius.

**Felspass-Varianten** (Szenen `scenes/transitions/rock_pass_*.tscn`, Auswahl über `SectorLink.pass_variant`)
- Canyon 20 m breit / 14 m Wand / flach geschwungen / Bögen alle 45 m hoch oben.
- Klamm 9 m / 28 m / fast gerade / einseitige Überhänge alle 16 m tief unten.
- Serpentine 13 m / 18 m / vier Kehren ±20 m / Bögen alle 30 m knapp unter der Kante.
- Steiler Aufstieg 12 m / 20 m / +30 m Höhe / Überhänge alle 22 m auf halber Höhe.
- Über die Karte verteilt (Canyon 5×, die anderen je 4×), 4 Regionen mischen mehrere Varianten.

**Langer Weg (`LongTrailTransition`, Typ `LONG_TRAIL`)**
- ~370 m offener Weg mit Randsteinen und Steinmännchen als Anker. Beim Betreten dockt das Ziel sofort an,
  aber nur als Grob-Stufe (`WhiteboxSector`: Boden, Wände, höchste Landmarken) – von weitem sichtbar.
  In den letzten 20 % wird die Detail-Stufe gebaut (vorher existiert sie nicht: kein Speicher, keine
  Collision). Die Herkunft wird erst nach 50 % entladen.
- 4 lange Wege: Flachland → See, Ruinen ↔ Dorf, Nordterrasse → Vorgebirge, Südterrasse → Felswüste.

**Tests**
- Neu `tests/transition_test.gd`: alle 35 Spieler-Verbindungen per Kapsel-Sweep hin und zurück (beide Seiten
  geladen), Umkehr je Verbindung, ungebaute Lager ohne Wände, Varianten-Kennwerte + Zuweisung, langer Weg
  (Grob → Detail, Entlade-Zeitpunkt, Sichtlinie zur Landmarke, keine verwaisten Nodes).

### 2026-11-19 – Phase 3E: Kleeblatt-Weltgerüst, blockierte Übergänge, ausbaubare Lager
**Welt-Graph (datengetrieben, `data/world/kleeblatt_world.tres`)**
- `WorldMapData` (Sektoren + Links, Breitensuche `find_path`, `neighbors`), `WorldSectorData` (Region, Szene,
  Dead-End, Tags, Lager), `SectorLink` (Übergangs-Typ, Sperre, `one_way`, `monster_only`). Keine feste
  Sektor-Zahl: Sektoren/Links im Inspector ergänzen oder löschen genügt.
- 30 Sektoren / 39 Links: HQ + Kathedralen-Höhle, Stängel (4 + Moosnische), Zentrum (Kreuzung mit
  Zentrumslager, Nord-/Südterrasse, Tiefe Senke), 4 Schleifen mit je 1–2 Dead-End-Nischen:
  Natur (Waldrand, Tiefer Wald `hidden_adds`, Flachland `flying_grapple_minions`, Seeufer),
  Sumpf (Sumpfrand, Ruinen, Zerfallenes Dorf), Berg (Vorgebirge, Steilwand, Gipfelgrat → Einbahn-Drop in
  die Tiefe Senke), Wüste (Felsen → Sand → Dünen → Monolithenfeld, `monolith_anchors`).
- 4 Monster-Pfade (`monster_only`), 2 Einbahn-Shortcuts (Gipfel → Senke, Zentrum → HQ).
- Platzhalter `data/world/hardcore_contrast_map.tres` (deaktiviert) + Regionen `HARDCORE_FIRE/ICE`.

**Übergänge & Streaming**
- Neues `SeamlessLoadingGate` (Basis aus dem Tunnel herausgelöst, Ablauf unverändert): Andocken über
  Exit-Marker `Exits/<Nachbar>`, Einbahn (`one_way_from`), Sperren. Tunnel-Anker liegen jetzt an den Toren.
- Neu: `RockPassTransition` (offene Schlucht, Felsbögen als Anker) und `SlopedCaveShortcut` (abfallende
  CSG-Höhle).
- `WorldMapManager` (Knoten in `world.tscn`, kein Singleton): setzt beim Laden eines Sektors dessen
  Übergänge an die Exit-Marker und gibt sie wieder frei → nur das aktive Areal im Speicher.
- 29 Whitebox-Sektoren (`scenes/areas/world/`, `WhiteboxSector`): Boden, Randwände mit Toren, Säulen/Monolithe
  (ein Body, ein MultiMesh). Das HQ ist ein Sektor mit dem unveränderten Homebase-Prefab als `Camp`.

**Blockierte Übergänge (`GateBlockType`)**
- `NONE`, `ROCK_BLOCK`, `BURNABLE_GROWTH`, `CLASH_TREE`: Hindernis mit Collision in der Mitte, das Gate
  lädt nichts. `unlock_gate()` / `WorldMapManager.unlock_link()` räumen es weg bzw. lassen den Baum umstürzen.

**Lager (`CampUnlockState`)**
- `UNDISCOVERED` → `LOCKED` (Liefer-Quest-Platzhalter) / `AVAILABLE_FOR_BUILD` → `TIER_1` → `UPGRADED`,
  Kosten als Material-Dictionary (`GuardianProgress.spend`). Ungebaute Lager sind unsichtbar, ohne SafeZone.
- Schnellreise nur aus einer SafeZone zu gebauten Lagern, asynchron über `load_threaded_request`.

**Tests**
- Neu `tests/world_map_test.gd`: Graph, Schleifen, monster_only/Einbahn, ohne Sektor-Limit, alle Szenen;
  alle 3 Sperren (Pass/Tunnel/Shortcut); Lager-Zustände; Schnellreise + SafeZone; Kette Höhle → HQ,
  Zentrum → Dorf → Ruinen. Tunnel-Test: HQ-Sektor + Andocken per Exit-Marker.

## v0.10 – Release 2026-11-18

### 2026-11-18 – Phase 3B: Damage-Number-Entzerrung, großer Tunnel, Elementar-Riesen
**Damage Numbers**
- Lebensdauer 3,0 s: 0,1 s Pop → bis 2,5 s voll sichtbar → 0,5 s schnelles lineares Ausfaden.
- Anti-Overlap im `DamageNumberManager`: Überdeckt eine neue Zahl auf dem Bildschirm eine lebende Zahl
  (Multi-Hit, mehrere Ziele), rückt sie auf einer Spirale (zufälliger Startwinkel) nach außen, bis ihr
  Text-Rechteck frei ist. Gerechnet in Pixeln mit der echten Textgröße (Krits doppelt so groß), Versatz in
  derselben Tiefe zurück in 3D projiziert – die Zahl hängt weiter im Raum. Der alte Zufalls-Jitter entfällt.
  (Ein fester Welt-Versatz von ±1,5 m reichte aus der Distanz nicht: im Test überlappten 420/380/250.)

**OrganicTransitionTunnel**
- Elliptischer Querschnitt **24 m breit × 18 m hoch** (vorher Ø 10 m). Damit sich die breite Röhre in den
  Biegungen nicht selbst schneidet, ist die S-Kurve weiter: ±18 m seitlich, Scheitel 36 m, Länge 183 m
  (vorher 103 m; eine kompaktere Variante riss an den Biegungen Löcher in die Röhre).
- End-Platten mit 10 × 10 m-Tor an beiden Enden (CSG) – die 18 m hohe Röhre ragt sonst über das
  Homebase-Dach ins Leere. Barrieren sind jetzt torgroß, Felsvorsprünge 3 × 1,5 × 3 m.

**Elementar-Riesen**
- `TrainingGiant.element` ersetzt `pillar`: Säule über `SpiritData.ELEMENT_PILLAR`, Farbe = `theme_color` des
  gleichnamigen Spirits als Glow (Albedo abgedunkelt, sonst wäscht das Tonemapping zu Pastell aus).
- Feuer-Riese 1,0× (rot), Wasser-Riese 1,4× (cyan), Erd-Titan 2,0× (ocker) – alle NATURE. Gegen sie:
  Leben/Zeit/Tod (CYCLE) 1,5×, Feuer/Wasser/Erde 1,0×, Licht/Schatten/Schwerkraft (ORDER) 0,75× (nach dem
  Rüstungsbruch).

**Tests**
- Spirit-System: 3-s-Timing, 8 gleichzeitige Zahlen am selben Punkt ohne Bildschirm-Überlappung (in der
  Bildebene, kompakt), freie Stelle ohne Versatz; Elemente/Säule/Glow der 3 Riesen; Feuer/Licht/Leben-Sockel
  gegen den Feuer-Riesen (1,0 / 0,75 / 1,5) inkl. Damage-Number; Armor-Test auf NATURE-Riesen umgestellt.
- Tunnel: Querschnitt, Wand-Abstand alle 6 m (12 m seitlich / 9 m oben-unten, Felsvorsprünge zählen),
  End-Platte über dem Tor. Smoke: Riesen-Elemente.

### 2026-11-17 – Fix: start_game.bat bricht bei lokal umgeschriebener project.godot ab
- Der Godot-Editor schreibt `project.godot` lokal um; ändert ein Commit dieselbe Datei (Phase 3A: Hauptszene
  `world.tscn`), scheiterte `git pull`. `start_game.bat` setzt `project.godot` jetzt vor jedem Pull auf den
  Repo-Stand zurück (im Spiel-Klon wird nichts von Hand geändert).

### 2026-11-17 – Phase 3A: Homebase, Armor-Break-Stahl, 3D-Grapple-Tunnel
**Neue Szenen-Struktur**
- Hauptszene ist jetzt `scenes/world.tscn` (Guardian, HUDs, Licht, Umgebung + `Areas`). `test_arena.tscn`
  ist nur noch die Höhle – ein Areal, das der Tunnel ent- und wieder laden kann. Die Höhle hat ein 10 × 10 m
  Tor in der +Z-Wand.

**Homebase-Outpost (`scenes/homebase_outpost.tscn`, Prefab)**
- 26 × 26 × 10 m (CSG-Raum mit Tor, Collision), komplett `SafeZone` (Gruppe `safe_zone`): dort bleibt der
  Feld-Spirit strikt in `FOLLOW_PROTECT` (kein Fokus-Ziel, kein Bodyguard).
- Gemeinsame Interaktion (`InteractionStation`): Trigger → „[F] Interagieren“ → F öffnet das Fenster
  (Maus frei, Bewegung/Kamera/Spirit-Tasten pausiert), F oder ESC schließt. Neue Action `interact` (F / Y).
- **Spirit-Altar** (Mitte): Roster frei aus allen 9 Spirits, jede 3er-Kombination erlaubt, nur keine Duplikate
  (`SpiritRosterComponent.is_valid_roster`).
- **Lagertruhe**: Beute Rucksack ↔ Truhe, Ausrüstung (Waffe/Rüstung/Haken) aus Rucksack oder Truhe anlegen.
- **Schmied**: Tabs Grappling Hook / Waffe / Rüstung-Set – Test-Upgrades +5 % Seil-Reichweite, +5 % Winde,
  +10 % Armor-Break, +10 % HP. Kosten als Material-Dictionary (heute Gold, später Monster-Materialien).
- **Händler**: Tabs Guardian (Heiltrank, Gas-Kartusche) / Spirit (Elementar-Gel, Spirit-Injektion).
- Neue Komponente `GuardianProgress` (Guardian/Progress): Material, Rucksack, Truhe, Ausrüstung,
  Verbrauchsgüter, Upgrade-Stufen – pro Guardian, kein Singleton. Ausrüstung hat noch keine Werte.

**Armor-Break**
- Riesen haben `max_armor` 500 (`armor_integrity`, Anzeige im Label). Treffer gehen zuerst in die Rüstung.
- Gepanzert: Elementar-Faktoren prallen ab (gesockelt 1,0×), reiner Stahl bricht mit `armor_break_multiplier`
  1,5×. Gebrochen (`armor_broken`): gesockelte Spirits wieder mit vollem Säulen-Faktor, Stahl 1,0× (+15 % bei
  High-Speed bleibt). Gilt auch für den Feld-Spirit (`SpiritRosterComponent.pillar_factor_against`).

**OrganicTransitionTunnel (`scenes/organic_transition_tunnel.tscn`)**
- 103 m lange 3D-S-Kurve: links/rechts ±11 m und steil auf 24 m hoch und wieder runter. Röhre = CSGPolygon3D
  entlang Path3D minus längere Innenröhre (offene Enden, Innenwand komplett mit Collision), 6 Felsvorsprünge
  an den Scheiteln (links, rechts, Decke) als Anker.
- Loading Gate: Eintritt → `ResourceLoader.load_threaded_request` der anderen Seite; nach 35 % der Strecke
  (erste große Biegung) wird das verlassene Areal entladen (`queue_free`) und dessen Barriere schließt;
  bei `THREAD_LOAD_LOADED` dockt die Szene am Anker an und die Ausgangs-Barriere öffnet. Rückweg symmetrisch.
- Feld-Spirit: neuer Notfall-Teleport, wenn er in `FOLLOW_PROTECT` 3 s weit weg feststeckt (z. B. vor der
  Tunnel-Steigung, die er ohne Grapple nicht schafft).

**Tests**
- Neu: `tests/homebase_test.gd` (4 Stationen, F/ESC, Bewegung pausiert, alle 84 Altar-Kombinationen,
  Duplikate abgelehnt, Truhe, Schmied, Händler, SafeZone) und `tests/tunnel_test.gd` (Länge, S-Kurve,
  Wand-Collision, Barrieren, Laden/Entladen Höhle → Homebase → Höhle).
- Spirit-System: Armor-Break 1,5× (Stahl vs. Feuer), Rüstung schluckt Schaden, Bruch-Signal, voller
  Säulen-Vorteil danach. Alle Suites laden jetzt `world.tscn`; der Smoke-Test nimmt den Riesen die Rüstung ab.

### 2026-11-17 – Phase 2D: 5-s-Damage-Numbers, leere Waffe, Säulen-Nachteil, Höhlen-Arena
**Damage Numbers (5,0 s)**
- 0–0,1 s Overshoot-Pop (0,3 → 1,3 → 1,0 × Zielgröße), bis 3,5 s voll sichtbar mit langsamer Drift nach oben,
  3,5–5,0 s lineares Ausfaden, danach entfernt.

**Leere Waffe / Reiner Stahl**
- Q/E-Zyklus hat einen 4. Zustand: Slot 1 → 2 → 3 → leer → Slot 1 (`weapon_socket_spirit_index = -1`,
  `SpiritRosterComponent.SOCKET_NONE`). HUD zeigt dann keinen Waffen-Kern, Klinge + Trail silber.
- Leere Waffe ignoriert Säulen (immer 1,0×) und gibt +15 % (`steel_momentum_bonus`) auf High-Speed-Treffer
  (Schlag-Tempo ≥ `steel_bonus_min_speed` 20 m/s). Treffer-Info: `steel_bonus`.

**Säulen-Multiplikator**
- Jetzt mit Nachteil: Vorteil 1,5×, **Nachteil 0,75×** (vorher 1,0×), gleiche Säule 1,0× – für gesockelte Waffe
  und Feld-Spirit. Die Riesen haben jetzt Säulen, der Faktor greift also im Spiel.

**Geschlossene Greybox-Höhle**
- Decke auf 3 × höchster Turm (`max_pillar_height` 45,5 m → Decke 136,4 m), Wände rundum am Bodenrand (±150 m),
  alles mit Collision. Wände/Decke werfen keine Schatten (sonst läge die Höhle im Sonnen-Schatten).
- 6 Stalagmiten, 8 Stalaktiten (25–60 m, Decken-Anker), 3 Mega-Säulen Boden → Decke. Zylinder als eigenes
  MultiMesh (+2 Draw Calls gesamt), Collision im gemeinsamen StaticBody3D.
- Drei Riesen: Standard 1,0× NATURE (bisherige Position), Großer Riese 1,4× ORDER, Titan 2,0× CYCLE (27,6 m,
  6000 HP). `TrainingGiant.size_scale` skaliert Teile, Shapes und Lock-Punkte direkt; Gesicht zur Mitte.

**Tests**
- Spirit-System: NONE im Zyklus (E/Q, Signal, HUD, Trail), Stahl-Bonus (1,15× ab 20 m/s, Säule egal, Rohschaden
  Stahl = Feuer × 1,15), Nachteil 0,75×, Damage-Number-Lebensdauer (α = 1 bis 3,5 s, 0,5 bei 4,25 s, weg nach 5 s).
- Smoke: Höhle (Decke per Raycast auf 3 × Turmhöhe, 4 Wände, Mega-Säulen, Stalaktit/Stalagmit, 3 Riesen inkl.
  Titan-Hitbox/-Lock-Punkte); Mausrad-Test zählt nur noch die Punkte des gewählten Riesen.

### 2026-11-17 – Phase 2C: Spirit-Leine, Dual-Unlock, Damage-Numbers, Anflug-Schub
**Spirit-Leine (kein Gummiband mehr)**
- Teleport zum Guardian entfernt. Nur noch Notfall: > 150 m Abstand (`emergency_teleport_distance`) oder
  unter die Map gefallen.
- Fokus-Ziel gilt nur, solange der Lock in Grapple-Reichweite ist (Rahmen farbig). Rahmen grau → Spirit bricht
  ab und läuft physisch (Sprint 32 m/s, an Wänden entlang) zum Guardian zurück; wieder in Reichweite → greift an.

**Hard-Lock lösen: Doppelklick ODER 0,5 s halten**
- Neu `lock_double_click` (0,3 s): zweiter Klick auf eine bestehende Auswahl löst sie. Auswählen + sofortiger
  Snap-Klick löst nicht (nur Klicks auf eine schon bestehende Auswahl zählen). `lock_clear_hold` 0,45 → 0,5 s.
- Beide Wege rufen den Feld-Spirit in `FOLLOW_PROTECT` zurück.

**Floating Damage Numbers (`DamageNumberManager`, `scenes/ui/damage_number.tscn`)**
- Jeder Treffer (Messer, Piercing-Nebentreffer, Feld-Spirit) zeigt die Zahl an der Trefferstelle der Hitbox
  (`info.hit_position` bzw. neuer Parameter `hit_position` an `SpiritEntity.hit_landed`).
- `t = Schaden / 400`: Größe 1,0× → 2,0×, Farbe Weiß → Gelb → Orange → Karmesin `(1, 0.1, 0.1)`, schwarze Outline.
- Pop 0,3 → 1,3 × Zielgröße (0,08 s) → 1,0×, Drift nach oben mit kleinem Zufalls-Versatz, Ausblenden nach 0,8 s.

**Anflug-Schub (LMB auf den Hard-Lock)**
- `attack_reel_boost_accel` = 21 m/s² zusätzlich entlang der Zielrichtung, additiv zu Schwerkraft, Momentum und
  Seil (kein Velocity-Override). Kalibriert über v² = v0² + 2·a·d: 50 m mit 100 m/s → ~110 m/s.
- Gemessen (Tempo-Deckel im Test angehoben, Messung 4 m vor dem Ziel): flach 100 → 108; bergauf 100 → 108,
  Sturzflug 106 → 114 – der Schwerkraft-Anteil bleibt gleich. Im normalen Spiel deckelt `terminal_speed` (75 m/s).

**Tests**
- Smoke: Doppelklick- und Halten-Unlock, Anflug-Schub (flach/bergauf/Sturzflug, Schwerkraft-Differenz).
- Spirit-Entity: Leine (kein Teleport, max. Schritt pro Frame, Rückkehr in Reichweite), Rückruf per
  Halten und per Doppelklick, Trefferposition auf der Hitbox.
- Spirit-System: Damage-Number-Skala/-Farbe (20 / 200 / 400), Pop-Overshoot, Drift, Entfernen, Zahl am Treffer.

### 2026-11-17 – Phase 2B: Feld-Spirit als Kampf-Monster + Hard-Lock-Befehl
**SpiritEntity (`scenes/spirits/spirit_entity.tscn`, ersetzt den schwebenden Platzhalter)**
- Greybox-Kapsel (3,0 m / r 0,8 m) mit Visor vorne, gefärbt in der `theme_color` des Feld-Spirits mit leichtem
  Glow. Spawnt 4,5 m neben dem Guardian; Taste 1/2/3 tauscht Daten + Farbe an Ort und Stelle (Scale-Pop).
- Eigener Kollisions-Layer 2: Guardian-Raycasts, Seile und Messer ignorieren den Spirit.
- Ist der Guardian > 60 m entfernt (Respawn, extremer Flug), wird der Spirit neben ihn versetzt.

**KI (`FOLLOW_PROTECT`, `CHASE`, `ATTACK`)**
- `FOLLOW_PROTECT`: folgt am Boden mit 4–6 m Abstand (weit weg: Aufhol-Tempo 32 m/s). Bodyguard: Gegner näher
  als 8 m am Guardian wird angegriffen, losgelassen ab 11 m, danach zurück zum Guardian.
- `CHASE`/`ATTACK`: Hard-Lock des Guardians = Fokus-Ziel (neues Signal `GuardianController.hard_lock_changed`),
  Mausrad-Wechsel zieht den Spirit mit. In Reichweite alle 1,8 s ein Lunge (Vorpreschen + Strecken der Kapsel),
  Treffer über die `Area3D`-Hitbox: 40 × Säulen-Multiplikator, Signal `hit_landed(target, damage, effect_tag)`
  + `[SPIRIT]`-Log.
- Lock-Taste halten (0,45 s, wie bisher) löst den Lock → Spirit kehrt in `FOLLOW_PROTECT` zurück.

**Tests**
- Neu: `tests/spirit_entity_test.gd` (Spawn/Farbe, Live-Wechsel 1 → 2, Follow-Abstand, Bodyguard,
  Hard-Lock → CHASE/ATTACK + Schaden + Takt, Ziel-Wechsel, Säulen-Faktor, Halten = Rückruf).
- Smoke- und Spirit-System-Test legen die Spirit-KI still, damit sie die Dummy-Messwerte nicht verfälscht.

### 2026-11-17 – Phase 2A: 9 Spirits, 3er-Roster & Minimal-HUD
**Spirit-Daten**
- Neue Resource `SpiritData` (`scripts/spirits/spirit_data.gd`): Name, Säule (`NATURE/ORDER/CYCLE`),
  Element (9), Evolutionsstufe (`CORE` … `GOD`, Standard `CORE`), `theme_color`, `weapon_damage_multiplier`
  (1,0), `special_effect_tag`.
- 9 Basis-Spirits unter `res://data/spirits/` (Zugriff über `SpiritLibrary`):
  Nature: Feuer (rot, `burn`), Wasser (cyan, `slow`), Erde (ocker, `stagger`) ·
  Order: Licht (gold, `blind`), Schatten (dunkelviolett, `crit_dive`), Schwerkraft (magenta, `pull_down`) ·
  Cycle: Leben (smaragd, `lifesteal`), Zeit (hellblau-silber, `echo_hit`), Tod (giftgrün-grau, `armor_decay`).

**3er-Roster (`SpiritRosterComponent`, Kind „SpiritRoster“ am Guardian)**
- Genau 3 Spirits aus den 9 (`set_roster()`), Start-Roster in der Test-Arena: Feuer, Licht, Leben.
- **1 / 2 / 3** schickt den Spirit aufs Feld (`field_spirit_changed`), Greybox-Avatar (leuchtende Kugel)
  folgt dem Guardian in der Spirit-Farbe.
- **Q / E** (Controller LB / RB) wechselt den Waffen-Sockel zyklisch (`weapon_spirit_changed`): Klinge glüht
  in der Spirit-Farbe, kurzer Slash-Trail in derselben Farbe, jeder Treffer trägt `element` + `effect_tag`.
- Schere-Stein-Papier: `pillar_multiplier()` NATURE > ORDER > CYCLE > NATURE = 1,5×, sonst 1,0×. Greift im
  Messer-Schaden automatisch bei Zielen mit `get_spirit_pillar()` (Dummies/Riese haben noch keine Säule).
- Coop-ready: keine Singletons; jede Komponente hängt an ihrem Guardian, Verbraucher binden sich per Signal.

**Minimal-HUD (`scenes/ui/minimal_hud.tscn`)**
- Oben links: HP-Balken (neue `HealthComponent` am Guardian) + Haken-Indikatoren L/R: abgefeuert = ausgegraut,
  danach Füllstand von unten bis bereit (kurzer Aufblitz), Combat-Seil = oranger Rand.
- Unten links: 3 Spirit-Slots in `theme_color` – Feld-Spirit mit Glow-Rahmen, Waffen-Spirit mit hellem Kern
  + Klingen-Symbol, Reserve gedimmt. Kein Text.
- **+ / Num+** blendet ein halbtransparentes Steuerungs-Overlay ein/aus (Tasten live aus der InputMap).
- Debug-HUD entschlackt: Hilfetext und Haken-Text entfernt (→ Overlay/Indikatoren), Debug-Werte oben rechts.

**Grapple**
- Hüft-Werfer haben einen kurzen Nachlade-Cooldown (`hook_cooldown` 0,3 s) nach dem Einholen; die andere Hüfte
  bleibt frei. Neue Signale `GuardianController.hook_fired / hook_released` (bzw. `GrappleHook.fired / released`).

**Tests**
- Neu: `tests/spirit_system_test.gd` (Ressourcen, Säulen-Matrix, 1/2/3 + Q/E per echtem Tastendruck inkl.
  Signale, Waffen-Element im Treffer, HUD-Slots/Haken/HP/Overlay).
- Smoke-Test: Doppel-Tap-Gameplay-Check wartet jetzt den Werfer-Cooldown ab.

### 2026-11-16 – Gegner-Anflug: Carving statt Rail-Snap, Doppelklick = doppelte Kraft
Ersetzt den unveröffentlichten Rail-Lock (kein sofortiges Umlenken beim Anheften, kein Einrasten auf eine Linie).
- **Carving:** Am Gegner dreht eine Lenk-Drehrate (`carve_turn_rate` 3,5 rad/s pro Seil, `Vector3.rotated`) die
  vorhandene Geschwindigkeit zum Ziel. Der Betrag bleibt exakt erhalten, die Flugkurve biegt sich stetig ein
  (Zentripetal-Beschleunigung = Rate × Tempo, Wenderadius = Tempo / Rate).
- **Schwerkraft am Gegner** wirkt nur noch entlang der Zielrichtung, wenn das Ziel unten liegt: Sturzflüge
  beschleunigen weiter, Durchsacken unter die Anflugbahn entfällt.
- **Ein Seil:** einfache Lenk- und Zugkraft, weiter Bogen, A/D bleibt aktiv.
- **Zwei Seile am selben Gegner** (LMB-Doppelklick + halten, RMB-Doppel-Tap oder RMB + LMB): doppelte Lenkrate
  und doppelte Zugkraft (beide Winden mit Combat-Stärke) → etwa halber Wenderadius. HUD zeigt `DOPPEL`.
- **LMB-Doppelklick:** Ein kurzer Klick (< `double_tap_window`) schlägt nicht sofort, das Seil zieht weiter; ein
  zweiter Klick im Fenster hängt das zweite Combat-Seil an dasselbe Ziel. Ohne zweiten Klick folgt der Schlag am
  Fensterende (max. 0,2 s später). Halten + Loslassen schlägt wie bisher sofort.
- Der Dash-Kick (`combat_pull_impulse`) kommt nur vom ersten Combat-Seil; ein Combat-Seil verdrängt nie ein anderes
  Combat-Seil. RMB auf einen Gegner-Körper ohne eigenen Lock-Punkt (Riese) merkt sich den Gegner als Seil-Ziel.
- Smoke-Test (22 m/s tangential an einem Dummy vorbei): ein Seil Radius 5,2 m / Zug 142 m/s², zwei Seile
  3,3 m / 258 m/s², Tempo 100 % erhalten, kein Durchsacken, beide treffen. Free-Flow-Sturzflug: 157 statt 210
  Schaden (zielt direkter auf den Lock-Punkt).

### 2026-11-16 – Code entschlackt (CLAUDE.md-Prinzip)
Kein Gameplay-Unterschied: Smoke-Test liefert dieselben Messwerte wie vorher.
- **Movement:** Seil-Zähler über `Array.any/filter`, Hüften-/Winden-/Kamera-Logik je einmal statt doppelt,
  `Vector3.slide` für Wall-Run und Seil-Steuerung, Seil-Rendering in kurze Funktionen geteilt.
  `GrappleHook`: ungenutzte Felder (`normal`, `attach_height`, `total_length`) entfernt.
- **Combat/Targeting:** Ziel-Suche über einen gemeinsamen Filter (`_lockables_within`), doppelte Aim-Start-/
  Lock-Punkt-Berechnungen entfernt, ungenutzter `toggle_hard_lock` gestrichen. Messer: ein `swing_radius()`
  für Kugel und Piercing-Bahn, `_pierce_entry` für die Debug-Liste. HUD-Treffertext vereinfacht.
- **Testarena:** Riese baut Körperteile/Lock-Punkte über `_add_part`/`_add_lock_point`, Flash-/Anzeige-Zeiten
  bei Dummy und Riese als Konstanten, Arena-Kollision ohne Zwischenvariablen.

### 2026-11-16 – CLAUDE.md
- `CLAUDE.md` im Hauptverzeichnis: kurze Projektstruktur + verbindliches Code-Prinzip (minimal, klar, Engine-Funktionen nutzen).

## v0.9 – Release 2026-11-16

### 2026-11-16 – Dual-Hooks: echte Kraft-Vektorsumme v0.9
**Neues Seil-Modell (Kraft statt Geschwindigkeits-Regelung)**
- Jede Winde zieht mit eigener Kraft entlang ihrer **Hüfte → Anker**-Richtung:
  `F_i = d_i · F_pull · (1 − v_i / v_max)`. `F_total = F_links + F_rechts` wird als Beschleunigung angewendet.
- `F_pull` = `reel_force` (200 m/s²) × Basis 0,4 / Combat 1,0, Turbo (W) zusätzlich × 2,5. Die Kraft läuft aus,
  je näher die Einzugsgeschwindigkeit an der Linien-Geschwindigkeit der Winde liegt (wie ein Motor) – das hält
  Basis- und Turbo-Tempo wie bisher (9,6 / 24 m/s) und verhindert Endlos-Beschleunigung.
- **Gleicher Anker/gleiche Richtung = 2× Beschleunigung** (Basis 160 statt 80 m/s², Turbo 400 statt 200 m/s²).
  Gegen die Schwerkraft merkt man das deutlich: zwei Seile heben schneller als eins.
- **Gegenüberliegende Anker:** Querkräfte heben sich auf, gemeinsame Anteile addieren sich (links/rechts oben →
  gerade nach oben, 2·F·cos 45°).
- Seillängen sind harte Constraints, iterativ gelöst (`rope_solver_iterations`), damit zwei Seile nicht
  gegeneinander arbeiten. Das Seil nimmt nur die nach außen gerichtete Radial-Geschwindigkeit weg.
- **S (starr)** mit einem oder zwei Seilen: Zugkraft 0, beide Längen eingefroren, Schwung bleibt erhalten.
- Doppel-Tap darf jetzt **denselben Punkt/Pfeiler** treffen (`dual_min_separation` = 0, vorher 2,5 m Pflichtabstand).
- Die Seile hängen physikalisch an den Hüft-Werfern (`HIP_SIDE` 0,38 m, `HIP_UP` −0,15 m) – dieselben Punkte wie
  die sichtbaren Seile.

**High-Speed-Schutz**
- `move_and_slide` fegt die Kollisionsform kontinuierlich (kein Tunneln durch Geometrie mit Volumen), dazu bleibt
  die Linien-Geschwindigkeit der Winde die Obergrenze fürs Einziehen (auch bei 2× Turbo) und `terminal_speed`
  (75 m/s) deckelt das Gesamttempo.

**Tests**
- Smoke-Test: 137 Checks (neu: 2× Kraft/Beschleunigung am selben Anker in Basis und Turbo, links/rechts-Auslöschung
  und gerader Aufstieg, schräge Anker = exakte Vektorsumme, S mit zwei Seilen, Doppel-Tap auf denselben Pfeiler,
  2× Turbo gegen einen Pfeiler ohne Tunneln).

### 2026-11-16 – Starres Seil auf S, Piercing-Schaden mit Distanz-Abfall v0.8
**S am Seil = starres Seil (ersetzt die Bremse)**
- S friert die Seillänge ein: kein Einholen, kein Nachlassen, keine Schwung-Dämpfung mehr (`reel_brake_mult` und
  `brake_damping` entfernt). Man pendelt verlustfrei auf festem Radius um den Pivot.
- Das Seil nimmt nur die nach außen gerichtete Radial-Geschwindigkeit weg – der tangentiale Schwung bleibt komplett.
  Innerhalb des Radius hängt es (wie ein echtes Seil) locker, bis es wieder spannt.
- HUD zeigt `STARR` statt `BREMSE`. W (Turbo) hat weiterhin Vorrang vor S.

**Piercing-Schlag: Multi-Hit mit dynamischem Distanz-Abfall**
- Bei Gegnern mit mehreren Körperteilen (mehrere `CollisionShape3D`, z. B. Riese) wird die komplette Flugbahn seit
  Schlag-Start ausgewertet.
- **Epizentrum** = Einschlagpunkt des Primär-Treffers (Lock-Punkt bzw. nächster Punkt des getroffenen Teils).
  Das Primär-Teil bekommt **100 %**.
- Durchquerte Nebenteile: `Anteil = 0,5 × (1 − d / 4,5 m)` mit d = Abstand Epizentrum → Teil-Oberfläche.
  Beispiel Sturz auf die Brust: Torso 100 % · Kopf 30 % (1,8 m) · Beine je 10 % (3,6 m) · Arme 0 % (nicht durchquert).
- Nicht durchquerte Teile und Teile außerhalb des Radius bekommen 0 %. Alle Nebenteile zusammen höchstens
  1× Primär-Schaden (`pierce_secondary_budget`) – kein Vervielfachen am Boss.
- Tuning am Messer: `pierce_secondary_max`, `pierce_radius`, `pierce_falloff_exp`, `pierce_path_step`.
- **Debug** (`debug_hits`, standardmäßig an): Konsolen-Tabelle `[PIERCE]` mit Epizentrum, Teil, Prozent, Schaden und
  Distanz sowie farbige Marker in der Welt (weiß = Epizentrum, rot = Primär, orange→gelb = Nebenteile, 2 s sichtbar).

**Tests**
- Smoke-Test: 124 Checks (neu: Luft-Pendel mit S – Länge exakt, Radius fest, Energie bleibt erhalten; Vergleich ohne S;
  Piercing-Sturz am Riesen mit Prozentwerten je Körperteil und HP-Summe).

### 2026-11-16 – Freie Kamera + Kamera-Snap, Auto-Clear, High-Speed-Hit-Window, Boss-Skalierung v0.7
**Freie Kamera statt Dauer-Lock**
- Der permanente Kamera-Lock ist raus – die Kamera bleibt beim Laufen und Schwingen komplett frei, auch mit
  gewähltem Ziel.
- **Mausrad-Klick / R3 = Kamera-Snap-Impuls:** ohne Auswahl wird das Ziel unterm Fadenkreuz gewählt; jeder Klick
  richtet die Kamera in 0,22 s (`snap_duration`) weich auf das gewählte Ziel/den Trefferpunkt, danach ist sie
  sofort wieder frei. Maus/Stick bewegen bricht den Snap ab (Spieler hat Vorrang).
- **Gedrückt halten (0,45 s, `lock_clear_hold`) löst die Auswahl.**
- **Mausrad** schaltet bei Gegnern mit mehreren Trefferpunkten (Riese) nur durch dessen Punkte (Kopf, Brust,
  Knie …); bei einfachen Zielen durch die anderen Ziele in der Nähe. Danach Klick = Snap auf den neuen Punkt.

**Auto-Clear nach Distanz**
- Die Auswahl bleibt bestehen, solange man in der Nähe ist (außerhalb der Grapple-Reichweite grau, kein Seil).
- Weiter als **3× Grapple-Reichweite (210 m, `lock_expire_range_mult`)** → Auswahl und Rahmen werden gelöscht.

**High-Speed-Hit-Window**
- Lock-Schlag-Reichweite wächst mit dem Tempo: 4 m im Stand, +0,03 m pro m/s, max. +2,5 m (≈ 6,1 m bei 70 m/s).
- Der Lock-Treffer prüft die ganze Flugstrecke seit dem letzten Physik-Frame – bei 60+ m/s rauscht man nicht
  mehr zwischen zwei Frames ohne Treffer am Ziel vorbei.
- Kugel-Radius (+ max. 1 m) und Active-Phase (+ max. 0,08 s) wachsen ebenfalls mit dem Tempo.
- Auto-Grab-Fang-Kegel wird mit dem Tempo breiter (+0,06° pro m/s, max. +5°).

**Schadens-Skalierung (Adds vs. Boss)**
- Rohschaden läuft durch einen weichen Deckel `cap · tanh(roh / cap)`: normale Treffer bleiben praktisch gleich,
  Top-Treffer nähern sich dem Deckel.
- Standard-Ziele: Deckel 285 (`hit_soft_cap`) → **Top-Sturzflug ≈ 95 % eines 300-HP-Dummys**, mittlerer Sturz ≈ 183.
- Bosse liefern `get_hit_cap()`: Riese max. **15 % der Max-HP pro Treffer** (`max_hit_fraction`) → Top-Sturz 450 von
  3000, mind. 7 perfekte Treffer, kein One-Hit-Kill.
- Treffer-Info enthält jetzt `raw_damage` und `hit_cap`.

**Tests**
- Smoke-Test: 111 Checks (neu: freie Kamera mit Auswahl beim Schwingen, Snap + Abbruch, Halten löst, Auto-Clear
  über 3× Reichweite, High-Speed-Vorbeiflug trifft, Dummy-/Boss-Schadensdeckel).

### 2026-11-15 – Dual-Mode-Targeting: Free-Flow Auto-Grab + echter Hard-Lock v0.6
**Free-Flow Auto-Grab (ohne Hard-Lock)**
- **LMB halten** greift automatisch den Gegner unter/nahe dem Fadenkreuz in Grapple-Reichweite und zieht heran,
  **LMB loslassen** = Momentum-Slash im Anflug. Kein Lock nötig.
- Großzügige Erkennung: Gegner exakt unterm Fadenkreuz → sonst nächster sichtbarer Trefferpunkt auf dem
  anvisierten Körper (z. B. Riese) → sonst Fang-Kegel 9° / min. 3,5 m (`auto_grab_cone_deg`, `auto_grab_radius`).
- Wird LMB gehalten und ein Ziel kommt erst später ins Fadenkreuz (oder zurück in Reichweite), greift das Seil sofort.
- Näher als 4,5 m (`auto_grab_min_dist`) schlägt LMB direkt zu, statt ein Seil zu schießen.
- Fadenkreuz wird orange, sobald LMB einen Gegner greifen würde.

**Hard-Lock = echter Kamera-Lock**
- Mit Hard-Lock übernimmt die Kamera: Yaw/Pitch folgen dem Lock-Punkt weich (`lock_camera_speed`), Maus und
  rechter Stick drehen nicht frei. Schulter-Versatz und Spring-Arm sind eingerechnet – der Lock-Punkt liegt
  exakt unterm Fadenkreuz.
- **Lock bleibt außerhalb der Reichweite bestehen** (kein Abbruch mehr bei 1,3× Reichweite). Er fällt nur weg,
  wenn das Ziel verschwindet/besiegt ist oder man ihn per Klick löst.
- Einrasten und Durchschalten bis 120 m (`lock_acquire_range`), auch über die Grapple-Reichweite hinaus.
- Mausrad-Wechsel mit **fester Reihenfolge**: Die mitdrehende Kamera wirft die Sortierung nicht mehr um
  (kein Hin-und-her zwischen zwei Punkten).

**Hitbox-Ausrichtung**
- Dummy-Lock-Punkt = Mitte der Kollisions-Kapsel (vorher Mesh-Origin + 0,4 m Versatz).
- Riesen-Lock-Punkte hängen jetzt unter der `CollisionShape3D` ihres Körperteils (`Shape_Torso`, `Shape_Kopf` …)
  und folgen damit der Hitbox. Ziele ohne eigenen Lock-Punkt nutzen die Mitte ihrer Kollisions-Shapes.
- `LockPoint`: neue Felder `radius` (Rahmengröße) und `center_on_shape`.

**Reticle-UI**
- Lock-Anzeige ohne Text/Namen: neuer `LockReticle` mit vier Eckklammern, exakt auf den Lock-Punkt projiziert,
  Größe passt sich Ziel-Radius und Distanz an.
- **Farbig** = in Grapple-Reichweite, **grau** = außerhalb (Lock bleibt, Seil erst wieder in Reichweite).

**Kampf**
- Der Schlag nutzt das stärkste Anflug-Momentum der letzten 0,12 s (`momentum_memory`) – ein Aufprall kurz vor
  dem Schlag-Start verschluckt den Speed-/Plunge-Bonus nicht mehr.
- Es gibt immer nur ein Combat-Seil; LMB loslassen löst es zuverlässig.

**Tests**
- Smoke-Test: 94 Checks (neu: Hitbox-Ausrichtung, Auto-Grab + Slash ohne Lock, Greifen beim Halten,
  Kamera-Lock + Reticle-Position, Mausrad-Wechsel mit Kamera, Lock außer Reichweite grau + Wiedergreifen).

### 2026-11-15 – Winde per W/S, Hard-Lock mit Mausrad, LMB-Angriffs-Loop v0.5
**Winde**
- **Base-Pull 0,4** (`reel_base_mult`): 0,4 × 24 m/s ≈ 9,6 m/s – straff, hält die Distanz, zieht nicht aggressiv.
- **W am Seil = Turbo-Einzug** (2,5× Basis, `reel_turbo_mult`). Shift ist wieder reiner Sprint.
- **S am Seil = Bremse**: Winde läuft nur noch mit 0,05 (≈ 1,2 m/s, `reel_brake_mult`), zusätzlich wird der
  eigene Schwung gedämpft (`brake_damping`) – man hängt fast regungslos an der Leine.
- **A / D** bleiben seitliches Ausweichen/Schwingen quer zum Seil.

**Hard-Lock & Ziel-Wechsel**
- **Mausrad-Klick / R3** rastet das Ziel im Lock-Kegel ein, erneut drücken löst. Der Lock hält, auch wenn das
  Fadenkreuz wegschaut (bis 1,3× Grapple-Reichweite, `lock_keep_range_mult`).
- **Mausrad hoch/runter** (Controller: D-Pad links/rechts) schaltet durch alle sichtbaren Ziele und
  Trefferpunkte, sortiert nach Nähe zum Fadenkreuz. Verdeckte Punkte (z. B. Nacken von vorne) sind nicht wählbar.
- HUD zeigt nur bei aktivem Hard-Lock eine Klammer mit Punktnamen.
- Tab-Lock und der automatische Sturzangriff entfallen.

**LMB-Angriffs-Loop**
- Mit Hard-Lock: **LMB halten** schießt das Combat-Seil zum Lock-Punkt und zieht heran (Winde 1,0 × 24 m/s,
  W-Turbo/S-Bremse wirken auch hier). **LMB loslassen** löst das Seil und führt den Schlag im Anflug aus.
- Ohne Hard-Lock: LMB = normaler Slash wie bisher.
- Schaden nutzt das **Momentum beim Schlag-Start** (nicht erst nach einem Aufprall) – Speed-Faktor und
  exponentieller Plunge-Bonus wie definiert. Treffer werden dem Lock-Punkt zugeordnet (`damage_mult` pro Punkt
  als Haken für Schwachstellen/Rüstung).

**Test-Arena**
- **Trainings-Riese** (~14 m, 3000 HP) bei (0, 0, -95) mit 7 Lock-Punkten: Kopf, Nacken, Brust, Schultern, Knie.
- Neue Klasse `LockPoint` (Marker3D) für beliebige anvisierbare Trefferpunkte an Gegnern.
- Smoke-Test: 65 Checks.

### 2026-11-15 – Grapple- & Kampf-Fundament v0.4 (straffes Seil, Turbo-Pull, Momentum-Schaden)
**Entfernt**
- **Slingshot und Tactical Nest** komplett entfernt – kein Auto-Schleudern, kein automatisches Fixieren mehr.
- Rebound-Kick am Anker und das Einholen per Leertaste entfallen (Seil arbeitet jetzt physikalisch ehrlich).

**Neu / Geändert**
- **Straffes Seil mit Winde (RMB / LT):** Das Seil lässt nie nach, reißt aber auch nicht weg. Eine Winde holt
  gleichmäßig ein – **Basis = 0,5× von 24 m/s = 12 m/s** (`reel_speed`, `reel_base_mult`). Am Ende hängt man
  ruhig am Anker (`hang_length`). Mehrere Seile werden gemeinsam gelöst und kämpfen nicht gegeneinander.
- **Turbo-Pull (Shift am Seil):** **2,75× der Basis ≈ 33 m/s** (`reel_turbo_mult`), wirkt auf beide Hüft-Haken.
- **Dual-Hooks:** RMB nutzt die nächste freie Hüfte (abwechselnd L/R); Doppel-Tap setzt den zweiten Haken –
  zwei ganz normale straffe Seile, keine Sondermodi.
- **WASD am Seil:** tangentiale Steuerung von Flugbahn/Pendel (`rope_steer_accel`), arbeitet nie gegen das Seil.
- **Target-Lock auf Tab / R3:** Tab feuert den Combat-Grapple auf den Gegner im Lock-Kegel (Anflug über das Ziel →
  Sturzangriff → Abprall). Tab erneut = abbrechen. RMB rastet nicht mehr auf Gegner ein.
- **Momentum-Schaden (Messer):** `min_damage` im Stand (5), Speed-Faktor überproportional
  (`1 + (v/20)^1.5`), **Plunge-Bonus** exponentiell bei steilem Sturz von oben (×2 je 10 m/s Fallspeed über
  15 m/s, × Steilheit, ×1,25 im Turbo). Beispiel: Stand 5 · 40 m/s flach 19 · 40 m/s Sturz 217.
  Treffer-Info (`speed_mult`, `plunge_mult`, `is_plunge`) als Basis für spätere Schwachstellen/Rüstung.
- Dummies: 300 HP, zeigen den letzten Treffer an. HUD: Trefferzeile mit Speed-/Plunge-Faktor, TURBO/DIVE.
- Smoke-Test: 49 Checks.

### 2026-11-15 – Dash entfernt, kontextsensitive Shift-Taste
**Entfernt**
- **Dash** restlos aus Code, Input-Map (Q / Strg / Xbox B) und HUD entfernt. Q, Strg und B sind frei.

**Neu / Geändert**
- **Shift kontextsensitiv:**
  - Am Boden: Sprint. Sprint-Speed **17 → 24 m/s**, Boden-Beschleunigung 80 → 110 („richtiges Rennen“).
  - In der Luft mit aktivem Seil: **Turbo-Einzug** – 1,5× der neuen, sanften Basis.
- **Sanfter Basis-Einzug:** Zug-Beschleunigung und -Höchstgeschwindigkeit des Grapples laufen jetzt mit
  0,5× (`reel_base_mult`), Turbo = 1,5× davon (`reel_turbo_mult`). Gilt auch fürs Einholen am hängenden Seil
  (Space sanft, Shift Turbo).
- **Zielführung im Einzug** (`pull_homing`): seitliches Driften wird gedämpft, damit man trotz sanfterem Zug
  nicht unter dem Ziel durchrauscht und es umkreist.
- **Ankunft beim Vorbeifliegen** (`pull_arrive_window`): Rebound bzw. Sturzangriff lösen auch aus, wenn man den
  nächsten Punkt zum Ziel passiert hat (nicht mehr nur innerhalb von 3,5 m).
- Fix: Nach dem Abwickeln eines Seil-Knicks löste der Rebound zu früh aus (Nähe-Wert wird bei Pivot-Wechsel
  zurückgesetzt).
- HUD zeigt `TURBO` neben dem State. Smoke-Test: 46 Checks.

### 2026-11-15 – Dual-Hip-Grapple v0.3 (Slingshot & Tactical Nest)
**Neu**
- **Dual-Hip-Grapple auf RMB / LT:** zwei Werfer an linker und rechter Hüfte.
  - Klick/Halten feuert den nächsten Hüfthaken (wechselt automatisch L ↔ R). Auf Gegner weiterhin
    Anflug + Sturzangriff, auf Geometrie Zug + Rebound.
  - **Doppel-Tap:** Nach dem Loslassen hängt das Seil 0,2 s locker (keine Kraft = sofortiges
    Abspring-Gefühl). Ein zweiter Klick in diesem Fenster spannt den ersten Haken wieder und setzt den
    zweiten an der neuen Zielfläche (mind. 2,5 m entfernt).
  - **Slingshot:** Beide Seile ziehen sich zusammen, Spannung lädt in 0,8 s auf (Seile verfärben sich).
    Loslassen oder Sprung schleudert in Blickrichtung (mind. leicht nach oben), 26–62 m/s je nach Ladung.
  - **Tactical Nest:** Sind beide Anker nah (≤ 9 m) oder beide an der Decke, wird der Spieler an einem
    stabilen Hängepunkt fixiert (keine Schwerkraft). Loslassen = fallen lassen, Sprung = Absprung in
    Blickrichtung.
- **Nest-Halle** in der Test-Arena (zwei Wände + Decke) zum Ausprobieren.
- Seile kommen sichtbar aus der Hüfte; Farbe zeigt den Zustand (gespannt / Slingshot-Ladung / Nest).

**Entfernt / Geändert**
- Q/E-Momentum-Swing (inkl. LB/RB) komplett entfernt. **Q ist wieder Dash** (zusätzlich Strg / Xbox B).
- Lock-Marker im HUD entfernt. Auto-Aim (2,5 m / 5°-Kegel) arbeitet unsichtbar weiter, das Fadenkreuz
  färbt sich nur dezent. HUD zeigt L/R-Haken und Slingshot-Ladung bzw. NEST.
- Input-Action `hook_combat` → `grapple`; `hook_left`/`hook_right` entfallen.
- Smoke-Test: 42 Checks (u. a. Hüft-Wechsel, Doppel-Tap-Fenster, Slingshot, Nest).

### 2026-11-15 – Fix: Pull-Abbruch durch lokale .uid-Datei
- `tests/movement_smoke_test.gd.uid` aus dem Repo genommen (wird lokal von Godot erzeugt, jetzt gitignored).
- `start_game.bat` loest kuenftig Konflikte mit lokal erzeugten `.uid`-Dateien selbst
  (`tools/fix_uid_conflicts.bat`) und bricht nur noch bei echten lokalen Aenderungen ab.

### 2026-11-15 – Kamera, neues Kampf-Layout, Seil-System v0.2
**Neu**
- **Kamera-Wechsel (P / Xbox View):** nahtlose Überblendung Third-Person ↔ First-Person
  (Kamera im Kopf, Körper wirft nur noch Schatten, eigenes Viewmodel-Messer).
  Fadenkreuz, Grapple-Raycast und Speed-FOV funktionieren in beiden Modi (FP mit eigenem FOV-Bereich).
- **Neues Tasten-Layout (Tastatur + Xbox):**
  LMB/X Messer · RMB/LT Combat-Grapple + Target-Lock · Q/LB + E/RB Momentum-Swing ·
  Shift/L3 Sprint · Space/A Sprung/Höhe · Strg/B Dash · P/View Kamera · R/Menu Reset ·
  rechter Stick Kamera.
- **Auto-Aim (Kegel):** Gegner rasten im Radius von mind. 2,5 m um das Fadenkreuz ein (wächst mit der
  Distanz über einen 5°-Kegel). Für Geometrie: exakter Strahl, sonst Strahlenkegel um das Fadenkreuz.
  Lock-Marker im HUD springt auf den eingerasteten Punkt.
- **Combat-Grapple (RMB halten):** zieht mit voller Wucht heran. Auf Gegner: Anflug über das Ziel →
  Sturzangriff von oben (3× Messerschaden) → Abprall nach oben, Seil bleibt dran.
- **Momentum-Swing (Q/E halten):** Haken links/rechts automatisch schräg vorne-oben, Bogen nach vorne,
  Höhen-Regler hält die Höhe; Q↔E-Wechsel übernimmt die Zielhöhe. Space = einholen / Höhe gewinnen.
- **Seil-Bending:** Seile wickeln sich um Kanten (Knickpunkt = temporärer physikalischer Anker) und
  wickeln sich beim Zurückschwingen wieder ab. Kein Durchschneiden von Wänden mehr.
- **Reißfeste Seile:** lösen sich nie von selbst, nur beim Loslassen der Taste. Am Ankerpunkt:
  Rebound im Bogen drüber hinaus statt Abkoppeln.
- **Jagdmesser (`scripts/knife_combat.gd`):** 3er-Combo (Windup/Active/Recovery), Treffer per
  Kugel-Abfrage in Blickrichtung, Schaden skaliert mit Tempo, blockiert das Movement nicht.
- **Trainings-Dummies** in der Arena (Boden, Plattformen, schwebend) + **Swing-Allee** (Säulenreihen).
- Alle Seil-Segmente werden über **ein** MultiMesh gerendert.

**Geändert**
- Dash von Q/RMB auf **Strg / Xbox B** verlegt (Q/E/RMB sind jetzt Seile).
- State `GRAPPLE` → `HOOKED` (ein oder mehrere Seile aktiv).
- Smoke-Test auf 38 Checks erweitert (Kamera, Messer, Auto-Aim, Dive, Rebound, Bending, Swing).

### 2026-11-15 – Movement-Prototyp v0.1
**Neu**
- Projektstruktur: `scenes/`, `scripts/`, `assets/`, `docs/`, `tests/`.
- Guardian-Controller (`scripts/guardian_controller.gd`, `CharacterBody3D`):
  - Laufen / Sprinten mit Momentum-Erhalt (Speed aus Dash/Grapple wird am Boden nur sanft abgebaut).
  - Air-Control (Quake-artig), variable Sprunghöhe, Coyote-Time, Jump-Buffer.
  - Dash mit 2 Charges (Boden/Luft), Dash-Jump, Gas-Stoß während des Grapples.
  - Grapple-Hook: Seil-Constraint mit Swing, automatisches Einholen, Space = Gas-Boost, Lenkung per WASD.
  - Wall-Run inkl. Wall-Jump.
  - Third-Person-Kamera mit SpringArm, speed-abhängiger FOV.
- Test-Arena (`scenes/test_arena.tscn`): Türme, Wall-Run-Wände, Schwebeplattformen, Blöcke –
  alles über **ein** MultiMesh + **einen** StaticBody gebaut.
- Debug-HUD: Crosshair (grün = Grapple-Ziel in Reichweite), Speed, State, Dash-Charges, FPS.
- Headless-Smoke-Test `tests/movement_smoke_test.gd`.
- Physics-Interpolation aktiviert (gegen Mikroruckler).

**Steuerung**
WASD Laufen · Shift Sprint · Space Sprung / am Seil Gas · Q / Strg / RMB Dash ·
LMB halten Grapple · R Reset · Esc Maus freigeben
