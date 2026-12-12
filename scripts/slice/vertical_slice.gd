class_name VerticalSlice
extends Node3D
## Vertical Slice v1 – erster geschlossener Spiel-Faden (Hauptszene):
##   Start am Rand der Basis-Ruine (Stufe-0-Ausruestung) -> Areal: Anker, Gegner, Materialien
##   -> Feuer-Statue erwecken (Feuer-Spirit-Begleiter) -> zurueck: Lagerfeuer + Schmiede aufbauen,
##   Messer/Haken/Ruestung schmieden.
## Diese Szene verdrahtet nur: Stufen-Werte anwenden, Meldungen ans HUD, Spielstand erfassen
## (capture_state) und wiederherstellen (apply_state; SaveManager laedt dafuer die Szene neu).

@onready var guardian: GuardianController = $Guardian
@onready var companion: FireSpiritCompanion = $Guardian/FireSpirit
@onready var statue: FireStatue = $Statue
@onready var campfire: CampfireStation = $Base/Campfire
@onready var blacksmith: BlacksmithStation = $Base/Blacksmith
@onready var overlay: ResourceOverlay = $ResourceOverlay

## Eingesammelte feste Knotenpunkte (ResourcePickup.node_id).
var collected_nodes: Array[String] = []


func _ready() -> void:
	guardian.progress.apply_gear()
	for n in get_tree().get_nodes_in_group("resource_node"):
		(n as ResourcePickup).collected.connect(_on_node_collected)
	for s: Node in [statue, campfire, blacksmith]:
		s.notice.connect(overlay.show_message)
	var pending: Dictionary = SaveManager.take_pending()
	if not pending.is_empty():
		apply_state(pending)
		overlay.show_message("Spielstand geladen  (%s)" % pending.get("timestamp", ""))


func _on_node_collected(p: ResourcePickup) -> void:
	if not collected_nodes.has(p.node_id):
		collected_nodes.append(p.node_id)


## Aktueller Zustand im Spielstand-Format (ohne save_version/timestamp – die setzt SaveManager).
func capture_state() -> Dictionary:
	var p := guardian.progress
	var pos := guardian.global_position
	var inv := {}
	for id: String in GuardianProgress.BASE_MATERIALS:
		inv[id] = p.materials.get(id, 0)
	return {
		"player": {"position": [pos.x, pos.y, pos.z], "rotation_y": guardian.view_yaw(),
				"current_hp": guardian.health.hp, "max_hp": guardian.health.max_hp},
		"gear": {"knife_level": p.gear_levels.knife, "grapple_level": p.gear_levels.grapple,
				"armor_level": p.gear_levels.armor},
		"spirits": {"fire_spirit_unlocked": companion.unlocked,
				"active_spirit": "fire" if companion.unlocked else "none"},
		"inventory": inv,
		"base": {"campfire_level": campfire.level, "blacksmith_level": blacksmith.level},
		"world_flags": {"fire_statue_activated": statue.is_active, "collected_nodes": collected_nodes.duplicate()},
	}


## Spielstand auf die frisch geladene Szene anwenden. Reihenfolge: Welt -> Ausruestung -> HP -> Position.
func apply_state(d: Dictionary) -> void:
	var flags: Dictionary = d.get("world_flags", {})
	_apply_world(flags, d.get("base", {}))
	if d.get("spirits", {}).get("fire_spirit_unlocked", false):
		companion.unlock()
	var p := guardian.progress
	var inv: Dictionary = d.get("inventory", {})
	for id: String in GuardianProgress.BASE_MATERIALS:
		p.materials[id] = int(inv.get(id, 0))
	var gear: Dictionary = d.get("gear", {})
	for slot: String in GuardianProgress.GEAR_SLOTS:
		p.gear_levels[slot] = int(gear.get(slot + "_level", 0))
	p.gear_bonus = blacksmith.gear_bonus()
	p.apply_gear()
	var pl: Dictionary = d.get("player", {})
	guardian.health.set_hp(float(pl.get("current_hp", guardian.health.max_hp)))
	var pos: Array = pl.get("position", [])
	if pos.size() == 3:
		guardian.teleport(Vector3(pos[0], pos[1], pos[2]), float(pl.get("rotation_y", 0.0)))


func _apply_world(flags: Dictionary, base: Dictionary) -> void:
	if flags.get("fire_statue_activated", false):
		statue.set_active(true)
	collected_nodes.assign(flags.get("collected_nodes", []))
	for n in get_tree().get_nodes_in_group("resource_node"):
		if collected_nodes.has((n as ResourcePickup).node_id):
			n.queue_free()
	campfire.set_level(int(base.get("campfire_level", 0)))
	if campfire.is_lit():
		guardian.set_spawn_point(campfire.respawn_point())
	blacksmith.set_level(int(base.get("blacksmith_level", 0)))
