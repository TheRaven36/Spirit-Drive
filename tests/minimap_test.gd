extends SceneTree
## Headless-Test fuer die Minimap: Zonen an ihren Welt-Ankern (Landzunge), gezoomte Ansicht = aktuelle
## Zone + Nachbarn, Spieler-Punkt = Weltposition, Bann/Uebergangsarten, Vollkarte per toggle_map.
## Aufruf: godot --headless --path . --script res://tests/minimap_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

const R := WorldSectorData.Region

var _fails := 0
var world: Node
var g: GuardianController
var wm: WorldMapManager
var mini: MiniMap
var full: MiniMap


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	root.add_child(world)
	g = world.get_node("Guardian")
	g.get_node("SpiritEntity").process_mode = Node.PROCESS_MODE_DISABLED
	wm = world.get_node("WorldMap")
	mini = world.get_node("Map/MiniMap")
	full = world.get_node("Map/FullMap")
	await _frames(10)

	_test_layout()
	_test_zoomed_view()
	await _test_player_position()
	await _test_toggle_full_map()

	print("MINIMAP TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


func _test_layout() -> void:
	print("Kartenpositionen = Welt-Anker")
	var seen := {}
	for s in wm.map.sectors:
		seen[s.anchor] = true
	_check(seen.size() == wm.map.sectors.size(), "jede Zone hat einen eigenen Anker")
	var c := _pos(&"forecourt")
	# Kueste und Fluss: Osthang/Muendung, dazu Prielsumpf, Hochsee und Seenplatte der Insel (suedlich)
	var quad := {R.LOOP_NATURE: Vector2(-1, 1), R.LOOP_MOUNTAIN: Vector2(-1, 1), R.LOOP_SWAMP: Vector2(1, 1)}
	for region: int in quad:
		var mid := Vector2.ZERO
		var secs := wm.map.in_region(region)
		for s in secs:
			mid += s.anchor / secs.size()
		_check((mid - c).sign() == quad[region], "%s liegt in Richtung %s vom Vorhof" % [R.keys()[region], str(quad[region])])
	_check(_pos(&"hq").y < c.y - 300.0 and _pos(&"nave").y > c.y, "Zuflucht im Norden auf der Landzunge, Kathedrale suedlich des Vorhofs")


func _test_zoomed_view() -> void:
	print("Gezoomte Minimap (Start im Vorhof)")
	_check(mini.current_sector() == &"forecourt", "aktuelle Zone: Vorhof")
	var focus := Array(mini.focus_sectors())
	_check(focus[0] == &"forecourt" and focus.size() == 1 + wm.map.neighbors(&"forecourt").size(),
			"Fokus: Vorhof + Nachbarn (%s)" % str(focus))
	var view := mini.target_view()
	_check(view.has_point(_pos(&"nave")) and not view.has_point(_pos(&"hq")), "Ausschnitt zeigt Nachbarn, nicht die Zuflucht")
	var all := full.target_view()
	_check(wm.map.sectors.all(func(s: WorldSectorData) -> bool: return all.has_point(s.anchor)),
			"Vollkarte enthaelt alle %d Zonen" % wm.map.sectors.size())
	_check(wm.map.links.any(func(l: SectorLink) -> bool: return not l.on_foot()), "Haken-Uebergaenge vorhanden (gestrichelt)")
	_check(wm.is_locked(&"estuary"), "Bann-Zone fuer die Markierung vorhanden")


func _test_player_position() -> void:
	print("Spieler-Punkt")
	var p := g.global_position
	_check(mini.player_map_position() == Vector2(p.x, p.z), "Spieler-Punkt = Weltposition (x/z)")
	_place(wm.spawn_point(&"causeway"))
	await _frames(4)
	_check(mini.current_sector() == &"causeway" and mini.focus_sectors().has(&"forecourt"),
			"auf dem Hals: Fokus wechselt mit (%s)" % str(mini.focus_sectors()))
	_place(Vector3(-3600, 151, 0))
	await _frames(2)
	_check(mini.focus_sectors().is_empty() and mini.target_view().has_point(_pos(&"nave")),
			"ausserhalb (Prolog): keine Zone, ganze Karte")
	_place(wm.spawn_point(&"hq"))
	mini.queue_redraw()
	full.queue_redraw()
	await _frames(3)


func _test_toggle_full_map() -> void:
	print("Vollkarte")
	var ev := InputEventAction.new()
	ev.action = "toggle_map"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(3)
	_check(full.visible and not mini.visible, "toggle_map oeffnet die Vollkarte (Ecken-Minimap aus)")
	Input.parse_input_event(ev)
	await _frames(3)
	_check(not full.visible and mini.visible, "toggle_map schliesst sie wieder")


# --- Helfer ---------------------------------------------------------------
func _pos(id: StringName) -> Vector2:
	return wm.map.sector(id).anchor


func _place(pos: Vector3) -> void:
	g.global_position = pos
	g.velocity = Vector3.ZERO
	g.reset_physics_interpolation()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [FAIL] ") + label)
	if not ok:
		_fails += 1
