extends SceneTree
## Headless-Test Deep Dive 3, Teil 2: Alpha-Predatoren und Spirit-Hauptbosse (BigMonster).
## Ruestungszonen + Armor-Break (reiner Stahl vs. gesockelter Spirit, freigelegte Stellen, Essenz-Bonus),
## Ruf-/Aufglueh-Mechanik (Telegraph mit Aura, Adds, Cooldown, Add-Limit im Raum, Unterbrechung),
## Nahkampf-Schlag, Sieg/Loot und Rueckzug mit Ruhe-Regeneration.
## Laeuft mit dem echten Guardian (world.tscn) auf einer eigenen Flaeche weit abseits der Arena.
## Aufruf: godot --headless --path . --script res://tests/big_monster_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

const P0 := Vector3(3000, 0, 0)

var _fails := 0
var world: Node
var g: GuardianController
var cat: FaunaCatalog
var stage: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	g = world.get_node("Guardian")
	(g.get_node("SpiritEntity") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	cat = FaunaCatalog.load_default()
	await _frames(10)

	await _test_armor_zones()
	await _test_knife_pipeline()
	await _test_call()
	await _test_add_limit()
	await _test_interrupt()
	await _test_slam()
	await _test_retreat_rest()
	await _test_defeat()

	print("BIG MONSTER TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


# --- Ruestungszonen ------------------------------------------------------------------
func _test_armor_zones() -> void:
	print("Ruestungszonen + Armor-Break")
	await _new_stage(Vector3(0, 1, 0))
	var m := _spawn_big(&"aschenhauer", Vector3(0, 0, -80))
	m.set_physics_process(false)
	var kopf := m.find_child("LP_Kopf", true, false) as LockPoint
	var brust := m.find_child("LP_Brust", true, false) as LockPoint
	var knife := g.knife
	var life := SpiritLibrary.get_spirit(SpiritData.Element.LIFE)  # CYCLE schlaegt NATURE (Feuer)
	_check(m.is_point_armored(kopf) and m.is_point_armored(brust) and m.armored_zone_count() == 4,
			"vier gepanzerte Zonen (Kopf, Torso, Arme)")
	knife.weapon_spirit = null
	_check(is_equal_approx(knife.element_multiplier(m, brust), knife.armor_break_multiplier),
			"reiner Stahl auf Ruestung: Armor-Break x%.1f" % knife.armor_break_multiplier)
	knife.weapon_spirit = life
	_check(is_equal_approx(knife.element_multiplier(m, brust), life.weapon_damage_multiplier),
			"gesockelt auf Ruestung: Elementar-Vorteil prallt ab")
	var broken := [""]
	m.zone_broken.connect(func(z: String) -> void: broken[0] = z)
	knife.last_hit = {"point": "Kopf"}
	m.take_hit(100.0, Vector3.FORWARD, g)
	_check(m.hp == m.max_hp and is_equal_approx(m.zone_armor["Kopf"], 50.0), "Kopf-Treffer geht in die Kopf-Zone")
	m.take_hit(100.0, Vector3.FORWARD, g)
	_check(broken[0] == "Kopf" and is_equal_approx(m.hp, m.max_hp - 50.0), "Zone bricht, Rest geht durch")
	_check(is_equal_approx(kopf.damage_mult, BigMonster.EXPOSED_MULT) and not m.is_point_armored(kopf)
			and m.is_point_armored(brust), "Kopf freigelegt (x%.1f), Torso weiter gepanzert" % BigMonster.EXPOSED_MULT)
	var exposed := (m.get_node("Kopf") as MeshInstance3D).material_override as StandardMaterial3D
	_check(exposed.emission_energy_multiplier >= BigMonster.EXPOSED_ENERGY, "freigelegte Stelle glueht in Element-Farbe")
	_check(is_equal_approx(knife.element_multiplier(m, kopf), life.weapon_damage_multiplier * SpiritRosterComponent.ADVANTAGE_MULT),
			"gesockelt auf freigelegter Stelle: Saeulen-Vorteil wirkt")
	g.spirit_roster.recover_essence(SpiritData.Element.LIFE)
	_check(is_equal_approx(knife.element_multiplier(m, kopf),
			life.weapon_damage_multiplier * SpiritRosterComponent.ADVANTAGE_MULT * SpiritRosterComponent.ESSENCE_BONUS),
			"zurueckgewonnene Essenz verstaerkt den Spirit (x%.1f)" % SpiritRosterComponent.ESSENCE_BONUS)
	_check(not g.spirit_roster.recover_essence(SpiritData.Element.LIFE), "Essenz je Spirit nur einmal")
	knife.weapon_spirit = null
	_check(is_equal_approx(knife.element_multiplier(m, kopf), 1.0), "Stahl auf freigelegter Stelle: kein Armor-Break-Bonus mehr")
	var torso_before: float = m.zone_armor["Torso"]
	m.take_hit(30.0, Vector3.FORWARD, world)  # Nicht-Messer-Quelle (z. B. Feld-Spirit)
	_check(is_equal_approx(m.zone_armor["Torso"], torso_before - 30.0), "Spirit-/Fremdtreffer gehen in die Torso-Zone")
	var all_broken := [false]
	m.armor_broken.connect(func() -> void: all_broken[0] = true)
	for z in ["Torso", "ArmL", "ArmR"]:
		var lbl := {"Torso": "Brust", "ArmL": "Schulter L", "ArmR": "Schulter R"}[z] as String
		knife.last_hit = {"point": lbl}
		m.take_hit(500.0, Vector3.FORWARD, g)
	_check(all_broken[0] and m.armored_zone_count() == 0 and not m.is_armored(), "alle Zonen gebrochen -> armor_broken")
	knife.last_hit = {}


## Echter Messer-Treffer (_deal) traegt den Punkt bis zur Zone durch.
func _test_knife_pipeline() -> void:
	print("Messer-Treffer punktgenau")
	await _new_stage(Vector3(0, 1, 0))
	var m := _spawn_big(&"aschenhauer", Vector3(0, 0, -80))
	m.set_physics_process(false)
	var brust := m.find_child("LP_Brust", true, false) as LockPoint
	g.knife.weapon_spirit = null
	var torso_before: float = m.zone_armor["Torso"]
	var dmg: float = g.knife._deal(m, 1.0, Vector3.FORWARD, brust.global_position, brust)
	var info: Dictionary = g.knife.last_hit
	_check(info.armor_hit and is_equal_approx(info.element_mult, g.knife.armor_break_multiplier),
			"Stahl-Treffer auf die Brust: Armor-Break aktiv")
	_check(is_equal_approx(m.zone_armor["Torso"], torso_before - dmg) and m.hp == m.max_hp,
			"Schaden landet in der Torso-Ruestung (%.0f)" % dmg)


# --- Ruf / Aufgluehen ---------------------------------------------------------------------
func _test_call() -> void:
	print("Ruf-Mechanik (Alpha, Schrei)")
	await _new_stage(Vector3(0, 1, 0))
	var m := _spawn_big(&"aschenhauer", Vector3(0, 0, -25))
	var started := [-1]
	var called := [-1]
	m.call_started.connect(func(s: CreatureData.CallStyle) -> void: started[0] = s)
	m.reinforcements_called.connect(func(n: int) -> void: called[0] = n)
	var base_glow := m.aura_energy()
	await _wait_until(func() -> bool: return started[0] != -1, 400)
	_check(m.is_fighting() and started[0] == CreatureData.CallStyle.ROAR, "ruft im Kampf (Schrei)")
	_check(m._label.text.contains("RUFT"), "Telegraph im Label: %s" % m._label.text.get_slice("\n", 2))
	await _frames(int(m.data.call_channel_time * 30))
	_check(m.is_calling() and m.aura_energy() > base_glow + 1.0 and m._aura.light_energy > 0.0,
			"Element-Aura blueht auf (%.1f -> %.1f)" % [base_glow, m.aura_energy()])
	await _wait_until(func() -> bool: return called[0] != -1, 120)
	_check(called[0] == m.data.adds_per_call, "%d Adds gerufen" % called[0])
	var adds := m.adds.filter(func(c: Creature) -> bool: return is_instance_valid(c))
	_check(adds.size() == m.data.adds_per_call and adds.all(func(c: Creature) -> bool:
			return c.data.id == m.data.add_species and c.state == Creature.State.ENGAGE), "Adds der Rudel-Art greifen sofort ein")
	_check(not m.can_call() and m._call_cd > m.data.call_cooldown - 0.5, "danach Cooldown (%.0f s)" % m.data.call_cooldown)
	_check(is_equal_approx(m._aura.light_energy, 0.0), "Aura erlischt nach dem Ruf")
	var cd: float = m._call_cd
	await _frames(60)
	_check(m._call_cd < cd - 0.5, "Cooldown laeuft ab")


func _test_add_limit() -> void:
	print("Add-Limit im Raum")
	await _new_stage(Vector3(0, 1, 0))
	var m := _spawn_big(&"aschenhauer", Vector3(0, 0, -25))
	m.set_physics_process(false)
	var pack := cat.get_creature(&"felskraller")
	for i in m.data.max_adds_in_room - 1:
		_spawn_creature(pack, Vector3(-40 + i * 3.0, 0, -40))
	await _frames(2)
	_check(m.room_space() == 1, "Raum fast voll: noch 1 Platz")
	m.start_call()
	m.set("_channel_t", 0.0)
	m._tick_call(0.016)
	_check(m.adds.size() == 1, "Ruf bringt nur so viele Adds, wie Platz ist")
	m.set("_call_cd", 0.0)
	m.set("_fight_t", 10.0)
	_check(m.room_space() == 0 and not m.can_call(), "Raum voll -> kein Ruf trotz freiem Cooldown")
	for c in stage.find_children("*", "Creature", true, false):
		(c as Creature).take_hit(999.0, Vector3.FORWARD, g)
	await _frames(2)
	_check(m.can_call(), "Adds abgeraeumt -> wieder rufbereit")


func _test_interrupt() -> void:
	print("Unterbrechen (Boss, Meditation)")
	await _new_stage(Vector3(0, 1, 0))
	var m := _spawn_big(&"gezeitenmutter", Vector3(0, 0, -30))
	m.set("_hunt_cd", 999.0)
	m.start_fight(g)
	var interrupted := [false]
	var called := [false]
	m.call_interrupted.connect(func() -> void: interrupted[0] = true)
	m.reinforcements_called.connect(func(_n: int) -> void: called[0] = true)
	m.start_call()
	await _frames(5)
	_check(m._label.text.contains("sammelt sich"), "Meditation als Telegraph (In-sich-Gehen)")
	var threshold := m.max_hp * BigMonster.INTERRUPT_FRACTION
	m.take_hit(threshold * 0.4, Vector3.FORWARD, world)
	_check(m.is_calling() and not interrupted[0], "kleiner Treffer bricht nicht ab")
	m.take_hit(threshold * 0.7, Vector3.FORWARD, world)
	_check(interrupted[0] and not m.is_calling(), "genug Schaden im Telegraph -> Ruf abgebrochen")
	_check(is_equal_approx(m._call_cd, m.data.call_cooldown * BigMonster.INTERRUPT_COOLDOWN_MULT),
			"verkuerzter Cooldown nach Abbruch (%.1f statt %.0f s)" % [m._call_cd, m.data.call_cooldown])
	await _frames(int(m.data.call_channel_time * 60) + 10)
	_check(not called[0] and m.adds.is_empty(), "keine Adds nach Abbruch")
	_check(m._aura.light_energy == 0.0, "Aura erlischt beim Abbruch")
	# Zonen-Bruch im Telegraph unterbricht ebenfalls.
	interrupted[0] = false
	m.start_call()
	g.knife.last_hit = {"point": "Knie L"}
	m.take_hit(m.zone_armor["BeinL"] + 1.0, Vector3.FORWARD, g)
	_check(interrupted[0], "Ruestungszone bricht im Telegraph -> Ruf abgebrochen")
	g.knife.last_hit = {}


# --- Nahkampf ----------------------------------------------------------------------------
func _test_slam() -> void:
	print("Nahkampf-Schlag")
	await _new_stage(Vector3(0, 1, 0))
	var m := _spawn_big(&"aschenhauer", Vector3(0, 0, -4))
	m.set("_call_cd", 999.0)
	g.health.reset()
	var telegraph := await _wait_until(func() -> bool: return m.state == BigMonster.State.SLAM, 120)
	_check(telegraph and m._label.text.contains("HOLT AUS"), "holt sichtbar aus (Telegraph)")
	var arm := m.get_node("ArmL") as Node3D
	var shape := m.get_node("Shape_ArmL") as Node3D
	var shape_pos := shape.position
	var raised := await _wait_until(func() -> bool: return arm.position.y > shape.position.y + 2.0, 60)
	_check(raised and shape.position == shape_pos, "Arme gehen ueber den Kopf, Hitbox bleibt stehen")
	var hit := await _wait_until(func() -> bool: return g.health.hp < g.health.max_hp, 120)
	_check(hit, "Schlag trifft den Guardian in Reichweite")
	g.health.hp = 1.0
	m.set("_slam_cd", 0.0)
	var died := await _wait_until(func() -> bool: return g.is_dead(), 120)
	_check(died and g.health.hp <= 0.0, "Schlag bei 1 HP toetet den Guardian")
	await g.respawned
	_check(not g.is_dead() and g.health.hp == g.health.max_hp, "Wiedereinstieg mit vollem Leben")


# --- Rueckzug -------------------------------------------------------------------------------
func _test_retreat_rest() -> void:
	print("Rueckzug + Ruhe (ohne Weltkarte)")
	await _new_stage(Vector3(0, 1, 0))
	var m := _spawn_big(&"aschenhauer", Vector3(0, 0, -20))
	m.set("_call_cd", 999.0)
	m.start_fight(g)
	var retreating := [false]
	m.retreat_started.connect(func() -> void: retreating[0] = true)
	var d0 := m.global_position.distance_to(g.global_position)
	m.hp = m.max_hp * (BigMonster.RETREAT_RATIO + 0.01)
	m.take_hit(m.max_hp * 0.02 + m.zone_armor["Torso"], Vector3.FORWARD, world)
	await _frames(5)
	_check(retreating[0] and m.state == BigMonster.State.RETREAT, "stark angeschlagen -> Rueckzug")
	_check(m._label.text.contains("zurueck"), "Rueckzug im Label sichtbar")
	await _wait_until(func() -> bool: return m.state == BigMonster.State.REST, 900)
	_check(m.state == BigMonster.State.REST and m.global_position.distance_to(g.global_position) > d0 + 30.0,
			"erreicht den Rueckzugsort und ruht (%.0f m entfernt)" % m.global_position.distance_to(g.global_position))
	_check(not m.is_active() and not m.is_fighting(), "ruhend: keine Bedrohung fuer Rudel/Fauna")
	m.hp = m.max_hp * (BigMonster.REST_HEAL_TO - 0.02)
	await _frames(120)
	_check(is_equal_approx(m.hp_ratio(), BigMonster.REST_HEAL_TO) and not m._has_retreated,
			"regeneriert bis %d %% (nicht voll), danach wieder rueckzugsbereit" % int(BigMonster.REST_HEAL_TO * 100))
	_place(m.global_position + Vector3(0, 1, BigMonster.WAKE_RADIUS * 0.5))
	await _frames(3)
	_check(m.is_fighting(), "Annaeherung weckt das Monster")


func _test_defeat() -> void:
	print("Sieg + Loot")
	await _new_stage(Vector3(0, 1, 0))
	var m := _spawn_big(&"aschenhauer", Vector3(0, 0, -60))
	m.set_physics_process(false)
	var defeated := [false]
	m.defeated.connect(func() -> void: defeated[0] = true)
	m.take_hit(m.max_hp + m.max_armor, Vector3.FORWARD, world)
	await _frames(2)
	var loot := stage.find_children("*", "LootPickup", true, false).map(func(p: LootPickup) -> String: return p.item)
	_check(defeated[0] and not m.is_alive() and not m.is_lockable() and m.collision_layer == 0, "besiegt: weg aus Kampf und Kollision")
	_check(loot.has("alpha_fell") and loot.has("alpha_horn") and loot.has("alpha_kern"), "Alpha-Loot liegt bereit: %s" % [loot])


# --- Hilfen ------------------------------------------------------------------------------------
func _new_stage(guardian_at: Vector3) -> void:
	if stage != null:
		stage.queue_free()
		await _frames(2)
	stage = Node3D.new()
	stage.name = "MonsterStage"
	world.add_child(stage)
	stage.global_position = P0
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(400, 1, 400)
	cs.shape = shape
	body.add_child(cs)
	stage.add_child(body)
	body.position = Vector3(0, -0.5, 0)
	_place(P0 + guardian_at)
	g.health.reset()
	await _frames(3)


func _spawn_big(id: StringName, pos: Vector3) -> BigMonster:
	var m := BigMonster.create(cat.get_creature(id))
	m.position = pos
	stage.add_child(m)
	return m


func _spawn_creature(d: CreatureData, pos: Vector3) -> Creature:
	var c := Creature.create(d)
	c.position = pos + Vector3.UP * 0.5
	stage.add_child(c)
	return c


func _place(pos: Vector3) -> void:
	g.global_position = pos
	g.velocity = Vector3.ZERO
	g.reset_physics_interpolation()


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
