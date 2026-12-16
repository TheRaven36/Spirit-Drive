extends SceneTree
## Headless-Test fuer das Spirit-System (Phase 2A):
## 9 Spirit-Ressourcen, 3er-Roster (Feld 1/2/3, Waffen-Sockel Q/E) inkl. Signale,
## Saeulen-Multiplikatoren, Waffen-Spirit im Messer und Minimal-HUD.
## Aufruf: godot --headless --path . --script res://tests/spirit_system_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

var _fails := 0
var world: Node
var arena: Node
var g: GuardianController
var roster: SpiritRosterComponent
var hud: MinimalHUD

var _field_events: Array[SpiritData] = []
var _weapon_events: Array[SpiritData] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_resources()
	_test_pillar_matrix()

	world = load("res://scenes/training_cave.tscn").instantiate()
	root.add_child(world)
	arena = world.get_node("Areas/TestArena")
	g = world.get_node("Guardian")
	roster = g.get_node("SpiritRoster")
	hud = world.get_node("MinimalHUD")
	# Feld-Spirit-KI aus (Bodyguard wuerde den Messer-Test-Dummy treffen); Daten-Bindung bleibt.
	g.get_node("SpiritEntity").set_physics_process(false)
	roster.field_spirit_changed.connect(func(s: SpiritData) -> void: _field_events.append(s))
	roster.weapon_spirit_changed.connect(func(s: SpiritData) -> void: _weapon_events.append(s))
	await _frames(20)

	await _test_input_map()
	await _test_field_switching()
	await _test_weapon_socket()
	await _test_weapon_damage()
	await _test_set_roster()
	await _test_hud_slots()
	await _test_hud_hooks()
	await _test_hud_health()
	await _test_controls_overlay()
	await _test_damage_numbers()
	await _test_armor_break()
	_test_giant_affinities()

	print("SPIRIT TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


# --- Ressourcen -----------------------------------------------------------
func _test_resources() -> void:
	print("9 Spirit-Ressourcen")
	var all := SpiritLibrary.load_all()
	_check(all.size() == 9 and not all.has(null), "alle 9 .tres laden (%d)" % all.size())
	var elements := {}
	var colors := {}
	var per_pillar := {}
	var ok_fields := true
	for s in all:
		if s == null:
			continue
		elements[s.element] = true
		colors[s.theme_color.to_html()] = true
		per_pillar[s.pillar] = per_pillar.get(s.pillar, 0) + 1
		ok_fields = ok_fields and s.is_consistent() and s.spirit_name != "" \
				and s.special_effect_tag != "" and s.weapon_damage_multiplier == 1.0 \
				and s.evolution_stage == SpiritData.EvolutionStage.CORE
	_check(elements.size() == 9, "jedes Element genau einmal")
	_check(colors.size() == 9, "9 eindeutige Signalfarben")
	_check(per_pillar.get(SpiritData.Pillar.NATURE, 0) == 3 and per_pillar.get(SpiritData.Pillar.ORDER, 0) == 3
			and per_pillar.get(SpiritData.Pillar.CYCLE, 0) == 3, "je 3 Spirits pro Saeule")
	_check(ok_fields, "Saeule passt zum Element, Name/Tag gesetzt, Stufe CORE, Multiplikator 1.0")
	var tags := {
		SpiritData.Element.FIRE: "burn", SpiritData.Element.WATER: "slow",
		SpiritData.Element.EARTH: "stagger", SpiritData.Element.LIGHT: "blind",
		SpiritData.Element.SHADOW: "crit_dive", SpiritData.Element.BALANCE: "equilibrium",
		SpiritData.Element.LIFE: "lifesteal", SpiritData.Element.TIME: "echo_hit",
		SpiritData.Element.DEATH: "armor_decay",
	}
	var tags_ok := true
	for e: int in tags:
		tags_ok = tags_ok and SpiritLibrary.get_spirit(e).special_effect_tag == tags[e]
	_check(tags_ok, "Effekt-Tags je Element korrekt")


func _test_pillar_matrix() -> void:
	print("Saeulen-Multiplikator (NATURE > ORDER > CYCLE > NATURE)")
	var N := SpiritData.Pillar.NATURE
	var O := SpiritData.Pillar.ORDER
	var C := SpiritData.Pillar.CYCLE
	var m := SpiritRosterComponent.pillar_multiplier
	_check(m.call(N, O) == 1.5, "NATURE vs ORDER = 1.5x")
	_check(m.call(O, C) == 1.5, "ORDER vs CYCLE = 1.5x")
	_check(m.call(C, N) == 1.5, "CYCLE vs NATURE = 1.5x")
	_check(m.call(O, N) == 0.75 and m.call(C, O) == 0.75 and m.call(N, C) == 0.75, "Nachteil = 0.75x")
	_check(m.call(N, N) == 1.0 and m.call(O, O) == 1.0 and m.call(C, C) == 1.0, "gleiche Saeule = 1.0x")


# --- Roster ---------------------------------------------------------------
func _test_input_map() -> void:
	print("Input-Map")
	var ok := true
	for a in ["field_spirit_1", "field_spirit_2", "field_spirit_3", "cycle_weapon_spirit_prev",
			"cycle_weapon_spirit_next", "toggle_controls_overlay"]:
		ok = ok and InputMap.has_action(a)
	_check(ok, "Spirit-Actions registriert")
	_check(_key_matches("cycle_weapon_spirit_prev", KEY_Q) and _key_matches("cycle_weapon_spirit_next", KEY_E),
			"Q = prev, E = next")
	_check(_key_matches("field_spirit_1", KEY_1) and _key_matches("field_spirit_3", KEY_3), "1 / 3 belegt")


func _test_field_switching() -> void:
	print("Feld-Spirit (1 / 2 / 3)")
	_check(roster.spirits.size() == 3 and roster.active_field_spirit_index == 0
			and roster.weapon_socket_spirit_index == 0, "Start: 3 Spirits, Feld = Waffe = Slot 1")
	var entity: SpiritEntity = g.get_node("SpiritEntity")
	_field_events.clear()
	await _key(KEY_2)
	_check(roster.active_field_spirit_index == 1, "Taste 2 -> Slot 2 aufs Feld")
	_check(_field_events.size() == 1 and _field_events[0] == roster.spirits[1],
			"Signal field_spirit_changed mit Slot-2-Daten")
	_check(entity.spirit == roster.spirits[1], "Feld-Spirit folgt dem Signal")
	await _key(KEY_2)
	_check(_field_events.size() == 1, "gleiche Taste erneut = kein doppeltes Signal")
	await _key(KEY_3)
	_check(roster.active_field_spirit_index == 2 and _field_events.size() == 2
			and _field_events[1] == roster.spirits[2], "Taste 3 -> Slot 3")
	await _key(KEY_1)
	_check(roster.active_field_spirit_index == 0 and _field_events[-1] == roster.spirits[0], "Taste 1 -> Slot 1")
	_check(roster.weapon_socket_spirit_index == 0 and _weapon_events.is_empty(),
			"Feld-Wechsel aendert den Waffen-Sockel nicht")


func _test_weapon_socket() -> void:
	print("Waffen-Sockel (Q / E)")
	_weapon_events.clear()
	await _key(KEY_E)
	_check(roster.weapon_socket_spirit_index == 1 and _weapon_events.size() == 1
			and _weapon_events[0] == roster.spirits[1], "E -> naechster Spirit + Signal")
	_check(g.knife.weapon_spirit == roster.spirits[1] and g.knife.trail_color == roster.spirits[1].theme_color,
			"Messer: Element + Trail-Farbe uebernommen")
	await _key(KEY_E)
	_check(roster.weapon_socket_spirit_index == 2, "E -> Slot 3")
	await _key(KEY_E)
	_check(roster.weapon_socket_spirit_index == SpiritRosterComponent.SOCKET_NONE
			and roster.weapon_spirit() == null and _weapon_events[-1] == null, "E -> leere Waffe (NONE) + Signal")
	_check(g.knife.weapon_spirit == null and g.knife.trail_color == KnifeCombat.STEEL_COLOR,
			"Messer: reiner Stahl, Trail silber")
	await _process_frames(1)
	_check(not hud.slots[0].is_weapon and not hud.slots[1].is_weapon and not hud.slots[2].is_weapon,
			"HUD: kein Slot mit Waffen-Indikator")
	await _key(KEY_E)
	_check(roster.weapon_socket_spirit_index == 0 and _weapon_events.size() == 4, "E wickelt um (leer -> 1)")
	await _key(KEY_Q)
	_check(roster.weapon_socket_spirit_index == SpiritRosterComponent.SOCKET_NONE, "Q rueckwaerts (1 -> leer)")
	await _key(KEY_Q)
	_check(roster.weapon_socket_spirit_index == 2 and _weapon_events[-1] == roster.spirits[2],
			"Q rueckwaerts (leer -> 3)")
	await _key(KEY_Q)
	_check(roster.weapon_socket_spirit_index == 1, "Q -> Slot 2")
	_check(roster.active_field_spirit_index == 0, "Sockel-Wechsel aendert den Feld-Spirit nicht")
	roster.set_weapon_spirit(0)
	await _frames(1)


func _test_weapon_damage() -> void:
	print("Waffen-Spirit im Schaden")
	var fire: SpiritData = roster.spirits[0]
	_check(fire.pillar == SpiritData.Pillar.NATURE and g.knife.weapon_spirit == fire, "Feuer gesockelt")
	var scr := GDScript.new()
	scr.source_code = "extends Node\nvar p := 0\nfunc get_spirit_pillar() -> int:\n\treturn p\n"
	scr.reload()
	var foe: Node = scr.new()
	foe.p = SpiritData.Pillar.ORDER
	_check(is_equal_approx(g.knife.element_multiplier(foe), 1.5), "Feuer vs ORDER-Ziel = 1.5x")
	foe.p = SpiritData.Pillar.CYCLE
	_check(is_equal_approx(g.knife.element_multiplier(foe), 0.75), "Feuer vs CYCLE-Ziel = 0.75x (Nachteil)")
	foe.p = SpiritData.Pillar.NATURE
	_check(is_equal_approx(g.knife.element_multiplier(foe), 1.0), "Feuer vs NATURE-Ziel = 1.0x")
	foe.p = SpiritData.Pillar.ORDER
	roster.set_weapon_spirit(2)  # Leben (CYCLE) vs ORDER -> Nachteil
	_check(is_equal_approx(roster.weapon_multiplier_against(SpiritData.Pillar.NATURE), 1.5)
			and is_equal_approx(g.knife.element_multiplier(foe), 0.75), "Leben: 1.5x gegen NATURE, 0.75x gegen ORDER")
	await _test_steel(foe)
	foe.free()
	roster.set_weapon_spirit(0)
	# Echter Treffer am Dummy (ohne Saeule): Tag am Treffer, Schaden unveraendert.
	var d: TrainingDummy = null
	for c in arena.get_children():
		if c is TrainingDummy and (c as Node3D).global_position.distance_to(Vector3(7, 1, -20)) < 1.0:
			d = c
	g._release_all_hooks()
	g.global_position = Vector3(7, 1.2, -17.8)
	g.velocity = Vector3.ZERO
	g._yaw = 0.0
	g._pitch = -0.1
	g._vel_history.clear()
	g.reset_physics_interpolation()
	await _frames(4)
	var hp0 := d.hp
	Input.action_press("attack")
	await _frames(2)
	Input.action_release("attack")
	await _frames(15)
	var h := g.knife.last_hit
	_check(hp0 - d.hp > 0.0 and h.get("effect_tag", "") == "burn" and h.get("element", "") == "FIRE",
			"Treffer traegt Element + Tag (burn)")
	var nums := world.get_node("DamageNumbers").get_children()
	_check(not nums.is_empty() and nums[-1] is DamageNumber
			and (nums[-1] as DamageNumber).world_pos == h.get("hit_position", Vector3.INF)
			and KnifeCombat.part_distance(d.get_node("Shape"), h.hit_position) < 0.05,
			"Damage-Number an der Trefferstelle der Hitbox")
	_check(absf((hp0 - d.hp) - g.knife.min_damage) < 0.6 and is_equal_approx(h.get("element_mult", 0.0), 1.0),
			"neutrales Ziel = Basis-Schaden (%.1f)" % (hp0 - d.hp))
	await _frames(30)


## Leere Waffe: Saeule egal, +15 % nur bei High-Speed. Vergleich ueber den Rohschaden.
func _test_steel(foe: Node) -> void:
	var k := g.knife
	roster.set_weapon_spirit(SpiritRosterComponent.SOCKET_NONE)
	k._swing_velocity = Vector3(0, 0, -30)
	foe.p = SpiritData.Pillar.CYCLE
	var cycle_m := k.element_multiplier(foe)
	foe.p = SpiritData.Pillar.ORDER
	_check(is_equal_approx(k.element_multiplier(foe), 1.15) and is_equal_approx(cycle_m, 1.15),
			"Stahl @ 30 m/s: 1.15x, Saeule des Ziels ignoriert")
	k._swing_velocity = Vector3(0, 0, -5)
	_check(is_equal_approx(k.element_multiplier(foe), 1.0) and not k.is_steel_bonus(), "Stahl @ 5 m/s: 1.0x")
	# Echter Treffer-Rohschaden: Stahl vs. Feuer am neutralen Dummy, gleiches Tempo
	var d := _dummy(Vector3(-7, 1, -24))
	k._swing_velocity = Vector3(0, 0, -30)
	k._deal(d, 1.0, Vector3.FORWARD, d.get_lock_point())
	var steel_raw: float = k.last_hit.raw_damage
	_check(k.last_hit.get("steel_bonus", false), "Treffer markiert steel_bonus")
	roster.set_weapon_spirit(0)
	k._deal(d, 1.0, Vector3.FORWARD, d.get_lock_point())
	_check(is_equal_approx(steel_raw / k.last_hit.raw_damage, 1.15),
			"High-Speed-Treffer: Stahl = Feuer x 1.15 (%.1f / %.1f)" % [steel_raw, k.last_hit.raw_damage])
	d.hp = d.max_hp
	k._swing_velocity = Vector3.ZERO


func _dummy(p: Vector3) -> TrainingDummy:
	for c in arena.get_children():
		if c is TrainingDummy and (c as Node3D).global_position.distance_to(p) < 1.0:
			return c
	return null


func _test_set_roster() -> void:
	print("Roster-Auswahl")
	var old := roster.spirits.duplicate()
	var bad: Array[SpiritData] = [SpiritLibrary.get_spirit(SpiritData.Element.WATER)]
	_check(not roster.set_roster(bad), "falsche Groesse wird abgelehnt")
	var pick: Array[SpiritData] = [
		SpiritLibrary.get_spirit(SpiritData.Element.WATER),
		SpiritLibrary.get_spirit(SpiritData.Element.BALANCE),
		SpiritLibrary.get_spirit(SpiritData.Element.TIME),
	]
	_field_events.clear()
	_weapon_events.clear()
	_check(roster.set_roster(pick) and roster.spirits[1].element == SpiritData.Element.BALANCE
			and _field_events.size() == 1 and _weapon_events.size() == 1, "neues 3er-Roster + Signale")
	_check(roster.reserve_indices() == [1, 2], "Reserve = nicht benutzte Slots")
	var restore: Array[SpiritData] = []
	restore.assign(old)
	roster.set_roster(restore)
	await _frames(1)


# --- HUD ------------------------------------------------------------------
func _test_hud_slots() -> void:
	print("HUD: Spirit-Slots")
	roster.set_field_spirit(1)
	roster.set_weapon_spirit(2)
	await _process_frames(1)
	var ok_col := true
	for i in 3:
		ok_col = ok_col and hud.slots[i].spirit == roster.spirits[i]
	_check(ok_col, "3 Slots zeigen die Roster-Spirits (theme_color)")
	_check(not hud.slots[0].is_field and hud.slots[1].is_field and not hud.slots[2].is_field,
			"Feld-Highlight nur auf Slot 2")
	_check(not hud.slots[0].is_weapon and not hud.slots[1].is_weapon and hud.slots[2].is_weapon,
			"Waffen-Kern nur auf Slot 3")
	await _key(KEY_1)
	await _key(KEY_Q)
	_check(hud.slots[0].is_field and hud.slots[1].is_weapon, "HUD folgt Tasten-Wechseln")
	roster.set_weapon_spirit(0)


func _test_hud_hooks() -> void:
	print("HUD: Haken-Indikatoren")
	var L := hud.hook_left_ind
	var R := hud.hook_right_ind
	await _process_frames(1)
	_check(L.is_ready() and R.is_ready() and L.ratio == 1.0, "Start: beide Haken bereit")
	var fired: Array = []
	g.hook_fired.connect(func(h: GrappleHook) -> void: fired.append(h), CONNECT_ONE_SHOT)
	g.hook_left.attach(g.global_position + Vector3(0, 10, -5), null, g.global_position)
	await _process_frames(1)
	_check(fired.size() == 1 and fired[0] == g.hook_left, "Signal hook_fired (links)")
	_check(L.active and L.ratio == 0.0 and not L.is_ready() and R.is_ready(), "abgefeuert = links ausgegraut")
	g.hook_left.release()
	await _frames(int(g.hook_cooldown * 30.0))
	await _process_frames(1)
	_check(not L.active and L.ratio > 0.1 and L.ratio < 0.95, "Cooldown fuellt sich auf (%.2f)" % L.ratio)
	_check(g._take_free_hip() == g.hook_right, "Werfer im Cooldown wird uebersprungen")
	await _frames(int(g.hook_cooldown * 60.0) + 2)
	await _process_frames(1)
	_check(L.is_ready() and L.ratio == 1.0, "nach Cooldown wieder bereit")


func _test_hud_health() -> void:
	print("HUD: HP-Balken")
	var hp: HealthComponent = g.get_node("Health")
	_check(hud.hp_bar.visible and hud.hp_bar.value == hp.max_hp, "voll beim Start")
	hp.take_damage(25.0)
	_check(is_equal_approx(hud.hp_bar.value, hp.max_hp - 25.0), "Schaden senkt den Balken")
	hp.reset()
	_check(hud.hp_bar.value == hp.max_hp, "Reset fuellt auf")


func _test_controls_overlay() -> void:
	print("HUD: Steuerungs-Overlay (+)")
	_check(not hud.controls_overlay.visible, "standardmaessig unsichtbar")
	await _key(KEY_PLUS, true)
	_check(hud.controls_overlay.visible, "+ blendet ein")
	_check(hud._controls_grid.get_child_count() == MinimalHUD.CONTROLS.size() * 2, "Belegung gelistet")
	await _key(KEY_PLUS, true)
	_check(not hud.controls_overlay.visible, "+ erneut blendet aus")
	await _key(KEY_KP_ADD)
	_check(hud.controls_overlay.visible, "Num+ funktioniert auch")
	await _key(KEY_KP_ADD)
	_check(MinimalHUD.key_text(&"cycle_weapon_spirit_next") == "E", "Tastennamen aus der InputMap")


func _test_damage_numbers() -> void:
	print("Damage-Numbers")
	var M := DamageNumberManager
	_check(is_equal_approx(M.scale_for(400.0), 2.0) and is_equal_approx(M.scale_for(800.0), 2.0),
			"400+ Schaden = 2.0x")
	_check(is_equal_approx(M.scale_for(20.0), 1.05) and is_equal_approx(M.scale_for(0.0), 1.0),
			"20 Schaden = 1.05x (Basis 1.0x)")
	_check(is_equal_approx(M.scale_for(400.0) / M.scale_for(0.0), 2.0), "Skala: doppelt so gross")
	var c20 := M.color_for(20.0)
	var c200 := M.color_for(200.0)
	var c400 := M.color_for(400.0)
	_check(c400.is_equal_approx(Color(1.0, 0.1, 0.1)), "400 = Karmesin %s" % c400)
	_check(c20.r == 1.0 and c20.g > 0.95 and c20.b > 0.8, "20 = fast weiss %s" % c20)
	_check(c200.r == 1.0 and c200.g < c20.g and c200.g > c400.g and c200.b < 0.3,
			"200 = Gelb/Orange dazwischen %s" % c200)
	var mgr: DamageNumberManager = world.get_node("DamageNumbers")
	var n := mgr.spawn(400.0, g.global_position + Vector3(0, 1, -5))
	_check(n != null and n.text == "400" and n.get_theme_color("font_color") == c400
			and n.get_theme_constant("outline_size") > 0, "Zahl, Farbe und schwarze Outline")
	await process_frame
	_check(n.scale.x < 1.3 * 2.0 and n.scale.x >= 0.3 * 2.0 - 0.01, "Pop startet klein (%.2f)" % n.scale.x)
	var peak := 0.0
	for i in 15:  # 0.25 s: Pop (0.08 s) + Einschwingen (0.1 s)
		await physics_frame
		peak = maxf(peak, n.scale.x)
	_check(peak > 2.2 and is_equal_approx(n.scale.x, 2.0), "Overshoot (max %.2f) -> 2.0x" % peak)
	var y0 := n.position.y
	await _frames(10)
	_check(n.position.y < y0, "driftet nach oben")
	await _frames(50)
	# Zeitbasis = Alter der Zahl (Tween-/Prozess-Zeit, headless nicht synchron zu Physik-Frames).
	await _until_age(n, 2.4)
	_check(n.modulate.a == 1.0, "bis 2.5 s voll sichtbar (alpha %.2f)" % n.modulate.a)
	await _until_age(n, 2.75)
	_check(absf(n.modulate.a - 0.5) < 0.1, "2.5 - 3.0 s schnelles Ausfaden (alpha %.2f bei 2.75 s)" % n.modulate.a)
	await _until_age(n, 2.9)
	_check(is_instance_valid(n), "lebt bis kurz vor 3.0 s")
	await _until_age(n, 3.2)
	_check(not is_instance_valid(n), "nach 3.0 s entfernt")
	_test_number_separation(mgr)


## Gleichzeitige Treffer an derselben Stelle: keine zwei Zahlen ueberlappen (auch Krits nicht).
func _test_number_separation(mgr: DamageNumberManager) -> void:
	for c in mgr.get_children():
		c.free()
	var cam := g.camera
	var pos := g.global_position + Vector3(0, 1, -8)
	var nums: Array[DamageNumber] = []
	for dmg in [400.0, 380.0, 50.0, 20.0, 300.0, 120.0, 420.0, 90.0]:
		nums.append(mgr.spawn(dmg, pos))
	_check(nums[0].world_pos == pos, "erste Zahl exakt an der Trefferstelle")
	# Pruefung auf dem Bildschirm: Text-Rechtecke (Endgroesse) duerfen sich nicht schneiden.
	var to_cam := cam.global_transform.affine_inverse()
	var depth := -(to_cam * pos).z
	var overlaps := 0
	var max_px := 0.0
	var same_depth := true
	var base_px := cam.unproject_position(pos)
	for i in nums.size():
		var ci := cam.unproject_position(nums[i].display_pos())
		max_px = maxf(max_px, cam.unproject_position(nums[i].world_pos).distance_to(base_px))
		same_depth = same_depth and absf(-(to_cam * nums[i].world_pos).z - depth) < 0.01
		for j in range(i + 1, nums.size()):
			var d := (cam.unproject_position(nums[j].display_pos()) - ci).abs()
			var need := nums[i].half_extent() + nums[j].half_extent()
			if d.x < need.x and d.y < need.y:
				overlaps += 1
	_check(overlaps == 0, "8 Zahlen am selben Punkt: keine Ueberlappung auf dem Bildschirm (Krits 2x gross)")
	_check(same_depth and max_px < 400.0, "Versatz in der Bildebene (gleiche Tiefe), kompakt (max %.0f px)" % max_px)
	var far := mgr.spawn(100.0, pos + Vector3(20, 0, 0))
	_check(far.world_pos == pos + Vector3(20, 0, 0), "freie Stelle: kein Versatz")
	for c in mgr.get_children():
		c.free()


func _until_age(n: DamageNumber, t: float) -> void:
	while is_instance_valid(n) and n._age < t:
		await process_frame


## Ruestung: Stahl 1.5x gegen Panzerung, Elemente prallen ab; gebrochen -> Saeulen-Vorteil voll.
## Wasser-Riese = NATURE -> Leben (CYCLE, Slot 3) hat Vorteil.
func _test_armor_break() -> void:
	print("Armor-Break (reiner Stahl)")
	var k := g.knife
	var giant: TrainingGiant = arena.get_node("GiantLarge")
	_check(giant.is_armored() and giant.armor_integrity == 500.0, "Riese gepanzert (500)")
	k._swing_velocity = Vector3.ZERO
	roster.set_weapon_spirit(SpiritRosterComponent.SOCKET_NONE)
	var steel_m := k.element_multiplier(giant)
	roster.set_weapon_spirit(2)
	var life_m := k.element_multiplier(giant)
	roster.set_weapon_spirit(0)
	var fire_m := k.element_multiplier(giant)
	_check(is_equal_approx(steel_m, 1.5) and is_equal_approx(fire_m, 1.0) and is_equal_approx(life_m, 1.0),
			"gepanzert: Stahl 1.5x, Leben/Feuer 1.0x (Saeulen-Vorteil prallt ab)")
	# Echte Treffer: Schaden geht in die Ruestung, HP bleiben
	var hp0 := giant.hp
	var a0 := giant.armor_integrity
	k._deal(giant, 1.0, Vector3.FORWARD, giant.global_position)
	var fire_armor := a0 - giant.armor_integrity
	roster.set_weapon_spirit(SpiritRosterComponent.SOCKET_NONE)
	a0 = giant.armor_integrity
	k._deal(giant, 1.0, Vector3.FORWARD, giant.global_position)
	var steel_armor := a0 - giant.armor_integrity
	_check(giant.hp == hp0 and k.last_hit.get("armor_hit", false), "Treffer gehen in die Ruestung, HP unveraendert")
	_check(absf(steel_armor / fire_armor - 1.5) < 0.01,
			"Stahl bricht Ruestung 1.5x schneller (%.2f vs %.2f)" % [steel_armor, fire_armor])
	# Brechen
	var broken := [false]
	giant.armor_broken.connect(func() -> void: broken[0] = true, CONNECT_ONE_SHOT)
	giant.armor_integrity = 1.0
	k._deal(giant, 1.0, Vector3.FORWARD, giant.global_position)
	_check(broken[0] and not giant.is_armored() and giant.hp < hp0, "Armor-Broken: Signal, Restschaden auf HP")
	_check(is_equal_approx(k.element_multiplier(giant), 1.0), "gebrochen: Stahl ohne Ruestungs-Bonus 1.0x")
	roster.set_weapon_spirit(2)
	_check(is_equal_approx(k.element_multiplier(giant), 1.5), "gebrochen: Leben vs NATURE voller Vorteil 1.5x")
	roster.set_weapon_spirit(0)
	var cyc := SpiritData.Pillar.CYCLE
	_check(is_equal_approx(SpiritRosterComponent.pillar_factor_against(cyc, giant), 1.5)
			and is_equal_approx(SpiritRosterComponent.pillar_factor_against(cyc, arena.get_node("TitanColossus")), 1.0),
			"Feld-Spirit (CYCLE): gepanzerter Titan 1.0x, gebrochener Riese 1.5x")
	giant.hp = giant.max_hp
	giant.armor_integrity = giant.max_armor


## Elementar-Riesen: festes NATURE-Element + Glow in der Spirit-Signalfarbe; Treffer wenden den
## Saeulen-Faktor des Sockels an und erscheinen als Damage-Number.
func _test_giant_affinities() -> void:
	print("Elementar-Riesen")
	var expect := {
		"TrainingGiant": SpiritData.Element.FIRE, "GiantLarge": SpiritData.Element.WATER,
		"TitanColossus": SpiritData.Element.EARTH,
	}
	for giant_name: String in expect:
		var gi: TrainingGiant = arena.get_node(giant_name)
		var col := SpiritLibrary.get_spirit(expect[giant_name]).theme_color
		_check(gi.element == expect[giant_name] and gi.get_spirit_pillar() == SpiritData.Pillar.NATURE
				and gi.element_color() == col and gi._mat.emission.is_equal_approx(col * TrainingGiant.GLOW_ENERGY),
				"%s: %s (NATURE), Glow %s" % [gi.display_name, SpiritData.Element.keys()[gi.element], col.to_html(false)])
	var fire_giant: TrainingGiant = arena.get_node("TrainingGiant")
	fire_giant.armor_integrity = 0.0
	var mgr: DamageNumberManager = world.get_node("DamageNumbers")
	var k := g.knife
	k._swing_velocity = Vector3.ZERO
	# Sockel -> erwarteter Faktor gegen NATURE: Feuer 1.0, Licht (ORDER) 0.75, Leben (CYCLE) 1.5
	for case: Array in [[0, 1.0], [1, 0.75], [2, 1.5]]:
		roster.set_weapon_spirit(case[0])
		var before := mgr.get_child_count()
		k._deal(fire_giant, 1.0, Vector3.FORWARD, fire_giant.global_position + Vector3(0, 8, 2))
		var num := mgr.get_child(mgr.get_child_count() - 1) as DamageNumber
		_check(is_equal_approx(k.last_hit.element_mult, case[1]) and mgr.get_child_count() == before + 1
				and num.text == str(roundi(k.last_hit.damage)),
				"%s vs Feuer-Riese: x%.2f -> Zahl %s" % [roster.weapon_spirit().spirit_name, case[1], num.text])
	roster.set_weapon_spirit(0)
	fire_giant.hp = fire_giant.max_hp
	fire_giant.armor_integrity = fire_giant.max_armor
	for c in mgr.get_children():
		c.free()


# --- Helfer ---------------------------------------------------------------
func _key_matches(action: String, key: Key) -> bool:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = true
	return InputMap.event_is_action(ev, action, true)


## Echter Tastendruck durch die Engine (Input -> _unhandled_input).
func _key(key: Key, label_only := false) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		if not label_only:
			ev.physical_keycode = key
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await _process_frames(1)
	await _frames(1)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _process_frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [FAIL] ") + label)
	if not ok:
		_fails += 1
