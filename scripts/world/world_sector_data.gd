class_name WorldSectorData
extends Resource
## Eine Zone (Knoten) der Weltkarte: ein benanntes Territorium der durchgehenden Landzunge – kein eigener
## Raum, keine eigene Szene. Die Zone ist dort, wo ihr Anker am naechsten ist (WorldMapManager.zone_at).
## Die Verbindungen stehen als SectorLink in WorldMapData.links (natuerliche Uebergaenge im Gelaende).

## Region auf der Kathedralen-Karte: HEADQUARTERS = Basen (Zuflucht auf der Landzunge, Himmelsinsel; ohne
## Tiere und Sammelgut), STEM = Hals (Weg zur
## Kathedrale), CENTER = Kathedralen-Bezirk; Aussenbereiche mit Thema in LOOP_THEMES: LOOP_NATURE =
## Wald und Wiesen (Wurzelwald, Quellwiesen; im Tiefland Mammutwald, Kratersteppe, Wurzelschluchten,
## Suedlager), LOOP_MOUNTAIN = Felsband + Windhorst + Ostwand (Steilwand) + Frostzinne + Alte Warte
## (Massiv), LOOP_SWAMP = Osthang, Fluss, Muendung, Kueste, Hochsee, Prielsumpf, Seenplatte,
## LOOP_DESERT = Glutduenen und Tafelberge im Osten der Insel.
## HARDCORE_* gehoeren zur spaeteren Kontrast-Map (Feuer vs. Eis).
enum Region {
	HEADQUARTERS, STEM, CENTER,
	LOOP_NATURE, LOOP_SWAMP, LOOP_MOUNTAIN, LOOP_DESERT,
	HARDCORE_FIRE, HARDCORE_ICE,
}
## Thematisches Profil je Aussenbereich: Name + Biome, die seine Zonen (tags) gemeinsam abdecken.
const LOOP_THEMES := {
	Region.LOOP_NATURE: {"name": "Wald und Wiesen", "biomes": ["forest"]},
	Region.LOOP_SWAMP: {"name": "Kueste und Fluss", "biomes": ["sea", "swamp", "river"]},
	Region.LOOP_MOUNTAIN: {"name": "Hochland", "biomes": ["mountain", "rock"]},
	Region.LOOP_DESERT: {"name": "Glutduenen", "biomes": ["dunes"]},
}
## Zweck einer abseitigen Zone (dead_end): Ruhe/Rueckzug, Rohstoffe, Futter, Anomalie.
const SPOT_TAGS := ["sleep_spot", "resource_spot", "feeding_spot", "anomaly_spot"]
enum CampKind { NONE, HEADQUARTERS, CENTER_CAMP, OUTPOST }
## Ausbaustufen eines Lagers. UNDISCOVERED -> (entdeckt) LOCKED oder AVAILABLE_FOR_BUILD
## -> (gebaut) TIER_1 -> (ausgebaut) UPGRADED. Schnellreise-Ziel ab TIER_1.
enum CampUnlockState { UNDISCOVERED, LOCKED, AVAILABLE_FOR_BUILD, TIER_1, UPGRADED }

@export var id: StringName
@export var display_name := ""
@export var region := Region.STEM
## Mitte der Zone in Welt-x/z (Hoehe = Gelaende); Lager stehen genau hier (ebener Bauplatz der Peninsula).
@export var anchor := Vector2.ZERO
## Schwebende Zone (Himmelsinsel): ebener Boden in dieser Hoehe (m); die Zone gilt nur auf dieser Hoehe
## innerhalb von radius, darunter liegt eine andere Zone. 0 = Gelaende.
@export var floor_height := 0.0
## Ungefaehre Ausdehnung (m): Streuradius fuer Loot/Tiere, Rueckzugsrand, Minimap.
@export var radius := 100.0
## Abseitige Sackgasse (Zweck als SPOT_TAGS in tags), nicht Teil des Rundlaufs.
@export var dead_end := false
## Abweichung von der Grundtemperatur der Region (°C), z. B. kalter, windiger Grat.
@export var temperature_offset := 0.0
## Freie Metadaten fuer Systeme (z. B. "forest" = Baeume, "rock" = Findlinge, "flying_grapple_minions").
@export var tags: PackedStringArray = []
## Rueckzugsplaetze (Welt-x/z) eines Boss-Reviers: Gross-Monster ziehen sich hierhin zurueck statt die Zone
## zu verlassen.
@export var retreats: PackedVector2Array = []

@export_group("Bann")
## Gesperrte Zone (Bann-Nebel stoesst zurueck), bis alle gesetzten Bedingungen erfuellt sind:
## Story-/Fortschritts-Auftrag (QuestLog-ID) erledigt ...
@export var lock_quest := ""
## ... und so viele Spirit-Essenzen zurueckgewonnen (= freigeschaltete Spirits, Boss-Siege).
@export var lock_essences := 0

@export_group("Camp")
@export var camp := CampKind.NONE
@export var camp_start_state := CampUnlockState.UNDISCOVERED
## Platzhalter: Liefer-/Haendler-Quest, die das Bauen erst freigibt (leer = nach Entdeckung baubar).
@export var camp_unlock_quest: StringName
@export var camp_build_cost := {}
@export var camp_upgrade_cost := {}


func has_lock() -> bool:
	return lock_quest != "" or lock_essences > 0
