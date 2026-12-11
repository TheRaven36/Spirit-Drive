class_name SpiritAbility
extends Resource
## Eine Faehigkeit aus dem Pool eines Spirits (reine Daten).
## Jeder Spirit hat einen Pool (SpiritData.ability_pool) und 3 ausruestbare Slots
## (SpiritRosterComponent.equipped_abilities). Der Feld-Spirit nutzt sie eigenstaendig
## im Wechsel mit seinem Basis-Angriff (SpiritEntity).

enum Kind { ATTACK, HEAL }

@export var id: StringName
@export var display_name := ""
@export var kind := Kind.ATTACK
@export var damage := 0.0
@export var cooldown := 5.0
## Zustand, den der Treffer am Ziel hinterlaesst (Combo-Zutat).
@export var status := StatusEffects.Status.NONE
## > 0: trifft auch alle Gegner in diesem Radius um das Ziel (Splash).
@export var splash_radius := 0.0
## HEAL: heilt das schwaechere Ziel auf diesen HP-Anteil (moderat, keine Vollheilung).
@export_range(0.0, 1.0) var heal_to := 0.6
