class_name CreatureData
extends Resource
## Datenblatt einer Kreatur (reine Daten): passive Fauna, kleine Monster ("Ads") und
## Alpha-Praedatoren. Die .tres liegen unter res://data/creatures/, Konzepte in docs/DESIGN.md.
##
## Rollen (Welt-Kohaerenz, siehe Style-Regeln):
##   PASSIVE ... harmlos, gedaempfte Natur-Farben, weiches Leuchten – Jagd- und Schwung-Ziel.
##   SMALL ..... schnell, ueberschaubar, kalt-rote Augen, Stacheln in der Silhouette – Loot-Quelle.
##   ALPHA ..... Masse, klare Telegraph-Muster (Glow wird rot), Rang 2 – erst mit Rang-2-Waffe.

enum Role { PASSIVE, SMALL, ALPHA }
enum Behavior { GRAZE, HUNT, FLY }

@export var id := ""
@export var display_name := ""
@export var role: Role = Role.PASSIVE
@export var behavior: Behavior = Behavior.GRAZE
## Rang des Monsters (Waffen-Rang darunter = GuardianProgress.TIER_PENALTY je Stufe).
@export var tier := 1
@export var max_hp := 100.0
@export var move_speed := 5.0
## Umherstreifen um den Spawn (m); Flieger kreisen auf hover_height.
@export var wander_radius := 12.0
@export var hover_height := 0.0
@export_group("Angriff")
@export var aggro_range := 0.0
@export var attack_damage := 0.0
@export var attack_range := 2.0
@export var attack_windup := 0.45
@export var attack_cooldown := 1.6
@export_group("Silhouette")
## Rumpf-Halbachsen (Ellipsoid), Grundfarbe gedaempft, Akzent leuchtet (Augen/Fluegel).
@export var body_size := Vector3(0.8, 0.6, 1.2)
@export var color := Color(0.35, 0.38, 0.32)
@export var accent := Color(0.6, 1.0, 0.7)
@export var spikes := 0
@export var wings := false
@export_group("Beute")
## Material-id -> Menge (GuardianProgress.MATERIALS).
@export var drops := {}
## Essenz fuer jeden Spirit im Roster (Spirit-Level).
@export var essence := 0
@export_group("Design")
@export_multiline var concept := ""


func is_hostile() -> bool:
	return role != Role.PASSIVE
