class_name Ecosystem
extends Node
## Lebendiges Oekosystem der Weltkarte (Welt-Zustand, ein Knoten in world.tscn, kein Singleton
## -> alle Guardians teilen Populationen, Boss-Fortschritt und ruhende Monster).
##
## Besiedlung: Aktiviert der WorldMapManager eine Zone, bekommt sie eine neutrale Gruppe ihrer Region,
##   ein Rudel und ggf. ein Gross-Monster – in Lager-Zonen bleibt das Lager friedlich (dort nur die
##   neutrale Gruppe), Rudel und Gross-Monster leben am Gegenrand der Zone. Bewusst wenige Tiere
##   (MAX_PER_SECTOR), alle auf dem Gelaende abgesetzt (WorldMapManager.ground_point). Offene oder
##   vertikale Zonen (AIR_TAGS) bekommen zusaetzlich einen Schwarm Luft-Adds ihrer Region in Flughoehe.
##   Die Zuflucht (HQ) bleibt leer. Deaktivieren = Tiere weg, ihre Population bleibt.
## Population: je Art; Erlegen senkt sie, je Spieltag waechst sie nach (DayNightCycle.ticked), sie
##   faellt nie unter population_min – auch nach dem Boss-Sieg bleibt seine Art Teil der Welt.
##   Gruppengroesse = Datenbereich x Populationsanteil x Spawn-Faktor der Tageszeit/des Wetters.
## Hauptbosse: LOCKED -> AVAILABLE (Vorgaenger besiegt + unlock_quest erledigt) -> DEFEATED.
##   Sieg -> Essenz fuer den zugehoerigen Spirit an jeden Guardian (SpiritRosterComponent.recover_essence).
## Rueckzug (Territoriumswechsel): Gross-Monster bekommen beim Spawnen den Weg zur naechsten Schlafzone
##   (sleep_spot) ueber den Zonen-Graphen. Sie laufen bis zur Grenze Richtung Nachbarzone (Mitte zwischen
##   den Ankern), ruhen dann in der Schlafzone weiter und tauchen beim naechsten Aktivieren dort schlafend
##   auf. Hat die Zone Rueckzugsplaetze (WorldSectorData.retreats, Boss-Revier), zieht es sich zum
##   naechsten davon zurueck und ruht dort – es verlaesst sein Revier nicht.

signal boss_unlocked(id: StringName)
signal boss_defeated(id: StringName, element: SpiritData.Element)
signal monster_resting(id: StringName, sector: StringName)

enum BossState { LOCKED, AVAILABLE, DEFEATED }

const NEUTRAL_OFFSET := Vector3(12, 0, 8)
const PACK_OFFSET := Vector3(-12, 0, -6)
const BIG_OFFSET := Vector3(0, 0, -16)
const AIR_OFFSET := Vector3(0, 0, 14)
## Lager-Zonen: Wildtiere an diesem Rand (Richtung Kathedrale und Steilwand), fern vom Lager am Anker.
const CAMP_WILD_DIR := Vector2(0, 1)
## Sektoren mit diesen Tags sind offen oder vertikal genug fuer Luft-Adds (Wiese, Duenen, Fels, Gipfel ...).
const AIR_TAGS := ["flying_grapple_minions", "meadow", "dunes", "sea", "hub", "mountain", "rock", "monolith_anchors"]
const GROUP_SPREAD := 3.0
const MAX_PER_SECTOR := 10
## Rueckzugspunkt am Rand: Anteil des Zonen-Radius.
const EDGE_SHARE := 0.8
## Tiere so hoch ueber dem Gelaende absetzen.
const GROUND_LIFT := 0.5
const SLEEP_TAG := "sleep_spot"

@export var catalog: FaunaCatalog
@export var world_map_path: NodePath
@export var cycle_path: NodePath
@export var quest_log_path: NodePath

var population := {}  # Art-ID -> float
var _bosses := {}     # Boss-ID -> BossState
var _resting := {}    # Sektor-ID -> {data, hp}

@onready var _map := get_node_or_null(world_map_path) as WorldMapManager
@onready var _cycle := get_node_or_null(cycle_path) as DayNightCycle
@onready var _quests := get_node_or_null(quest_log_path) as QuestLog


func _ready() -> void:
	if catalog == null:
		catalog = FaunaCatalog.load_default()
	for c in catalog.creatures:
		population[c.id] = c.population_max
	for b in catalog.bosses():
		_bosses[b.id] = BossState.LOCKED
	refresh_bosses()
	if _cycle != null:
		_cycle.ticked.connect(regrow)
	if _quests != null:
		_quests.quest_completed.connect(func(_id: String) -> void: refresh_bosses())
	if _map != null:
		_map.sector_loaded.connect(populate)
		for id: StringName in _map.loaded_sectors():
			populate(id, _map.sector_node(id))


# --- Population -------------------------------------------------------------------
func regrow(days: float) -> void:
	for c in catalog.creatures:
		population[c.id] = minf(population[c.id] + c.regrowth_per_day * days, c.population_max)


func _on_killed(d: CreatureData) -> void:
	population[d.id] = maxf(population[d.id] - 1.0, d.population_min)


func group_size(d: CreatureData, rng: RandomNumberGenerator) -> int:
	var spawn: float = _cycle.monster_modifiers().spawn if _cycle != null else 1.0
	var share: float = population[d.id] / d.population_max
	return maxi(roundi(rng.randi_range(d.group_size.x, d.group_size.y) * share * spawn), 1)


# --- Besiedlung -----------------------------------------------------------------------
func populate(id: StringName, node: Node3D) -> void:
	var sector := _map.map.sector(id) if _map != null else null
	if sector == null or node == null or sector.region == WorldSectorData.Region.HEADQUARTERS:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var base := _anchor(node)
	var budget := MAX_PER_SECTOR
	budget -= _spawn_group(_pick(catalog.in_region(CreatureData.Kind.NEUTRAL, sector.region), rng),
			node, base + NEUTRAL_OFFSET, budget, rng)
	if sector.camp != WorldSectorData.CampKind.NONE:
		base = _edge_point(id, CAMP_WILD_DIR)  # Lager friedlich: Wildtiere am Gegenrand
	budget -= _spawn_group(_pick(catalog.in_region(CreatureData.Kind.PACK, sector.region), rng),
			node, base + PACK_OFFSET, budget, rng)
	if has_airspace(sector):
		_spawn_group(_pick(catalog.in_region(CreatureData.Kind.FLYER, sector.region), rng),
				node, base + AIR_OFFSET, budget, rng)
	var big := big_monster_for(id)
	if big != null:
		_spawn_big(big, node, id, base + BIG_OFFSET)


static func has_airspace(sector: WorldSectorData) -> bool:
	return AIR_TAGS.any(func(t: String) -> bool: return sector.tags.has(t))


func _anchor(node: Node3D) -> Vector3:
	var spawn := node.get_node_or_null("Spawn") as Node3D
	return spawn.global_position if spawn != null else node.global_position


func _pick(list: Array[CreatureData], rng: RandomNumberGenerator) -> CreatureData:
	return list[rng.randi() % list.size()] if not list.is_empty() else null


## Gruppe/Rudel unter einem eigenen Knoten (Geschwister = ein Rudel). Rueckgabe: gespawnte Anzahl.
func _spawn_group(d: CreatureData, sector: Node3D, center: Vector3, budget: int, rng: RandomNumberGenerator) -> int:
	if d == null or budget <= 0:
		return 0
	var n := mini(group_size(d, rng), budget)
	var lift := Creature.FLY_HEIGHT if d.kind == CreatureData.Kind.FLYER else 0.0
	var box := Node3D.new()
	box.name = "Group_" + String(d.id)
	sector.add_child(box)
	for i in n:
		var c := Creature.create(d)
		c.position = box.to_local(_ground(center + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / n) * GROUP_SPREAD, lift))
		if _cycle != null:
			c.sight_mult = _cycle.monster_modifiers().sight
		c.died.connect(func(cr: Creature, _k: Node) -> void: _on_killed(cr.data))
		box.add_child(c)
	return n


## Gross-Monster dieses Sektors: ruhendes Monster > freigeschalteter Boss (zuhause) > Alpha.
func big_monster_for(id: StringName) -> CreatureData:
	if _resting.has(id):
		return _resting[id].data
	for b in catalog.bosses():
		if b.home_sectors.has(id) and boss_state(b.id) == BossState.AVAILABLE and not is_resting(b):
			return b
	for a in catalog.of_kind(CreatureData.Kind.ALPHA):
		if a.home_sectors.has(id) and population[a.id] >= 1.0 and not is_resting(a):
			return a
	return null


func _spawn_big(d: CreatureData, sector: Node3D, id: StringName, pos: Vector3) -> BigMonster:
	var m := BigMonster.create(d)
	m.position = sector.to_local(_ground(pos, 0.0))
	sector.add_child(m)
	m.defeated.connect(_on_big_defeated.bind(m, id))
	m.retreated.connect(_on_retreated.bind(m))
	plan_retreat(m, id, sector)
	if _resting.has(id):
		m.hp = m.max_hp * _resting[id].hp
		m.start_resting()
	return m


func is_resting(d: CreatureData) -> bool:
	return _resting.values().any(func(r: Dictionary) -> bool: return r.data == d)


func resting_sector(d: CreatureData) -> StringName:
	for s: StringName in _resting:
		if _resting[s].data == d:
			return s
	return &""


# --- Rueckzug -------------------------------------------------------------------------
## Kuerzester Weg zur naechsten Schlafzone; [from] = hier ist eine.
func retreat_path(from: StringName) -> Array[StringName]:
	var best: Array[StringName] = []
	for s in _map.map.sectors:
		if not s.tags.has(SLEEP_TAG):
			continue
		var path := _map.map.find_path(from, s.id)
		if not path.is_empty() and (best.is_empty() or path.size() < best.size()):
			best = path
	return best


func plan_retreat(m: BigMonster, id: StringName, sector: Node3D) -> void:
	var alcoves: Array[Vector3] = []
	for r in _map.map.sector(id).retreats:
		alcoves.append(_map.ground_point(Vector3(r.x, 0, r.y)))
	if not alcoves.is_empty():
		m.retreat_point = _nearest(alcoves, m.global_position)
		m.retreat_sector = &""
		return
	var path := retreat_path(id)
	if path.size() <= 1:
		m.retreat_point = _edge_point(id, Vector2(0, 1))  # eigene Schlafzone: an den Rand, dort ruhen
		m.retreat_sector = &""
		return
	m.retreat_point = exit_toward(sector, id, path[1])
	m.retreat_sector = path[-1]


func _nearest(points: Array[Vector3], from: Vector3) -> Vector3:
	var best := points[0]
	for p in points:
		if p.distance_to(from) < best.distance_to(from):
			best = p
	return best


## Grenze Richtung Nachbarzone: Mitte zwischen den beiden Ankern (auf dem Gelaende).
func exit_toward(_sector: Node3D, from: StringName, to: StringName) -> Vector3:
	return (_map.anchor_point(from) + _map.anchor_point(to)) * 0.5


func _edge_point(id: StringName, dir: Vector2) -> Vector3:
	var data := _map.map.sector(id)
	var p := data.anchor + dir * data.radius * EDGE_SHARE
	return _map.ground_point(Vector3(p.x, 0, p.y))


## Auf das Gelaende (+ lift ueber Boden, z. B. Flughoehe) setzen; ohne Weltkarte ueber p.
func _ground(p: Vector3, lift: float) -> Vector3:
	var ground := _map.ground_point(p) if _map != null else p
	return ground + Vector3.UP * (lift + GROUND_LIFT)


func _on_retreated(to_sector: StringName, m: BigMonster) -> void:
	_forget_resting(m.data)
	_resting[to_sector] = {"data": m.data, "hp": m.hp_ratio()}
	monster_resting.emit(m.data.id, to_sector)


# --- Hauptbosse ---------------------------------------------------------------------------
func boss_state(id: StringName) -> BossState:
	return _bosses.get(id, BossState.LOCKED)


func refresh_bosses() -> void:
	for b in catalog.bosses():
		if boss_state(b.id) == BossState.LOCKED and _requirements_met(b):
			_bosses[b.id] = BossState.AVAILABLE
			boss_unlocked.emit(b.id)


## Vorgaenger in der Reihenfolge besiegt + Hauptauftrag erledigt (ohne QuestLog: nur Reihenfolge).
func _requirements_met(b: CreatureData) -> bool:
	for prev in catalog.bosses():
		if prev.boss_order == b.boss_order - 1 and boss_state(prev.id) != BossState.DEFEATED:
			return false
	return b.unlock_quest == "" or _quests == null or _quests.state(b.unlock_quest) == QuestLog.State.DONE


func _forget_resting(d: CreatureData) -> void:
	for s: StringName in _resting.keys():
		if _resting[s].data == d:
			_resting.erase(s)


func _on_big_defeated(m: BigMonster, _sector: StringName) -> void:
	_forget_resting(m.data)
	_on_killed(m.data)
	if m.is_boss():
		defeat_boss(m.data)
	m.queue_free()


## Boss besiegt: Essenz an jeden Guardian, naechster Boss kann freigeschaltet werden.
func defeat_boss(b: CreatureData) -> void:
	_bosses[b.id] = BossState.DEFEATED
	for g in get_tree().get_nodes_in_group("guardian"):
		var roster := g.get("spirit_roster") as SpiritRosterComponent
		if roster != null:
			roster.recover_essence(b.element)
	boss_defeated.emit(b.id, b.element)
	refresh_bosses()
