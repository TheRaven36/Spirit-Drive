extends SceneTree
## Headless-Test fuer den Vertical Slice: Kathedralen-Areal (Layout + Collision), Kreaturen und
## Alpha, Core Loop (Starter-Gear schwach -> Erz/Teile -> Schmiede -> Rang-2-Waffe), Spirit-Level
## mit Rang-Deckel, Split-Fusion, QuestLog, Quest-Tafel (Kamera 1,5 s, Tueren 0,5 s, Abbruch)
## und Fadenkreuz-Symbole.
## Aufruf: godot --headless --path . --script res://tests/vertical_slice_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

const BASE_POS := Vector3(400, 0, 0)

var _fails := 0
var world: Node
var g: GuardianController
var reach: CathedralReach
var base: HomebaseOutpost


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	g = world.get_node("Guardian")
	reach = world.get_node("Areas/CathedralReach")
	base = load("res://scenes/homebase_outpost.tscn").instantiate()
	base.position = BASE_POS
	world.get_node("Areas").add_child(base)
	await _frames(10)

	_test_layout()
	_test_creatures()
	await _test_core_loop()
	_test_spirit_growth()
	await _test_shard_and_fusion()
	_test_quest_log()
	await _test_quest_board()
	_test_target_icons()
	_test_alpha_patterns()

	print("VERTICAL SLICE TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


# --- Areal -----------------------------------------------------------------
func _test_layout() -> void:
	print("Kathedralen-Areal")
	var o := reach.global_position
	_check(_ground(o + Vector3(20, 0, 128)) == CathedralReach.PLATEAU_Y, "Vorhof-Plateau auf 12 m")
	_check(_ground(o + Vector3(60, 0, 60)) == 0.0, "Talboden auf 0 m")
	_check(_ground(o + Vector3(-140, 0, 100)) == CathedralReach.SWAMP_Y, "Sumpf-Becken auf -25 m")
	var tip := reach.shard_position()
	_check(_ground(o + Vector3(tip.x - 6, 0, tip.z)) >= CathedralReach.SUMMIT_Y - 1.0,
			"Felsvorsprung auf ~61 m ueber der Kathedrale")
	var nave := _cast(o + Vector3(0, 80, 182), o + Vector3(0, -5, 182))
	_check(not nave.is_empty() and nave.position.y > CathedralReach.PLATEAU_Y + 10.0, "Schiff: Querbalken als Anker")
	var ramp_mid := _ground(o + Vector3(-28, 0, 104))
	_check(ramp_mid > 2.0 and ramp_mid < 10.0, "Aufgang vorne links steigt an (%.1f m)" % ramp_mid)
	var path := CathedralReach.arc_point(CathedralReach.ARC_CENTER, CathedralReach.PATH_RADIUS, -28.0)
	var py := _ground(o + path)
	_check(absf(py - reach._path_height(-28.0)) < 2.5, "Pilgerpfad am Bergbogen (%.1f m)" % py)
	var sp := CathedralReach.arc_point(CathedralReach.SPIRAL_CENTER, CathedralReach.SPIRAL_RADIUS, -180.0)
	var sy := _ground(o + sp)
	_check(sy < -5.0 and sy > -20.0, "Wendel-Abstieg um die Felsnadel (%.1f m)" % sy)
	var gate := _cast(o + Vector3(-115, -21, 214), o + Vector3(-115, -21, 226))
	var wall := _cast(o + Vector3(-150, -21, 214), o + Vector3(-150, -21, 226))
	_check(gate.is_empty() and not wall.is_empty(), "Schleuse: Mauer mit passierbarem Tor")
	var tunnel := _cast(o + Vector3(-70, -3, 51), o + Vector3(-86, -12, 51))
	_check(tunnel.is_empty(), "Geroell-Tunnel frei %s" % [tunnel.get("position", "")])
	var door := _cast(BASE_POS + Vector3(0, 3, 10), BASE_POS + Vector3(0, 3, 16))
	_check(door.is_empty(), "Homebase: zweites Tor Richtung Kathedrale")


## Hoehe des ersten Bodens unter (x, z), von oben gesucht. -999 = nichts.
func _ground(p: Vector3) -> float:
	var hit := _cast(Vector3(p.x, 120, p.z), Vector3(p.x, -60, p.z))
	return snappedf(hit.position.y, 0.1) if not hit.is_empty() else -999.0


func _test_creatures() -> void:
	print("Kreaturen")
	var passive := root.get_tree().get_nodes_in_group("passive").filter(func(n: Node) -> bool: return n is Creature)
	var hostile := root.get_tree().get_nodes_in_group("hostile").filter(func(n: Node) -> bool: return n is Creature)
	_check(passive.size() == 11 and hostile.size() == 10, "11 passive + 10 feindliche Kreaturen (%d/%d)" % [passive.size(), hostile.size()])
	var all := passive + hostile
	_check(all.all(func(c: Creature) -> bool: return c.is_in_group("lock_target") and c.is_lockable()),
			"alle anvisier- und angrappelbar (lock_target)")
	var moth := reach.get_children().filter(func(n: Node) -> bool:
			return n is Creature and n.data.id == "schleiermotte")[0] as Creature
	_check(moth.motion_mode == CharacterBody3D.MOTION_MODE_FLOATING and moth.global_position.y > moth.home.y,
			"Schleiermotte steigt auf ihre Flughoehe (%.1f m)" % moth.global_position.y)
	var alpha := reach.get_node("Moorschlund") as AlphaPredator
	_check(alpha.get_tier() == 2 and alpha.element == SpiritData.Element.WATER, "Alpha Moorschlund: Rang 2, Wasser")


# --- Core Loop -------------------------------------------------------------
func _test_core_loop() -> void:
	print("Core Loop: Starter-Gear -> Material -> Schmiede")
	var p := g.progress
	var alpha := reach.get_node("Moorschlund") as AlphaPredator
	var claw := _creature("grabkralle")
	_check(is_equal_approx(g.knife.gear_factor(alpha), GuardianProgress.TIER_PENALTY),
			"Starter-Messer gegen Alpha: nur %.0f %% Schaden" % (g.knife.gear_factor(alpha) * 100.0))
	_check(is_equal_approx(g.knife.gear_factor(claw), 1.0), "Starter-Messer gegen kleines Monster: 100 %")
	var hp0 := alpha.hp
	alpha.armor_integrity = 0.0
	g.knife._deal(alpha, 1.0, Vector3.FORWARD, alpha.global_position)
	_check(hp0 - alpha.hp < g.knife.min_damage, "Treffer am Alpha mit Starter-Gear minimal (%.2f)" % (hp0 - alpha.hp))
	_check(not p.craft("daemmer_klinge"), "Fertigung ohne Material verweigert")
	for i in 3:
		claw.take_hit(9999.0, Vector3.FORWARD, g)
		claw._down_t = 0.0
		claw.hp = claw.data.max_hp
	_check(p.materials.get("kralle", 0) == 6, "3 Grabkrallen -> 6 Krallen (Beute)")
	var ore := reach.get_children().filter(func(n: Node) -> bool: return n is OreDeposit)[0] as OreDeposit
	for i in ore.yield_count:
		ore._hit_cd = 0.0
		ore.take_hit(1.0, Vector3.FORWARD, g)
	_check(p.materials.get("daemmererz", 0) == ore.yield_count and ore.left == 0, "Erz-Ader: 4 Treffer -> 4 Daemmererz, leer")
	p.add_material("daemmererz", 2)
	_check(p.craft("daemmer_klinge") and p.backpack.has("daemmer_klinge") and p.equip("daemmer_klinge"),
			"Daemmererz-Klinge gefertigt und angelegt")
	_check(is_equal_approx(g.knife.gear_factor(alpha), 1.4), "Rang-2-Waffe gegen Alpha: x1.4")
	g.health.reset()
	var full := g.health.hp
	g.receive_hit(20.0, claw)
	p.equip("titan_set")
	var mid := g.health.hp
	g.receive_hit(20.0, claw)
	_check(full - mid == 20.0 and is_equal_approx(mid - g.health.hp, 16.0), "Ruestung daempft Monster-Schaden (Titan 20 %)")
	g.health.reset()
	await _frames(2)


# --- Spirit-Wachstum -------------------------------------------------------
func _test_spirit_growth() -> void:
	print("Spirit-Level + Guardian-Rang")
	var p := g.progress
	var e := SpiritData.Element.LIGHT
	_check(p.spirit_level(e) > 1 or p.spirit_xp(e) > 0, "Essenz aus Kills fuellt Roster-Spirits")
	p.add_spirit_essence(e, 10000)
	_check(p.spirit_level(e) == 5 and p.spirit_level_cap() == 5, "Rang 1: Deckel Level 5 (trotz viel Essenz)")
	_check(p.spirit_xp(e) == p.xp_to_next(5), "am Deckel hoechstens ein Level vorgemerkt")
	p.rank_up()
	_check(p.spirit_level(e) == 6 and p.spirit_xp(e) == 0, "Rang 2: genau EIN Level nach (kein Sprung)")
	_check(p.spirit_power(e) > 1.0, "Level erhoeht Spirit-Schaden (x%.2f)" % p.spirit_power(e))


func _test_shard_and_fusion() -> void:
	print("Split-Fusion")
	var p := g.progress
	var shard := reach.get_node("SpiritShard") as SpiritShard
	var e := shard.element
	_check(not p.can_fuse(e), "ohne Splitter keine Fusion")
	for i in shard.hits_needed:
		shard.take_hit(1.0, Vector3.FORWARD, g)
	await _frames(2)
	_check(p.spirit_shards.has(e) and not is_instance_valid(shard), "Kristall gebrochen -> Splitter befreit")
	p.add_spirit_essence(e, 200)
	var before := p.spirit_power(e)
	_check(p.fuse_spirit(e) and p.spirit_stage(e) == SpiritData.EvolutionStage.ASPIRANT, "Fusion -> ASPIRANT")
	_check(is_equal_approx(p.spirit_power(e), before * GuardianProgress.FUSION_DAMAGE_MULT), "Fusion x1.35 Schaden")
	_check(not p.fuse_spirit(e), "Fusion nur einmal")


# --- Quests ----------------------------------------------------------------
func _test_quest_log() -> void:
	print("QuestLog")
	var ql := g.quest_log
	var p := g.progress
	_check(ql.accept("q_stecher") and not ql.accept("q_stecher"), "Quest annehmen (einmal)")
	ql.register("sumpfstecher", 2)
	_check(ql.count_of("q_stecher") == 2 and not ql.is_ready("q_stecher"), "Fortschritt 2/3")
	ql.register("sumpfstecher", 5)
	_check(ql.is_ready("q_stecher") and ql.count_of("q_stecher") == 3, "abgabebereit (gedeckelt 3/3)")
	var gold := p.gold()
	_check(ql.turn_in("q_stecher") and p.gold() == gold + 120 and ql.done.has("q_stecher"), "Abgabe -> 120 Gold")
	var rank := p.guardian_rank
	ql.accept("q_alpha")
	ql.register("moorschlund", 1)
	ql.turn_in("q_alpha")
	_check(p.guardian_rank == rank + 1, "Alpha-Quest -> Guardian-Rang +1")


func _test_quest_board() -> void:
	print("Quest-Tafel")
	var board := base.get_node("QuestBoard") as QuestBoard
	_check(board.global_basis.z.dot(Vector3.RIGHT) > 0.99, "Tafel blickt in den Raum (+X)")
	g.global_position = board.global_position + board.global_basis.z * 2.0 + Vector3.UP * 1.2
	g.velocity = Vector3.ZERO
	g.reset_physics_interpolation()
	await _frames(6)
	g.quest_log.accept("q_grabkrallen")
	g.quest_log.register("grabkralle", 4)
	var start := g.camera.global_position
	board.open()
	_check(board.phase == QuestBoard.Phase.CAMERA and g.controls_locked, "Oeffnen: Kamerafahrt, Steuerung gesperrt")
	await create_timer(0.75).timeout
	var cam := board._cam.global_position
	_check(cam.distance_to(start) > 0.1 and cam.distance_to(board.view_transform().origin) > 0.1
			and board.phase == QuestBoard.Phase.CAMERA, "nach 0,75 s noch unterwegs")
	await create_timer(0.85).timeout
	_check(board._cam.global_position.distance_to(board.view_transform().origin) < 0.05
			and board.phase == QuestBoard.Phase.DOORS, "nach ~1,5 s vor der Tafel, Tueren oeffnen")
	await create_timer(0.6).timeout
	_check(board.phase == QuestBoard.Phase.SHOWN
			and absf(rad_to_deg(board.doors[0].rotation.y) + QuestBoard.DOOR_OPEN_DEG) < 1.0
			and absf(rad_to_deg(board.doors[1].rotation.y) - QuestBoard.DOOR_OPEN_DEG) < 1.0,
			"nach weiteren 0,5 s Tueren offen")
	await create_timer(0.4).timeout
	_check(board._cards.get_child_count() == QuestLog.QUESTS.size()
			and board._cards.get_children().all(func(c: Control) -> bool: return c.modulate.a > 0.99),
			"Quest-Zettel aufgeploppt (%d)" % board._cards.get_child_count())
	var card := board._cards.get_node("q_grabkrallen")
	var title := card.get_child(0).get_child(0).get_child(1) as Label
	_check(title.get_theme_color("font_color") == QuestBoard.GOLD, "abgabebereite Quest in Gold-Schrift + Haken")
	board.close()
	await create_timer(QuestBoard.RETURN_TIME + 0.15).timeout
	_check(board.phase == QuestBoard.Phase.IDLE and g.camera.current and not g.controls_locked, "Schliessen: zurueck zum Spieler")
	board.open()
	await create_timer(0.4).timeout
	board.close()
	await create_timer(QuestBoard.RETURN_TIME + 0.15).timeout
	_check(board.phase == QuestBoard.Phase.IDLE and g.camera.current and not g.controls_locked
			and absf(board.doors[0].rotation.y) < 0.01, "Abbruch waehrend der Kamerafahrt sauber")


# --- Fadenkreuz + Alpha ----------------------------------------------------
func _test_target_icons() -> void:
	print("Fadenkreuz-Symbole")
	var ore := reach.get_children().filter(func(n: Node) -> bool: return n is OreDeposit)[0] as Node
	var giant_point := world.get_node("Areas/TestArena/TrainingGiant").find_children("*", "LockPoint", true, false)[0] as Node
	_check(TargetIcon.kind_of(_creature("moosgrazer")) == TargetIcon.Kind.PASSIVE, "Pflanzenfresser: Blatt-Symbol")
	_check(TargetIcon.kind_of(_creature("grabkralle")) == TargetIcon.Kind.HOSTILE, "kleines Monster: feindliches Symbol")
	_check(TargetIcon.kind_of(giant_point) == TargetIcon.Kind.HOSTILE, "Lock-Punkt am Riesen: feindlich")
	_check(TargetIcon.kind_of(ore) == TargetIcon.Kind.NONE and TargetIcon.kind_of(null) == TargetIcon.Kind.NONE,
			"Struktur / nichts: kein Symbol")
	var hud := world.get_node("HUD")
	_check(hud.target_icon is TargetIcon, "Symbol haengt am Fadenkreuz")


func _test_alpha_patterns() -> void:
	print("Alpha-Muster")
	var a := reach.get_node("Moorschlund") as AlphaPredator
	var near := a.global_position + Vector3(6, 0, 0)
	_check(a.is_hit("wave", near, true) and not a.is_hit("wave", near + Vector3.UP * 3.0, false),
			"Schockwelle trifft am Boden, Sprung weicht aus")
	var front := a.global_position + a.global_basis.z * AlphaPredator.SLAM_REACH * a.size_scale
	_check(a.is_hit("slam", front, true) and not a.is_hit("slam", a.global_position - a.global_basis.z * 15.0, true),
			"Hieb trifft nur vorne")


# --- Helfer ---------------------------------------------------------------
func _creature(id: String) -> Creature:
	for n in reach.get_children():
		if n is Creature and n.data.id == id:
			return n
	return null


func _cast(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1, [g.get_rid()])
	return g.get_world_3d().direct_space_state.intersect_ray(q)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [FAIL] ") + label)
	if not ok:
		_fails += 1
