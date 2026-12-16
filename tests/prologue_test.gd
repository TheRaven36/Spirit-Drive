extends SceneTree
## Headless-Test Deep Dive 5, Teil 1: Prolog vom Portal-Schluessel bis zum Lichtimpuls.
## Start ohne Werkzeuge/Spirits, Portal-Blitz + fallender Schluessel, verschlossene/geoeffnete Ruine,
## Guardian-Geschirr + schwache Basis-Werkzeuge, Statuen leuchten nur mit Geschirr, schrittweise
## Befreiung (Feuer, Wasser, Terra) mit Konfrontationen (erst Boden, dann Luft-Fernkampf, dann
## Sturzflieger), Lichtimpuls -> Chronist, Ausgang zurueck an den Weltstart.
## Laeuft mit der echten Hauptszene (main.tscn = world.tscn mit aktivem Prolog).
## Aufruf: godot --headless --path . --script res://tests/prologue_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

const STEP := Prologue.Step
const B := CreatureData.Behavior
const LIFT := Vector3(0, 1.2, 0)
## Weltstart (Guardian in world.tscn): Vorhof vor der Kathedrale.
const WORLD_START := &"forecourt"

var _fails := 0
var world: Node
var g: GuardianController
var pro: Prologue
var hud: StoryHUD
var _events := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/main.tscn",
			"Hauptszene (F5) startet mit dem Prolog")
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	g = world.get_node("Guardian")
	(g.get_node("SpiritEntity") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	pro = world.get_node("Areas/Prologue")
	hud = world.get_node("StoryHUD")
	for sig in ["portal_flashed", "light_pulse", "finished"]:
		_events[sig] = 0
		pro.connect(sig, func(_a = null) -> void: _events[sig] += 1)
	await _frames(5)

	await _test_start()
	await _test_key()
	await _test_ruin()
	await _test_gear()
	await _test_statues()
	await _test_exit()
	_test_world_without_prologue()

	print("PROLOGUE TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


func _test_start() -> void:
	print("Start: orientierungslos, ohne Ausruestung")
	_check(pro.step == STEP.WANDER and hud.tracker.text.begins_with("Prolog:"), "Prolog laeuft, HUD zeigt sein Ziel")
	_check(_flat(g.global_position, _marker("Spawn")) < 2.0, "Guardian startet im Prolog-Areal")
	_check(not g.has_tool("harness") and not g.has_tool("hook") and not g.has_tool("weapon"),
			"kein Geschirr, keine Haken, keine Klinge")
	_check(g.spirit_roster.spirits.is_empty() and g.spirit_roster.field_spirit() == null,
			"alle Start-Spirits noch in ihren Statuen gebunden")
	Input.action_press("grapple")
	Input.action_press("attack")
	await _frames(3)
	Input.action_release("grapple")
	Input.action_release("attack")
	_check(g.hooks_out() == 0 and g.knife.phase == KnifeCombat.Phase.IDLE, "Seil und Messer ohne Geschirr nicht nutzbar")
	var statue := pro.statues()[0]
	await _put(statue.global_position + Vector3(3, 0, 0))
	_check(statue.guardian == g and not statue.is_awake() and not statue.try_activate(),
			"Statue bleibt ohne Geschirr dunkel und stumm")
	await _put(_marker("Spawn"))
	g.global_position += Vector3(5, 0, 0)
	g.call("_respawn")
	_check(_flat(g.global_position, _marker("Spawn")) < 1.0, "Reset (R) fuehrt zum Prolog-Start zurueck")


func _test_key() -> void:
	print("Portal-Blitz + Schluessel")
	await _put(_marker("KeyDrop") + Vector3(0, 0, Prologue.KEY_TRIGGER - 2.0))
	_check(pro.step == STEP.KEY and _events.portal_flashed == 1, "in der Naehe blitzt kurz ein Portal auf")
	var flash := pro.get_node_or_null("PortalFlash")
	_check(flash != null, "helles Portal sichtbar")
	await _frames(60)
	_check(not is_instance_valid(flash), "... und sofort wieder verschwunden")
	var key := pro.get_node("Key") as Node3D
	_check(key.global_position.y < _marker("KeyDrop").y + 1.5, "Schluessel ist vor dem Spieler zu Boden gefallen")
	await _put(_gate_lock())
	_check(pro.step == STEP.KEY and not pro.is_gate_open("SouthGate"), "ohne Schluessel bleibt die Ruine zu")
	await _put(key.global_position)
	_check(pro.step == STEP.RUIN and g.progress.count(Prologue.KEY_ITEM) == 1, "Schluessel aufgehoben (Rucksack)")


func _test_ruin() -> void:
	print("Ruine oeffnen")
	await _put(_gate_lock())
	_check(pro.step == STEP.HARNESS and pro.is_gate_open("SouthGate"), "Schluessel oeffnet das Ruinen-Tor")
	_check(g.progress.count(Prologue.KEY_ITEM) == 0, "Schluessel verbraucht")
	_check(not pro.is_gate_open("NorthGate"), "Weg nach draussen noch versperrt")


func _test_gear() -> void:
	print("Guardian-Geschirr + Basis-Werkzeuge")
	var base_range := g.grapple_range
	var base_damage := g.knife.min_damage
	await _put(_gear("guardian_geschirr"))
	_check(g.has_tool("harness") and not g.has_tool("hook") and not g.has_tool("weapon"),
			"Geschirr angelegt – noch ohne Werkzeuge")
	_check(not pro.is_gate_open("NorthGate") and pro.step == STEP.HARNESS, "ohne Werkzeuge nicht bereit")
	await _put(_gear("altes_messer"))
	await _put(_gear("alte_haken"))
	_check(g.has_tool("hook") and g.has_tool("weapon"), "Haken und Klinge am Geschirr nutzbar")
	_check(g.progress.equipped.harness == "guardian_geschirr" and g.progress.equipped.weapon == "altes_messer"
			and g.progress.equipped.hook == "alte_haken", "Ausruestung: Geschirr, altes Messer, alte Haken")
	_check(is_equal_approx(g.grapple_range, base_range * 0.8) and is_equal_approx(g.knife.min_damage, base_damage * 0.7),
			"aelteste, schwache Ausfuehrung (Reichweite %.0f m, Grundschaden %.1f)" % [g.grapple_range, g.knife.min_damage])
	_check(pro.step == STEP.STATUES and pro.is_gate_open("NorthGate"), "bereit: Nord-Tor zum Aussenbereich offen")


func _test_statues() -> void:
	print("Statuen: schrittweise Befreiung")
	var st := pro.statues()
	await _put(st[0].global_position + Vector3(3, 0, 0))
	_check(st[0].is_awake() and st[0]._light.light_energy > 0.0, "mit Geschirr leuchtet die Statue")
	_check(st[0].try_activate() and st[0].freed, "Statue aktiviert")
	_check(g.spirit_roster.spirits == [SpiritLibrary.get_spirit(SpiritData.Element.FIRE)]
			and g.spirit_roster.field_spirit() != null, "Feuer-Spirit befreit, sofort auf dem Feld")
	_check(pro.wave.size() >= 2 and pro.wave.all(func(c: Creature) -> bool: return not c.is_flying()),
			"1. Konfrontation: %d Boden-Adds (Nahkampf, Ausweichen)" % pro.wave.size())
	await _frames(5)
	_check(pro.wave.all(func(c: Creature) -> bool: return c.state == Creature.State.ENGAGE), "Adds greifen an")
	_check(hud.tracker.text.contains("Angreifer"), "HUD: Angreifer abwehren")
	await _put(st[1].global_position + Vector3(3, 0, 0))
	st[1].try_activate()
	_check(not st[1].freed, "naechste Statue erst nach der Konfrontation")
	await _clear_wave()
	_check(pro.step == STEP.STATUES and pro.freed_count == 1, "Konfrontation geschafft, weiter geht's")

	_check(st[1].try_activate() and g.spirit_roster.spirits.size() == 2, "Wasser-Spirit befreit")
	_check(_has(B.AIR_RANGED) and pro.wave.any(func(c: Creature) -> bool: return not c.is_flying()),
			"2. Konfrontation: Boden-Adds + Luft-Schuetzen")
	var airborne := await _wait_until(func() -> bool: return pro.wave.filter(func(c: Creature) -> bool:
			return c.is_flying()).all(func(c: Creature) -> bool: return c.global_position.y > g.global_position.y + 4.0), 120)
	_check(airborne, "Flieger halten sich im Luftraum ueber dem Guardian")
	await _clear_wave()

	await _put(st[2].global_position + Vector3(3, 0, 0))
	_check(st[2].try_activate() and g.spirit_roster.spirits.size() == 3, "Terra-Spirit befreit")
	_check(_has(B.DIVE) and _has(B.AIR_RANGED) and _has(B.RANGED), "3. Konfrontation: Sturzflieger, Luft- und Boden-Schuetzen")
	var dove := await _wait_until(func() -> bool: return pro.wave.any(func(c: Creature) -> bool: return c.is_diving()), 600)
	_check(dove, "Sturzflieger greift aus der Hoehe an")
	await _clear_wave()
	var trio: Array[SpiritData] = []
	for e in [SpiritData.Element.FIRE, SpiritData.Element.WATER, SpiritData.Element.EARTH]:
		trio.append(SpiritLibrary.get_spirit(e))
	_check(g.spirit_roster.spirits == trio and SpiritRosterComponent.is_valid_roster(g.spirit_roster.spirits),
			"erstes Dreier-Set komplett: Feuer, Wasser, Terra")
	var quests := world.get_node("QuestLog") as QuestLog
	_check(_events.light_pulse == 1 and pro.get_node_or_null("LightPulse") != null, "Lichtimpuls")
	_check(quests.level(Prologue.CHRONICLER) == 1, "der Chronist findet den Weg in die Basis")
	_check(pro.step == STEP.DONE and pro._exit_portal.visible, "Portal zum Weltstart geoeffnet")


func _test_exit() -> void:
	print("Ausgang")
	await _put(_marker("Exit") + Vector3.UP * (Prologue.PORTAL_HEIGHT - LIFT.y))
	_check(_events.finished == 1, "Prolog abgeschlossen")
	var wm := world.get_node("WorldMap") as WorldMapManager
	var start := wm.spawn_point(WORLD_START)
	_check(_flat(g.global_position, start) < 2.0, "zurueck am Startpunkt der Welt (Vorhof der Kathedrale)")
	await _frames(2)
	_check(not is_instance_valid(pro), "Prolog-Areal entladen")
	_check(hud.tracker.text.begins_with("Auftrag: Erwachen"), "HUD wechselt zum ersten Auftrag")
	g.global_position += Vector3(10, 0, 0)
	g.call("_respawn")
	_check(_flat(g.global_position, start) < 2.0, "Reset fuehrt jetzt zum Weltstart")
	_check(g.has_tool("hook") and g.spirit_roster.spirits.size() == 3, "Werkzeuge und Spirits bleiben")


func _test_world_without_prologue() -> void:
	print("world.tscn ohne Prolog (Tests, Direktstart)")
	var w: Node = load("res://scenes/world.tscn").instantiate()
	var p := w.get_node("Areas/Prologue") as Prologue
	_check(not p.start_active, "Prolog in world.tscn inaktiv")
	w.free()


# --- Hilfen --------------------------------------------------------------------------------
func _has(b: CreatureData.Behavior) -> bool:
	return pro.wave.any(func(c: Creature) -> bool: return c.data.behavior == b)


func _clear_wave() -> void:
	for c in pro.wave.duplicate():
		(c as Creature).take_hit(9999.0, Vector3.FORWARD, g)
	await _frames(3)


func _marker(n: String) -> Vector3:
	return (pro.get_node(n) as Node3D).global_position


func _gate_lock() -> Vector3:
	return (pro.get_node("GateLock") as Node3D).global_position - Vector3(0, 1, 0)


func _gear(id: String) -> Vector3:
	return (pro.get_node("Gear_" + id) as Node3D).global_position + Vector3(0, -LIFT.y, 1.2)


## Guardian versetzen (Boden-Hoehe + LIFT) und kurz warten, bis die Trigger greifen. Erst weg vom
## alten Ort, damit ein erneutes Betreten zaehlt.
func _put(pos: Vector3) -> void:
	_teleport(_marker("Spawn") + Vector3(0, 0, -20))
	await _frames(3)
	_teleport(pos)
	await _frames(6)


func _teleport(pos: Vector3) -> void:
	g.velocity = Vector3.ZERO
	g.global_position = pos + LIFT
	g.reset_physics_interpolation()


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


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
