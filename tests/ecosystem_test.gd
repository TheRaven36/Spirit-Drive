extends SceneTree
## Headless-Test Deep Dive 3, Teil 3: Oekosystem in der Kleeblatt-Welt.
## Daten + Story-Freischaltung der 9 Spirit-Hauptbosse, Essenz-Rueckgewinnung, Populations-Zyklus
## (Erlegen, Nachwachsen, Untergrenze – die Art bleibt), Besiedlung geladener Sektoren (Dichte-Deckel,
## friedliche Lager, Boss zuhause, Luft-Adds in offenen Sektoren), Rueckzug ueber monster_only-Wege bis in die Schlafnische und
## Momentum-Stoerung am echten Guardian.
## Aufruf: godot --headless --path . --script res://tests/ecosystem_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

const FAR := Vector3(5000, 0, 0)
const BS := Ecosystem.BossState

var _fails := 0
var world: Node
var g: GuardianController
var eco: Ecosystem
var wm: WorldMapManager
var ql: QuestLog
var cycle: DayNightCycle
var cat: FaunaCatalog
var _slot := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	g = world.get_node("Guardian")
	(g.get_node("SpiritEntity") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	eco = world.get_node("Ecosystem")
	wm = world.get_node("WorldMap")
	ql = world.get_node("QuestLog")
	cycle = world.get_node("DayNightCycle")
	cat = eco.catalog
	await _frames(10)

	_test_boss_data()
	_test_story_unlock()
	await _test_populate()
	await _test_boss_spawn_and_defeat()
	await _test_population_cycle()
	_test_spawn_modifiers()
	_test_retreat_routes()
	await _test_retreat_to_niche()
	await _test_guardian_momentum()

	print("ECOSYSTEM TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


# --- 9 Hauptbosse ---------------------------------------------------------------------
func _test_boss_data() -> void:
	print("Daten der 9 Spirit-Hauptbosse")
	var bosses := cat.bosses()
	var elements := {}
	for b in bosses:
		elements[b.element] = true
	_check(bosses.size() == 9 and elements.size() == 9, "9 Hauptbosse, je Spirit genau einer")
	_check(range(9).all(func(i: int) -> bool: return bosses[i].boss_order == i + 1), "Freischalt-Reihenfolge 1-9")
	_check(bosses.all(func(b: CreatureData) -> bool:
			return wm.map.sector(b.home_sectors[0]) != null and not b.armor_zones.is_empty()),
			"jeder Boss hat ein Zuhause in der Welt und Ruestungszonen")
	var kin_ok := true
	for b in bosses:
		var kin := cat.get_creature(b.add_species)
		kin_ok = kin_ok and kin != null and kin.kind == CreatureData.Kind.PACK and kin.element == b.element
	_check(kin_ok, "jeder Boss ruft das Rudel seines eigenen Spirits (Muttertier)")
	var circles := [0, 0, 0]
	for b in bosses:
		circles[SpiritData.ELEMENT_PILLAR[b.element]] += 1
	_check(circles == [3, 3, 3], "drei Zirkel mit je drei Bossen")
	_check(bosses.all(func(b: CreatureData) -> bool: return b.unlock_quest == "" or ql.QUESTS.has(b.unlock_quest)),
			"Story-Auftraege der Bosse existieren im QuestLog")


func _test_story_unlock() -> void:
	print("Story-Freischaltung + Essenz")
	var first := cat.bosses()[0]
	var second := cat.bosses()[1]
	_check(eco.boss_state(first.id) == BS.LOCKED, "vor dem Erwachen ist kein Boss frei")
	var unlocked: Array[StringName] = []
	eco.boss_unlocked.connect(func(id: StringName) -> void: unlocked.append(id))
	ql._complete("arrival", g.progress)
	_check(eco.boss_state(first.id) == BS.AVAILABLE and unlocked == [first.id],
			"Auftrag '%s' erledigt -> %s frei" % [first.unlock_quest, first.display_name])
	_check(cat.bosses().slice(1).all(func(b: CreatureData) -> bool: return eco.boss_state(b.id) == BS.LOCKED),
			"die anderen 8 bleiben gesperrt (schrittweise)")
	var essence := [-1]
	g.spirit_roster.essence_recovered.connect(func(e: SpiritData.Element) -> void: essence[0] = e)
	eco.defeat_boss(first)
	_check(eco.boss_state(first.id) == BS.DEFEATED and essence[0] == first.element
			and g.spirit_roster.has_essence(first.element), "Sieg -> Essenz fuer den Spirit zurueckgewonnen")
	_check(eco.boss_state(second.id) == BS.LOCKED, "%s wartet noch auf Auftrag '%s'" % [second.display_name, second.unlock_quest])
	ql._complete(second.unlock_quest, g.progress)
	_check(eco.boss_state(second.id) == BS.AVAILABLE, "Auftrag erledigt + Vorgaenger besiegt -> frei")
	_check(eco.boss_state(cat.bosses()[2].id) == BS.LOCKED, "Boss 3 erst nach Boss 2")


# --- Besiedlung --------------------------------------------------------------------------
func _test_populate() -> void:
	print("Besiedlung geladener Sektoren")
	var wild := wm.map.sectors.filter(func(s: WorldSectorData) -> bool:
			return s.region != WorldSectorData.Region.HEADQUARTERS)
	_check(wild.all(func(s: WorldSectorData) -> bool:
			return (not cat.in_region(CreatureData.Kind.NEUTRAL, s.region).is_empty()
					and not cat.in_region(CreatureData.Kind.PACK, s.region).is_empty())),
			"jedes Wildnis-Areal hat eine Gruppe/ein Rudel (%d Sektoren)" % wild.size())
	var node := await _load_sector(&"stem_2")
	var creatures := _creatures(node)
	var packs := creatures.filter(func(c: Creature) -> bool: return not c.is_neutral())
	_check(creatures.size() <= Ecosystem.MAX_PER_SECTOR and creatures.size() >= 3,
			"ueberschaubare Dichte: %d Tiere (max %d)" % [creatures.size(), Ecosystem.MAX_PER_SECTOR])
	_check(creatures.any(func(c: Creature) -> bool: return c.is_neutral()) and not packs.is_empty(),
			"neutrale Gruppe + Rudel")
	_check(packs.all(func(c: Creature) -> bool: return c.get_parent() == packs[0].get_parent()), "Rudel = ein Knoten (Geschwister)")
	var big := _bigs(node)
	_check(big.size() == 1 and big[0].data.id == &"aschenhauer", "Alpha lebt in seinem Revier")
	var camp := await _load_sector(&"center_crossing")
	_check(not _creatures(camp).is_empty() and _creatures(camp).all(func(c: Creature) -> bool: return c.is_neutral())
			and _bigs(camp).is_empty(), "Lager-Sektor bleibt friedlich (nur neutrale Tiere)")
	var hq := await _load_sector(&"hq")
	_check(_creatures(hq).is_empty(), "HQ ohne Wildtiere")
	var peak := await _load_sector(&"mountain_summit")
	var flyers := _creatures(peak).filter(func(c: Creature) -> bool: return c.is_flying())
	_check(not flyers.is_empty() and flyers.all(func(c: Creature) -> bool:
			return c.global_position.y - peak.global_position.y >= Creature.FLY_HEIGHT * 0.8),
			"offener Gipfel: %d Luft-Adds in Flughoehe" % flyers.size())
	_check(_creatures(peak).size() <= Ecosystem.MAX_PER_SECTOR, "Flieger zaehlen zum Dichte-Deckel")
	_check(not _creatures(node).any(func(c: Creature) -> bool: return c.is_flying()), "enger Stamm-Sektor ohne Flieger")
	for n in [node, camp, hq, peak]:
		n.queue_free()


func _test_boss_spawn_and_defeat() -> void:
	print("Boss zuhause, Sieg, Art bleibt")
	var second := cat.bosses()[1]  # nach _test_story_unlock frei
	var home: StringName = second.home_sectors[0]
	var node := await _load_sector(home)
	var bosses := _bigs(node).filter(func(m: BigMonster) -> bool: return m.is_boss())
	_check(bosses.size() == 1 and bosses[0].data == second, "%s wartet in %s" % [second.display_name, home])
	var kin := cat.get_creature(second.add_species)
	bosses[0].take_hit(bosses[0].max_hp + bosses[0].max_armor, Vector3.FORWARD, world)
	await _frames(3)
	_check(eco.boss_state(second.id) == BS.DEFEATED and g.spirit_roster.has_essence(second.element),
			"Boss besiegt -> Essenz + naechster Boss rueckt nach")
	_check(eco.boss_state(cat.bosses()[2].id) == BS.AVAILABLE, "Boss 3 jetzt frei")
	_check(eco.population[kin.id] >= kin.population_min and not cat.in_region(CreatureData.Kind.PACK, kin.regions[0]).is_empty(),
			"seine Art (%s) lebt weiter" % kin.display_name)
	node.queue_free()
	var again := await _load_sector(home)
	_check(_bigs(again).filter(func(m: BigMonster) -> bool: return m.is_boss()).is_empty(), "besiegter Boss kehrt nicht zurueck")
	again.queue_free()


# --- Population ------------------------------------------------------------------------------
func _test_population_cycle() -> void:
	print("Populations-Zyklus")
	var node := await _load_sector(&"stem_1")
	var victim: Creature = _creatures(node)[0]
	var d := victim.data
	var before: float = eco.population[d.id]
	victim.take_hit(999.0, Vector3.FORWARD, g)
	await _frames(2)
	# Waehrenddessen waechst die Population mit der laufenden Spielzeit minimal nach.
	_check(absf(eco.population[d.id] - (before - 1.0)) < 0.05, "Erlegen senkt die Population (%s)" % d.display_name)
	for i in 50:
		eco._on_killed(d)
	_check(is_equal_approx(eco.population[d.id], d.population_min), "faellt nie unter das Minimum (Art bleibt)")
	cycle.advance(0.5)
	_check(eco.population[d.id] > d.population_min, "waechst ueber die Tage nach")
	cycle.advance(10.0)
	_check(is_equal_approx(eco.population[d.id], d.population_max), "bis zur Obergrenze")
	var rng := RandomNumberGenerator.new()
	eco.population[d.id] = d.population_min
	rng.seed = 7
	var small := eco.group_size(d, rng)
	eco.population[d.id] = d.population_max
	rng.seed = 7
	_check(eco.group_size(d, rng) >= small and small >= 1, "duenne Population -> kleinere Gruppen (min. 1)")
	node.queue_free()


func _test_spawn_modifiers() -> void:
	print("Tageszeit beeinflusst Gruppengroesse")
	var d := cat.get_creature(&"moosgrasser")
	var rng := RandomNumberGenerator.new()
	cycle.days = floorf(cycle.days) + 12.0 / 24.0
	cycle.advance(0.0)
	rng.seed = 3
	var day := eco.group_size(d, rng)
	cycle.days = floorf(cycle.days) + 23.0 / 24.0
	cycle.advance(0.0)
	rng.seed = 3
	var night := eco.group_size(d, rng)
	_check(night >= day, "nachts mindestens so viele Tiere (%d vs. %d)" % [night, day])
	cycle.days = floorf(cycle.days) + 12.0 / 24.0
	cycle.advance(0.0)


# --- Rueckzug ------------------------------------------------------------------------------------
func _test_retreat_routes() -> void:
	print("Rueckzugswege ueber monster_only")
	var path := eco.retreat_path(&"nature_deep_forest")
	var link := wm.map.link_between(path[0], path[1]) if path.size() > 1 else null
	_check(path.back() == &"nature_reed_bay" and link != null and link.monster_only,
			"Tiefer Wald -> Schilfbucht ueber Monster-Pfad: %s" % [path])
	var player := wm.map.find_path(&"nature_deep_forest", &"nature_reed_bay", false)
	_check(player.size() > path.size(), "Spieler muss den laengeren Weg nehmen (%d vs. %d Sektoren)" % [player.size(), path.size()])
	_check(eco.retreat_path(&"stem_niche") == [&"stem_niche"], "in einer Schlafnische: dort ruhen")


func _test_retreat_to_niche() -> void:
	print("Rueckzug in die Schlafnische")
	var node := await _load_sector(&"nature_deep_forest")
	var probe := BigMonster.create(cat.get_creature(&"dornenbrecher"))
	node.add_child(probe)
	eco.plan_retreat(probe, &"nature_deep_forest", node)
	var edge: float = (node as WhiteboxSector).size.x * 0.5 - Ecosystem.EDGE_INSET
	_check(probe.retreat_sector == &"nature_reed_bay" and node.get_node_or_null("Exits/nature_lake") == null
			and is_equal_approx(Vector2(probe.retreat_point.x - node.global_position.x,
			probe.retreat_point.z - node.global_position.z).length(), edge),
			"Ziel: Sektor-Rand Richtung Seeufer (kein Spieler-Ausgang)")
	probe.queue_free()
	node.queue_free()
	var stem := await _load_sector(&"stem_2")
	var alpha: BigMonster = _bigs(stem)[0]
	_check(alpha.retreat_sector == &"stem_niche", "Alpha in Stamm 2 kennt seine Nische")
	var rest_at := [&""]
	eco.monster_resting.connect(func(_id: StringName, s: StringName) -> void: rest_at[0] = s)
	alpha.hp = alpha.max_hp * 0.25
	alpha.start_retreat()
	await _wait_until(func() -> bool: return rest_at[0] != &"", 900)
	await _frames(2)
	_check(rest_at[0] == &"stem_niche" and not is_instance_valid(alpha), "verlaesst den Sektor Richtung Nische")
	_check(eco.big_monster_for(&"stem_2") == null, "Revier leer, solange es ruht")
	stem.queue_free()
	var niche := await _load_sector(&"stem_niche")
	var sleeper := _bigs(niche)
	_check(sleeper.size() == 1 and sleeper[0].data.id == &"aschenhauer" and sleeper[0].state == BigMonster.State.REST
			and absf(sleeper[0].hp_ratio() - 0.25) < 0.01, "ruht in der Nische weiter (25 % HP, regeneriert)")
	niche.queue_free()


func _test_guardian_momentum() -> void:
	print("Momentum-Stoerung am echten Guardian")
	g.global_position = FAR + Vector3(0, 200, 0)
	await _frames(3)  # ein Physik-Schritt in der Luft (is_on_floor() aktualisieren)
	g.velocity = Vector3(20, 0, 0)
	g.health.reset()
	Creature.disrupt_momentum(g, 2.0)
	_check(is_equal_approx(g.velocity.length(), 20.0 * Creature.MOMENTUM_KEEP) and g.health.hp == g.health.max_hp - 2.0,
			"in der Luft: Tempo x%.2f, 2 Schaden" % Creature.MOMENTUM_KEEP)
	g.global_position = Vector3(0, 1.2, 0)
	g.velocity = Vector3.ZERO


# --- Hilfen ------------------------------------------------------------------------------------
## Sektor-Szene weit abseits instanziieren und wie beim Streaming melden (WorldMapManager.sector_loaded).
func _load_sector(id: StringName) -> Node3D:
	var node := (load(wm.map.sector(id).scene_path) as PackedScene).instantiate() as Node3D
	_slot += 1
	node.position = FAR + Vector3(0, 0, 400 * _slot)
	world.get_node("Areas").add_child(node)
	await _frames(2)
	wm.sector_loaded.emit(id, node)
	await _frames(2)
	return node


func _creatures(node: Node) -> Array:
	return node.find_children("*", "Creature", true, false)


func _bigs(node: Node) -> Array:
	return node.find_children("*", "BigMonster", true, false)


func _wait_until(cond: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await physics_frame
	return cond.call()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [FAIL] ") + label)
	if not ok:
		_fails += 1
