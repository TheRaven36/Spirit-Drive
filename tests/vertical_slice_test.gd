extends SceneTree
## Headless-Test fuer den Vertical Slice v1 (scenes/vertical_slice.tscn): Start-Ausruestung Stufe 0,
## Landmark-Sicht, Materialien sammeln, Gegner (Telegraph, Treffer, Knockback, Loot), Feuer-Statue +
## Begleiter (Infusion, Glut-Burst), Lagerfeuer (Bau, Rast, Checkpoint), Schmiede (Aufbau, Gear-Stufen,
## Ausbau +20 %), Tod/Respawn, Speichern/Laden (JSON-Struktur, Szene neu laden), Pause-Menue.
## Aufruf: godot --headless --path . --script res://tests/vertical_slice_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

const SLICE := "res://scenes/vertical_slice.tscn"
const TEST_SAVE_DIR := "user://test_saves/"
const EPS := 0.01

var _fails := 0
var slice: VerticalSlice
var g: GuardianController


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveManager.save_dir = TEST_SAVE_DIR  # echte Spielstaende bleiben unberuehrt
	_clear_saves()
	await _spawn_slice()

	_test_start()
	await _test_pickups()
	await _test_enemy()
	await _test_statue()
	await _test_campfire()
	await _test_blacksmith()
	await _test_death()
	await _test_save_load()
	await _test_pause_menu()

	_clear_saves()
	print("VERTICAL SLICE TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


func _spawn_slice() -> void:
	var s := (load(SLICE) as PackedScene).instantiate()
	root.add_child(s)
	current_scene = s
	await _frames(5)
	_bind(s)


func _bind(s: Node) -> void:
	slice = s as VerticalSlice
	if slice == null:
		_check(false, "Slice-Szene geladen")
		print("VERTICAL SLICE TEST: ABBRUCH")
		quit(1)
		return
	g = slice.guardian


# --- Einstieg -----------------------------------------------------------------
func _test_start() -> void:
	print("Einstieg (Stufe 0)")
	var p := g.progress
	_check(p.gear_levels == {"knife": 0, "grapple": 0, "armor": 0}, "Ausruestung Stufe 0")
	_check(is_equal_approx(g.knife.min_damage, 10.0), "Messer 10 Schaden")
	_check(is_equal_approx(g.grapple_range, 18.0) and is_equal_approx(g.hook_left.cooldown_time, 0.8),
			"Haken 18 m, Cooldown 0.8 s")
	_check(is_equal_approx(g.health.max_hp, 100.0) and g.health.damage_reduction == 0.0, "Ruestung 100 HP, 0 %")
	_check(not slice.companion.unlocked and not slice.companion.visible, "Kein Feuer-Spirit")
	_check(p.materials.get("gold", 0) == 0 and p.materials.get("erz_splitter", 0) == 0, "Leerer Vorrat")
	var flame := slice.statue.global_position + Vector3(0, FireStatue.BOWL_HEIGHT + 1.0, 0)
	var eye := g.global_position + Vector3(0, 0.7, 0)
	_check(_cast(eye, flame).is_empty(), "Statuen-Glut vom Start aus sichtbar (%.0f m)" % eye.distance_to(flame))
	_check(slice.statue._light.light_energy > 0.0 and not slice.statue.is_active, "Statue ruht, Glut leuchtet")
	var env := (slice.get_node("WorldEnvironment") as WorldEnvironment).environment
	_check(env.fog_enabled and env.fog_height_density > 0.0, "Distanz- + Hoehennebel")
	var anchors := slice.get_node("Terrain/Anchors") as MultiMeshInstance3D
	_check(anchors.multimesh.instance_count >= 8, "Cyan-Ankerpunkte: %d" % anchors.multimesh.instance_count)


func _test_pickups() -> void:
	print("Materialien sammeln")
	var holz := slice.get_node("Field/Pickups/Holz01") as ResourcePickup
	var overlay := slice.overlay
	await _put(holz.global_position + Vector3(0, 1.0, 0))
	await _frames(3)
	_check(g.progress.materials.get("altes_holz", 0) == 2, "+2 Altes Holz")
	_check(slice.collected_nodes.has("holz01"), "Knotenpunkt gemerkt")
	_check(overlay._toasts.get_child_count() > 0 and (overlay._counts.altes_holz as Label).text.ends_with("2"),
			"HUD: Einblendung + Zaehler")


# --- Gegner -------------------------------------------------------------------
func _test_enemy() -> void:
	print("Gegner")
	var e := slice.get_node("Field/Hunter1") as ShadeEnemy
	var hp_before := g.health.hp
	await _face_enemy(e, 1.6)
	var saw_telegraph := false
	for i in 90:
		await physics_frame
		saw_telegraph = saw_telegraph or e.state == ShadeEnemy.State.TELEGRAPH
		if g.health.hp < hp_before:
			break
	_check(saw_telegraph, "Telegraph vor dem Angriff")
	_check(is_equal_approx(hp_before - g.health.hp, e.attack_damage), "Treffer: -%d HP" % e.attack_damage)
	await _face_enemy(e, 1.5)
	var hp := e.hp
	g.knife.request_slash()
	await _frames(12)
	# Stand: Basisschaden (Restschwung nach dem Versetzen gibt hoechstens ein paar Zehntel dazu).
	_check(hp - e.hp >= 10.0 and hp - e.hp < 10.5, "Messer-Slash Stufe 0: %.1f Schaden" % (hp - e.hp))
	var v0 := e.velocity
	e.take_hit(10.0, Vector3(1, 0, 0), g)
	_check(e.state == ShadeEnemy.State.STAGGER and e.velocity.x > v0.x + 1.0, "Stagger + Knockback")
	var erz: int = g.progress.materials.get("erz_splitter", 0)
	g.teleport(g.global_position + Vector3(0, 0, 6), 0.0)  # Loot nicht sofort einsammeln
	e.take_hit(999.0, Vector3.FORWARD, g)
	await _frames(3)
	var loot := slice.get_node("Field").get_children().filter(func(n: Node) -> bool: return n is ResourcePickup)
	_check(e.is_dead() and not e.is_lockable() and loot.size() == 2, "Tod: %d Loot-Drops" % loot.size())
	await _put(e.global_position + Vector3(0, 1.0, 0))
	await _frames(20)
	_check(g.progress.materials.get("erz_splitter", 0) == erz + 1, "Loot eingesammelt")
	var brute := slice.get_node("Field/Brute") as ShadeEnemy
	_check(brute.attack_style == ShadeEnemy.Style.SLAM and brute.drops.has("glut_essenz"), "Brecher: Flaechenschlag, Glut-Loot")


# --- Feuer-Statue -------------------------------------------------------------
func _test_statue() -> void:
	print("Feuer-Statue")
	var st := slice.statue
	await _put(st.global_position + Vector3(0, 1.2, 4.5))
	_check(st.guardian == g and st._prompt.visible, "Hinweis in Reichweite")
	await _key(KEY_F)
	var c := slice.companion
	_check(st.is_active and c.unlocked and c.visible, "Statue erweckt, Feuer-Spirit freigeschaltet")
	_check(is_equal_approx(g.knife.infusion_damage, 5.0) and g.knife.trail_color == FireSpiritCompanion.FIRE_COLOR,
			"Feuer-Infusion +5, Glut-Trail")
	_check(slice.overlay.message_text().contains("Feuer-Spirit"), "Meldung im HUD")
	await _frames(30)
	_check(c.global_position.distance_to(g.global_position) < 2.5, "Begleiter an der Schulter")
	var e := slice.get_node("Field/Hunter2") as ShadeEnemy
	await _face_enemy(e, 1.5)
	var hp := e.hp
	g.knife.request_slash()
	await _frames(12)
	_check(hp - e.hp >= 15.0 and hp - e.hp < 15.5, "Slash mit Infusion: %.1f Schaden" % (hp - e.hp))
	e.global_position = g.global_position + Vector3(2.5, -1.2, 0)
	await _frames(2)
	hp = e.hp
	_check(c.try_burst(), "Glut-Burst ausgeloest")
	_check(e.hp < hp and e._burn_t > 0.0 and e.velocity.length() > 5.0, "Burst: Schaden, Brennen, Stoss")
	_check(not c.try_burst() and is_equal_approx(c.cooldown_left, 8.0), "8 s Cooldown")


# --- Basis --------------------------------------------------------------------
func _test_campfire() -> void:
	print("Lagerfeuer")
	var cf := slice.campfire
	var p := g.progress
	await _put(cf.global_position + Vector3(0, 1.2, 2.2))
	await _key(KEY_F)
	var win := cf.window
	_check(cf.is_open() and win.visible and not p.can_afford(CampfireStation.BUILD_COST), "Bau-Fenster, zu wenig Material")
	await _key(KEY_ESCAPE)
	_check(not win.visible and not get_paused(), "ESC schliesst Fenster (kein Pause-Menue)")
	_give({"altes_holz": 5, "erz_splitter": 3})
	cf.open()
	cf._build()
	_check(cf.is_lit() and cf._fire_root.visible and not g.controls_locked, "Lagerfeuer entzuendet")
	_check(g._spawn.is_equal_approx(cf.respawn_point()), "Checkpoint gesetzt")
	g.health.take_damage(40.0)
	var dead := slice.get_node("Field/Hunter1") as ShadeEnemy
	await _key(KEY_F)
	_check(is_equal_approx(g.health.hp, g.health.max_hp), "Ausruhen heilt voll")
	_check(not dead.is_dead(), "Gegner kehren zurueck")


func _test_blacksmith() -> void:
	print("Schmiede")
	var bs := slice.blacksmith
	var p := g.progress
	await _put(bs.global_position + Vector3(0, 1.2, 2.5))
	_check(bs.level == 0 and bs._ruin.visible and not bs._built.visible, "Ruine")
	_give({"erz_splitter": 6, "altes_holz": 4})
	bs.open()
	bs._rebuild()
	_check(bs.level == 1 and bs._built.visible and not bs._ruin.visible, "Wiederaufgebaut (Stufe 1)")
	var stock := p.materials.duplicate()
	_give({"erz_splitter": 13, "altes_holz": 2, "glut_essenz": 2})
	bs._forge("knife")
	bs._forge("grapple")
	bs._forge("armor")
	_check(is_equal_approx(g.knife.min_damage, 18.0) and is_equal_approx(g.knife.hit_radius, 1.7)
			and g.knife.blade_glow > 0.0, "Messer Lv1: 18 Schaden, groesserer Bogen, Gravur")
	_check(is_equal_approx(g.grapple_range, 26.0) and is_equal_approx(g.reel_speed, 18.0 * 1.25)
			and is_equal_approx(g.hook_right.cooldown_time, 0.8 * 0.8), "Haken Lv1: 26 m, Einzug +25 %, Cooldown -20 %")
	_check(is_equal_approx(g.health.max_hp, 140.0) and is_equal_approx(g.health.damage_reduction, 0.15)
			and is_equal_approx(g.health.hp, 140.0), "Ruestung Lv1: 140 HP, 15 %")
	var same := GuardianProgress.BASE_MATERIALS.all(func(id: String) -> bool:
		return p.materials.get(id, 0) == stock.get(id, 0))
	_check(same, "Kosten korrekt abgezogen")
	g.health.take_damage(20.0)
	_check(is_equal_approx(g.health.hp, 140.0 - 17.0), "15 % Schadensreduktion")
	_check(not p.upgrade_gear("knife") and p.gear_cost("knife").is_empty(), "Stufe 1 = Maximum")
	_give({"erz_splitter": 10, "altes_holz": 6, "glut_essenz": 3})
	bs._expand()
	_check(bs.level == 2 and bs._expanded.visible, "Ausgebaut (Stufe 2)")
	_check(is_equal_approx(g.knife.min_damage, 21.6) and is_equal_approx(g.grapple_range, 31.2)
			and is_equal_approx(g.health.max_hp, 168.0), "+20 % Gear-Werte")
	bs.close()


func _test_death() -> void:
	print("Tod + Respawn")
	await _put(Vector3(0, 1.2, -25))
	g.health.take_damage(9999.0)
	await _frames(2)
	_check(g.global_position.distance_to(slice.campfire.respawn_point()) < 0.5
			and is_equal_approx(g.health.hp, g.health.max_hp), "Respawn am Lagerfeuer mit vollen HP")


# --- Speichern / Laden --------------------------------------------------------
func _test_save_load() -> void:
	print("Speichern / Laden")
	await _put(Vector3(3, 1.2, -20))
	g.teleport(g.global_position, 1.25)
	g.health.set_hp(77.0)
	g.progress.materials["erz_splitter"] = 4
	var menu := slice.get_node("PauseMenu") as PauseMenu
	menu.open()
	menu._show(PauseMenu.View.SAVE)
	_check(menu.save_to(1) and menu._feedback.text.begins_with("Spielstand gespeichert"), "Gespeichert mit Feedback")
	menu.resume()
	var d: Dictionary = SaveManager.read_slot(1)
	var keys := ["save_version", "timestamp", "player", "gear", "spirits", "inventory", "base", "world_flags"]
	_check(d.keys() == keys, "JSON-Struktur: %s" % [d.keys()])
	_check(d.player.keys() == ["position", "rotation_y", "current_hp", "max_hp"]
			and d.gear.keys() == ["knife_level", "grapple_level", "armor_level"]
			and d.spirits.keys() == ["fire_spirit_unlocked", "active_spirit"]
			and d.inventory.keys() == ["erz_splitter", "altes_holz", "glut_essenz"]
			and d.base.keys() == ["campfire_level", "blacksmith_level"]
			and d.world_flags.keys() == ["fire_statue_activated", "collected_nodes"], "Pflicht-Felder")
	var ts := String(d.timestamp)
	_check(ts.length() == 19 and ts[10] == " " and int(d.save_version) == 1, "Zeitstempel %s, Version 1" % ts)
	_check(d.spirits.active_spirit == "fire" and int(d.base.blacksmith_level) == 2, "Inhalt stimmt")
	_check(PauseMenu.slot_summary(1).contains("Schmied Stufe 2") and PauseMenu.slot_summary(2).ends_with("Leer"),
			"Slot-Metadaten")
	var collected := slice.collected_nodes.duplicate()
	SaveManager.load_slot(1)
	await _await_new_scene()
	_check(slice.companion.unlocked and slice.statue.is_active and is_equal_approx(g.knife.infusion_damage, 5.0),
			"Feuer-Spirit + Statue wiederhergestellt")
	_check(slice.campfire.is_lit() and slice.blacksmith.level == 2 and slice.blacksmith._expanded.visible,
			"Basis wiederhergestellt")
	_check(is_equal_approx(g.knife.min_damage, 21.6) and is_equal_approx(g.health.max_hp, 168.0)
			and is_equal_approx(g.health.hp, 77.0), "Gear-Stufen + HP")
	_check(g.global_position.distance_to(Vector3(3, 1.2, -20)) < 0.3 and is_equal_approx(g.view_yaw(), 1.25),
			"Position + Blickrichtung")
	_check(g.progress.materials.erz_splitter == 4, "Vorrat")
	_check(slice.collected_nodes == collected and not slice.has_node("Field/Pickups/Holz01")
			and slice.has_node("Field/Pickups/Erz01"), "Eingesammelte Knoten bleiben weg")
	_check(g._spawn.is_equal_approx(slice.campfire.respawn_point()), "Checkpoint wiederhergestellt")


func _test_pause_menu() -> void:
	print("Pause-Menue")
	var menu := slice.get_node("PauseMenu") as PauseMenu
	await _key(KEY_ESCAPE)
	_check(menu.is_open() and get_paused() and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "ESC pausiert, Maus frei")
	_check(menu._list.get_child_count() == 5, "5 Eintraege")
	await _key(KEY_ESCAPE)
	_check(not menu.is_open() and not get_paused(), "ESC: weiterspielen")
	menu.open()
	menu._show(PauseMenu.View.LOAD)
	var slots := menu._list.get_children()
	_check((slots[0] as Button).text.contains("Slot 1") and (slots[1] as Button).disabled, "Laden: leere Slots gesperrt")
	menu.new_attempt()
	await _await_new_scene()
	_check(not get_paused() and not slice.companion.unlocked and slice.campfire.level == 0
			and g.progress.gear_levels.knife == 0 and slice.has_node("Field/Pickups/Holz01"), "Neuer Versuch: frischer Zustand")


# --- Helfer -------------------------------------------------------------------
func _await_new_scene() -> void:
	var old := slice
	for i in 60:
		await process_frame
		if current_scene != null and current_scene != old and current_scene.is_node_ready():
			break
	await _frames(3)
	_bind(current_scene)


func _put(p: Vector3) -> void:
	g.teleport(p, g.view_yaw())
	await _frames(6)


## Guardian dist m vor den Gegner stellen, Blick auf ihn.
func _face_enemy(e: ShadeEnemy, dist: float) -> void:
	var away := Vector3(0, 0, 1)
	var p := e.global_position + away * dist + Vector3(0, 1.2, 0)
	g.teleport(p, atan2(away.x, away.z))
	await _frames(2)


func _give(cost: Dictionary) -> void:
	for id: String in cost:
		g.progress.add_material(id, cost[id])


func _clear_saves() -> void:
	for slot in range(1, 6):
		DirAccess.remove_absolute(SaveManager.slot_path(slot))


func _cast(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1, [g.get_rid()])
	return g.get_world_3d().direct_space_state.intersect_ray(q)


func _key(key: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.physical_keycode = key
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await process_frame
	await process_frame


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [FAIL] ") + label)
	if not ok:
		_fails += 1


func get_paused() -> bool:
	return paused
