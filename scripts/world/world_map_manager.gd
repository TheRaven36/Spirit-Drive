class_name WorldMapManager
extends Node
## Laufzeit-Seite der Weltkarte (ein Knoten in world.tscn, kein Singleton -> coop-tauglich:
## alle Guardians teilen sich den Welt-Zustand dieses Knotens).
##
## Streaming-Kette: Laedt ein SeamlessLoadingGate einen Sektor, setzt der Manager fuer jede weitere
##   Spieler-Verbindung dieses Sektors den passenden Uebergang an dessen Exit-Marker. Uebergaenge,
##   deren beide Seiten weder geladen sind noch laden, werden entfernt -> nur das aktive Areal
##   (+ seine Uebergaenge) liegt im Speicher. monster_only-Links bekommen keinen Uebergang.
## Sperren: Laufzeit-Zustand je Link (Start = SectorLink.block); unlock_link() oeffnet auch das Gate.
##   Freischaltung: refresh_unlocks() oeffnet jede Sperre, deren Bedingung (SectorLink.unlock_quest erledigt,
##   unlock_essences Spirit-Essenzen zurueckgewonnen) erfuellt ist – bei jedem erledigten Auftrag und jeder
##   neuen Essenz. So oeffnen sich Felsbogen, Kueste und Kirchenschiff schrittweise.
## Absturz-Rettung: Faellt ein Guardian FALL_MARGIN unter den tiefsten geladenen Boden (Sektor oder
##   Uebergang), landet er wieder an seiner letzten sicheren Bodenposition (Rueckfallebene hinter den
##   lueckenlosen Weltgrenzen).
## Lager: CampUnlockState je Sektor; Schnellreise nur aus einer SafeZone zu Lagern ab TIER_1
##   und erst mit Versorgungsweg (QuestLog-Ausbau "transport", ohne QuestLog frei).
## Loot: beim Laden streut der Sektor Material seiner Region (LootPickup.scatter) und Erntestellen
## (HarvestNode.scatter: Kraeuter/Erz/Kristall, mit dem Messer zu ernten).
## Vorladen: Areale bis PRELOAD_DEPTH Schritte vom geladenen Areal entfernt liegen als fertige PackedScene
##   im Speicher – direkte Nachbarn mit voller Kraft (Sub-Threads), zwei Schritte entfernt nebenbei.
##   Betritt man einen Uebergang, holt das Gate die Szene sofort aus dem Cache statt erst zu laden.

signal sector_loaded(id: StringName, node: Node3D)
signal sector_unloaded(id: StringName)
signal link_unlocked(link: SectorLink)
signal camp_state_changed(id: StringName, state: WorldSectorData.CampUnlockState)
signal fast_travel_finished(id: StringName)

const TRANSITION_SCENES := {
	SectorLink.TransitionType.ORGANIC_TUNNEL: "res://scenes/organic_transition_tunnel.tscn",
	SectorLink.TransitionType.SLOPED_SHORTCUT: "res://scenes/transitions/sloped_cave_shortcut.tscn",
	SectorLink.TransitionType.LONG_TRAIL: "res://scenes/transitions/long_trail_transition.tscn",
}
const ROCK_PASS_SCENES := {
	SectorLink.PassVariant.CANYON: "res://scenes/transitions/rock_pass_canyon.tscn",
	SectorLink.PassVariant.GORGE: "res://scenes/transitions/rock_pass_gorge.tscn",
	SectorLink.PassVariant.SERPENTINE: "res://scenes/transitions/rock_pass_serpentine.tscn",
	SectorLink.PassVariant.STEEP: "res://scenes/transitions/rock_pass_steep.tscn",
}
const CAMP := WorldSectorData.CampUnlockState
## Material je Region (HQ: keins – dort wird gebaut, nicht gesammelt).
const REGION_LOOT := {
	WorldSectorData.Region.STEM: ["holz", "stein"],
	WorldSectorData.Region.CENTER: ["stein", "holz", "dung"],
	WorldSectorData.Region.LOOP_NATURE: ["holz", "dung"],
	WorldSectorData.Region.LOOP_SWAMP: ["dung", "holz", "riesen_splitter"],
	WorldSectorData.Region.LOOP_MOUNTAIN: ["stein", "riesen_splitter"],
	WorldSectorData.Region.LOOP_DESERT: ["stein", "dung"],
}
## Erntestellen je Region (HarvestNode.scatter): Kraeuter, Erz, Kristall.
const REGION_HARVEST := {
	WorldSectorData.Region.STEM: ["heilkraut", "eisenerz"],
	WorldSectorData.Region.CENTER: ["heilkraut", "eisenerz", "kristall"],
	WorldSectorData.Region.LOOP_NATURE: ["heilkraut", "windblatt"],
	WorldSectorData.Region.LOOP_SWAMP: ["steinmoos", "heilkraut"],
	WorldSectorData.Region.LOOP_MOUNTAIN: ["eisenerz", "kristall"],
	WorldSectorData.Region.LOOP_DESERT: ["glutwurz", "kristall"],
}
## Hoehe ueber dem Spawn-Marker bei der Schnellreise-Ankunft (Kapsel-Mitte).
const SPAWN_LIFT := 1.0
## So tief unter dem tiefsten geladenen Boden gilt ein Guardian als aus der Welt gefallen.
const FALL_MARGIN := 40.0
## Gespeicherte sichere Position muss so nah ueber Boden liegen (sonst ist ihr Areal schon entladen).
const SAFE_GROUND_PROBE := 4.0
## So viele Schritte (offene Spieler-Wege) weit wird vorgeladen.
const PRELOAD_DEPTH := 2

@export var map: WorldMapData
## Platzhalter fuer die spaetere Hardcore-Kontrast-Map (Feuer/Vulkan vs. Eis/Blizzard), noch deaktiviert.
@export var hardcore_map: WorldMapData
@export var areas_path: NodePath
@export var guardian_path: NodePath

var _areas: Node3D
var _guardian: Node3D
var _blocks := {}   # SectorLink -> GateBlockType (Laufzeit)
var _camps := {}    # Sektor-ID -> CampUnlockState
var _opened := {}   # SectorLink -> true: Einbahn-Abkuerzung von innen geoeffnet (Geroell weg)
var _loaded := {}   # Sektor-ID -> Node3D
var _gates := {}    # SectorLink -> SeamlessLoadingGate
var _travel_target: StringName
var _travel_guardian: Node3D
var _safe := {}     # Guardian -> letzte Position auf dem Boden
var _preloaded := {}   # Szenen-Pfad -> PackedScene (fertig, Referenz haelt sie im Cache)
var _preloading := {}  # Szenen-Pfad -> true (Hintergrund-Laden laeuft)


func _ready() -> void:
	add_to_group("world_map")
	_areas = get_node(areas_path) as Node3D
	_guardian = get_node_or_null(guardian_path) as Node3D
	for l in map.links:
		_blocks[l] = l.block
	for s in map.sectors:
		_camps[s.id] = s.camp_start_state
	# Bereits in der Welt platzierte Uebergaenge (z. B. Hoehlen-Tunnel) uebernehmen.
	for c in _areas.get_children():
		if c is SeamlessLoadingGate:
			_register_gate(c, map.link_between(c.sector_a, c.sector_b))
	for c in _gates.values():
		for e in [SeamlessLoadingGate.End.A, SeamlessLoadingGate.End.B]:
			if c.area(e) != null:
				_on_sector_loaded(c.sector_at(e), c.area(e))
	_connect_progress.call_deferred()


func loaded_sectors() -> Array:
	return _loaded.keys()


func sector_node(id: StringName) -> Node3D:
	var n: Node3D = _loaded.get(id)
	return n if is_instance_valid(n) else null


func gate_for(link: SectorLink) -> SeamlessLoadingGate:
	var g: SeamlessLoadingGate = _gates.get(link)
	return g if is_instance_valid(g) else null


func gates() -> Array[SeamlessLoadingGate]:
	var out: Array[SeamlessLoadingGate] = []
	for l: SectorLink in _gates:
		if gate_for(l) != null:
			out.append(gate_for(l))
	return out


## Sektor, in dem body gerade ist: im Uebergang die naehere Seite, sonst der naechste geladene Sektor.
func current_sector(body: Node3D) -> StringName:
	for g in gates():
		var p := g.progress_of(body.global_position)
		if p >= 0.0:
			return g.sector_a if p < g.length * 0.5 else g.sector_b
	var best: StringName
	var best_d := INF
	for id: StringName in _loaded:
		var n := sector_node(id)
		if n != null and n.global_position.distance_to(body.global_position) < best_d:
			best_d = n.global_position.distance_to(body.global_position)
			best = id
	return best


# --- Streaming-Kette ---------------------------------------------------------
func _register_gate(gate: SeamlessLoadingGate, link: SectorLink) -> void:
	if link == null:
		push_warning("WorldMap: kein Link fuer Uebergang %s" % gate.name)
		return
	_gates[link] = gate
	gate.area_loaded.connect(func(end: int, node: Node3D) -> void: _on_sector_loaded(gate.sector_at(end), node))
	gate.area_unloaded.connect(func(end: int) -> void: _on_sector_unloaded(gate.sector_at(end)))
	gate.shortcut_opened.connect(func() -> void: _opened[link] = true)


func _on_sector_loaded(id: StringName, node: Node3D) -> void:
	_loaded[id] = node
	if _camps.get(id) == CAMP.UNDISCOVERED:
		discover_camp(id)
	_apply_camp(id)
	if map.sector(id) != null:
		LootPickup.scatter(node, REGION_LOOT.get(map.sector(id).region, []), hash(id))
		HarvestNode.scatter(node, REGION_HARVEST.get(map.sector(id).region, []), hash(id) + 1)
	for l in map.links_of(id):
		if not l.monster_only and gate_for(l) == null:
			_spawn_gate(l, id)
	_update_preload()
	sector_loaded.emit(id, node)


func _on_sector_unloaded(id: StringName) -> void:
	_loaded.erase(id)
	for l: SectorLink in _gates.keys():
		var g := gate_for(l)
		if g == null or not _gate_alive(g):
			if g != null:
				g.queue_free()
			_gates.erase(l)
	_update_preload()
	sector_unloaded.emit(id)


func _gate_alive(g: SeamlessLoadingGate) -> bool:
	for e in [SeamlessLoadingGate.End.A, SeamlessLoadingGate.End.B]:
		if g.area(e) != null or g.is_loading(e):
			return true
	return false


## Uebergang am Exit-Marker "Exits/<Nachbar>" des geladenen Sektors from_id einsetzen (Seite A = from_id).
func _spawn_gate(link: SectorLink, from_id: StringName) -> void:
	var gate := make_gate(link, from_id, sector_node(from_id))
	if gate == null:
		return
	_areas.add_child(gate)
	_register_gate(gate, link)


## Konfiguriertes, am Exit-Marker von from_node ausgerichtetes Gate (noch nicht im Baum).
func make_gate(link: SectorLink, from_id: StringName, from_node: Node3D) -> SeamlessLoadingGate:
	var to_id := link.other(from_id)
	var marker := from_node.get_node_or_null("Exits/" + str(to_id)) as Node3D
	if marker == null:
		push_warning("WorldMap: Sektor %s hat keinen Exit-Marker zu %s" % [from_id, to_id])
		return null
	var gate := (load(scene_for(link)) as PackedScene).instantiate() as SeamlessLoadingGate
	gate.name = "Gate_%s_%s" % [from_id, to_id]
	gate.sector_a = from_id
	gate.sector_b = to_id
	gate.scene_a = map.sector(from_id).scene_path
	gate.scene_b = map.sector(to_id).scene_path
	gate.block_type = _blocks[link]
	gate.one_way_from = -1 if not link.one_way or is_shortcut_open(link) else \
			(SeamlessLoadingGate.End.A if link.from_sector == from_id else SeamlessLoadingGate.End.B)
	gate.area_a_path = NodePath("../" + str(from_node.name))
	if _guardian != null:
		gate.guardian_path = NodePath("../" + str(_areas.get_path_to(_guardian)))
	var anchor := gate.get_node("EntryAnchor") as Node3D
	gate.transform = _areas.global_transform.affine_inverse() * marker.global_transform \
			* anchor.transform.affine_inverse()
	return gate


func scene_for(link: SectorLink) -> String:
	if link.transition == SectorLink.TransitionType.ROCK_PASS:
		return ROCK_PASS_SCENES[link.pass_variant]
	return TRANSITION_SCENES[link.transition]


# --- Vorladen ------------------------------------------------------------------
## Abstand (Schritte ueber offene Spieler-Wege) jedes Areals bis max_depth zum naechsten geladenen Areal.
func distances(max_depth: int) -> Dictionary:
	var dist := {}
	var queue: Array[StringName] = []
	for id: StringName in _loaded:
		dist[id] = 0
		queue.append(id)
	while not queue.is_empty():
		var cur: StringName = queue.pop_front()
		if dist[cur] >= max_depth:
			continue
		for n in map.neighbors(cur):
			if not dist.has(n) and block_of(map.link_between(cur, n)) == SectorLink.GateBlockType.NONE:
				dist[n] = dist[cur] + 1
				queue.append(n)
	return dist


func is_preloaded(scene_path: String) -> bool:
	return _preloaded.has(scene_path)


func is_preloading(scene_path: String) -> bool:
	return _preloading.has(scene_path)


## Nachbarn (1 Schritt) mit Sub-Threads, 2 Schritte entfernt nebenbei laden; Fernes freigeben.
func _update_preload() -> void:
	var wanted := _preload_wanted()
	for path: String in _preloaded.keys():
		if not wanted.has(path):
			_preloaded.erase(path)
	for path: String in wanted:
		if not _preloaded.has(path) and not _preloading.has(path):
			ResourceLoader.load_threaded_request(path, "", wanted[path] == 1)
			_preloading[path] = true


## Szenen-Pfad -> Abstand (1..PRELOAD_DEPTH) der vorzuladenden Areale.
func _preload_wanted() -> Dictionary:
	var wanted := {}
	var dist := distances(PRELOAD_DEPTH)
	for id: StringName in dist:
		var s := map.sector(id)
		if dist[id] > 0 and s != null and s.scene_path != "":
			wanted[s.scene_path] = mini(wanted.get(s.scene_path, PRELOAD_DEPTH), dist[id])
	return wanted


## Fertige Hintergrund-Ladevorgaenge abholen (nur behalten, was noch gebraucht wird).
func _collect_preloads() -> void:
	if _preloading.is_empty():
		return
	var wanted := _preload_wanted()
	for path: String in _preloading.keys():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_preloading.erase(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var scene := ResourceLoader.load_threaded_get(path)
			if wanted.has(path):
				_preloaded[path] = scene


# --- Sperren -----------------------------------------------------------------
## Einbahn-Abkuerzung schon einmal durchquert (Geroell am falschen Eingang weggestossen)?
func is_shortcut_open(link: SectorLink) -> bool:
	return _opened.has(link)


func block_of(link: SectorLink) -> SectorLink.GateBlockType:
	return _blocks.get(link, SectorLink.GateBlockType.NONE)


## Story-/Monster-Fortschritt: Sperre aufheben (Daten + ggf. geladenes Gate).
func unlock_link(link: SectorLink) -> void:
	if block_of(link) == SectorLink.GateBlockType.NONE:
		return
	_blocks[link] = SectorLink.GateBlockType.NONE
	var g := gate_for(link)
	if g != null:
		g.unlock_gate()
	_update_preload()
	link_unlocked.emit(link)


# --- Freischaltung ------------------------------------------------------------
## Auftraege (QuestLog) und Spirit-Essenzen (je Guardian) melden Fortschritt -> Sperren pruefen.
## Deferred: QuestLog und Guardians sind erst nach ihrem _ready in ihren Gruppen.
func _connect_progress() -> void:
	var q := _quest_log()
	if q != null:
		q.quest_completed.connect(func(_id: String) -> void: refresh_unlocks())
	for g in get_tree().get_nodes_in_group("guardian"):
		var roster := g.get_node_or_null("SpiritRoster") as SpiritRosterComponent
		if roster != null:
			roster.essence_recovered.connect(func(_e: SpiritData.Element) -> void: refresh_unlocks())
	refresh_unlocks()


func _quest_log() -> QuestLog:
	return get_tree().get_first_node_in_group("quest_log") as QuestLog


## Meiste zurueckgewonnene Essenzen eines Guardians (Coop: der Fortschritt der Gruppe zaehlt).
func essence_count() -> int:
	var best := 0
	for g in get_tree().get_nodes_in_group("guardian"):
		var roster := g.get_node_or_null("SpiritRoster") as SpiritRosterComponent
		if roster != null:
			best = maxi(best, roster.essence.size())
	return best


## Bedingung der Sperre erfuellt? Ohne Bedingung nie (nur per unlock_link, z. B. Story-Skript).
## Ohne QuestLog zaehlt nur die Essenz-Bedingung (wie Ecosystem bei den Bossen).
func unlock_condition_met(link: SectorLink) -> bool:
	if not link.has_unlock_condition():
		return false
	var q := _quest_log()
	if link.unlock_quest != "" and q != null and q.state(link.unlock_quest) != QuestLog.State.DONE:
		return false
	return essence_count() >= link.unlock_essences


func refresh_unlocks() -> void:
	for l in map.links:
		if block_of(l) != SectorLink.GateBlockType.NONE and unlock_condition_met(l):
			unlock_link(l)


# --- Absturz-Rettung ----------------------------------------------------------
func _physics_process(_delta: float) -> void:
	if _loaded.is_empty():
		return
	var limit := fall_limit()
	for g in get_tree().get_nodes_in_group("guardian"):
		var body := g as CharacterBody3D
		if body == null:
			continue
		if body.global_position.y < limit:
			rescue(body)
		elif body.is_on_floor():
			_safe[body] = body.global_position


## Unterhalb dieser Hoehe ist man aus der Welt gefallen (tiefster geladener Boden - FALL_MARGIN).
func fall_limit() -> float:
	var low := INF
	for id: StringName in _loaded:
		var n := sector_node(id)
		if n != null:
			low = minf(low, n.global_position.y)
	for g in gates():
		low = minf(low, g.lowest_floor_y())
	return low - FALL_MARGIN


## Zurueck auf die letzte sichere Bodenposition (liegt dort kein Boden mehr: Spawn des aktuellen Sektors).
func rescue(body: CharacterBody3D) -> void:
	var target: Vector3 = _safe.get(body, Vector3.INF)
	if target == Vector3.INF or not _has_ground(body, target):
		target = _spawn_point(current_sector(body))
	if body is GuardianController:
		for h: GrappleHook in (body as GuardianController).hooks:
			h.release()
	body.velocity = Vector3.ZERO
	body.global_position = target
	body.reset_physics_interpolation()


## Wiedereinstieg nach dem Tod: Spawn des Sektors, in dem man gefallen ist (INF = kein Sektor geladen).
func death_point(body: Node3D) -> Vector3:
	if _loaded.is_empty():
		return Vector3.INF
	return _spawn_point(current_sector(body))


func _spawn_point(id: StringName) -> Vector3:
	var sector := sector_node(id)
	if sector == null:
		sector = sector_node(_loaded.keys()[0])
	var spawn := sector.get_node_or_null("Spawn") as Node3D
	return (spawn.global_position if spawn != null else sector.global_position) + Vector3.UP * SPAWN_LIFT


func _has_ground(body: CharacterBody3D, pos: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(pos, pos + Vector3.DOWN * SAFE_GROUND_PROBE, 1, [body.get_rid()])
	return not body.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# --- Lager (CampUnlockState) -------------------------------------------------
func camp_state(id: StringName) -> WorldSectorData.CampUnlockState:
	return _camps.get(id, CAMP.UNDISCOVERED)


func _set_camp(id: StringName, state: WorldSectorData.CampUnlockState) -> void:
	_camps[id] = state
	_apply_camp(id)
	camp_state_changed.emit(id, state)


## Erstes Betreten: ohne Freischalt-Quest direkt baubar, sonst LOCKED bis complete_camp_quest().
func discover_camp(id: StringName) -> void:
	var s := map.sector(id)
	if s == null or s.camp == WorldSectorData.CampKind.NONE or camp_state(id) != CAMP.UNDISCOVERED:
		return
	_set_camp(id, CAMP.LOCKED if s.camp_unlock_quest != &"" else CAMP.AVAILABLE_FOR_BUILD)


## Platzhalter-Andockpunkt fuer Liefer-/Haendler-Quests.
func complete_camp_quest(id: StringName) -> void:
	if camp_state(id) == CAMP.LOCKED:
		_set_camp(id, CAMP.AVAILABLE_FOR_BUILD)


func build_camp(id: StringName, progress: GuardianProgress) -> bool:
	return _advance_camp(id, CAMP.AVAILABLE_FOR_BUILD, CAMP.TIER_1, map.sector(id).camp_build_cost, progress)


func upgrade_camp(id: StringName, progress: GuardianProgress) -> bool:
	return _advance_camp(id, CAMP.TIER_1, CAMP.UPGRADED, map.sector(id).camp_upgrade_cost, progress)


func _advance_camp(id: StringName, from: int, to: int, cost: Dictionary, progress: GuardianProgress) -> bool:
	if camp_state(id) != from or not progress.spend(cost):
		return false
	_set_camp(id, to)
	return true


func is_camp_built(id: StringName) -> bool:
	return camp_state(id) >= CAMP.TIER_1


## Camp-Prefab im geladenen Sektor erst ab TIER_1 sichtbar/aktiv (inkl. SafeZone und Collision).
func _apply_camp(id: StringName) -> void:
	var node := sector_node(id)
	if node != null:
		apply_camp_state(node, is_camp_built(id))


func apply_camp_state(sector: Node3D, built: bool) -> void:
	var camp := sector.get_node_or_null("Camp") as Node3D
	if camp == null:
		return
	camp.visible = built
	camp.process_mode = Node.PROCESS_MODE_INHERIT if built else Node.PROCESS_MODE_DISABLED
	# process_mode/visible schalten CSG-Collision nicht ab -> sonst unsichtbare Waende (Einbahn-Gefuehl).
	for csg: CSGShape3D in camp.find_children("*", "CSGShape3D", true, false):
		if csg.is_root_shape():
			csg.use_collision = built


# --- Schnellreise ------------------------------------------------------------
func is_in_safe_zone(body: Node3D) -> bool:
	for z in get_tree().get_nodes_in_group("safe_zone"):
		if z is Area3D and (z as Area3D).is_inside_tree() and (z as Area3D).overlaps_body(body):
			return true
	return false


func can_fast_travel(guardian: Node3D, camp_id: StringName) -> bool:
	return _travel_target == &"" and has_supply_route() and is_camp_built(camp_id) and is_in_safe_zone(guardian)


func has_supply_route() -> bool:
	var q := get_tree().get_first_node_in_group("quest_log") as QuestLog
	return q == null or q.level("transport") > 0


## Startet das asynchrone Laden des Ziel-Lagers; Ankunft per fast_travel_finished.
func fast_travel(guardian: Node3D, camp_id: StringName) -> bool:
	if not can_fast_travel(guardian, camp_id):
		return false
	_travel_target = camp_id
	_travel_guardian = guardian
	ResourceLoader.load_threaded_request(map.sector(camp_id).scene_path)
	return true


func is_fast_travelling() -> bool:
	return _travel_target != &""


func _process(_delta: float) -> void:
	_collect_preloads()
	if _travel_target == &"":
		return
	var path := map.sector(_travel_target).scene_path
	var status := ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var id := _travel_target
	_travel_target = &""
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		push_error("WorldMap: %s konnte nicht geladen werden" % path)
		return
	_arrive(id, (ResourceLoader.load_threaded_get(path) as PackedScene).instantiate() as Node3D)


## Alte Areale + Uebergaenge sofort aus dem Baum nehmen, Ziel im Ursprung aufbauen, Guardian an Spawn.
func _arrive(id: StringName, node: Node3D) -> void:
	for n: Node in _loaded.values() + _gates.values():
		if is_instance_valid(n):
			_areas.remove_child(n)
			n.queue_free()
	_loaded.clear()
	_gates.clear()
	_areas.add_child(node)
	_on_sector_loaded(id, node)
	var g := _travel_guardian
	if g is GuardianController:
		for h: GrappleHook in (g as GuardianController).hooks:
			h.release()
		(g as GuardianController).velocity = Vector3.ZERO
	var spawn := node.get_node_or_null("Spawn") as Node3D
	g.global_position = (spawn.global_position if spawn != null else node.global_position) + Vector3.UP * SPAWN_LIFT
	g.reset_physics_interpolation()
	fast_travel_finished.emit(id)
