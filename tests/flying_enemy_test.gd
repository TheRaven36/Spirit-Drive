extends SceneTree
## Headless-Test Deep Dive 5, Teil 2: Fliegende Gegner (Luft-Adds) im Oekosystem.
## Katalog + Verbreitung in offenen/vertikalen Sektoren, Schweben in Flughoehe, Luft-Positionierung
## ueber dem Guardian, Luft-Fernangriff mit Momentum-Stoerung, Sturzflug (Treffer, Ausweichen ->
## Absturz, Konter im Sturz) und Reaktion als riskantes Grapple-Ziel.
## Isolierte Test-Welt (Boden + Guardian-Stub) -> unabhaengig von der Arena.
## Aufruf: godot --headless --path . --script res://tests/flying_enemy_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

const K := CreatureData.Kind
const B := CreatureData.Behavior
## Stub: fliegt mit seiner velocity (kein Boden-Kontakt -> "in der Luft/am Seil"), traegt Haken wie der Guardian.
const STUB_SRC := "extends CharacterBody3D\nvar health: HealthComponent\nvar fly := false\nvar hooks: Array = []\n" \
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
	_test_world_spread()
	_test_rig()
	await _test_hover()
	await _test_air_ranged()
	await _test_dive_hit()
	await _test_dive_dodge()
	await _test_dive_counter()
	await _test_grapple_target()
	print("FLYING ENEMY TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


# --- Daten --------------------------------------------------------------------------------
func _test_catalog() -> void:
	print("Katalog: Luft-Adds")
	var flyers := cat.of_kind(K.FLYER)
	var regions := {}
	for f in flyers:
		for r in f.regions:
			regions[r] = true
	_check(flyers.size() >= 3, "%d fliegende Arten" % flyers.size())
	_check(flyers.any(func(f: CreatureData) -> bool: return f.behavior == B.DIVE)
			and flyers.any(func(f: CreatureData) -> bool: return f.behavior == B.AIR_RANGED),
			"Sturzflieger und Luft-Schuetzen vertreten")
	_check(flyers.all(func(f: CreatureData) -> bool: return f.behavior in [B.DIVE, B.AIR_RANGED]),
			"jeder Flieger hat ein Luft-Profil")
	_check(regions.size() >= 4, "in %d Regionen verbreitet (nicht nur Bodentiere)" % regions.size())
	_check(cat.of_kind(K.PACK).size() == 9, "die 9 Boden-Rudel bleiben unveraendert")


func _test_world_spread() -> void:
	print("Verbreitung auf der Kathedralen-Karte")
	var map := load("res://data/world/cathedral_world.tres") as WorldMapData
	var air := map.sectors.filter(func(s: WorldSectorData) -> bool:
			return Ecosystem.has_airspace(s) and s.region != WorldSectorData.Region.HEADQUARTERS)
	_check(air.size() >= 5, "%d offene/vertikale Wildnis-Zonen mit Luftraum" % air.size())
	_check(air.all(func(s: WorldSectorData) -> bool: return not cat.in_region(K.FLYER, s.region).is_empty()),
			"jeder davon hat eine Flieger-Art seiner Region")
	var kinds := {}
	for s: WorldSectorData in air:
		for f in cat.in_region(K.FLYER, s.region):
			kinds[f.behavior] = true
	_check(kinds.size() == 2, "Sturzflug- und Fernkampf-Sektoren gemischt")


# --- Verhalten ----------------------------------------------------------------------------
func _test_rig() -> void:
	print("Animation: Fluegelschlag, Telegraph, Sturz, Absturz")
	var rig := CreatureRig.create("flyer", StandardMaterial3D.new(), 1.0)
	var wings := rig._wings
	var lifts: Array[float] = []
	for i in 20:
		rig.animate(0.03, Vector3(4, 0, 0), CreatureRig.Mode.FLY, false)
		lifts.append(wings[0].rotation.z)
	_check(lifts.max() - lifts.min() > 0.6 and is_equal_approx(wings[0].rotation.z, -wings[1].rotation.z),
			"Fluegel schlagen spiegelgleich (%.2f rad Hub)" % (lifts.max() - lifts.min()))
	for i in 20:
		rig.animate(0.03, Vector3(4, 0, 0), CreatureRig.Mode.FLY, true)
	_check(wings[0].rotation.z > CreatureRig.WING_RAISE * 0.9, "Telegraph: Fluegel hoch gespannt")
	for i in 20:
		rig.animate(0.03, Vector3(2, -20, 0), CreatureRig.Mode.DIVE, false)
	_check(wings[0].rotation.y > CreatureRig.WING_FOLD.y * 0.9 and rig.rotation.x > 0.8, "Sturzflug: Fluegel angelegt, Nase runter")
	for i in 30:
		rig.animate(0.03, Vector3.ZERO, CreatureRig.Mode.DOWN, false)
	_check(rig.rotation.z > CreatureRig.DOWN_ROLL * 0.9 and wings[0].rotation.z < 0.0, "betaeubt: auf der Seite, Fluegel haengen")
	rig.free()


func _test_hover() -> void:
	print("Schweben in Flughoehe")
	await _new_stage()
	var f := _spawn(&"nebelschwinge", Vector3(0, Creature.FLY_HEIGHT, 0))
	var start := f.global_position
	await _frames(180)
	_check(absf(f.global_position.y - Creature.FLY_HEIGHT) < 1.5, "faellt nicht (y = %.1f)" % f.global_position.y)
	_check(f.state == Creature.State.IDLE and f.global_position.distance_to(start) > 0.5, "kreist frei um den Heimpunkt")


func _test_air_ranged() -> void:
	print("Luft-Schuetze: Position ueber dem Guardian + Stoer-Schuss")
	await _new_stage()
	guardian.global_position = Vector3(0, 1, 0)
	var f := _spawn(&"nebelschwinge", Vector3(16, Creature.FLY_HEIGHT, 0))
	f.set("_shot_t", 99.0)  # erst Position pruefen
	await _frames(240)
	var above := f.global_position.y - guardian.global_position.y
	var flat := _flat_dist(f, guardian)
	_check(f.state == Creature.State.ENGAGE, "greift den Guardian an")
	_check(absf(above - Creature.AIR_HEIGHT) < 3.0, "haelt Hoehe ueber dem Guardian (%.1f m)" % above)
	_check(flat >= Creature.RANGED_BAND.x * 0.8 and flat <= Creature.RANGED_BAND.y * 1.2, "haelt Abstand (%.1f m)" % flat)
	guardian.global_position = Vector3(0, 6, 0)
	guardian.velocity = Vector3(0, 0, 12)
	guardian.set("fly", true)
	f.set("_shot_t", 0.0)
	var shots := [0]
	f.shot_fired.connect(func(_t: Node3D) -> void: shots[0] += 1)
	var hp_before := _hc().hp
	var hit := await _wait_until(func() -> bool: return _hc().hp < hp_before, 240)
	guardian.set("fly", false)
	_check(shots[0] >= 1 and hit, "schiesst aus der Luft und trifft den schwingenden Guardian")
	_check(guardian.velocity.length() < 12.0 * Creature.MOMENTUM_KEEP + 0.01, "Treffer stoert das Momentum")


func _test_dive_hit() -> void:
	print("Sturzflug-Treffer")
	await _new_stage()
	guardian.global_position = Vector3(0, 1, 0)
	var f := _spawn(&"aschenfalke", Vector3(8, Creature.FLY_HEIGHT, 0))
	var peak := [0.0]
	var dives := [0]
	f.dive_started.connect(func(_t: Node3D) -> void:
		dives[0] += 1
		peak[0] = f.global_position.y - guardian.global_position.y)
	var hp_before := _hc().hp
	var hit := await _wait_until(func() -> bool: return _hc().hp < hp_before, 600)
	_check(dives[0] >= 1 and peak[0] >= Creature.DIVE_HEIGHT * 0.6, "stuerzt aus der Hoehe (%.1f m ueber dem Ziel)" % peak[0])
	_check(hit and hp_before - _hc().hp <= f.data.attack_damage + 0.01, "Treffer: %.1f Schaden" % (hp_before - _hc().hp))
	await _frames(90)
	_check(f.state == Creature.State.ENGAGE and f.global_position.y > guardian.global_position.y + 4.0,
			"steigt danach wieder auf (y = %.1f)" % f.global_position.y)


func _test_dive_dodge() -> void:
	print("Ausweichen -> Absturz + Betaeubung")
	await _new_stage()
	guardian.global_position = Vector3(0, 1, 0)
	var f := _spawn(&"grathabicht", Vector3(8, Creature.FLY_HEIGHT, 0))
	f.dive_started.connect(func(_t: Node3D) -> void: guardian.global_position += Vector3(0, 0, 25))
	var hp_before := _hc().hp
	var crashed := await _wait_until(func() -> bool: return f.is_stunned(), 600)
	_check(crashed and _hc().hp == hp_before, "Bahn steht fest: ausgewichen -> kracht ins Leere/in den Boden")
	await _frames(40)
	_check(f.global_position.y < 2.0, "betaeubt am Boden (Konter-Fenster, y = %.1f)" % f.global_position.y)
	await _frames(int(Creature.DIVE_STUN * 60) + 60)
	_check(not f.is_stunned() and f.global_position.y > 3.0, "fliegt danach wieder auf")


func _test_dive_counter() -> void:
	print("Konter im Sturzflug")
	await _new_stage()
	guardian.global_position = Vector3(0, 1, 0)
	var f := _spawn(&"aschenfalke", Vector3(8, Creature.FLY_HEIGHT, 0))
	var diving := await _wait_until(func() -> bool: return f.is_diving(), 600)
	f.take_hit(5.0, Vector3.FORWARD, null)
	_check(diving and f.is_stunned() and not f.is_diving(), "Treffer im Sturz holt ihn herunter")


func _test_grapple_target() -> void:
	print("Riskantes Grapple-Ziel")
	await _new_stage()
	guardian.global_position = Vector3(0, 1, 0)
	var f := _spawn(&"aschenfalke", Vector3(0, Creature.FLY_HEIGHT, 35))
	var lp := f.find_children("*", "LockPoint", true, false)
	_check(lp.size() == 1 and (lp[0] as LockPoint).is_lockable(), "anvisierbar (Lock-Punkt, Grapple-/Messer-Ziel)")
	_check(f.state == Creature.State.IDLE, "Guardian ausser Sicht -> kein Angriff")
	var hook := GrappleHook.new(GrappleHook.Kind.HIP_LEFT)
	hook.attach(f.global_position, f, guardian.global_position)
	guardian.set("hooks", [hook])
	f.set("_dive_cd", 99.0)
	var dives := [0]
	f.dive_started.connect(func(_t: Node3D) -> void: dives[0] += 1)
	await _wait_until(func() -> bool: return dives[0] > 0, 90)
	_check(f.state in [Creature.State.ENGAGE, Creature.State.DIVE] and dives[0] >= 1,
			"Seil am Flieger -> greift sofort an (Sturzflug)")
	hook.release()
	var shooter := _spawn(&"nebelschwinge", Vector3(14, Creature.FLY_HEIGHT, 0))
	await _frames(20)
	shooter.set("_shot_t", 99.0)
	var shots := [0]
	shooter.shot_fired.connect(func(_t: Node3D) -> void: shots[0] += 1)
	hook.attach(shooter.global_position, shooter, guardian.global_position)
	await _wait_until(func() -> bool: return shots[0] > 0, 90)
	_check(shots[0] >= 1, "Luft-Schuetze am Seil schiesst sofort")


# --- Hilfen --------------------------------------------------------------------------------
func _new_stage() -> void:
	if stage != null:
		stage.queue_free()
		await _frames(2)
	stage = Node3D.new()
	root.add_child(stage)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = Vector3(400, 1, 400)
	body.add_child(cs)
	stage.add_child(body)
	body.global_position = Vector3(0, -0.5, 0)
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


func _spawn(id: StringName, pos: Vector3) -> Creature:
	var c := Creature.create(cat.get_creature(id))
	c.position = pos
	stage.add_child(c)
	return c


func _hc() -> HealthComponent:
	return guardian.get("health")


func _flat_dist(a: Node3D, b: Node3D) -> float:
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
