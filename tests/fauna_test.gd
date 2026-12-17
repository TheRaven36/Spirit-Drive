extends SceneTree
## Headless-Test Deep Dive 3, Teil 1: Fauna-Katalog, neutrale Tiere (Material, Dung, Flucht) und die
## Rudel-Profile der kleinen Monster (Bedraengen, Fernkampf mit Momentum-Stoerung, Wandklammern,
## defensives Eingreifen, Rudel-Alarm) sowie die Alpha-Jagd auf neutrale Tiere.
## Isolierte Test-Welt (Boden, Wand, fliegender Guardian-Stub) -> unabhaengig von der Arena.
## Aufruf: godot --headless --path . --script res://tests/fauna_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

const K := CreatureData.Kind
const B := CreatureData.Behavior
const WILD_REGIONS := [1, 2, 3, 4, 5, 6]
## Stub: fliegt mit seiner velocity (kein Boden-Kontakt -> zaehlt als "in der Luft/am Seil").
const STUB_SRC := "extends CharacterBody3D\nvar health: HealthComponent\nvar fly := false\n" \
		+ "func _physics_process(d: float) -> void:\n\tif fly:\n\t\tglobal_position += velocity * d\n"

var _fails := 0
var cat: FaunaCatalog
var stage: Node3D
var guardian: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	cat = FaunaCatalog.load_default()
	_test_catalog()
	_test_rig()
	await _test_neutral_drops()
	await _test_neutral_flee()
	await _test_harass()
	await _test_ranged()
	await _test_wall_cling()
	await _test_defensive()
	await _test_pack_alert()
	await _test_alpha_hunt()
	print("FAUNA TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


# --- Katalog ----------------------------------------------------------------------
func _test_catalog() -> void:
	print("Katalog")
	var neutrals := cat.of_kind(K.NEUTRAL)
	_check(neutrals.size() >= 2 and neutrals.all(func(c: CreatureData) -> bool:
			return c.loot.has("dung") or c.drop_item == "dung"), "neutrale Fauna liefert Garten-/Dung-Material")
	_check(neutrals.all(func(c: CreatureData) -> bool: return c.behavior == B.NONE and c.attack_damage == 0.0),
			"neutrale Tiere: kein Rudel-Profil, kein Angriff")
	var packs := cat.of_kind(K.PACK)
	var elements := {}
	var behaviors := {}
	for p in packs:
		elements[p.element] = true
		behaviors[p.behavior] = true
	_check(packs.size() == 9 and elements.size() == 9, "9 spirit-gepraegte Rudel, je Spirit eines")
	_check(packs.all(func(p: CreatureData) -> bool: return p.behavior != B.NONE),
			"jedes Rudel hat genau ein Verhaltensprofil")
	_check(behaviors.has(B.RANGED) and behaviors.has(B.WALL_CLING) and behaviors.has(B.DEFENSIVE),
			"alle drei Profile vertreten (Fernkampf, Wandklammern, defensiv)")
	var covered := WILD_REGIONS.all(func(r: int) -> bool:
			return not cat.in_region(K.NEUTRAL, r).is_empty() and not cat.in_region(K.PACK, r).is_empty())
	_check(covered, "jede Wildnis-Region hat neutrale Tiere und mindestens ein Rudel")
	var alphas := cat.of_kind(K.ALPHA)
	_check(alphas.size() >= 3 and alphas.all(func(a: CreatureData) -> bool:
			return a.loot.has("alpha_kern") and not a.armor_zones.is_empty() and cat.get_creature(a.add_species) != null),
			"Alphas: Material-Loot, Ruestungszonen, rufbare Rudel-Art")
	var items_known := cat.creatures.all(func(c: CreatureData) -> bool:
			return Array(c.loot).all(func(i: String) -> bool: return GuardianProgress.ITEMS.has(i)))
	_check(items_known, "aller Loot ist ein bekannter Gegenstand (Rucksack/Truhe)")


# --- Animation ------------------------------------------------------------------------
func _test_rig() -> void:
	print("Animation: Gang, Stand, Telegraph, Biss")
	var rig := CreatureRig.create("pack", StandardMaterial3D.new(), 1.0)
	for i in 10:
		rig.animate(0.05, Vector3(3, 0, 0), CreatureRig.Mode.WALK, false)
	var legs := rig._legs
	_check(legs.size() == 4 and absf(legs[0].rotation.x) > 0.1, "Beine schwingen im Gang")
	_check(is_equal_approx(legs[0].rotation.x, legs[3].rotation.x) and is_equal_approx(legs[0].rotation.x, -legs[1].rotation.x),
			"diagonale Beinpaare gegengleich")
	for i in 10:
		rig.animate(0.05, Vector3.ZERO, CreatureRig.Mode.WALK, true)
	_check(legs[0].rotation.x == 0.0 and rig._head.rotation.x < -CreatureRig.REAR * 0.8, "Telegraph im Stand: Kopf hoch gereckt")
	rig.bite()
	for i in 3:
		rig.animate(0.05, Vector3.ZERO, CreatureRig.Mode.WALK, false)
	_check(rig._head.rotation.x > 0.0, "Biss: Kopf stoesst vor")
	rig.free()


# --- Neutral --------------------------------------------------------------------------
func _test_neutral_drops() -> void:
	print("Neutrale Fauna: Dung + Material")
	await _new_stage()
	var d := (cat.get_creature(&"dungkaefer").duplicate() as CreatureData)
	d.drop_interval = 0.2
	var bug := _spawn(d, Vector3.ZERO)
	await _frames(60)
	_check(_pickups("dung") == Creature.MAX_DROPS, "hinterlaesst Dung, hoechstens %d Haufen" % Creature.MAX_DROPS)
	var died := [false]
	bug.died.connect(func(_c: Creature, _k: Node) -> void: died[0] = true)
	bug.take_hit(999.0, Vector3.FORWARD, guardian)
	await _frames(2)
	_check(died[0] and not is_instance_valid(bug), "erlegt -> died + entfernt")
	_check(_pickups("chitin") == 1 and _pickups("dung") == Creature.MAX_DROPS + 1, "Beute: Chitin + Dung")
	await _test_loot_falls()


## Beute aus der Luft (Flieger) faellt auf den Boden und bleibt liegen.
func _test_loot_falls() -> void:
	var p := LootPickup.drop(stage, "feder", Vector3(3, 12, 3))
	await _frames(150)
	_check(not p.falling and absf(p.global_position.y - LootPickup.HEIGHT) < 0.05,
			"Beute faellt auf den Boden (y %.2f)" % p.global_position.y)


func _test_neutral_flee() -> void:
	print("Neutrale Fauna flieht vor Rudeln")
	await _new_stage()
	var grazer := _spawn(cat.get_creature(&"moosgrasser"), Vector3.ZERO)
	var pack := _spawn(cat.get_creature(&"waagwaechter"), Vector3(4, 0, 0))
	await _frames(40)
	_check(grazer.state == Creature.State.FLEE, "erkennt das Rudel-Tier als Bedrohung")
	_check(_dist(grazer, pack) > 6.0, "laeuft davon (%.1f m)" % _dist(grazer, pack))


func _test_harass() -> void:
	print("Rudel bedraengt neutrale Tiere (ohne Jagd)")
	await _new_stage()
	var grazer := _spawn(cat.get_creature(&"moosgrasser"), Vector3(14, 0, 0))
	var pack := _spawn(cat.get_creature(&"felskraller"), Vector3.ZERO)
	await _frames(20)
	_check(pack.state == Creature.State.HARASS, "geht auf das neutrale Tier zu")
	var legs: Array[MeshInstance3D] = (pack.get_node("Body") as CreatureRig)._legs
	_check(await _wait_until(func() -> bool: return absf(legs[0].rotation.x) > 0.1, 30), "Beine laufen im Gang mit")
	var fled := await _wait_until(func() -> bool: return grazer.state == Creature.State.FLEE, 180)
	await _frames(60)
	_check(grazer.is_alive() and grazer.hp == grazer.max_hp, "kein Schaden – das Reissen bleibt den Alphas")
	_check(fled, "das neutrale Tier wird verscheucht")


# --- Fernkampf ------------------------------------------------------------------------
func _test_ranged() -> void:
	print("Fernkampf-Rudel: Abstand, Telegraph, Momentum-Stoerung")
	await _new_stage()
	var shooter := _spawn(cat.get_creature(&"funkenspeier"), Vector3.ZERO)
	guardian.global_position = Vector3(4, 1, 0)
	await _frames(90)
	_check(shooter.state == Creature.State.ENGAGE, "Guardian in Sicht -> Kampf")
	_check(_dist(shooter, guardian) >= Creature.RANGED_BAND.x * 0.8, "haelt Abstand (%.1f m)" % _dist(shooter, guardian))
	# Schwingender Guardian in der Luft, quer zur Schusslinie.
	guardian.global_position = shooter.global_position + Vector3(0, 6, 15)
	guardian.velocity = Vector3(14, 0, 0)
	guardian.set("fly", true)
	var shots := [0]
	shooter.shot_fired.connect(func(_t: Node3D) -> void: shots[0] += 1)
	var hp_before := _hc().hp
	var hit := await _wait_until(func() -> bool: return _hc().hp < hp_before, 360)
	guardian.set("fly", false)
	_check(shots[0] >= 1, "schiesst (mit Telegraph-Aufleuchten vorher)")
	_check(hit, "trifft den schwingenden Guardian (Vorhalt)")
	_check(hp_before - _hc().hp <= shooter.data.attack_damage + 0.01, "nur geringer Schaden (%.1f)" % (hp_before - _hc().hp))
	_check(guardian.velocity.length() < 14.0 * Creature.MOMENTUM_KEEP + 0.01,
			"Treffer nimmt Momentum (%.1f -> %.1f m/s)" % [14.0, guardian.velocity.length()])
	_hc().hp = 1.0
	Creature.disrupt_momentum(guardian, 5.0)
	_check(_hc().is_dead(), "Treffer bei 1 HP toetet (kein 1-HP-Halt)")
	_hc().reset()


# --- Wandklammern -----------------------------------------------------------------------
func _test_wall_cling() -> void:
	print("Wandklammern vor anrueckendem Gross-Monster")
	await _new_stage()
	guardian.global_position = Vector3(0, 1, 200)
	var climber := _spawn(cat.get_creature(&"felskraller"), Vector3.ZERO)
	var alpha := _spawn_big(cat.get_creature(&"grathorn"), Vector3(-15, 0, 0))
	alpha.set("_hunt_cd", 999.0)
	var clung := await _wait_until(func() -> bool:
			return climber.is_clinging() and climber.global_position.y >= Creature.CLING_HEIGHT * 0.8, 300)
	_check(climber.state == Creature.State.CLING, "sucht Schutz an der Wand")
	_check(clung and absf(climber.global_position.x - 10.0) < 2.0, "klettert die Wand hoch (y = %.1f)" % climber.global_position.y)
	guardian.global_position = Vector3(-15, 1, 25)
	alpha.start_fight(guardian)
	await _frames(10)
	_check(not climber.is_clinging() and climber.state == Creature.State.ENGAGE,
			"Monster kaempft -> springt ab und greift gezielt ein")


# --- Defensiv ---------------------------------------------------------------------------
func _test_defensive() -> void:
	print("Defensives Rudel haelt Stellung")
	await _new_stage()
	var alpha := _spawn_big(cat.get_creature(&"moorschlinger"), Vector3(0, 0, -20))
	alpha.set("_hunt_cd", 999.0)
	var guards: Array[Creature] = []
	for i in 3:
		guards.append(_spawn(cat.get_creature(&"strudelmolch"), Vector3(i * 2.0 - 2.0, 0, 0)))
	# In Sicht der Waechter (< AGGRO_RADIUS), ausserhalb der Stellung und des Alpha-Aggro-Radius.
	guardian.global_position = Vector3(0, 1, 19)
	await _frames(90)
	_check(guards.all(func(c: Creature) -> bool: return c.state == Creature.State.HOLD),
			"Guardian in Sicht, aber ausserhalb der Stellung -> warten")
	alpha.start_fight(guardian)
	await _frames(10)
	_check(guards.all(func(c: Creature) -> bool: return c.state == Creature.State.ENGAGE),
			"Gross-Monster greift an -> Rudel mischt mit")
	await _new_stage()
	var lone := _spawn(cat.get_creature(&"dornhuepfer"), Vector3.ZERO)
	guardian.global_position = Vector3(0, 1, 15)
	await _frames(30)
	_check(lone.state == Creature.State.HOLD, "ohne Monster: haelt den Heimpunkt")
	guardian.global_position = Vector3(0, 1, 5)
	await _frames(10)
	_check(lone.state == Creature.State.ENGAGE, "Guardian betritt die Stellung -> Angriff")


func _test_pack_alert() -> void:
	print("Rudel-Alarm")
	await _new_stage()
	guardian.global_position = Vector3(0, 1, 30)
	var pack: Array[Creature] = []
	for i in 3:
		pack.append(_spawn(cat.get_creature(&"waagwaechter"), Vector3(i * 2.0, 0, 0), "Pack"))
	await _frames(10)
	pack[0].take_hit(5.0, Vector3.FORWARD, guardian)
	await _frames(2)
	_check(pack.all(func(c: Creature) -> bool: return c.state == Creature.State.ENGAGE),
			"Treffer an einem Tier alarmiert das ganze Rudel")
	var hp_before := _hc().hp
	guardian.global_position = pack[0].global_position + Vector3(0, 0.5, 1.0)
	await _wait_until(func() -> bool: return _hc().hp < hp_before, 120)
	_check(_hc().hp < hp_before, "Nahkampf trifft den Guardian")


# --- Alpha-Jagd ---------------------------------------------------------------------------
func _test_alpha_hunt() -> void:
	print("Alpha jagt neutrale Tiere")
	await _new_stage()
	guardian.global_position = Vector3(0, 1, 300)
	var grazer := _spawn(cat.get_creature(&"moosgrasser"), Vector3(20, 0, 0))
	var alpha := _spawn_big(cat.get_creature(&"aschenhauer"), Vector3(-10, 0, 0))
	alpha.set("_hunt_cd", 0.0)
	var killed := [false]
	alpha.prey_killed.connect(func(_p: Creature) -> void: killed[0] = true)
	await _wait_until(func() -> bool: return killed[0], 600)
	await _frames(2)
	_check(killed[0] and not is_instance_valid(grazer), "reisst das neutrale Tier")
	_check(_pickups("fell") == 0, "keine Beute fuer den Spieler (vom Alpha gerissen)")
	_check(alpha.state == BigMonster.State.IDLE, "danach wieder ruhig (naechste Jagd nach Cooldown)")


# --- Hilfen --------------------------------------------------------------------------------
## Frische Test-Welt: Boden 200 x 200, eine Wand bei x = +10, Guardian-Stub.
func _new_stage() -> void:
	if stage != null:
		stage.queue_free()
		await _frames(2)
	stage = Node3D.new()
	root.add_child(stage)
	_box(Vector3(0, -0.5, 0), Vector3(400, 1, 400))
	_box(Vector3(10.5, 6, 0), Vector3(1, 12, 30))
	var scr := GDScript.new()
	scr.source_code = STUB_SRC
	scr.reload()
	guardian = CharacterBody3D.new()
	guardian.set_script(scr)
	guardian.add_to_group("guardian")
	var hc := HealthComponent.new()
	guardian.add_child(hc)
	guardian.set("health", hc)
	stage.add_child(guardian)
	guardian.global_position = Vector3(0, 1, 150)
	await _frames(2)


func _box(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	stage.add_child(body)
	body.global_position = pos


func _spawn(d: CreatureData, pos: Vector3, group := "") -> Creature:
	var parent: Node3D = stage
	if group != "":
		parent = stage.get_node_or_null(group) as Node3D
		if parent == null:
			parent = Node3D.new()
			parent.name = group
			stage.add_child(parent)
	var c := Creature.create(d)
	c.position = pos + Vector3.UP * 0.5
	parent.add_child(c)
	return c


func _spawn_big(d: CreatureData, pos: Vector3) -> BigMonster:
	var m := BigMonster.create(d)
	m.position = pos
	stage.add_child(m)
	return m


func _pickups(item: String) -> int:
	var n := 0
	for p in stage.find_children("*", "LootPickup", true, false):
		if (p as LootPickup).item == item:
			n += 1
	return n


func _hc() -> HealthComponent:
	return guardian.get("health")


func _dist(a: Node3D, b: Node3D) -> float:
	return Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()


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
