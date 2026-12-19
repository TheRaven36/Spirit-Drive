class_name QuestLog
extends Node
## Haupt- und Nebenauftraege der Basis + Ausbaustufen ihrer Infrastruktur. Welt-Zustand (ein Knoten
## in world.tscn, Gruppe "quest_log", kein Singleton -> alle Guardians teilen ihn, und er ueberlebt
## das Ent-/Laden des HQ-Sektors). Auftraege schalten Stationen frei bzw. bauen sie aus; ohne Ausbau
## bleiben Stationen Ruinen (InteractionStation.requires). "defense" = Verteidigung des Expeditionslagers
## (camp_defense.gd: Palisade -> Graben -> Steinmauer).
##
## Ablauf: LOCKED (Vorgaenger offen) -> AVAILABLE -> annehmen -> ACTIVE -> abgeben -> DONE.
## "reach"-Auftraege (Prolog) sind von Anfang an aktiv und schliessen sich beim Erreichen selbst.

signal quest_changed(id: String, state: State)
signal quest_completed(id: String)
signal infrastructure_changed(infra: String, level: int)

enum State { LOCKED, AVAILABLE, ACTIVE, DONE }
enum Kind { MAIN, SIDE }

## id -> {kind, name, giver, text, requires [ids], deliver {material: menge} | reach Sektor-ID,
##        unlocks [Infrastruktur, Stufe], reward Gold}. Reihenfolge = Anzeige-Reihenfolge.
const QUESTS := {
	"arrival": {"kind": Kind.MAIN, "name": "Erwachen", "giver": "",
		"text": "Folge dem Hals der Landzunge zum Lager der Expedition – zu dem, was davon uebrig ist.",
		"requires": [], "reach": "hq", "unlocks": [], "reward": 0},
	"own_room": {"kind": Kind.MAIN, "name": "Ein Dach ueber dem Kopf", "giver": "Expeditionsbuch",
		"text": "Zimmer mit Truhe und Ausruestungsstand wieder herrichten.",
		"requires": ["arrival"], "deliver": {"holz": 3}, "unlocks": ["room", 1], "reward": 50},
	"shrine": {"kind": Kind.MAIN, "name": "Der stille Schrein", "giver": "Expeditionsbuch",
		"text": "Den Spirit-Altar im Schrein neu aufrichten.",
		"requires": ["arrival"], "deliver": {"stein": 3}, "unlocks": ["shrine", 1], "reward": 50},
	"palisade": {"kind": Kind.MAIN, "name": "Pfahl um Pfahl", "giver": "Expeditionsbuch",
		"text": "Die Kreaturen kamen ueber die verbrannte Palisade. Neue Pfaehle rings ums Lager setzen.",
		"requires": ["arrival"], "deliver": {"holz": 5}, "unlocks": ["defense", 1], "reward": 60},
	"ditch": {"kind": Kind.MAIN, "name": "Graben und Reiter", "giver": "Expeditionsbuch",
		"text": "Den alten Graben mit Spanischen Reitern spicken, Wachplattformen an die Tore.",
		"requires": ["palisade", "own_room"], "deliver": {"holz": 4, "stein": 2}, "unlocks": ["defense", 2],
		"reward": 80},
	"stone_wall": {"kind": Kind.MAIN, "name": "Mauer aus Stein", "giver": "Schmied",
		"text": "Holz brennt. Eine Steinmauer mit Wehrgang und Tortuermen ersetzt die Palisade.",
		"requires": ["ditch", "forge"], "deliver": {"stein": 8, "holz": 2, "gold": 100}, "unlocks": ["defense", 3],
		"reward": 120},
	"forge": {"kind": Kind.MAIN, "name": "Funken am Amboss", "giver": "Expeditionsbuch",
		"text": "Esse und Amboss fuer den Schmied aufbauen.",
		"requires": ["own_room"], "deliver": {"stein": 4, "holz": 2}, "unlocks": ["forge", 1], "reward": 80},
	"forge_2": {"kind": Kind.MAIN, "name": "Haerteres Eisen", "giver": "Schmied",
		"text": "Der Schmied braucht Riesen-Material fuer bessere Arbeit.",
		"requires": ["forge", "shrine"], "deliver": {"riesen_splitter": 1, "stein": 3, "gold": 100},
		"unlocks": ["forge", 2], "reward": 100},
	"merchant": {"kind": Kind.SIDE, "name": "Ein Haendler auf Durchreise", "giver": "Haendler",
		"text": "Ein Stand aus Holz, dann bleibt der Haendler.",
		"requires": ["arrival"], "deliver": {"holz": 2, "gold": 50}, "unlocks": ["merchant", 1], "reward": 0},
	"supply_route": {"kind": Kind.SIDE, "name": "Versorgungsweg", "giver": "Haendler",
		"text": "Wegmarken und Lagerkisten: danach Schnellreise zwischen gebauten Lagern.",
		"requires": ["merchant"], "deliver": {"holz": 4, "stein": 2}, "unlocks": ["transport", 1], "reward": 60},
	"garden": {"kind": Kind.SIDE, "name": "Ein Fleck Erde", "giver": "Gaertner",
		"text": "Ein Beet anlegen. Dung macht die Erde fett.",
		"requires": ["arrival"], "deliver": {"dung": 2, "holz": 1}, "unlocks": ["garden", 1], "reward": 30},
	"garden_2": {"kind": Kind.SIDE, "name": "Zweites Beet", "giver": "Gaertner",
		"text": "Noch ein Beet – mehr Ernte.",
		"requires": ["garden"], "deliver": {"dung": 3}, "unlocks": ["garden", 2], "reward": 30},
	"forge_3": {"kind": Kind.SIDE, "name": "Meisterstueck", "giver": "Haendler",
		"text": "Ueber den Versorgungsweg kommt Werkzeug fuer die letzte Schmied-Stufe.",
		"requires": ["forge_2", "supply_route"], "deliver": {"riesen_splitter": 2, "gold": 200},
		"unlocks": ["forge", 3], "reward": 150},
}

@export var world_map_path: NodePath
@export var guardian_path: NodePath

var _states := {}   # Auftrags-ID -> State
var _levels := {}   # Infrastruktur -> Stufe

@onready var _world_map := get_node_or_null(world_map_path) as WorldMapManager
@onready var _guardian := get_node_or_null(guardian_path) as GuardianController


# Zustand schon vor _ready, damit Stationen ihn unabhaengig von der Baum-Reihenfolge lesen koennen.
func _init() -> void:
	for id: String in QUESTS:
		_states[id] = State.ACTIVE if QUESTS[id].has("reach") and QUESTS[id].requires.is_empty() \
				else State.LOCKED
	_refresh_available()


func state(id: String) -> State:
	return _states.get(id, State.LOCKED)


func level(infra: String) -> int:
	return _levels.get(infra, 0)


func quests_of(kind: Kind) -> Array[String]:
	var out: Array[String] = []
	for id: String in QUESTS:
		if QUESTS[id].kind == kind:
			out.append(id)
	return out


func active_quests() -> Array[String]:
	var out: Array[String] = []
	for id: String in QUESTS:
		if state(id) == State.ACTIVE:
			out.append(id)
	return out


func has_active_quests() -> bool:
	return not active_quests().is_empty()


func accept(id: String) -> bool:
	if state(id) != State.AVAILABLE:
		return false
	_set_state(id, State.ACTIVE)
	return true


func can_turn_in(id: String, progress: GuardianProgress) -> bool:
	return state(id) == State.ACTIVE and QUESTS[id].has("deliver") and progress.can_afford(QUESTS[id].deliver)


## Liefer-Auftrag abgeben: Material aus Rucksack + Truhe, Belohnung in Gold.
func turn_in(id: String, progress: GuardianProgress) -> bool:
	if not can_turn_in(id, progress) or not progress.spend(QUESTS[id].deliver):
		return false
	_complete(id, progress)
	return true


## Ausbaustufe setzen (nur aufwaerts). Von Auftraegen genutzt.
func raise_level(infra: String, to_level: int) -> void:
	if to_level <= level(infra):
		return
	_levels[infra] = to_level
	infrastructure_changed.emit(infra, to_level)


func _complete(id: String, progress: GuardianProgress) -> void:
	_set_state(id, State.DONE)
	var q: Dictionary = QUESTS[id]
	if not q.unlocks.is_empty():
		raise_level(q.unlocks[0], q.unlocks[1])
	if progress != null and q.reward > 0:
		progress.materials["gold"] = progress.gold() + q.reward
		progress.changed.emit()
	_refresh_available()
	quest_completed.emit(id)


func _set_state(id: String, s: State) -> void:
	_states[id] = s
	quest_changed.emit(id, s)


func _refresh_available() -> void:
	for id: String in QUESTS:
		if state(id) == State.LOCKED and QUESTS[id].requires.all(func(r: String) -> bool: return state(r) == State.DONE):
			_set_state(id, State.AVAILABLE)


# --- Ziel erreichen (Prolog) --------------------------------------------------
## "reach": erledigt, sobald der Guardian in der SafeZone des Ziel-Sektors steht.
func _physics_process(_delta: float) -> void:
	if _world_map == null or _guardian == null:
		return
	for id in active_quests():
		var target: String = QUESTS[id].get("reach", "")
		if target != "" and _world_map.current_sector(_guardian) == StringName(target) \
				and _world_map.is_in_safe_zone(_guardian):
			_complete(id, _guardian.progress)
