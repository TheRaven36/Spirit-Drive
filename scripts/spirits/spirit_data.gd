class_name SpiritData
extends Resource
## Datenblatt eines Spirits (reine Daten, keine Logik im Kampf).
##
## Die 9 Basis-Spirits liegen als .tres unter res://data/spirits/ (siehe SpiritLibrary).
## Drei Zirkel (Saeulen) mit je drei Spirits:
##   NATURE  Zirkel 1, Ur-Elemente ............. FIRE (+ Blitz/Entladung), WATER (+ Eis/Frost), EARTH (Terra)
##   ORDER   Zirkel 2, Licht/Schatten/Balance .. LIGHT, SHADOW, BALANCE (Gleichgewicht zwischen beiden)
##   CYCLE   Zirkel 3, Zeit/Leben/Tod .......... LIFE, TIME, DEATH
## Saeulen-Vorteil (Schere-Stein-Papier): NATURE > ORDER > CYCLE > NATURE,
## siehe SpiritRosterComponent.pillar_multiplier().

enum Pillar { NATURE, ORDER, CYCLE }
enum Element { FIRE, WATER, EARTH, LIGHT, SHADOW, BALANCE, LIFE, TIME, DEATH }
enum EvolutionStage { CORE, ASPIRANT, KEEPER, TITAN, GOD }

## Element -> zugehoerige Saeule (zur Validierung der Ressourcen).
const ELEMENT_PILLAR := {
	Element.FIRE: Pillar.NATURE, Element.WATER: Pillar.NATURE, Element.EARTH: Pillar.NATURE,
	Element.LIGHT: Pillar.ORDER, Element.SHADOW: Pillar.ORDER, Element.BALANCE: Pillar.ORDER,
	Element.LIFE: Pillar.CYCLE, Element.TIME: Pillar.CYCLE, Element.DEATH: Pillar.CYCLE,
}

@export var spirit_name := ""
@export var pillar: Pillar = Pillar.NATURE
@export var element: Element = Element.FIRE
@export var evolution_stage: EvolutionStage = EvolutionStage.CORE
## Eindeutige Signalfarbe: Greybox-Visual, Klingen-Glow/-Trail und HUD-Slot.
@export var theme_color := Color.WHITE
## Faktor auf den Messer-Schaden, solange der Spirit in der Waffe gesockelt ist.
@export var weapon_damage_multiplier := 1.0
## Elementar-Effekt beim Treffer, z. B. "burn", "slow", "stagger" ...
@export var special_effect_tag := ""
## Faehigkeiten-Pool (inkl. Sub-Elemente, z. B. Feuer -> Entladung). 3 davon sind ausgeruestet.
@export var ability_pool: Array[SpiritAbility] = []

## Anzahl ausruestbarer Faehigkeiten-Slots pro Spirit.
const ABILITY_SLOTS := 3


## Standard-Ausruestung: die ersten ABILITY_SLOTS Faehigkeiten des Pools.
func default_loadout() -> Array[SpiritAbility]:
	return ability_pool.slice(0, ABILITY_SLOTS)


func pillar_name() -> String:
	return Pillar.keys()[pillar]


func element_name() -> String:
	return Element.keys()[element]


## true, wenn Element und Saeule zusammenpassen.
func is_consistent() -> bool:
	return ELEMENT_PILLAR.get(element, -1) == pillar
