extends SceneTree
## Headless-Test Deep Dive 2, Teil 1: die 9 Spirits in drei 3er-Zirkeln, Faehigkeiten-Pools,
## 3 ausruestbare Slots pro Spirit, Faehigkeiten-Rotation und Heil-Schwelle
## (kein Heilen ueber 50 % HP, moderat auf 60–70 %, schwaecheres Ziel zuerst, kein Spam).
## Aufruf: godot --headless --path . --script res://tests/spirit_circles_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

const OPEN_SPOT := Vector3(-10, 1.2, -8)
const NEAR_FOCUS := Vector3(3, 1.2, -30)

var _fails := 0
var world: Node
var arena: Node
var g: GuardianController
var sp: SpiritEntity
var roster: SpiritRosterComponent


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_circles()
	_test_pools()
	_test_loadout()
	world = load("res://scenes/training_cave.tscn").instantiate()
	root.add_child(world)
	arena = world.get_node("Areas/TestArena")
	g = world.get_node("Guardian")
	sp = g.get_node("SpiritEntity")
	roster = g.spirit_roster
	g.climate.set_physics_process(false)  # kein Klima-Einfluss auf die HP
	await _frames(20)
	await _test_rotation()
	await _test_heal_threshold()
	await _test_heal_weakest()
	await _test_heal_defensive()

	print("SPIRIT CIRCLES TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


func _test_circles() -> void:
	print("9 Spirits in drei Zirkeln")
	var E := SpiritData.Element
	var circles := {
		SpiritData.Pillar.NATURE: [E.FIRE, E.WATER, E.EARTH],
		SpiritData.Pillar.ORDER: [E.LIGHT, E.SHADOW, E.BALANCE],
		SpiritData.Pillar.CYCLE: [E.TIME, E.LIFE, E.DEATH],
	}
	var all := SpiritLibrary.load_all()
	_check(all.size() == 9 and not all.has(null), "alle 9 Spirits laden")
	for pillar: int in circles:
		var ok := true
		for e: int in circles[pillar]:
			var s := SpiritLibrary.get_spirit(e)
			ok = ok and s.pillar == pillar and s.is_consistent()
		_check(ok, "Zirkel %s: %s" % [SpiritData.Pillar.keys()[pillar], _names(circles[pillar])])
	_check(SpiritLibrary.get_spirit(E.BALANCE).spirit_name == "Balance", "Zirkel 2: Balance (Gleichgewicht)")
	_check(SpiritLibrary.get_spirit(E.EARTH).spirit_name == "Terra", "Zirkel 1: Terra")


func _test_pools() -> void:
	print("Faehigkeiten-Pools")
	var ok := true
	var heal_ok := true
	for s in SpiritLibrary.load_all():
		ok = ok and s.ability_pool.size() > SpiritData.ABILITY_SLOTS and s.default_loadout().size() == 3
		for ab in s.ability_pool:
			ok = ok and ab.id != &"" and ab.display_name != "" and ab.cooldown > 0.0
			if ab.kind == SpiritAbility.Kind.HEAL:
				heal_ok = heal_ok and ab.heal_to >= 0.6 and ab.heal_to <= 0.65
			else:
				ok = ok and ab.damage > 0.0
	_check(ok, "jeder Spirit: Pool > 3, Standard-Ausruestung = 3 Slots, Werte gesetzt")
	_check(heal_ok, "Heilungen moderat (heal_to 0.60–0.65, Defensiv +%.2f)" % SpiritEntity.DEFENSIVE_HEAL_BONUS)
	_check(_has_status(SpiritData.Element.FIRE, StatusEffects.Status.CHARGED),
			"Feuer hat eine Blitz-/Entladungs-Faehigkeit (Geladen)")
	_check(_has_status(SpiritData.Element.WATER, StatusEffects.Status.FROST),
			"Wasser hat eine Eis-/Frost-Faehigkeit (Unterkuehlt)")


func _test_loadout() -> void:
	print("3 Faehigkeiten-Slots")
	var r := SpiritRosterComponent.new()
	var water := SpiritLibrary.get_spirit(SpiritData.Element.WATER)
	var fire := SpiritLibrary.get_spirit(SpiritData.Element.FIRE)
	var pool := water.ability_pool
	_check(r.equipped_abilities(water) == water.default_loadout(), "ohne Wahl: Standard-Ausruestung")
	var events := []
	r.abilities_changed.connect(func(s: SpiritData) -> void: events.append(s))
	_check(r.equip_ability(water, 0, pool[3]) and r.equipped_abilities(water)[0] == pool[3]
			and events == [water], "Slot 1 tauschen (Pool-Faehigkeit 4) + Signal")
	_check(not r.equip_ability(water, 1, pool[3]), "dieselbe Faehigkeit nicht doppelt")
	_check(not r.equip_ability(water, 3, pool[0]), "nur Slots 0..2")
	_check(not r.equip_ability(water, 1, fire.ability_pool[0]), "fremde Faehigkeit abgelehnt")
	_check(r.equipped_abilities(water).size() == 3 and water.default_loadout()[0] == pool[0],
			"weiter 3 Slots, Spirit-Ressource unveraendert")
	r.free()


func _test_rotation() -> void:
	print("Rotation Basis-Angriff + Faehigkeiten")
	var dummy := _dummy_near(Vector3(0, 1, -40))
	await _place(NEAR_FOCUS)
	sp._cooldowns.clear()
	g.hard_lock = dummy
	var used: Array = []
	var hits := [0]
	var on_used := func(ab: SpiritAbility, _t: Node) -> void: used.append(ab)
	var on_hit := func(_t: Node, _d: float, _tag: String, _p: Vector3) -> void: hits[0] += 1
	sp.ability_used.connect(on_used)
	sp.hit_landed.connect(on_hit)
	await _frames(60 * 9)
	sp.ability_used.disconnect(on_used)
	sp.hit_landed.disconnect(on_hit)
	var loadout := sp.equipped_abilities()
	_check(loadout.size() == 3 and loadout == roster.equipped_abilities(sp.spirit), "Feld-Spirit nutzt das Roster-Loadout")
	_check(used.size() >= 2 and used[0] == loadout[0] and used[1] == loadout[1],
			"Faehigkeiten in Slot-Reihenfolge (%s)" % ", ".join(used.map(func(a: SpiritAbility) -> String: return a.display_name)))
	_check(hits[0] > used.size(), "Basis-Angriffe dazwischen (%d Treffer, %d Faehigkeiten)" % [hits[0], used.size()])
	var cd_ok := true
	for ab in used:
		cd_ok = cd_ok and used.count(ab) <= ceili(9.0 / ab.cooldown)
	_check(cd_ok, "Cooldowns werden eingehalten")
	g.release_hard_lock()


func _test_heal_threshold() -> void:
	print("Heil-Schwelle (Wasser: Quellwasser)")
	await _field(SpiritData.Element.WATER)
	await _place(OPEN_SPOT)
	sp._cooldowns.clear()
	var heals := []
	var on_heal := func(hc: HealthComponent, amount: float) -> void: heals.append([hc, amount])
	sp.healed.connect(on_heal)
	g.health.hp = g.health.max_hp * 0.55
	sp.health.reset()
	await _frames(120)
	_check(heals.is_empty() and is_equal_approx(g.health.ratio(), 0.55), "55 % HP: keine Heilung (kein Spam ueber 50 %)")
	g.health.hp = g.health.max_hp * 0.4
	await _frames(5)
	var r := g.health.ratio()
	_check(heals.size() == 1 and heals[0][0] == g.health, "unter 50 %: genau eine Heilung")
	_check(r >= 0.6 and r <= 0.7 and r < 1.0, "moderat auf %.0f %% (keine Vollheilung)" % (r * 100.0))
	g.health.hp = g.health.max_hp * 0.3
	await _frames(120)
	_check(heals.size() == 1, "Cooldown: kein Heil-Spam direkt danach")
	sp.healed.disconnect(on_heal)
	g.health.reset()


func _test_heal_weakest() -> void:
	print("Heilt das schwaechere Ziel")
	sp._cooldowns.clear()
	g.health.hp = g.health.max_hp * 0.45
	sp.health.hp = sp.health.max_hp * 0.2
	_check(sp.weakest_health() == sp.health, "Spirit (20 %) ist schwaecher als Guardian (45 %)")
	await _frames(3)
	_check(sp.health.ratio() >= 0.6 and sp.health.ratio() <= 0.7 and is_equal_approx(g.health.ratio(), 0.45),
			"Spirit geheilt (%.0f %%), Guardian noch nicht" % (sp.health.ratio() * 100.0))
	g.health.reset()
	sp.health.reset()


func _test_heal_defensive() -> void:
	print("Defensiv: Heilung hoeher gewichtet")
	sp._cooldowns.clear()
	sp.set_command(SpiritEntity.Command.DEFENSIVE)
	g.health.hp = g.health.max_hp * 0.4
	await _frames(3)
	var r := g.health.ratio()
	var normal := sp.equipped_abilities()[2].heal_to
	_check(r > normal + 0.01 and r <= 0.7 + 0.001, "Defensiv heilt auf %.0f %% (normal %.0f %%)" % [r * 100.0, normal * 100.0])
	sp.set_command(SpiritEntity.Command.SUPPORT)
	g.health.reset()


# --- Helfer ---------------------------------------------------------------
func _has_status(e: SpiritData.Element, s: StatusEffects.Status) -> bool:
	return SpiritLibrary.get_spirit(e).ability_pool.any(func(a: SpiritAbility) -> bool: return a.status == s)


func _names(elements: Array) -> String:
	return ", ".join(elements.map(func(e: int) -> String: return SpiritLibrary.get_spirit(e).spirit_name))


## Spirit des Elements als Slot 1 ins Roster und aufs Feld.
func _field(e: SpiritData.Element) -> void:
	var list: Array[SpiritData] = [SpiritLibrary.get_spirit(e), roster.spirits[1], roster.spirits[2]]
	if list.count(list[0]) == 1:
		roster.set_roster(list)
	await _frames(2)


func _place(pos: Vector3) -> void:
	g.global_position = pos
	g.velocity = Vector3.ZERO
	g._yaw = 0.0
	g.reset_physics_interpolation()
	await _frames(2)


func _dummy_near(p: Vector3) -> TrainingDummy:
	for c in arena.get_children():
		if c is TrainingDummy and (c as Node3D).global_position.distance_to(p) < 1.0:
			return c
	return null


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [FAIL] ") + label)
	if not ok:
		_fails += 1
