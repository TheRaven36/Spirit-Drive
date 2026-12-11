class_name FaunaCatalog
extends Resource
## Alle Tierarten des Oekosystems (res://data/ecosystem/fauna_catalog.tres): neutrale Fauna,
## spirit-gepraegte Rudel, Alpha-Predatoren und die 9 Spirit-Hauptbosse. Reine Abfragen.

const PATH := "res://data/ecosystem/fauna_catalog.tres"

@export var creatures: Array[CreatureData] = []


static func load_default() -> FaunaCatalog:
	return load(PATH) as FaunaCatalog


func get_creature(id: StringName) -> CreatureData:
	for c in creatures:
		if c.id == id:
			return c
	return null


func of_kind(kind: CreatureData.Kind) -> Array[CreatureData]:
	var out: Array[CreatureData] = []
	for c in creatures:
		if c.kind == kind:
			out.append(c)
	return out


## Arten einer Sorte, die in region leben.
func in_region(kind: CreatureData.Kind, region: int) -> Array[CreatureData]:
	return of_kind(kind).filter(func(c: CreatureData) -> bool: return c.lives_in(region))


## Die 9 Hauptbosse in Freischalt-Reihenfolge.
func bosses() -> Array[CreatureData]:
	var out := of_kind(CreatureData.Kind.SPIRIT_BOSS)
	out.sort_custom(func(a: CreatureData, b: CreatureData) -> bool: return a.boss_order < b.boss_order)
	return out


func boss_of(element: SpiritData.Element) -> CreatureData:
	for b in bosses():
		if b.element == element:
			return b
	return null
