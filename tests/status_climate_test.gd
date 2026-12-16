extends SceneTree
## Headless-Test Deep Dive 2, Teil 3: Status-Zustaende am Ziel (Vergabe, Dauer, Visuals),
## Elementar-Combos (Durchnaesst + Blitz, Brennend + Frost/Schock, Splash) und das Klima-System
## (Hitze-Stufen mit HP-Verlust, Kaelte-Stufen mit Tempo-Bremse, Konter, Erholung).
## Aufruf: godot --headless --path . --script res://tests/status_climate_test.gd
## Exit-Code 0 = alles ok, 1 = Fehler.

const S := StatusEffects.Status
const NEAR_FOCUS := Vector3(3, 1.2, -30)

var _fails := 0
var world: Node
var arena: Node
var g: GuardianController
var sp: SpiritEntity
var climate: ClimateComponent


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	world = load("res://scenes/training_cave.tscn").instantiate()
	root.add_child(world)
	arena = world.get_node("Areas/TestArena")
	g = world.get_node("Guardian")
	sp = g.get_node("SpiritEntity")
	climate = g.climate
	await _frames(20)
	await _place(Vector3(-10, 1.2, -8))  # Spirit soll die Test-Dummies nicht angreifen

	await _test_status_apply()
	await _test_status_visuals()
	await _test_combos()
	await _test_burn_and_weakened()
	await _test_spirit_combo()
	_test_temperature()
	await _test_heat()
	_test_cold()
	_test_counters()

	print("STATUS CLIMATE TEST: %s" % ("OK" if _fails == 0 else "%d FEHLER" % _fails))
	quit(1 if _fails > 0 else 0)


func _test_status_apply() -> void:
	print("Status-Vergabe")
	var dummy := _dummy_near(Vector3(0, 18, -60))
	_check(StatusEffects.of(dummy, false) == null, "ohne Treffer keine Komponente")
	var fx := StatusEffects.of(dummy)
	_check(fx != null and fx.get_parent() == dummy and StatusEffects.of(dummy) == fx, "lazy angelegt, eine pro Ziel")
	_check(fx.apply(S.WET, 1.0).is_empty() and fx.has(S.WET), "Durchnaesst liegt")
	_check(fx.names() == PackedStringArray(["Durchnaesst"]), "lesbarer Name")
	await _frames(70)
	_check(not fx.has(S.WET), "laeuft nach seiner Dauer ab (zeitlich begrenzt)")


func _test_status_visuals() -> void:
	print("Visuals am Monster")
	var dummy := _dummy_near(Vector3(0, 18, -60))
	var fx := StatusEffects.of(dummy)
	var mat := (dummy.get_node("Mesh") as MeshInstance3D).material_override as StandardMaterial3D
	var base := mat.albedo_color
	fx.apply(S.WET)
	var wet := mat.albedo_color
	_check(wet.get_luminance() < base.get_luminance() and wet.b > base.b, "Durchnaesst: dunkler + blaeulich gefaerbt")
	_check(_emitter(fx, "Durchnaesst") != null and _emitter(fx, "Durchnaesst").gravity.y < 0.0,
			"Durchnaesst: abtropfende Partikel")
	fx.apply(S.WEAKENED)
	_check(_emitter(fx, "Geschwaecht") != null and fx.get_child_count() == 2, "pro Zustand genau ein Emitter")
	_check(_emitter(fx, "Durchnaesst").amount <= StatusEffects.PARTICLES, "wenige Partikel (%d)" % StatusEffects.PARTICLES)
	fx.clear()
	await process_frame
	_check(mat.albedo_color.is_equal_approx(base), "Farbe zurueck nach Ablauf")
	await _frames(2)
	_check(_emitter(fx, "Durchnaesst") == null and _emitter(fx, "Geschwaecht") == null, "Emitter wieder entfernt")


func _test_combos() -> void:
	print("Combos")
	var dummy := _dummy_near(Vector3(0, 18, -60))
	var fx := StatusEffects.of(dummy)
	var combos := []
	fx.combo_triggered.connect(func(n: String, m: float) -> void: combos.append([n, m]))
	fx.apply(S.WET)
	var r := fx.apply(S.CHARGED)
	_check(r.get("name") == "Kurzschluss" and r.get("mult") == 2.0 and combos.size() == 1,
			"Durchnaesst + Blitz/Entladung = Kurzschluss (x2.0)")
	_check(not fx.has(S.WET) and not fx.has(S.CHARGED), "beide Zustaende verbraucht")
	fx.apply(S.BURNING)
	_check(fx.apply(S.FROST).get("name") == "Thermoschock", "Brennend + Frost = Thermoschock")
	fx.apply(S.BURNING)
	_check(fx.apply(S.CHARGED).get("name") == "Ueberladung", "Brennend + Schock = Ueberladung")
	fx.apply(S.CHARGED)
	_check(fx.apply(S.WET).get("name") == "Kurzschluss", "Reihenfolge egal (Geladen + Nass)")
	_check(fx.apply(S.WEAKENED).is_empty() and fx.apply(S.WEAKENED).is_empty(), "ohne Partner keine Combo")
	await process_frame
	_check(fx.get_children().any(func(c: Node) -> bool: return c.name.begins_with("Combo_")),
			"Combo-Funkenstoss am Ziel")
	fx.clear()


func _test_burn_and_weakened() -> void:
	print("Brennend (DoT) + Geschwaecht")
	var dummy := _dummy_near(Vector3(0, 18, -60))
	var fx := StatusEffects.of(dummy)
	var hp0 := dummy.hp
	fx.apply(S.BURNING, 2.0)
	await _frames(125)
	var burned := hp0 - dummy.hp
	_check(burned >= StatusEffects.BURN_DPS * 1.5 and burned <= StatusEffects.BURN_DPS * 2.0 + 0.1,
			"Brennend tickt Schaden (%.0f in 2 s)" % burned)
	_check(StatusEffects.damage_taken_mult(dummy) == 1.0, "ohne Geschwaecht 1.0x")
	fx.apply(S.WEAKENED)
	_check(StatusEffects.damage_taken_mult(dummy) == StatusEffects.WEAKENED_TAKEN, "Geschwaecht: x%.2f Schaden" % StatusEffects.WEAKENED_TAKEN)
	fx.clear()


func _test_spirit_combo() -> void:
	print("Spirit-Faehigkeit loest Combo aus (+ Splash)")
	var fire := SpiritLibrary.get_spirit(SpiritData.Element.FIRE)
	var water := SpiritLibrary.get_spirit(SpiritData.Element.WATER)
	var entladung := fire.ability_pool.filter(func(a: SpiritAbility) -> bool: return a.status == S.CHARGED)[0] as SpiritAbility
	var flut := water.ability_pool.filter(func(a: SpiritAbility) -> bool: return a.splash_radius > 0.0)[0] as SpiritAbility
	var a := _dummy_near(Vector3(7, 1, -20))
	var b := _dummy_near(Vector3(-7, 1, -24))
	await _place(NEAR_FOCUS)
	sp.set_spirit(water)
	# Flutwelle mitten zwischen beide Dummies: Splash macht beide nass.
	var mid := Node3D.new()
	arena.add_child(mid)
	mid.add_to_group("lock_target")
	mid.global_position = (a.get_lock_point() + b.get_lock_point()) * 0.5
	var hit := []
	var on_hit := func(t: Node, _d: float, _tag: String, _p: Vector3) -> void: hit.append(t)
	sp.hit_landed.connect(on_hit)
	flut.splash_radius = 9.0  # Dummies stehen 14 m auseinander
	sp.use_ability(flut, mid)
	flut.splash_radius = 6.0
	_check(hit.has(a) and hit.has(b), "Splash trifft beide Dummies")
	_check(StatusEffects.of(a).has(S.WET) and StatusEffects.of(b).has(S.WET), "Splash legt Durchnaesst auf beide")
	sp.set_spirit(fire)
	var combos := []
	var on_combo := func(t: Node, n: String, dmg: float) -> void: combos.append([t, n, dmg])
	sp.combo_landed.connect(on_combo)
	var hp0 := a.hp
	sp.use_ability(entladung, a)
	_check(combos.size() == 1 and combos[0][1] == "Kurzschluss", "Feuer-Entladung auf nasses Ziel = Kurzschluss")
	_check(is_equal_approx(hp0 - a.hp, entladung.damage * 2.0), "Bonus-Schaden x2 (%.0f)" % (hp0 - a.hp))
	sp.hit_landed.disconnect(on_hit)
	sp.combo_landed.disconnect(on_combo)
	mid.queue_free()
	StatusEffects.of(b).clear()
	sp.set_spirit(g.spirit_roster.field_spirit())


func _test_temperature() -> void:
	print("Temperatur aus Region, Tageszeit, Wetter")
	climate.set_physics_process(false)
	var R := WorldSectorData.Region
	var hot: float = ClimateComponent.REGION_TEMP[R.LOOP_DESERT] + ClimateComponent.DAY_SWING + ClimateComponent.WEATHER_OFFSET[0]
	var cold: float = ClimateComponent.REGION_TEMP[R.LOOP_MOUNTAIN] - ClimateComponent.DAY_SWING + ClimateComponent.WEATHER_OFFSET[4]
	_check(hot >= climate.heat_threshold, "Wueste, Mittag, klar = Hitze (%.0f°)" % hot)
	_check(cold <= climate.cold_threshold, "Berg, Nacht, Sturm = Kaelte (%.0f°)" % cold)
	_check(ClimateComponent.REGION_TEMP[R.HARDCORE_FIRE] > climate.heat_threshold
			and ClimateComponent.REGION_TEMP[R.HARDCORE_ICE] < climate.cold_threshold, "Hardcore: Vulkan heiss, Eis kalt")
	var cycle := world.get_node("DayNightCycle") as DayNightCycle
	var t_day := climate.ambient_temperature()
	cycle.advance(0.5)  # 12 h weiter
	_check(climate.ambient_temperature() < t_day, "nachts kuehler als tagsueber (%.0f° -> %.0f°)" % [t_day, climate.ambient_temperature()])
	var map := world.get_node("WorldMap") as WorldMapManager
	var data := map.map.sector(map.current_sector(g))
	_check(data != null and climate.region_temperature() == ClimateComponent.REGION_TEMP[data.region]
			and climate.region_temperature() > climate.cold_threshold and climate.region_temperature() < climate.heat_threshold,
			"aktueller Sektor %s: %.0f° (mild)" % [data.id if data else &"?", climate.region_temperature()])


func _test_heat() -> void:
	print("Hitze")
	var hc := g.health
	hc.reset()
	climate.step(44.0, 1.0)
	_check(climate.heat_stage == 1, "ueber der Schwelle: Hitze I")
	var hp0 := hc.hp
	_run_climate(44.0, 10.0)
	var slow := hp0 - hc.hp
	_check(slow > 0.0 and slow <= ClimateComponent.HEAT_DRAIN[1] * 10.0 + 0.01, "Hitze I: langsamer HP-Verlust (%.1f in 10 s)" % slow)
	_run_climate(44.0, climate.heat_severe_time)
	_check(climate.heat_stage == 2, "anhaltende Hitze: Hitze II")
	hp0 = hc.hp
	_run_climate(44.0, 10.0)
	var fast := hp0 - hc.hp
	_check(fast > slow * 3.0, "Hitze II: deutlich staerker (%.1f in 10 s)" % fast)
	_run_climate(44.0, 120.0)
	_check(hc.is_dead() and g.is_dead(), "anhaltende Hitze toetet (kein 1-HP-Halt)")
	await g.respawned
	_check(not g.is_dead() and hc.hp == hc.max_hp, "Wiedereinstieg mit vollem Leben")
	_run_climate(20.0, 1.0)
	_check(climate.heat_stage == 0, "Abkuehlen: Stufe weg")
	hp0 = hc.hp
	_run_climate(20.0, 5.0)
	_check(hc.hp == hp0, "kein HP-Verlust bei angenehmer Temperatur")
	_run_climate(20.0, 60.0)
	hc.reset()


func _test_cold() -> void:
	print("Kaelte")
	var speed0 := g.winch_speed()
	_check(g.climate_factor() == 1.0, "ohne Kaelte Faktor 1.0")
	var factors: Array[float] = []
	_run_climate(-8.0, 1.0)
	factors.append(g.climate_factor())
	_run_climate(-8.0, climate.cold_step_time)
	factors.append(g.climate_factor())
	_run_climate(-8.0, climate.cold_step_time)
	factors.append(g.climate_factor())
	_run_climate(-8.0, climate.cold_step_time * 3.0)
	_check(climate.cold_stage == 3 and factors[0] > factors[1] and factors[1] > factors[2]
			and g.climate_factor() == factors[2], "Kaelte I -> II -> III, Tempo %s (Deckel Stufe III)" % str(factors))
	_check(is_equal_approx(g.winch_speed(), speed0 * factors[2]), "Seil-Winde gebremst (%.1f -> %.1f m/s)" % [speed0, g.winch_speed()])
	_check(g.health.hp == g.health.max_hp, "Kaelte kostet keine HP, nur Dynamik (%.1f)" % g.health.hp)
	_check(climate.status_text().begins_with("Kaelte III"), "HUD-Text: %s" % climate.status_text())
	_run_climate(20.0, 1.0)
	_check(climate.cold_stage == 0 and g.climate_factor() == 1.0, "Aufwaermen: volle Dynamik")


func _test_counters() -> void:
	print("Konter: Spirits + SafeZone")
	var water := SpiritLibrary.get_spirit(SpiritData.Element.WATER)
	var fire := SpiritLibrary.get_spirit(SpiritData.Element.FIRE)
	var light := SpiritLibrary.get_spirit(SpiritData.Element.LIGHT)
	var life := SpiritLibrary.get_spirit(SpiritData.Element.LIFE)
	var roster := g.spirit_roster
	roster.set_roster(_list(water, fire, life))
	_check(climate.buffered(44.0) == 44.0 - climate.spirit_buffer, "Wasser-Spirit kuehlt Hitze (44° -> %.0f°)" % climate.buffered(44.0))
	_check(climate.buffered(-8.0) == -8.0, "Wasser hilft nicht gegen Kaelte")
	roster.set_field_spirit(1)
	_check(climate.buffered(-8.0) == -8.0 + climate.spirit_buffer, "Feuer-Spirit waermt Kaelte (-8° -> %.0f°)" % climate.buffered(-8.0))
	roster.set_roster(_list(light, fire, life))
	_check(climate.buffered(44.0) == 44.0, "anderer Spirit puffert nicht")
	var map := world.get_node("WorldMap") as WorldMapManager
	_check(not map.is_in_safe_zone(g) and climate.effective_temperature() == climate.buffered(climate.ambient_temperature()),
			"draussen: gefuehlte = Umgebungs-Temperatur")


# --- Helfer ---------------------------------------------------------------
func _list(a: SpiritData, b: SpiritData, c: SpiritData) -> Array[SpiritData]:
	return [a, b, c]


## Klima `seconds` lang bei Temperatur t in 0.1-s-Schritten simulieren.
func _run_climate(t: float, seconds: float) -> void:
	for i in roundi(seconds * 10.0):
		climate.step(t, 0.1)


func _emitter(fx: StatusEffects, status_name: String) -> CPUParticles3D:
	var n := fx.get_node_or_null("FX_" + status_name)
	return n as CPUParticles3D if n and not n.is_queued_for_deletion() else null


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


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	print(("  [OK]   " if ok else "  [FAIL] ") + label)
	if not ok:
		_fails += 1
