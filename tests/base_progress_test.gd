extends SceneTree
## Headless-Test fuer den Basis-Aufbau (Deep Dive 1): Prolog-Ankunft im HQ, Ruinen-Stationen,
## Haupt-/Nebenauftraege schalten Stationen frei und bauen sie aus, Truhen-Zugriff (Lieferung,
## Schmied), Expeditionslager (Graben, Seilmast-Portale, Palisade als Ausbau), Schmied-Stufen (Upgrades + Rezepte), Schnellreise erst mit Versorgungsweg und nur
## aus der SafeZone, Loot-Pickups, Ausbau ueberlebt das Neuladen des Camps.
## Aufruf: godot --headless --path . --script res://tests/base_progress_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

const S := QuestLog.State
const CAMP := WorldSectorData.CampUnlockState

var _fails := 0
var world: Node
var g: GuardianController
var p: GuardianProgress
var wm: WorldMapManager
var ql: QuestLog
var base: HomebaseOutpost


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	g = world.get_node("Guardian")
	g.get_node("SpiritEntity").process_mode = Node.PROCESS_MODE_DISABLED
	p = g.progress
	wm = world.get_node("WorldMap")
	ql = world.get_node("QuestLog")
	await _frames(10)

	_test_start_state()
	await _test_arrival()
	_test_ruins()
	await _test_defense()
	await _test_room_quest()
	_test_forge_progression()
	_test_merchant_and_board()
	await _test_fast_travel_rules()
	await _test_loot_pickup()
	await _test_survives_reload()

	print("BASE PROGRESS TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


func _test_start_state() -> void:
	print("Start (Prolog)")
	_check(ql.state("arrival") == S.ACTIVE and ql.active_quests() == ["arrival"], "nur 'Erwachen' aktiv")
	_check(QuestLog.QUESTS.keys().all(func(id: String) -> bool: return id == "arrival" or ql.state(id) == S.LOCKED),
			"alle anderen Auftraege gesperrt")
	_check(["room", "shrine", "forge", "merchant", "garden", "transport"].all(
			func(i: String) -> bool: return ql.level(i) == 0), "keine Infrastruktur ausgebaut")
	_check(p.stash.is_empty() and p.backpack == ["riesen_splitter"], "Ruinen-Start: Truhe leer, nur Beute im Rucksack")
	var hud: StoryHUD = world.get_node("StoryHUD")
	_check(hud.tracker.text.begins_with("Auftrag: Erwachen"), "HUD zeigt den Prolog-Auftrag")


## Wie die Schnellreise: Guardian an den Spawn der Zuflucht (in der SafeZone).
func _test_arrival() -> void:
	print("Ankunft in der Ruinen-Basis")
	wm.arrive(&"hq", g)
	await _frames(8)
	base = wm.sector_node(&"hq").get_node("Camp")
	_check(ql.state("arrival") == S.DONE, "Erwachen erledigt beim Betreten der HQ-SafeZone")
	_check(["own_room", "shrine", "merchant", "garden"].all(func(i: String) -> bool: return ql.state(i) == S.AVAILABLE)
			and ql.state("forge") == S.LOCKED and ql.state("forge_2") == S.LOCKED,
			"Folgeauftraege verfuegbar, Schmied noch gesperrt")


func _test_ruins() -> void:
	print("Ruinen-Stationen")
	for n in ["SpiritAltar", "EquipmentStash", "Forge", "Merchant", "Garden"]:
		var st: InteractionStation = base.get_node(n)
		var prop := st.get_node("Prop") as Node3D
		var shapes := prop.find_children("*", "CollisionShape3D", true, false)
		_check(not st.is_unlocked() and not prop.visible and st.get_node("Rubble").visible
				and shapes.all(func(c: CollisionShape3D) -> bool: return c.disabled)
				and st._prompt.text == InteractionStation.RUIN_PROMPT, "%s: Ruine (Truemmer, keine Collision)" % n)
	var forge: ForgeStation = base.get_node("Forge")
	forge.guardian = g
	forge.open()
	_check(not forge.is_open(), "Ruine oeffnet kein Fenster")
	forge.guardian = null
	var board: QuestBoard = base.get_node("QuestBoard")
	_check(board.is_unlocked() and board.get_node("Prop").visible, "Auftragstafel steht von Anfang an")
	_test_sanctuary_layout()


## Sanctuary: jede Station in ihrem eigenen Gebaeude/Areal, verteilt ueber das ganze HQ, alles SafeZone.
func _test_sanctuary_layout() -> void:
	var names := ["SpiritAltar", "EquipmentStash", "Forge", "Merchant", "Garden"]
	var min_gap := INF
	for i in names.size():
		for j in range(i + 1, names.size()):
			var a := (base.get_node(names[i]) as Node3D).global_position
			var b := (base.get_node(names[j]) as Node3D).global_position
			min_gap = minf(min_gap, Vector2(a.x - b.x, a.z - b.z).length())
	_check(min_gap > 25.0, "Stationen weit verteilt – jede ein eigenes Areal (min. %.0f m)" % min_gap)
	_check(base.get_node("Ruins/Ruins") is StaticBody3D and base.get_node("Ruins/RuinsMesh") is MultiMeshInstance3D,
			"Ruinen-Gebaeude als ein Body + ein MultiMesh")
	var stash := (base.get_node("EquipmentStash") as Node3D).global_position
	var roof := _cast(stash + Vector3.UP * 3.0, stash + Vector3.UP * 20.0)
	_check(not roof.is_empty(), "Truhe steht drinnen in der Guardian-Halle (Dach darueber)")
	var forge := (base.get_node("Forge") as Node3D).global_position
	_check(not _cast(forge + Vector3.UP * 3.0, forge + Vector3.UP * 20.0).is_empty(), "Schmiede ueberdacht")
	var altar := base.get_node("SpiritAltar") as Node3D
	var under := _cast(altar.global_position + Vector3(0, 3, 0), altar.global_position + Vector3(0, -3, 0))
	_check(not under.is_empty() and under.position.y > base.global_position.y + 0.5, "Altar erhoeht auf der Schrein-Plattform")
	var zone := base.get_node("SafeZone/Shape") as CollisionShape3D
	var size: Vector3 = (zone.shape as BoxShape3D).size
	_check(size.x >= 140.0 and size.z >= 140.0, "ganzes HQ ist Schutzraum (SafeZone %.0f x %.0f m)" % [size.x, size.z])


## Expeditionslager: zerstoert (nur Truemmer), Graben mit Damm am Tor, Seilmast-Portale ueber den Toren,
## Auftrag "Pfahl um Pfahl" baut die Palisade (Kollision), weitere Stufen bauen neu.
func _test_defense() -> void:
	print("Expeditionslager: Verteidigung")
	var defense := base.get_node("Defense")
	_check(defense.get_node_or_null("Defense") == null and defense.get_node("DefenseMesh") is MultiMeshInstance3D,
			"zerstoert: nur Truemmer der Palisade (keine Kollision)")
	var c := base.global_position
	var dam := wm.ground_point(c + Vector3(0, 0, Peninsula.DITCH.x))
	var ditch := wm.ground_point(c + Vector3(30, 0, Peninsula.DITCH.x))
	_check(ditch.y < dam.y - Peninsula.DITCH_DEPTH * 0.7, "Graben vor der Palisade, Erddamm am Tor (%.1f m tief)" % (dam.y - ditch.y))
	var ruins := base.get_node("Ruins")
	var beam_y: float = c.y + ruins.MAST_H * ruins.BEAM_Y
	for gate: Vector2 in Peninsula.HQ_GATES:
		var mid: Vector3 = c + Vector3(gate.x, 0, gate.y) * ruins.GATE_MASTS.x
		var hit := _cast(Vector3(mid.x, beam_y + 5.0, mid.z), Vector3(mid.x, beam_y - 5.0, mid.z))
		_check(not hit.is_empty(), "Tor %s: Seilmast-Portal mit Querbalken als Haken-Anker" % gate)
	_check(ql.state("palisade") == S.AVAILABLE and ql.accept("palisade"), "Auftrag Palisade verfuegbar")
	p.stash.append_array(["holz", "holz", "holz", "holz", "holz"])
	_check(ql.turn_in("palisade", p) and ql.level("defense") == 1, "Palisade gebaut (Stufe 1)")
	await _frames(1)
	var body := defense.get_node_or_null("Defense") as StaticBody3D
	var gate_mid := c + Vector3(0, 2, 70)
	_check(body != null and body.get_child_count() > 20 and _cast(gate_mid + Vector3(30, 0, -10), gate_mid + Vector3(30, 0, 10)).size() > 0
			and _cast(gate_mid + Vector3(0, 0, -10), gate_mid + Vector3(0, 0, 10)).is_empty(),
			"Palisade blockiert, Torgasse frei")
	for lvl in [2, 3]:
		ql.raise_level("defense", lvl)
		_check(defense.get_node_or_null("Defense") != null, "Stufe %d neu gebaut" % lvl)
	await _frames(1)


func _test_room_quest() -> void:
	print("Auftrag -> Zimmer (Truhen-Zugriff bei Lieferung)")
	_check(not ql.can_turn_in("own_room", p), "nicht angenommen: nicht abgebbar")
	_check(ql.accept("own_room") and ql.state("own_room") == S.ACTIVE, "angenommen")
	_check(not ql.turn_in("own_room", p), "ohne Holz nicht abgebbar")
	p.backpack.append_array(["holz", "holz"])
	p.stash.append("holz")
	var gold0 := p.gold()
	_check(ql.turn_in("own_room", p) and p.count("holz") == 0 and not p.stash.has("holz"),
			"2 Holz Rucksack + 1 Holz Truhe geliefert")
	_check(ql.state("own_room") == S.DONE and p.gold() == gold0 + 50 and ql.level("room") == 1, "Belohnung + Zimmer Stufe 1")
	await _frames(2)
	var stash: InteractionStation = base.get_node("EquipmentStash")
	_check(stash.is_unlocked() and stash.get_node("Prop").visible and not stash.get_node("Rubble").visible,
			"Truhe + Ausruestungsstand aufgebaut")
	_check(stash.get_node("Prop/Rack") != null, "Ausruestungsstand im Zimmer")
	_check(ql.state("forge") == S.AVAILABLE, "Schmied-Auftrag freigeschaltet")


func _test_forge_progression() -> void:
	print("Schmied-Ausbau + Truhen-Zugriff")
	var forge: ForgeStation = base.get_node("Forge")
	p.stash.append_array(["stein", "stein", "stein", "stein", "holz", "holz"])
	ql.accept("forge")
	_check(ql.turn_in("forge", p) and forge.tier() == 1 and forge.is_unlocked(), "Esse + Amboss: Schmied-Stufe 1")
	forge.guardian = g
	_check(forge.max_level("hook_range") == 1 and forge.max_level("vitality") == 0, "Stufe 1: 1 Haken-Upgrade, kein Set-Effekt")
	_check(forge.can_forge("hook_range") and p.buy_upgrade("hook_range") and not forge.can_forge("hook_range"),
			"Haken-Upgrade Stufe 1, danach gedeckelt")
	p.stash.append_array(["stein", "stein", "stein", "holz"])
	_check(forge.can_craft("schwere_klinge") and not forge.can_craft("leicht_haken"), "Rezepte nach Schmied-Stufe")
	_check(p.craft("schwere_klinge") and p.stash.has("schwere_klinge") and p.count("stein") == 0,
			"Klinge aus Truhen-Material geschmiedet -> Truhe")
	forge.open()
	var chest := forge.window._tabs.get_child(4) as VBoxContainer
	_check(forge.is_open() and forge.window._tabs.get_tab_title(4) == "Truhe"
			and chest.get_child_count() == p.backpack.size() + p.stash.size(), "Truhe beim Schmied einsehbar")
	_check(p.equip("schwere_klinge") and p.equipped.weapon == "schwere_klinge", "aus der Truhe direkt angelegt")
	forge.close()
	# Stufe 2: braucht Schrein + Riesen-Splitter (liegt im Rucksack).
	p.stash.append_array(["stein", "stein", "stein", "stein", "stein", "stein"])
	ql.accept("shrine")
	ql.turn_in("shrine", p)
	ql.accept("forge_2")
	_check(ql.turn_in("forge_2", p) and forge.tier() == 2, "Haerteres Eisen: Schmied-Stufe 2")
	_check(forge.can_forge("hook_range") and forge.max_level("vitality") == 1 and not forge.can_craft("titan_set"),
			"Stufe 2: zweites Haken-Upgrade, Set-Effekt, Titan-Set noch nicht")
	forge.guardian = null


func _test_merchant_and_board() -> void:
	print("Haendler + Auftragstafel")
	var merchant: InteractionStation = base.get_node("Merchant")
	_check(not merchant.is_unlocked(), "Haendler fehlt noch")
	p.backpack.append_array(["holz", "holz"])
	ql.accept("merchant")
	_check(ql.turn_in("merchant", p) and merchant.is_unlocked(), "Nebenauftrag: Haendler bleibt")
	_check(ql.state("supply_route") == S.AVAILABLE, "Haendler-Auftrag Versorgungsweg verfuegbar")
	var board: QuestBoard = base.get_node("QuestBoard")
	board.guardian = g
	board.open()
	var w := board.window
	_check(w._tabs.get_tab_count() == 2 and w._tabs.get_tab_title(0) == "Hauptauftraege"
			and w._tabs.get_tab_title(1) == "Nebenauftraege", "Tafel: Haupt- / Nebenauftraege")
	board._accept("garden")
	_check(ql.state("garden") == S.ACTIVE, "Annehmen ueber die Tafel")
	board.close()
	board.guardian = null


func _test_fast_travel_rules() -> void:
	print("SafeZone + Schnellreise")
	wm._set_camp(&"forecourt", CAMP.TIER_1)
	var hq := wm.sector_node(&"hq")
	_place(hq.get_node("Spawn").global_position + Vector3.UP)
	await _frames(4)
	_check(wm.is_in_safe_zone(g) and not wm.has_supply_route() and not wm.can_fast_travel(g, &"forecourt"),
			"ohne Versorgungsweg keine Schnellreise (trotz SafeZone + gebautem Lager)")
	p.stash.append_array(["holz", "holz", "holz", "holz", "stein", "stein"])
	ql.accept("supply_route")
	_check(ql.turn_in("supply_route", p) and wm.has_supply_route() and wm.can_fast_travel(g, &"forecourt"),
			"Versorgungsweg gebaut: Schnellreise frei")
	_check(not wm.can_fast_travel(g, &"estuary"), "nur zu gebauten Lagern")
	_place(wm.ground_point(hq.global_position + Vector3(-200, 0, 0)) + Vector3.UP * 1.2)  # ganzes HQ ist SafeZone -> westlich daneben
	await _frames(4)
	_check(not wm.is_in_safe_zone(g) and not wm.can_fast_travel(g, &"forecourt"), "ausserhalb der SafeZone gesperrt")


func _test_loot_pickup() -> void:
	print("Loot")
	var stem := wm.sector_node(&"causeway")
	var radius := wm.map.sector(&"causeway").radius
	var loot := stem.find_children("Loot_*", "LootPickup", false, false)
	_check(loot.size() == LootPickup.PER_ZONE and loot.all(func(l: LootPickup) -> bool:
			return (Vector2(l.position.x, l.position.z).length() < radius
				and absf(l.global_position.y - LootPickup.HEIGHT - wm.ground_point(l.global_position).y) < 0.5)),
			"%d Pickups in der aktiven Zone Hals, alle auf dem Gelaende" % loot.size())
	var pick := loot[0] as LootPickup
	var item := pick.item
	var before := p.backpack.count(item)
	_place(pick.global_position)
	await _frames(4)
	_check(not is_instance_valid(pick) and p.backpack.count(item) > before, "Pickup eingesammelt -> Rucksack (%s)" % item)


func _test_survives_reload() -> void:
	print("Ausbau ueberlebt Neuladen")
	var fresh := (load("res://scenes/homebase_outpost.tscn") as PackedScene).instantiate() as HomebaseOutpost
	fresh.position = Vector3(-2000, 0, 0)
	world.get_node("Areas").add_child(fresh)
	await _frames(2)
	_check((fresh.get_node("Forge") as InteractionStation).tier() == 2 and (fresh.get_node("EquipmentStash") as InteractionStation).is_unlocked()
			and (fresh.get_node("Merchant") as InteractionStation).is_unlocked()
			and not (fresh.get_node("Garden") as InteractionStation).is_unlocked(), "neue Camp-Instanz liest den Welt-Ausbau")
	fresh.queue_free()


# --- Helfer ---------------------------------------------------------------
func _place(pos: Vector3) -> void:
	g.global_position = pos
	g.velocity = Vector3.ZERO
	g.reset_physics_interpolation()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _cast(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1, [g.get_rid()])
	q.collide_with_areas = false
	return g.get_world_3d().direct_space_state.intersect_ray(q)


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [FAIL] ") + label)
	if not ok:
		_fails += 1
