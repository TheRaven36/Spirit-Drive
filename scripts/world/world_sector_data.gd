class_name WorldSectorData
extends Resource
## Ein Sektor (Knoten) des Kleeblatt-Weltgeruests: Region, Whitebox-Szene, optionales Lager.
## Die Verbindungen stehen als SectorLink in WorldMapData.links (kein festes Array pro Sektor).

## Lage im Kleeblatt (Themen siehe LOOP_THEMES; LOOP_SWAMP = Kuesten-Schleife mit Meer, Sumpf und Fluss).
## HARDCORE_* gehoeren zur spaeteren Kontrast-Map (Feuer/Vulkan vs. Eis/Blizzard).
enum Region {
	HEADQUARTERS, STEM, CENTER,
	LOOP_NATURE, LOOP_SWAMP, LOOP_MOUNTAIN, LOOP_DESERT,
	HARDCORE_FIRE, HARDCORE_ICE,
}
## Thematisches Profil je Kleeblatt-Schleife: Name + Biome, die ihre Sektoren (tags) gemeinsam abdecken.
const LOOP_THEMES := {
	Region.LOOP_NATURE: {"name": "Wald-Schleife", "biomes": ["forest"]},
	Region.LOOP_SWAMP: {"name": "Kuesten-Schleife", "biomes": ["sea", "swamp", "river"]},
	Region.LOOP_MOUNTAIN: {"name": "Gipfel-Schleife", "biomes": ["mountain", "snow"]},
	Region.LOOP_DESERT: {"name": "Wuesten-Schleife", "biomes": ["desert", "rock"]},
}
## Zweck einer aeusseren Nische (dead_end): Ruhe/Rueckzug, Rohstoffe, Futter, Anomalie.
const SPOT_TAGS := ["sleep_spot", "resource_spot", "feeding_spot", "anomaly_spot"]
enum CampKind { NONE, HEADQUARTERS, CENTER_CAMP, OUTPOST }
## Ausbaustufen eines Lagers. UNDISCOVERED -> (entdeckt) LOCKED oder AVAILABLE_FOR_BUILD
## -> (gebaut) TIER_1 -> (ausgebaut) UPGRADED. Schnellreise-Ziel ab TIER_1.
enum CampUnlockState { UNDISCOVERED, LOCKED, AVAILABLE_FOR_BUILD, TIER_1, UPGRADED }

@export var id: StringName
@export var display_name := ""
@export var region := Region.STEM
@export_file("*.tscn") var scene_path := ""
## Lage auf der Karte (Minimap). Die Sektoren docken zur Laufzeit relativ aneinander an und haben
## keine gemeinsamen Welt-Koordinaten – daher feste Kartenpositionen (Einheit frei, y = Sueden).
@export var map_position := Vector2.ZERO
## Abseitige Sackgassen-Nische (Zweck als SPOT_TAGS in tags), nicht Teil des Rundlaufs.
@export var dead_end := false
## Abweichung von der Grundtemperatur der Region (°C), z. B. kalter, verschneiter Gipfel.
@export var temperature_offset := 0.0
## Freie Platzhalter-Metadaten fuer spaetere Systeme (z. B. "hidden_adds", "flying_grapple_minions").
@export var tags: PackedStringArray = []

@export_group("Camp")
@export var camp := CampKind.NONE
@export var camp_start_state := CampUnlockState.UNDISCOVERED
## Platzhalter: Liefer-/Haendler-Quest, die das Bauen erst freigibt (leer = nach Entdeckung baubar).
@export var camp_unlock_quest: StringName
@export var camp_build_cost := {}
@export var camp_upgrade_cost := {}
