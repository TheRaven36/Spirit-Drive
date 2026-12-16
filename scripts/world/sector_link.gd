class_name SectorLink
extends Resource
## Eine Nachbarschaft im Welt-Graph zwischen zwei Zonen (Kante des WorldMapData-Graphen). Der Uebergang
## ist echtes Gelaende der Landzunge – kein Tunnel, kein Ladetor: kind beschreibt, wie man hinueberkommt.
## Der Graph steuert Vorladen/Aktivieren (Nachbarn), Monster-Wege (Rueckzug) und die Minimap.

## Natuerliche Uebergaenge: zu Fuss begehbar (RIDGE Grat, SLOPE Hang, BREACH Ruinen-Durchbruch, SHORE
## Ufer/Strand) oder nur mit Haken/Sprung (CLIFF Steilkante, ROCK_RIB ueber die Felsrippe).
enum Kind { RIDGE, SLOPE, BREACH, SHORE, CLIFF, ROCK_RIB }
const ON_FOOT: Array[Kind] = [Kind.RIDGE, Kind.SLOPE, Kind.BREACH, Kind.SHORE]

@export var from_sector: StringName
@export var to_sector: StringName
@export var kind := Kind.SLOPE


func connects(a: StringName, b: StringName) -> bool:
	return (from_sector == a and to_sector == b) or (from_sector == b and to_sector == a)


func other(id: StringName) -> StringName:
	return to_sector if id == from_sector else from_sector


func on_foot() -> bool:
	return ON_FOOT.has(kind)
