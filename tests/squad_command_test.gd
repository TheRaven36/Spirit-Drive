extends SceneTree
## Headless-Test Deep Dive 2, Teil 2: Squad-Befehlsrat des Feld-Spirits.
## Unterstuetzen (Hard-Lock, Grapple-Ziel, Messer-Ziel bis down/Wechsel), Adds (kleinstes Ziel),
## Defensiv (nur Bedrohungen am Guardian, Hard-Lock egal), Frei (naechstes Ziel), Umschalten per C, HUD.
## Aufruf: godot --headless --path . --script res://tests/squad_command_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

const OPEN_SPOT := Vector3(-10, 1.2, -8)
## Zwischen Feuer-Riese (0, 0, -95) und Dummy (0, 18, -60): beide im Adds-Radius.
const GIANT_SPOT := Vector3(0, 1.2, -72)
const NEAR_FOCUS := Vector3(3, 1.2, -30)

var _fails := 0
var world: Node
var arena: Node
var g: GuardianController
var sp: SpiritEntity
var giant: TrainingGiant


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	world = load("res://scenes/training_cave.tscn").instantiate()
	root.add_child(world)
	arena = world.get_node("Areas/TestArena")
	g = world.get_node("Guardian")
	sp = g.get_node("SpiritEntity")
	giant = arena.get_node("TrainingGiant")
	g.climate.set_physics_process(false)
	await _frames(20)

	await _test_cycle_and_hud()
	await _test_support_knife()
	await _test_support_grapple()
	await _test_adds()
	await _test_defensive()
	await _test_free()

	print("SQUAD COMMAND TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


func _test_cycle_and_hud() -> void:
	print("Befehlsrat umschalten (C)")
	var hud := world.get_node("MinimalHUD") as MinimalHUD
	_check(sp.command == SpiritEntity.Command.SUPPORT and hud.command_label.text.ends_with("Unterstuetzen"),
			"Start: Unterstuetzen (HUD)")
	var seen: Array = []
	for i in SpiritEntity.Command.size():
		await _key(KEY_C)
		seen.append(sp.command)
	_check(seen == [SpiritEntity.Command.ADDS, SpiritEntity.Command.DEFENSIVE, SpiritEntity.Command.FREE,
			SpiritEntity.Command.SUPPORT], "C: Unterstuetzen -> Adds -> Defensiv -> Frei -> Unterstuetzen")
	await _key(KEY_C)
	_check(hud.command_label.text.ends_with("Adds"), "HUD zeigt den aktuellen Befehl (%s)" % hud.command_label.text)
	sp.set_command(SpiritEntity.Command.SUPPORT)


func _test_support_knife() -> void:
	print("Unterstuetzen: Messer-Ziel des Guardians")
	var dummy := _dummy_near(Vector3(0, 1, -40))
	var other := _dummy_near(Vector3(7, 1, -20))
	await _place(NEAR_FOCUS)
	g.knife.hit_landed.emit(dummy, 10.0, {})
	await _frames(2)
	_check(sp.engaged_target == dummy and sp.current_target() == dummy, "Guardian trifft Dummy -> Spirit fokussiert ihn")
	await _frames(300)
	_check(dummy.hits_taken > 1, "Spirit greift das Ziel an (%d Treffer)" % dummy.hits_taken)
	g.knife.hit_landed.emit(other, 10.0, {})
	await _frames(2)
	_check(sp.current_target() == other, "Guardian wechselt das Ziel -> Spirit wechselt mit")
	other.take_hit(other.hp + 1.0, Vector3.ZERO, null)  # down
	await _frames(2)
	_check(sp.engaged_target == null and sp.current_target() != other, "Ziel down -> Fokus endet")
	g.hard_lock = dummy
	g.knife.hit_landed.emit(other, 10.0, {})
	await _frames(2)
	_check(sp.current_target() == dummy, "Hard-Lock hat Vorrang vor dem Messer-Ziel")
	g.release_hard_lock()
	await _frames(240)  # Dummy-Respawn abwarten


func _test_support_grapple() -> void:
	print("Unterstuetzen: Grapple-Ziel des Guardians")
	var dummy := _dummy_near(Vector3(7, 1, -20))
	sp.engaged_target = null
	await _place(NEAR_FOCUS)
	_check(g._fire_combat_hook(dummy), "Combat-Seil am Dummy")
	await _frames(2)
	_check(sp.engaged_target == dummy and sp.current_target() == dummy, "gegrappeltes Ziel = Spirit-Ziel")
	g._release_combat_hooks()
	await _frames(2)
	_check(sp.current_target() == dummy, "bleibt nach dem Loslassen, bis es down ist oder wechselt")
	sp.engaged_target = null


func _test_adds() -> void:
	print("Adds: kleinere Gegner zuerst")
	sp.set_command(SpiritEntity.Command.ADDS)
	await _place(GIANT_SPOT)
	await _frames(3)
	var t := sp.current_target()
	var rc := GuardianController.hit_receiver_of(t) if t else null
	var giant_near := g.global_position.distance_to(g._lock_point_of(giant.get_node("Shape_Torso/LP_Brust"))) < sp.adds_radius
	_check(giant_near, "Riese im Adds-Radius")
	_check(rc is TrainingDummy, "Spirit waehlt den Dummy (300 HP) statt des Riesen (3000 HP)")
	g.hard_lock = giant.get_node("Shape_Torso/LP_Brust")
	await _frames(2)
	_check(sp.current_target() == t, "Hard-Lock auf den Riesen aendert das Adds-Ziel nicht")
	g.release_hard_lock()


func _test_defensive() -> void:
	print("Defensiv: bleibt am Guardian")
	sp.set_command(SpiritEntity.Command.DEFENSIVE)
	var far := _dummy_near(Vector3(0, 1, -40))
	await _place(OPEN_SPOT)
	g.hard_lock = far
	await _frames(90)
	_check(sp.current_target() == null and sp.state == SpiritEntity.State.FOLLOW_PROTECT,
			"Hard-Lock auf entferntes Ziel wird ignoriert")
	var d := Vector2(sp.global_position.x - g.global_position.x, sp.global_position.z - g.global_position.z).length()
	_check(d <= sp.follow_max + 0.5, "Spirit bleibt beim Guardian (%.1f m)" % d)
	g.release_hard_lock()
	var near := _dummy_near(Vector3(-7, 1, -24))
	await _place(Vector3(-7, 1.2, -19))
	await _frames(3)
	_check(sp.current_target() == near, "Bedrohung im guard_radius wird angegriffen")


func _test_free() -> void:
	print("Frei: eigenstaendig")
	sp.set_command(SpiritEntity.Command.FREE)
	await _place(NEAR_FOCUS)
	await _frames(3)
	var t := sp.current_target()
	_check(t != null and sp._dist_to_guardian(t) <= sp.free_radius, "waehlt selbst ein Ziel im free_radius")
	var nearest := INF
	for c in g._lockables_within(sp.free_radius):
		nearest = minf(nearest, sp._dist_to_guardian(c))
	_check(t != null and is_equal_approx(sp._dist_to_guardian(t), nearest), "naechstes verfuegbares Ziel")
	await _frames(240)
	_check(sp.hits_dealt > 0, "kaempft ohne Befehl (%d Treffer gesamt)" % sp.hits_dealt)
	sp.set_command(SpiritEntity.Command.SUPPORT)


# --- Helfer ---------------------------------------------------------------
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


func _key(key: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.physical_keycode = key
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await process_frame
	await _frames(1)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [FAIL] ") + label)
	if not ok:
		_fails += 1
