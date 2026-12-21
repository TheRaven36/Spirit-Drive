class_name WorldMapManager
extends Node
## Laufzeit-Seite der Weltkarte (ein Knoten in world.tscn, kein Singleton -> coop-tauglich:
## alle Guardians teilen sich den Welt-Zustand dieses Knotens).
##
## Eine durchgehende Welt statt Kasten-Areale: Gelaende, Meer, Fluss, Kathedrale und Berg
##   (Peninsula) stehen immer und ueberall gleich da – leichte Fernsicht ohne Physik-/KI-Kosten ausser
##   ihrer statischen Kollision. Zonen sind nur Territorien darauf: zone_at() = naechster Zonen-Anker.
## Zonen-Streaming: die Zone jedes Guardians + ihre Nachbarn (Graph) sind AKTIV – ein Knoten "Zone_<id>"
##   unter Areas mit Lager, Baeumen/Findlingen/Ruinen (ZoneProps), Loot, Erntestellen und Tieren
##   (Ecosystem lauscht auf sector_loaded). Faellt eine Zone aus der Nachbarschaft, wird ihr Knoten
##   entfernt (sector_unloaded). Aufbau hoechstens BUILDS_PER_FRAME Zonen je Frame (kein Ruckler beim
##   Schwingen); weil die Nachbarn schon stehen, ist eine Zone beim Betreten fertig (Wechsel = 0 ms).
##   Zonenwechsel mit HYSTERESIS (kein Flackern an der Grenze). Lager-Szenen der Zonen bis
##   PRELOAD_DEPTH Schritte voraus laedt ein Hintergrund-Thread vor.
## Bann: Zonen mit Sperre (WorldSectorData.lock_quest/lock_essences) liegen unter Bann-Nebel und stossen
##   Guardians zurueck, bis refresh_unlocks() die Bedingung erfuellt sieht (jeder Auftrag, jede Essenz).
##   Der Bann gilt fuer die Zone, nicht fuer einen Weg – Haken und Klippen umgehen ihn nicht.
## Schwebende Zonen (floor_height, Himmelsinsel): gelten nur ab ihrer Bodenhoehe innerhalb ihres Radius und
##   haben vor allen Boden-Zonen Vorrang; darunter gilt das Voronoi der Boden-Zonen.
## Rettung: Guardians tiefer als DROWN_DEPTH im Wasser oder FALL_MARGIN unter dem Gelaende landen auf
##   ihrer letzten sicheren Bodenposition; Tiere unter dem Gelaende werden auf den Boden gesetzt.
## Lager: CampUnlockState je Zone (entdeckt beim ersten Betreten); Schnellreise nur aus einer SafeZone zu
##   Lagern ab TIER_1 und erst mit Versorgungsweg (QuestLog-Ausbau "transport", ohne QuestLog frei).

signal sector_loaded(id: StringName, node: Node3D)
signal sector_unloaded(id: StringName)
signal zone_unlocked(id: StringName)
signal camp_state_changed(id: StringName, state: WorldSectorData.CampUnlockState)
signal fast_travel_finished(id: StringName)

const CAMP := WorldSectorData.CampUnlockState
const CAMP_SCENES := {
	WorldSectorData.CampKind.HEADQUARTERS: "res://scenes/homebase_sanctuary.tscn",
	WorldSectorData.CampKind.CENTER_CAMP: "res://scenes/homebase_outpost.tscn",
	WorldSectorData.CampKind.OUTPOST: "res://scenes/homebase_outpost.tscn",
}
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
## Kristalladern auf den Simsen der Seitenwaende (Lohn fuer den Aufstieg per Haken).
const SHELF_HARVEST := ["kristall"]
## Ankunftspunkt einer Zone relativ zum Anker (vor dem Lager-Platz) und Hoehe darueber (Kapsel-Mitte).
const SPAWN_OFFSET := Vector3(0, 0, -6)
const SPAWN_LIFT := 1.0
const BUILDS_PER_FRAME := 1
## Eine andere Zone muss um so viel (m) naeher sein, bevor man wechselt.
const HYSTERESIS := 12.0
## Schwebende Zone: gilt schon so weit (m) unter ihrem Boden (Sprung, Kapsel-Mitte, Ruckler).
const FLOOR_BELOW := 6.0
const PRELOAD_DEPTH := 2
## Rettung: so tief unter Wasser bzw. unter dem Gelaende.
const DROWN_DEPTH := 3.0
const FALL_MARGIN := 6.0
## Gespeicherte sichere Position muss so nah ueber Boden liegen (sonst Spawn der Zone).
const SAFE_GROUND_PROBE := 4.0
## Bann: Rueckstoss (waagerecht, aufwaerts in m/s) und Nebel (Hoehe m, Dichte).
const BANN_PUSH := Vector2(24, 6)
const BANN_FOG := Vector2(160, 0.05)
const BANN_COLOR := Color(0.32, 0.22, 0.42)
## Streupunkte: Abstand zum Anker (Anteil des Radius), Mindestabstand, max. Hang (Hoehenunterschied je m),
## Versuche je Punkt.
const SPOT_RING := Vector2(0.15, 0.8)
const SPOT_GAP := 5.0
const SPOT_SLOPE := 0.6
const SPOT_TRIES := 6

@export var map: WorldMapData
## Platzhalter fuer die spaetere Hardcore-Kontrast-Map (Feuer/Vulkan vs. Eis/Blizzard), noch deaktiviert.
@export var hardcore_map: WorldMapData
@export var areas_path: NodePath
@export var peninsula_path: NodePath

var _areas: Node3D
var _peninsula: Peninsula
var _camps := {}    # Zonen-ID -> CampUnlockState
var _bann := {}     # Zonen-ID -> FogVolume, solange gesperrt
var _active := {}   # Zonen-ID -> Node3D
var _zone_of := {}  # Koerper -> Zonen-ID (mit Hysterese)
var _safe := {}     # Guardian -> letzte Position auf dem Boden
var _preloaded := {}   # Szenen-Pfad -> PackedScene
var _preloading := {}  # Szenen-Pfad -> true
var _travel_target: StringName
var _travel_guardian: Node3D


func _ready() -> void:
	add_to_group("world_map")
	_areas = get_node(areas_path) as Node3D
	_peninsula = get_node_or_null(peninsula_path) as Peninsula
	ZoneProps.warm_up()
	for s in map.sectors:
		_camps[s.id] = s.camp_start_state
		if s.has_lock():
			_set_bann(s, true)
	_connect_progress.call_deferred()


# --- Zonen ---------------------------------------------------------------------
## Schwebende Zone, wenn man auf ihrer Hoehe ist; sonst naechster Anker einer Boden-Zone (x/z).
## Ausserhalb des Gelaendes (z. B. Prolog) keine Zone.
func zone_at(pos: Vector3) -> StringName:
	if _peninsula == null or not _peninsula.contains(pos):
		return &""
	var xz := Vector2(pos.x, pos.z)
	var best: StringName
	var best_d := INF
	for s in map.sectors:
		var d := s.anchor.distance_to(xz)
		if s.floor_height > 0.0:
			if pos.y > s.floor_height - FLOOR_BELOW and d < s.radius:
				return s.id
			continue
		if d < best_d:
			best_d = d
			best = s.id
	return best


## Zone von body; ein Wechsel braucht HYSTERESIS Vorsprung der neuen Zone.
func current_sector(body: Node3D) -> StringName:
	var now := zone_at(body.global_position)
	var was: StringName = _zone_of.get(body, &"")
	if was != &"" and now != &"" and now != was and map.sector(was).floor_height == 0.0 \
			and map.sector(now).floor_height == 0.0:
		var p := Vector2(body.global_position.x, body.global_position.z)
		if map.sector(was).anchor.distance_to(p) - map.sector(now).anchor.distance_to(p) < HYSTERESIS:
			return was
	return now


func ground_point(p: Vector3) -> Vector3:
	return _peninsula.ground_point(p) if _peninsula != null else Vector3(p.x, 0, p.z)


func anchor_point(id: StringName) -> Vector3:
	var a := map.sector(id).anchor
	return zone_ground(id, Vector3(a.x, 0, a.y))


## Boden einer Zone an x/z: schwebende Zonen haben ihren ebenen Boden, sonst das Gelaende.
func zone_ground(id: StringName, p: Vector3) -> Vector3:
	var h := map.sector(id).floor_height
	return Vector3(p.x, h, p.z) if h > 0.0 else ground_point(p)


func loaded_sectors() -> Array:
	return _active.keys()


func sector_node(id: StringName) -> Node3D:
	var n: Node3D = _active.get(id)
	return n if is_instance_valid(n) else null


## Aktiv sein sollen: die Zone jedes Guardians zuerst, dann ihre Nachbarn.
func wanted_zones() -> Array[StringName]:
	var out: Array[StringName] = []
	for g: Node3D in get_tree().get_nodes_in_group("guardian"):
		var id: StringName = _zone_of.get(g, &"")
		if id == &"" or out.has(id):
			continue
		out.push_front(id)
		for n in map.neighbors(id):
			if not out.has(n):
				out.append(n)
	return out


func _physics_process(_delta: float) -> void:
	for g: Node3D in get_tree().get_nodes_in_group("guardian"):
		_track(g)
	_stream()
	_keep_creatures_grounded()


func _track(g: Node3D) -> void:
	var id := current_sector(g)
	if id != _zone_of.get(g, &""):
		_zone_of[g] = id
		if id != &"":
			discover_camp(id)
	var body := g as CharacterBody3D
	if body == null or id == &"":
		return
	if is_locked(id):
		_push_out(body, id)
	elif _needs_rescue(body):
		rescue(body)
	elif body.is_on_floor():
		_safe[body] = body.global_position


## Nicht mehr gebrauchte Zonen sofort entfernen, fehlende im Budget aufbauen (eigene Zone zuerst).
func _stream() -> void:
	var wanted := wanted_zones()
	for id: StringName in _active.keys():
		if not wanted.has(id):
			_deactivate(id)
	var built := 0
	for id in wanted:
		if built >= BUILDS_PER_FRAME:
			break
		if not _active.has(id):
			_activate(id)
			built += 1
	_update_preload()


func _activate(id: StringName) -> void:
	var data := map.sector(id)
	var zone := Node3D.new()
	zone.name = "Zone_" + String(id)
	zone.position = anchor_point(id)
	var spawn := Marker3D.new()
	spawn.name = "Spawn"
	spawn.position = zone_ground(id, zone.position + SPAWN_OFFSET) - zone.position
	zone.add_child(spawn)
	if data.camp != WorldSectorData.CampKind.NONE:
		var camp := _camp_scene(data).instantiate() as Node3D
		camp.name = "Camp"
		zone.add_child(camp)
	var spots := spots(id, ZoneProps.count(data) + LootPickup.PER_ZONE + HarvestNode.PER_ZONE, hash(id))
	ZoneProps.build(zone, data, spots.slice(0, ZoneProps.count(data)))
	spots = spots.slice(ZoneProps.count(data))
	LootPickup.scatter(zone, REGION_LOOT.get(data.region, []), spots.slice(0, LootPickup.PER_ZONE), hash(id))
	HarvestNode.scatter(zone, REGION_HARVEST.get(data.region, []), spots.slice(LootPickup.PER_ZONE), hash(id) + 1)
	HarvestNode.scatter(zone, SHELF_HARVEST, shelf_tops(id), hash(id) + 2)
	_areas.add_child(zone)
	_active[id] = zone
	_apply_camp(id)
	sector_loaded.emit(id, zone)


func _deactivate(id: StringName) -> void:
	var zone := sector_node(id)
	_active.erase(id)
	if zone != null:
		_areas.remove_child(zone)
		zone.queue_free()
	sector_unloaded.emit(id)


## Freie, begehbare Bodenpunkte (Welt) in der Zone: ueber Wasser, nicht zu steil, ohne Ueberschneidung
## mit Gebaeuden/Fels und mit Abstand zueinander (reproduzierbar je seed).
func spots(id: StringName, count: int, seed_value: int) -> Array[Vector3]:
	var data := map.sector(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array[Vector3] = []
	for i in count * SPOT_TRIES:
		if out.size() >= count:
			break
		var off := Vector2.from_angle(rng.randf() * TAU) * data.radius * rng.randf_range(SPOT_RING.x, SPOT_RING.y)
		var p := zone_ground(id, Vector3(data.anchor.x + off.x, 0, data.anchor.y + off.y))
		if _spot_ok(p, out, data.floor_height > 0.0):
			out.append(p)
	return out


## Oberkanten der Simse (Mountain.SHELVES), die in dieser Zone liegen.
func shelf_tops(id: StringName) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for s in Mountain.SHELVES:
		var top := Vector3(s.x, s.y, s.z)
		if zone_at(top) == id:
			out.append(top)
	return out


func _spot_ok(p: Vector3, taken: Array[Vector3], floating := false) -> bool:
	if p.y < Peninsula.SEA_LEVEL + 0.5 or taken.any(func(t: Vector3) -> bool: return t.distance_to(p) < SPOT_GAP):
		return false
	if floating:
		return _floor_below(p + Vector3.UP, []) and _free(p)  # schwebende Zone: nicht ueber den Rand hinaus
	var slope := absf(ground_point(p + Vector3.RIGHT).y - p.y) + absf(ground_point(p + Vector3.BACK).y - p.y)
	if slope > SPOT_SLOPE or (_peninsula != null and Mountain.solid(p + Vector3.UP * 2.0)):
		return false  # zu steil oder im Fels (die Kugel-Abfrage erkennt das Innere der Trimesh nicht)
	if p.y > _terrain_y(p) + 1.0:
		return false  # auf der Steilwand (Hochland, Felsband): Wege und Nest bleiben frei
	return _free(p)


## Kein Gebaeude/Fels an p (Kugel in Brusthoehe).
func _free(p: Vector3) -> bool:
	var probe := PhysicsShapeQueryParameters3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 1.5
	probe.shape = shape
	probe.transform = Transform3D(Basis(), p + Vector3.UP * 2.0)
	return _areas.get_world_3d().direct_space_state.intersect_shape(probe, 1).is_empty()


func _camp_scene(data: WorldSectorData) -> PackedScene:
	var path: String = CAMP_SCENES[data.camp]
	return _preloaded.get(path, load(path))


# --- Vorladen ------------------------------------------------------------------
## Abstand (Schritte ueber nicht gebannte Zonen) jeder Zone bis max_depth zur naechsten aktiven Zone.
func distances(max_depth: int) -> Dictionary:
	var dist := {}
	var queue: Array[StringName] = []
	for id: StringName in _active:
		dist[id] = 0
		queue.append(id)
	while not queue.is_empty():
		var cur: StringName = queue.pop_front()
		if dist[cur] >= max_depth:
			continue
		for n in map.neighbors(cur):
			if not dist.has(n) and not is_locked(n):
				dist[n] = dist[cur] + 1
				queue.append(n)
	return dist


func is_preloaded(scene_path: String) -> bool:
	return _preloaded.has(scene_path)


func is_preloading(scene_path: String) -> bool:
	return _preloading.has(scene_path)


## Lager-Szenen der Zonen bis PRELOAD_DEPTH voraus im Hintergrund laden, fertige abholen.
func _update_preload() -> void:
	var wanted := {}
	for id: StringName in distances(PRELOAD_DEPTH):
		var s := map.sector(id)
		if s.camp != WorldSectorData.CampKind.NONE:
			wanted[CAMP_SCENES[s.camp]] = true
	for path: String in wanted:
		if not _preloaded.has(path) and not _preloading.has(path):
			ResourceLoader.load_threaded_request(path, "", true)
			_preloading[path] = true
	for path: String in _preloading.keys():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_preloading.erase(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_preloaded[path] = ResourceLoader.load_threaded_get(path)


# --- Bann ----------------------------------------------------------------------
func is_locked(id: StringName) -> bool:
	return _bann.has(id)


## Bann-Nebel ueber der Zone ein-/ausschalten.
func _set_bann(data: WorldSectorData, on: bool) -> void:
	if not on:
		var fog: FogVolume = _bann.get(data.id)
		if is_instance_valid(fog):
			fog.queue_free()
		_bann.erase(data.id)
		return
	var fog := FogVolume.new()
	fog.name = "Bann_" + String(data.id)
	fog.size = Vector3(data.radius * 2.0, BANN_FOG.x, data.radius * 2.0)
	fog.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	var mat := FogMaterial.new()
	mat.density = BANN_FOG.y
	mat.albedo = BANN_COLOR
	fog.material = mat
	fog.position = anchor_point(data.id)
	_areas.add_child(fog)
	_bann[data.id] = fog


## Weg vom Zonen-Anker stossen (Haken los) – der Bann laesst niemanden hinein.
func _push_out(body: CharacterBody3D, id: StringName) -> void:
	var away := body.global_position - anchor_point(id)
	var dir := Vector2(away.x, away.z).normalized()
	if body is GuardianController:
		for h: GrappleHook in (body as GuardianController).hooks:
			h.release()
	body.velocity = Vector3(dir.x * BANN_PUSH.x, BANN_PUSH.y, dir.y * BANN_PUSH.x)


func unlock_zone(id: StringName) -> void:
	if not is_locked(id):
		return
	_set_bann(map.sector(id), false)
	zone_unlocked.emit(id)


## Auftraege (QuestLog) und Spirit-Essenzen (je Guardian) melden Fortschritt -> Bann pruefen.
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


## Bann-Bedingung erfuellt? Ohne QuestLog zaehlt nur die Essenz-Bedingung (wie Ecosystem bei den Bossen).
func unlock_condition_met(data: WorldSectorData) -> bool:
	var q := _quest_log()
	if data.lock_quest != "" and q != null and q.state(data.lock_quest) != QuestLog.State.DONE:
		return false
	return essence_count() >= data.lock_essences


func refresh_unlocks() -> void:
	for s in map.sectors:
		if is_locked(s.id) and unlock_condition_met(s):
			unlock_zone(s.id)


# --- Rettung -------------------------------------------------------------------
func _needs_rescue(body: Node3D) -> bool:
	var p := body.global_position
	return p.y < Peninsula.SEA_LEVEL - DROWN_DEPTH or p.y < _terrain_y(p) - FALL_MARGIN


## Gelaendehoehe ohne Berg: Rettung je Frame (guenstig; zerklueftete Felswaende loesen nichts aus).
func _terrain_y(p: Vector3) -> float:
	return _peninsula.height_at(p.x, p.z) if _peninsula != null else 0.0


## Tiere, die unter das Gelaende geraten (Schub, Ruckler), zurueck auf den Boden.
func _keep_creatures_grounded() -> void:
	if _peninsula == null:
		return
	for c: Node3D in get_tree().get_nodes_in_group("creature") + get_tree().get_nodes_in_group("big_monster"):
		var p := c.global_position
		if not _peninsula.contains(p) or p.y > _terrain_y(p) - FALL_MARGIN:
			continue
		c.global_position = ground_point(p) + Vector3.UP
		if c is CharacterBody3D:
			(c as CharacterBody3D).velocity = Vector3.ZERO


## Zurueck auf die letzte sichere Bodenposition (liegt dort kein Boden mehr: Spawn der Zone).
func rescue(body: CharacterBody3D) -> void:
	var target: Vector3 = _safe.get(body, Vector3.INF)
	if target == Vector3.INF or not _has_ground(body, target):
		target = spawn_point(current_sector(body))
	if body is GuardianController:
		for h: GrappleHook in (body as GuardianController).hooks:
			h.release()
	body.velocity = Vector3.ZERO
	body.global_position = target
	body.reset_physics_interpolation()


## Wiedereinstieg nach dem Tod: Spawn der Zone, in der man gefallen ist (INF = keine Zone).
func death_point(body: Node3D) -> Vector3:
	var id := current_sector(body)
	return spawn_point(id) if id != &"" else Vector3.INF


func spawn_point(id: StringName) -> Vector3:
	if id == &"":
		id = map.start_sector
	return zone_ground(id, anchor_point(id) + SPAWN_OFFSET) + Vector3.UP * SPAWN_LIFT


func _has_ground(body: CharacterBody3D, pos: Vector3) -> bool:
	return _floor_below(pos, [body.get_rid()])


func _floor_below(pos: Vector3, exclude: Array[RID]) -> bool:
	var q := PhysicsRayQueryParameters3D.create(pos, pos + Vector3.DOWN * SAFE_GROUND_PROBE, 1, exclude)
	return not _areas.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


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


## Camp-Prefab einer aktiven Zone erst ab TIER_1 sichtbar/aktiv (inkl. SafeZone und Collision).
func _apply_camp(id: StringName) -> void:
	var node := sector_node(id)
	if node != null:
		apply_camp_state(node, is_camp_built(id))


func apply_camp_state(zone: Node3D, built: bool) -> void:
	var camp := zone.get_node_or_null("Camp") as Node3D
	if camp == null:
		return
	camp.visible = built
	camp.process_mode = Node.PROCESS_MODE_INHERIT if built else Node.PROCESS_MODE_DISABLED
	# process_mode/visible schalten CSG-Collision nicht ab -> sonst unsichtbare Waende.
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
	var q := _quest_log()
	return q == null or q.level("transport") > 0


## Startet die Reise; die Ankunft folgt, sobald die Lager-Szene geladen ist (fast_travel_finished).
func fast_travel(guardian: Node3D, camp_id: StringName) -> bool:
	if not can_fast_travel(guardian, camp_id):
		return false
	_travel_target = camp_id
	_travel_guardian = guardian
	return true


func is_fast_travelling() -> bool:
	return _travel_target != &""


func _process(_delta: float) -> void:
	if _travel_target == &"":
		return
	var path: String = CAMP_SCENES[map.sector(_travel_target).camp]
	if not _preloaded.has(path):
		if not _preloading.has(path):
			ResourceLoader.load_threaded_request(path, "", true)
			_preloading[path] = true
		return
	arrive(_travel_target, _travel_guardian)


## Guardian an den Spawn der Zone setzen; die Zone selbst wird dafuer sofort aufgebaut.
func arrive(id: StringName, g: Node3D) -> void:
	_travel_target = &""
	if not _active.has(id):
		_activate(id)
	if g is GuardianController:
		for h: GrappleHook in (g as GuardianController).hooks:
			h.release()
		(g as GuardianController).velocity = Vector3.ZERO
	g.global_position = spawn_point(id)
	g.reset_physics_interpolation()
	_zone_of[g] = id
	discover_camp(id)
	fast_travel_finished.emit(id)
