extends SceneTree
## Headless-Test fuer Loot-Meldungen, Auftrags-Hinweis und Ernte-Grundlage: "+1 Stein (11)" stapelt sich
## je Gegenstand und blendet aus, abgabebereite Auftraege stehen vorn (gold, Haken je Bedingung),
## Material-Kategorien/Kraut-Wirkungen/Alchemie/Waffen-Pfade als Daten, Erntestelle mit Messer.
## Aufruf: godot --headless --path . --script res://tests/harvest_loot_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

var _fails := 0
var world: Node
var g: GuardianController
var p: GuardianProgress
var hud: StoryHUD
var ql: QuestLog


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	g = world.get_node("Guardian")
	g.get_node("SpiritEntity").process_mode = Node.PROCESS_MODE_DISABLED
	p = g.progress
	hud = world.get_node("StoryHUD")
	ql = world.get_node("QuestLog")
	await _frames(10)

	await _test_loot_toasts()
	_test_quest_hint()
	_test_item_data()
	_test_weapon_paths()
	await _test_harvest()

	print("HARVEST LOOT TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


func _test_loot_toasts() -> void:
	print("Loot-Meldungen")
	for i in 3:
		p.add_item("stein")
	p.add_item("holz")
	await process_frame
	_check(hud.loot_box.get_child_count() == 2, "gleiche Gegenstaende teilen sich eine Zeile (2 Zeilen)")
	var line: Label = hud._loot["stein"].label
	_check(line.text == "+3 Stein (%d)" % p.count("stein"), "Zeile '+3 Stein (Bestand)': %s" % line.text)
	for i in 4:
		await create_timer(1.0).timeout
		p.add_item("stein")
	_check(hud._loot.has("stein") and line.modulate.a > 0.9, "erneute Beute haelt die Zeile sichtbar")
	_check(not hud._loot.has("holz"), "andere Zeile blendet nach ~%.1f s aus" % (StoryHUD.LOOT_HOLD + StoryHUD.LOOT_FADE))
	await create_timer(StoryHUD.LOOT_HOLD + StoryHUD.LOOT_FADE + 0.3).timeout
	_check(hud._loot.is_empty(), "alle Meldungen weg")


func _test_quest_hint() -> void:
	print("Auftrags-Hinweis")
	ql._complete("arrival", p)
	ql.accept("shrine")
	_strip("stein")
	_check(hud.tracker.text.contains("Der stille Schrein") and hud.tracker_status.text == "Stein 0/3",
			"offener Auftrag mit Bedingung 'Stein 0/3': %s" % hud.tracker_status.text)
	ql.accept("own_room")
	_strip("holz")
	for i in 3:
		p.add_item("holz")
	_check(hud.tracker.text.contains("Ein Dach"), "abgabebereiter Auftrag rutscht nach vorn")
	_check(hud.tracker_status.text.begins_with("✓ Abgabebereit") and hud.tracker_status.text.contains("Holz 3/3 ✓"),
			"Haken an der erfuellten Bedingung: %s" % hud.tracker_status.text)
	_check(hud.tracker.get_theme_color("font_color") == StoryHUD.READY_COLOR, "Auftrag in Gold-Schrift")
	ql.turn_in("own_room", p)
	_check(hud.tracker.text.contains("Der stille Schrein") and hud.tracker.get_theme_color("font_color") != StoryHUD.READY_COLOR,
			"nach Abgabe wieder der offene Auftrag in normaler Farbe")


func _test_item_data() -> void:
	print("Material-Daten")
	_check(p.category("stein") == "gestein" and p.category("eisenerz") == "erz" and p.category("kristall") == "kristall",
			"Gestein / Erz / Kristall")
	var types := {}
	for id: String in GuardianProgress.ITEMS:
		var it: Dictionary = GuardianProgress.ITEMS[id]
		if it.has("category"):
			_check(GuardianProgress.CATEGORIES.has(it.category), "%s: bekannte Kategorie" % id)
		if it.get("category", "") == "kraut":
			types[it.effect.type] = true
	_check(types.keys().size() == GuardianProgress.HERB_EFFECTS.size(), "je Wirkungs-Typ ein Kraut (%s)" % [types.keys()])
	for id: String in GuardianProgress.ALCHEMY:
		var r: Dictionary = GuardianProgress.ALCHEMY[id]
		_check(GuardianProgress.HERB_EFFECTS.has(r.effect.type)
				and r.cost.keys().all(func(m: String) -> bool: return GuardianProgress.ITEMS.has(m)),
				"Trank %s: bekannte Wirkung + Zutaten" % id)


func _test_weapon_paths() -> void:
	print("Waffen-Pfade")
	var k := g.knife
	var base_wind := k.slash_windup
	var base_dmg := k.min_damage
	p.backpack.append("flinke_klinge")
	p.equip("flinke_klinge")
	_check(k.slash_windup < base_wind and k.min_damage < base_dmg, "Tempo: schneller Schwung, weniger Schaden")
	p.backpack.append("schwere_klinge")
	p.equip("schwere_klinge")
	_check(k.slash_windup > base_wind and k.min_damage > base_dmg, "Wucht: langsamer Schwung, mehr Schaden")
	p.equip("jagdmesser")
	_check(is_equal_approx(k.slash_windup, base_wind) and is_equal_approx(k.min_damage, base_dmg),
			"zurueck zur neutralen Klinge: Werte wie vorher")


func _test_harvest() -> void:
	print("Ernte")
	var node := HarvestNode.new()
	node.item = "heilkraut"
	world.add_child(node)
	node.global_position = g.global_position + Vector3(1.0, -0.9, 0)
	await _frames(30)
	_check(g.is_on_floor(), "Guardian steht")
	var before := p.count("heilkraut")
	_check(node.harvest(g) and g.is_harvesting(), "Ernte startet (Messer am Geschirr)")
	_check(not node.harvest(g), "keine zweite Ernte waehrend des Schnitts")
	await create_timer(g.harvest_time * 0.5).timeout
	_check(g.harvest_progress() > 0.2 and g.harvest_progress() < 0.9, "Ernte-Animation laeuft (%.2f)" % g.harvest_progress())
	await create_timer(g.harvest_time * 0.5 + 0.2).timeout
	_check(not g.is_harvesting() and p.count("heilkraut") == before + HarvestNode.AMOUNT,
			"+%d Heilkraut im Rucksack" % HarvestNode.AMOUNT)
	_check(not is_instance_valid(node), "Erntestelle verschwunden")
	_check(hud._loot.has("heilkraut"), "Loot-Meldung fuer die Ernte")
	var zone := Node3D.new()
	zone.position = Vector3(10, 0, 0)
	var spots: Array[Vector3] = [Vector3(12, 1, 0), Vector3(10, 1, 4)]
	HarvestNode.scatter(zone, ["eisenerz"], spots, 1)
	_check(zone.get_child_count() == 2 and (zone.get_child(0) as HarvestNode).item == "eisenerz"
			and (zone.get_child(1) as Node3D).position == Vector3(0, 1, 4),
			"scatter: eine Erntestelle je Platz (zonen-lokal)")
	zone.free()


## Material ganz aus Rucksack und Truhe nehmen (definierter Ausgangsstand).
func _strip(id: String) -> void:
	while p.backpack.has(id):
		p.backpack.erase(id)
	while p.stash.has(id):
		p.stash.erase(id)
	p.changed.emit()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [FAIL] ") + label)
	if not ok:
		_fails += 1
