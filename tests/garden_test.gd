extends SceneTree
## Headless-Test fuer den Garten: Ausbau (1-2 Beete), einheitlicher Takt von 2 abgeschlossenen
## Auftraegen (Haupt oder Neben), Aussenwelt-Zeit ohne Auftrag als Aequivalent (nicht in der SafeZone,
## nicht mit aktivem Auftrag), Dung fuer Ertrag oder Tempo, Wachstumsstadien, Gaertner-Saetze ohne
## Zaehler-Texte, Pflanzen-Modelle in der GardenStation.
## Aufruf: godot --headless --path . --script res://tests/garden_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

const ST := Garden.Stage
const BASE_POS := Vector3(3000, 0, 0)

var _fails := 0
var world: Node
var g: GuardianController
var p: GuardianProgress
var ql: QuestLog
var garden: Garden
var cycle: DayNightCycle
var base: HomebaseOutpost


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	g = world.get_node("Guardian")
	g.get_node("SpiritEntity").process_mode = Node.PROCESS_MODE_DISABLED
	p = g.progress
	ql = world.get_node("QuestLog")
	garden = world.get_node("Garden")
	cycle = world.get_node("DayNightCycle")
	cycle.process_mode = Node.PROCESS_MODE_DISABLED  # Zeit nur ueber advance()
	base = load("res://scenes/homebase_outpost.tscn").instantiate()
	base.position = BASE_POS
	world.get_node("Areas").add_child(base)
	await _frames(6)

	_test_unlock()
	_test_quest_rhythm()
	await _test_outdoor_time()
	_test_fertilizer()
	_test_gardener_lines()
	await _test_station_visuals()

	print("GARDEN TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


func _test_unlock() -> void:
	print("Ausbau")
	_check(garden.plot_count() == 0 and not garden.plant(0, "heilkraut"), "ohne Garten-Auftrag kein Beet")
	ql._complete("arrival", p)
	p.stash.append_array(["dung", "dung", "holz"])
	ql.accept("garden")
	_check(ql.turn_in("garden", p) and garden.plot_count() == 1, "Ein Fleck Erde: 1 Beet")
	_check(garden.plant(0, "heilkraut") and not garden.plant(1, "glutbeere"), "Beet 1 bepflanzt, Beet 2 fehlt noch")


func _test_quest_rhythm() -> void:
	print("Takt: 2 Auftraege")
	_check(garden.stage(0) == ST.SEEDED, "frisch eingesetzt")
	_finish_side_quest("merchant", ["holz", "holz"])
	_check(garden.stage(0) == ST.GROWING, "nach 1 Auftrag (Neben): halb gewachsen")
	_check(garden.harvest(0, p) == 0, "unreif: keine Ernte")
	p.stash.append_array(["holz", "holz", "holz"])
	ql.accept("own_room")
	ql.turn_in("own_room", p)
	_check(garden.stage(0) == ST.RIPE, "nach 2 Auftraegen (Neben + Haupt): reif")
	var potions: int = p.consumables.get("heal_potion", 0)
	_check(garden.harvest(0, p) == 2 and p.consumables.heal_potion == potions + 2 and garden.stage(0) == ST.EMPTY,
			"Ernte: 2 Heiltraenke, Beet frei")


func _test_outdoor_time() -> void:
	print("Freie Jagd: Aussenwelt-Zeit")
	g.global_position = BASE_POS + Vector3(0, 1.2, -60)  # Start in der Zuflucht (SafeZone) -> raus
	g.reset_physics_interpolation()
	await _frames(4)
	garden.plant(0, "glutbeere")
	_check(not ql.has_active_quests() and garden.counts_outdoor_time(), "draussen ohne Auftrag: Zeit zaehlt")
	cycle.advance(garden.outdoor_days_per_quest * 0.5)
	_check(garden.stage(0) == ST.SPROUT, "halber Ausflug: keimt")
	cycle.advance(garden.outdoor_days_per_quest * 0.5)
	_check(garden.stage(0) == ST.GROWING, "ein langer Ausflug = 1 Auftrag")
	ql.accept("shrine")
	cycle.advance(garden.outdoor_days_per_quest)
	_check(not garden.counts_outdoor_time() and garden.stage(0) == ST.GROWING, "mit aktivem Auftrag zaehlt nur der Auftrag")
	p.stash.append_array(["stein", "stein", "stein"])
	ql.turn_in("shrine", p)
	garden.harvest(0, p)
	garden.plant(0, "glutbeere")
	g.global_position = BASE_POS + Vector3(0, 1.2, -6)
	g.velocity = Vector3.ZERO
	g.reset_physics_interpolation()
	await _frames(4)
	cycle.advance(garden.outdoor_days_per_quest * 2.0)
	_check(not garden.counts_outdoor_time() and garden.stage(0) == ST.SEEDED, "in der SafeZone waechst nichts")
	g.global_position = BASE_POS + Vector3(0, 1.2, -60)
	g.reset_physics_interpolation()
	await _frames(4)
	cycle.advance(garden.outdoor_days_per_quest)
	cycle.advance(garden.outdoor_days_per_quest)
	_check(garden.stage(0) == ST.RIPE, "zwei lange Ausfluege: reif")
	garden.harvest(0, p)


func _test_fertilizer() -> void:
	print("Dung")
	garden.plant(0, "heilkraut")
	p.backpack.erase("dung")
	p.stash.erase("dung")
	_check(p.count("dung") == 0 and not garden.fertilize(0, true, p), "ohne Dung kein Duengen")
	p.stash.append_array(["dung", "dung"])
	_check(garden.fertilize(0, true, p) and garden.stage(0) == ST.GROWING and p.count("dung") == 1,
			"Tempo-Dung aus der Truhe: +1 Auftrag")
	_check(not garden.fertilize(0, false, p), "nur einmal pro Pflanzung")
	garden.add_growth(1.0)
	garden.harvest(0, p)
	garden.plant(0, "heilkraut")
	_check(garden.fertilize(0, false, p), "Ertrags-Dung")
	garden.add_growth(Garden.QUESTS_TO_RIPEN)
	_check(garden.harvest(0, p) == 2 + Garden.FERTILIZER_YIELD, "Ertrag erhoeht (%d)" % (2 + Garden.FERTILIZER_YIELD))


func _test_gardener_lines() -> void:
	print("Gaertner")
	var seen := {}
	var digits := RegEx.create_from_string("\\d")
	garden.plant(0, "heilkraut")
	for growth in [0.0, 0.5, 1.0, 2.0]:
		garden.plots[0].growth = growth
		var line := garden.gardener_line(0)
		seen[garden.stage(0)] = line
		_check(digits.search(line) == null, "Stadium %d: \"%s\"" % [garden.stage(0), line])
	_check(seen.size() == 4 and seen.values().all(func(l: String) -> bool: return seen.values().count(l) == 1),
			"jedes Stadium klingt anders")
	_check(seen[ST.SEEDED].contains("Gerade erst eingesetzt") and seen[ST.GROWING].contains("bald koennen wir ernten"),
			"Saetze aus der Vorgabe")
	garden.harvest(0, p)


func _test_station_visuals() -> void:
	print("GardenStation")
	var st: GardenStation = base.get_node("Garden")
	var plant := st.get_node("Prop/Bed1/Plant") as MeshInstance3D
	garden.plant(0, "heilkraut")
	await process_frame
	var s0 := plant.scale.y
	garden.add_growth(1.0)
	await process_frame
	var s1 := plant.scale.y
	garden.add_growth(1.0)
	await process_frame
	_check(st.is_unlocked() and s0 < s1 and s1 < plant.scale.y, "Pflanze waechst sichtbar (%.2f -> %.2f -> %.2f)" % [s0, s1, plant.scale.y])
	_check(not st.get_node("Prop/Bed2").visible, "Beet 2 erst mit Ausbau")
	p.stash.append_array(["dung", "dung", "dung"])
	ql.accept("garden_2")
	ql.turn_in("garden_2", p)
	await process_frame
	_check(garden.plot_count() == 2 and st.get_node("Prop/Bed2").visible, "Zweites Beet")
	st.guardian = g
	st.open()
	var tab := st.window._tabs.get_child(0) as VBoxContainer
	_check(st.is_open() and tab.get_child_count() == 2 and st.window._info.text.begins_with("Gaertner:"),
			"Fenster: 2 Beete + Gaertner spricht")
	st.close()


## Nebenauftrag annehmen + mit Material aus der Truhe abgeben.
func _finish_side_quest(id: String, items: Array) -> void:
	for i: String in items:
		p.stash.append(i)
	ql.accept(id)
	ql.turn_in(id, p)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [FAIL] ") + label)
	if not ok:
		_fails += 1
